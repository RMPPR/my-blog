APK 本体：
    通常安装到 /data/app/package-random/base.apk

Dex：
    仍然在 APK 里的 classes.dex / classes2.dex 等。

AOT/JIT/verify 产物：
    通常在 /data/app/package-random>/oat/isa/base.odex
    以及 /data/app/package-random/oat/isa/base.vdex
    某些版本/场景下可能还有 base.art。

Native .so：
    要么被解压到 /data/app/package-random/lib/isa/
    要么仍然保留在 APK 内，由 linker 直接从 APK 映射加载。

运行时：
    App 进程由 zygote fork 出来；
    ART 在进程内加载 APK 的 dex/oat/vdex；
    native 库在 System.loadLibrary 或 framework 需要时由 linker 加载。

##  app被运行时的过程：
Launcher
  -> Binder 调用 system_server 中的 ActivityTaskManager/ActivityManager
  -> system_server 查询 PackageManager，确定要启动哪个 package、activity、uid、进程名
  -> 如果目标 App 进程不存在，请求 zygote fork
  -> zygote fork 出 App 进程
  -> App 子进程 specialize：设置 uid/gid、SELinux context、进程名、cgroup、rlimit 等
  -> 子进程进入 ActivityThread.main()
  -> system_server 通过 Binder 调用 bindApplication
  -> App 进程创建 ClassLoader，加载 APK/dex/oat/vdex
  -> 创建 Application 对象
  -> 创建并启动 Activity

App 进程不是从零加载一切。它是从 zygote fork 出来的，所以一开始已经继承了 zygote 的很多内容：
已加载的 libart.so
已初始化的 ART Runtime
boot classpath 中的 framework 类
预加载的 framework class
预加载资源
部分系统 native 库
zygote heap / boot image 映射

这就是 zygote 模型的意义：很多系统类和资源在 zygote 中已经加载好，App 进程 fork 后通过 copy-on-write 共享这些只读或未修改页面，减少启动成本和内存占用。你的文档中也提到，zygote 是 Java 世界的第一个进程，其他 App 进程和 system_server 从 zygote fork 后，会继承预加载类。

## ART的职责
第一类是“执行前/执行中的代码准备”：
dex 加载
dex 校验
dex quickening
AOT 编译 dex2oat
JIT 编译热点方法
解释执行未编译方法
加载 oat / odex / vdex / art 文件
方法解析和入口设置

第二类是“程序运行时管理”：
Java 对象分配
Java heap 管理
GC 垃圾回收
Java Thread 与 pthread 的绑定
ThreadState / ThreadList 管理
JNI 调用边界管理
异常处理
synchronized / monitor
ClassLoader / 类加载
反射
栈回溯
debugger / profiler
signal / fault 处理
deoptimization

**OAT** 是一种 ART 编译产物格式，本质上是 ELF 文件，里面可以包含 dex 相关信息、AOT 编译后的机器码、方法元数据、映射表等。

**ODEX** 通常可以理解为 optimized dex / optimized oat-dex 文件，是 Android 实际落盘时常见的编译产物文件名。现代 Android 中，`.odex` 文件里面装的通常就是 oat 格式内容。

## Hook技术
在 Android/ART 里，常见 hook 大概分四类：
1. Java/ART 方法 hook
2. JNI/native 方法 hook
3. PLT/GOT hook
4. inline hook

#### 第一类：Java/ART 方法 hook，改的是 ART 方法入口。

Java/Kotlin 方法最终在 ART 里会对应一个 native 层的 `ArtMethod` 结构。这个结构不是 Java 对象，而是 ART 用来描述某个方法的运行时元数据。它里面记录了方法所属类、dex method index、访问标志、hotness、以及最关键的：**这个方法应该从哪里开始执行**。

dex 方法运行时可能走解释器、AOT 机器码、JIT 机器码。ART 因此需要为方法维护入口地址。典型概念包括：
entry_point_from_quick_compiled_code:
    指向 AOT/JIT compiled code 或解释器桥接入口。

entry_point_from_jni:
    native 方法对应的 JNI 函数入口。

interpreter bridge:
    如果没有机器码，或者强制解释执行，就进入解释器桥。

Java 方法 hook 的核心就是：**让某个 Java 方法的 ArtMethod 入口不再指向原始 compiled code，而是指向 hook 框架自己的 bridge/trampoline。**

尤其要注意 **inlining**。如果一个方法已经被 AOT/JIT 内联进调用者，那么修改被调方法的入口不一定能影响已经内联的调用点。比如：
int x = foo();
如果 `foo()` 被内联到 caller 中，caller 里可能已经没有一次真实的 `call foo`。这时只改 `foo` 的入口地址，可能拦不到这个调用。这也是为什么很多 hook 框架会处理 deoptimization，强制某些方法回到解释执行或禁用内联。

## 第二类：JNI/native 方法 hook，改的是 native 方法入口。

Java native 方法长这样：

```
public native int check(String s);
```

它在 ART 中仍然有一个 `ArtMethod`，但这个方法的执行入口最终会指向一个 native 函数。这个 native 函数可能来自：

```
静态注册：    函数名形如 Java_com_example_App_check
动态注册：    JNI_OnLoad 中调用 RegisterNatives，把 Java 方法映射到 C/C++ 函数指针
```

动态注册时，本质上会有一张映射表：

```
JNINativeMethod methods[] = {    {"check", "(Ljava/lang/String;)I", (void*)native_check}};
```

ART 记录这个 Java native 方法对应的 native function pointer。JNI hook 可以修改的地方有两种：

```
1. 修改 ArtMethod 中 native entrypoint
2. 拦截 RegisterNatives，把原始 fnPtr 换成 hook fnPtr
```

原来：
Java check()
  -> ArtMethod native entry
  -> native_check()
hook 后：
Java check()
  -> ArtMethod native entry
  -> hook_native_check()
       -> before logic
       -> original native_check()
       -> after logic
#### PLT/GOT hook，改的是动态链接器的函数解析入口。
这是 native 层 hook。它不关心 ART 的 `ArtMethod`，而是针对 ELF 动态链接机制。

一个 `.so` 调用外部函数，比如：
open()
read()
connect()
strcmp()
malloc()
编译后通常不是直接写死函数绝对地址，而是通过 PLT/GOT 间接跳转。简化理解：

```
caller in libfoo.so  -> PLT stub  -> GOT slot  -> real function address
```

GOT 表里保存的是目标函数的真实地址。PLT/GOT hook 的核心就是：**把 GOT 表中某个函数地址替换成 hook 函数地址**。

原来：

```
libfoo.so calls open()  -> GOT["open"] = libc.open  -> libc.open()
```

hook 后：

```
GOT["open"] = my_openlibfoo.so calls open()  -> my_open()       -> before logic       -> libc.open()       -> after logic
```

所以这里修改的“跳转地址”是：

```
ELF GOT 表项中的函数地址
```

这类 hook 的优点是比较稳定，不需要改代码段机器指令；缺点是只能影响通过该 GOT 表项间接调用的函数。如果目标代码已经直接调用、静态链接、内联，或者走其他路径，就拦不到。

#### 第四类：inline hook，直接改目标函数开头的机器指令。
inline hook 是最底层、最直接的一种 native hook。它不改 `ArtMethod`，也不改 GOT，而是直接修改目标函数开头几条机器指令，把它改成跳转到 hook 函数。
原始 native 函数：
target:
    instr_1
    instr_2
    instr_3
    ...
inline hook 后：
target:
    branch hook_function
    nop / padding
    ...

hook_function:
    before logic
    call original_trampoline
    after logic

问题是：如果直接覆盖 `target` 开头指令，那么原始函数前几条指令丢了。所以 hook 框架通常会构造一个 trampoline：
original_trampoline:
    被覆盖的原始指令副本
    jump back to target + N
caller
  -> target
       -> branch hook_function
            -> before logic
            -> original_trampoline
                 -> instr_1
                 -> instr_2
                 -> jump target+N
            -> after logic