## 参考博文：
[1] https://blog.csdn.net/lyabc123456/article/details/134956749
## 基础知识
### dex文件
一个Class对应一个Java源码文件，一个dex文件对应多个Java源码文件，在class2dex的过程中，对每一个java会生成一个同名的.class，然后将不同的.class合并为一个classes.dex
这种做法的优点在于不同的class文件可能存在重复的字符串信息，另外一个class依赖于另一个class的话可以减少在虚拟机中的I/O操作
注意，在Java和class文件中采用的是大端，但在dex文件中采用的是小端
### dex文件结构：
- header：类型为header_item
- string_ids：类型为string_id_item，存储和字符串相关的信息
- type_ids：类型为type_id_item，存储类型相关的信息（由`TypeDescriptor` 描述）
- field_ids`：数组，元素类型为`field_id_item`，存储成员变量 信息，包括变量名、类型等。
- `method_ids`：数组，元素类型为`method_id_item`，存储成员函数信息包括函数名、参数和返回值类型等。
- class_defs：数组，元素类型为class_def_item，存储类的信息。
- data：Dex文件重要的数据内容都存在data区域里。一些数据结构会通过如xx_off这样的成员变量指向文件的某个位置，从该位置开始，存储了对应数据结构的内容，而xx_off的位置一般落在data区域里。
- link_data：理论上是预留区域，没有特别的作用。
### dex指令码
Dex 指令码的条数和 Class 指令码差不多，都不超过 255 条，但是 Dex 文件中存储函数内容的insns数组（位于code_item结构体里）却比Class文件中存储函数内容的code 数组（位于 Code 属性中）解析起来要有难度。其中一个原因是 Android 虚拟机在执行指令码的时候不需要操作数栈，所有参数要么和 Class 指令码一样直接跟在指令码后面，要么就存储在寄存器中。对于参数位于寄存器中的指令，指令码就需要携带一些信息来表示该指令执行时需要操作哪些寄存器。
![[Pasted image 20260609160933.png]]
字节操作码只有8位，因此不会超过255个操作，但是dex的指令码与第一个参数混在一起构成了一个双字节元素，其中低8位为指令码，高8位为参数。
code_item.insn是用来存放函数中代码的数组，他是一个ushort类型，即每个数组只有16位，其中小端是opcode，大端是参数
指令格式编号：

| 格式    | 含义                              | 典型指令                                  |
| ----- | ------------------------------- | ------------------------------------- |
| `10x` | 1 个 `ushort`，0 个寄存器，无额外数据       | `nop`、`return-void`                   |
| `12x` | 1 个 `ushort`，2 个寄存器，无额外数据       | `move vA, vB`                         |
| `21c` | 2 个 `ushort`，1 个寄存器，1 个常量池索引    | `const-string vAA, string@BBBB`       |
| `22x` | 2 个 `ushort`，2 个寄存器，无额外非寄存器数据   | `move/from16 vAA, vBBBB`              |
| `23x` | 2 个 `ushort`，3 个寄存器，无额外数据       | `add-int vAA, vBB, vCC`               |
| `31i` | 3 个 `ushort`，1 个寄存器，32-bit 立即数  | `const vAA, #+BBBBBBBB`               |
| `35c` | 3 个 `ushort`，最多 5 个寄存器，1 个常量池索引 | `invoke-virtual {vC, ...}, meth@BBBB` |
| `51l` | 5 个 `ushort`，1 个寄存器，64-bit 立即数  | `const-wide vAA, #+BBBBBBBBBBBBBBBB`  |
|       |                                 |                                       |
|       |                                 |                                       |
## Java字节码编译和C/C++编译的区别
![[Pasted image 20260609170653.png]]
原因是因为Java字节码在被编译的时候虚拟机会添加一些必要和特殊的指令，使得机器码在实际执行的时候离不开虚拟机管控，举例：
- Java虚拟机的垃圾回收器做对象标记前，往往会设置一个标志，表示自己要做对象标记了。- 其他线程运行时要经常检查这个标志，发现这个标志为`true`时，这些线程就得等待，好让垃圾回收器能安全地做对象标记。否则的话，垃圾回收器一边做对象标记，其他线程同时又去创建对象或更改对象间的引用关系，这将导致对象标记不准确，影响垃圾回收。
Android 在 Dalvik 时代采用的是 Java 虚拟机技术中较为成熟的 Just-In-Time（即时编译， 简写为 JIT）编译方案，JIT 会将热点 Java 函数的字节码转换成机器码，这样可提升虚拟机的运行速度。而 Android 虚拟机换为 ART 后，Google 最初却非常激进地抛弃了 JIT，转而采用了 Ahead-Of-Time（预编译，简写为 AOT）编译方案。AOT 导致系统在安装应用程序之时就会尝试将 APK 中大部分 Java 函数的字节码转换为机器码，其尽一切可能提升虚拟机运行速度的努力用心良苦。但 AOT 却带来了应用程序安装时间过长，编译生成的 oat 文件过大等一系列较为影响用户体验的副作用。为此，Android 在 7.0（Nougat）中对 ART 虚拟机进行了改造，综合使用了 JIT、AOT 编译方案，解决了纯 AOT 的弊端，同时还达到了预期目标。


## 为什么dalvik虚拟机在高android版本被弃用了但编译java的过程仍然要先编译为dex？
1. 构建流程现状：.java → .class → .dex (通过d8) → 打包进APK。设备安装时，dex2oat将dex编译成.oat (或.vdex) 用于ART。
    
2. 为什么必须保留dex这一中间步骤：  
    a. dex是Android应用的跨平台中间表示(IR)，独立于CPU架构和ART版本。APK包含dex，体积小。设备端负责将其编译为本地机器码(oat)，以适配具体硬件和系统版本。  
    b. 运行时仍然依赖dex：ART需要dex中的元数据(类、方法、调试信息)用于反射、异常处理、GC等。oat文件内通常包含完整的dex副本（或vdex包含），可见dex不可或缺。  
    c. 兼容性和可重编译：设备OTA更新、ART升级后可能需要重新编译，此时仍需要原始dex文件。如果分发的是oat，则无源可编译，导致兼容性问题。  
    d. 构建工具链分离：开发者构建无需考虑目标机器架构，设备端dex2oat可以高度优化。如果直出oat，要么APK包含所有架构的oat巨大，要么设备需处理Java源码编译（太重）。  
    e. 历史积累和生态：所有库、框架、调试工具、字节码操作都基于dex。直接更改代价巨大且无必要。

## ART上的ELF文件.oat

### ELF文件
![[Pasted image 20260609172001.png]]

图4-1表明，我们从不同角度（View）来观察ELF的话，将会看到不同的信息。

- Linking View：链接视图，它是从编译链接的角度来观察一个ELF文件应该包含什么内容。
- Execution View：执行视图，它是从执行的角度（可执行文件或动态库文件）来观察一个ELF文件应该包含什么信息。
介绍几个关键的.text和.bss等section。
- .text section：用于存储程序的指令。简单点说，程序的机器指令就放在这个section中。根据规范，.text section的 sh_type 为 SHT_PROGBITS（取值为1），意为 Program Bits，即完全由应用程序自己决定（程序的机器指令当然是由程序自己决定的），sh_flags 为 SHF_ALLOC（当ELF文件加载到内存时，表示该Section会分配内存）和 SHF_EXECINSTR（表示该Section包含可执行的机器指令）。
- .bss section：bss 是 block storage segment 的缩写。ELF规范中，.bss section包含了一块内存区域，这块区域在ELF文件被加载到进程空间时会由系统创建并设置这块内存的内容为 0。注意，.bss section 在 ELF 文件里不占据任何文件的空间，所以其 sh_type 为 SHF_NOBITS（取值为8），它只是在ELF加载到内存的时候会分配一块由 sh_size 指定大小的内存。.bss 的sh_flags 取值必须为 SHF_ALLOC 和 SHF_WRITE（表示该区域的内存是可写的。同时， 因为该区域要初始化为0，所以要求该区域内存可写）。什么样的数据应该属于 .bss section 呢？如果读者在 main.c 中定义一个全局的＂int a = 0＂之后，生成的 main.o 就包含有效的 .bss section了。
- .data section：.data 和 .bss 类似，但是它包含的数据不会初始化为0。这种情况下就需要在文件中包含对应的信息了。所以 .data 的 sh_type 为 SHF_PROGBITS，但 sh_flags 和 .bss 一样。读者可以尝试在 main.c 中定义一个比如＂char c = 'f'＂这样的变量就能看到 .data section 的变化了。
- .rodata section：包含只读数据的信息，比如 main.c 中 printf 里的字符串就属于这一类。 它的 sh_flags 只能为 SHF_ALLOC。

### 虚拟机的创建与启动
#### 阶段一：init启动zygote进程
在android系统中java虚拟机由zygote创建而来，假设目标设备为32位CPU架构，zygote 进程对应的配置脚本文件是system/core/rootdir/init.zygote32.rc，该文件描述了init该如何启动zygote进程，如图7-1所示。
Android系统启动时，最早由init进程解析.rc配置文件，这个配置文件告诉zygote服务，启动哪个二进制，传什么参数，通常入口程序是app_process
![[Pasted image 20260610082648.png]]
这个阶段的核心任务就是把zygote进程拉起来
#### 阶段二：进入AndroidRuntime::start
ART的start函数，位置frameworks/base/core/jni/AndroidRuntime.cpp
![[Pasted image 20260610083441.png]]
这一阶段的关键是要做启动VM前的准备工作，包括确定要加载哪个VM，准备JNI环境，准备VM启动参数，后续进入startVm创建JavaVM
上述代码中和启动ART虚拟机密切相关的两个重要函数如下所示。

- `Jnilnvocation`的`Init`函数：它将加载ART虚拟机的核心动态库。
- `AndroidRuntime`的`startVm`函数：在ART虚拟机对应的核心动态库加载到`zyogte`进程后，该函数将启动ART虚拟机。
#### 阶段三：JNIinvocation::init加载libart.so
![[Pasted image 20260610083542.png]]

由上述代码可知，我们将从 libart.so 里将取出并保存三个函数的函数指针：
dlsym("JNI_CreateJavaVM")  
-> dlsym("JNI_GetCreatedJavaVMs")  
-> dlsym("JNI_GetDefaultJavaVMInitArgs")
- 这三个函数的代码位于 java_vm_ext.cc 中。
- 第二个函数JNI_CreateJavaVM用于创建Java虚拟机，所以它是最关键的。
#### AndroidRuntime startVm 构造参数并调用JNI_CreateJavaVM

`startVm` 的主要工作不是自己实现虚拟机，而是准备一大堆启动参数，然后调用 `JNI_CreateJavaVM`。这些参数通常包括：

```
堆大小参数GC 
参数JIT / AOT 
相关参数boot 
classpathsystem 
classpathcheckjni 
参数调试参数zygote 
模式参数JNI 
版本信息
```
接着来看AndroidRuntime的startVm函数，代码如下所示。
![[Pasted image 20260610083841.png]]
如上述代码中的注释所言， `JNI_CreateJavaVM` 函数并非是`Jnilnovcation` `Init`从 `libart.so`获取的那个`JNI_CreateJavaVM`函数。相反，它是直接在`AndroidRuntime.cpp`中定义的，其代码如下所示。
![[Pasted image 20260610084308.png]]
#### 五阶段：libart.so的JNI_createJavaVM创建Runtime对象
![[Pasted image 20260610083911.png]]
在上述libart.so的JNI_CreateJavaVM代码中，我们见到了ART虚拟机的化身Runtime（即 ART虚拟机在代码中是由Runtime类来表示的）。其中：
Runtime::Create 将创建一个Runtime对象。
Runtime::Start 函数将启动这个Runtime对象，也就是启动Java虚拟机。
先来看 Runtime 对象的创建。

VM 和 Runtime:
虚拟机一词的英文为Virtual Machine（简写为VM）。Runtime则是另外一个在虚拟机 技术领域常用于表示虚拟机的单词。Runtime也被翻译为运行时，在本书中，笔者使用虚拟机来表示它。在ART虚拟机Native层代码中，Runtime是一个类。而JDK源码里也有一个Runtime 类（位于java.lang包下）。这个Java Runtime类提供了一些针对整个虚拟机层面而言的API，比如exit（退出虚拟机）、gc（触发垃圾回收）、load（加载动态库）等。

#### 阶段六：Runtime::Start 真正启动虚拟机运行。
`Runtime::Create` 更像“构建”，`Runtime::Start` 更像“点火”。文档也明确区分了这两个函数：`Runtime::Create` 创建 Runtime，`Runtime::Start` 启动 Runtime。

`Runtime::Start` 大致会做这些事情：

```
1. 把当前 native 线程 attach 到虚拟机
2. 创建主线程对应的 Thread 对象
3. 启动或准备 GC 相关线程
4. 启动调试、信号、运行时辅助线程
5. 完成 class linker / boot class 初始化
6. 让 JNI 环境正式可用
7. 让后续可以调用 Java main 方法
```

这一阶段结束后，ART 虚拟机就已经处于可运行状态。也就是说，native 代码可以通过 JNI 去找 Java 类、调用 Java 方法。
#### 阶段七：回到 AndroidRuntime，执行 ZygoteInit.main
ART Runtime 启动完成后，zygote 还没有完成全部工作。接下来 AndroidRuntime 会进入 Java 层，调用类似：

```
com.android.internal.os.ZygoteInit.main()
```

从这里开始，zygote 进入 Java 世界。后续会做：

```
1. 注册 Android framework 的 native 方法
2. 预加载 framework class
3. 预加载资源
4. 创建 system_server
5. 打开 socket，等待 AMS 请求 fork 应用进程
```

严格说，这部分已经不是“ART Runtime 自身启动”的核心，而是“zygote Java 层初始化”。但是在 Android 系统启动链路里，它紧跟在 ART 启动之后，所以很多资料会把它放在一起讲。

#### 整体调用链
init
  -> 解析 init.zygote32.rc
  -> 启动 app_process / zygote

zygote native main
  -> AndroidRuntime::start

AndroidRuntime::start
  -> JniInvocation::Init
       -> 加载 libart.so
       -> 解析 JNI_CreateJavaVM 等函数指针

  -> AndroidRuntime::startVm
       -> 准备 VM 参数
       -> 调用 JNI_CreateJavaVM

libart.so::JNI_CreateJavaVM
  -> Runtime::Create
       -> 创建 Runtime
       -> 初始化堆、GC、线程、类加载、JNI、boot image 等

  -> Runtime::Start
       -> 启动 Runtime
       -> attach 当前线程
       -> 启动运行时必要线程

AndroidRuntime::start
  -> 调用 ZygoteInit.main
       -> 进入 Java 层 zygote 初始化
       -> preload
       -> start system_server
       -> 等待 fork app

## 内存映射
MemMap是一个辅助工具类，它封装了和内存 映射（memory map）有关的操作。
- MemMap使用mmap、msync、mprotect等系统调用来完成具体的内存映射、设置内存读写权限等相关操作。它可创建基于文件的内存映射以及匿名内存映射。
- mmap 系统调用的返回值只是一个代表地址的指针，而MemMap则提供了更多的成员变量来辅助我们更好地使用mmap得到的这块映射内存。比如，每一个MemMap对象都有一个名称。
- 另外，对于非x86_64的64位平台，如果要想映射内存到进程的低2G空间地址的话（即想在非x86_64的64位平台上使用mmap的MAP_32BIT标志），MemMap需要做一些特殊处理。

与线程同步相关的辅助类

ART 提供了 Mutex、ReadWriteMutex、ConditionVariable 等辅助类来实现互斥锁、条件变量等常用的同步操作。它们定义于mutex.h中，不同平台的实现略有不同。另外，ART 还借助一种称之为 Lock Hierarchies 的方法来解决线程同步时经常出现的因为使用锁的顺序不一样导致死锁的问题（即线程应该按相同的顺序抢占互斥锁，比如先锁住互斥锁A，接着再锁住互斥锁B，否则极易出现死锁的情况）。在 Lock Hierachies 体系下，互斥锁可以设置一个优先级，如果某个资源需要多个锁来保护的话，只有先拿到高优先级的锁之后才能去抢占低优先级的锁。如果顺序反了，运行时可以采取报错或程序退出的方式来处理。注意，LockHierachies 只是提供了解决死锁问题的思路，读者可结合 ART 代码以及下文的资料 http://www.drdobbs.com/parallel/use-lock-hierarchies-to-avoid-deadlock/204801163 来加深对它的认识。

## OAT文件
oatfilemanager介绍
`OatFileManager`用于管理虚拟机加载的`oat`文件。`dex`字节码编译成**机器码**后，相关内容会存储在一个以`.oat`为后缀名的文件里。我们先来简单认识 OAT 文件的格式。
![[Pasted image 20260610094759.png]]
图7-3展示了OAT文件的部分内容及格式。

- 一个OAT文件包含一个OatHeader头结构。注意，这个OatHeader信息并不存储在OAT文件的头部。OAT文件其实是一个ELF格式的文件，相关信息存储在ELF对应的段中。
- Oat文件是怎么来的呢？ 它是对jar包或apk包中的dex项（名为classes.dex、 classes2.dex、classes3.dex等，其实就是dex文件打包到jar或apk里了。以后我们统称它们为dex文件，而不必理会它们是单独的.dex文件还是jar或apk包中的一项）进行编译处理后得到的（该过程借助dex2oat来完成）。jar或apk中可包含多个dex项（即所谓的multidex），每一个jar或apk中的所有dex文件在oat文件中对应都有一个OatDexFile项，OatDexFile项存储了一些信息，比如它所对应的dex文件的路径、dex文件的校验以及其他各种信息在oat文件中的位置（offset）等。
- OatDexFile区域之后的是DexFile区域。在生成oat文件时，jar或apk 中 classes.dex 的（如果有多个话，则包含classes2.dex、classes3.dex）内容会完整地拷贝到Oat文件中对应的DexFile区域。简单点说，OAT文件里的一个DexFile项包含一个.dex文件的全部内容。通过在OAT文件中包含dex文件的内容，ART虚拟机只需要加载OAT文件即可获取相关信息，而不需要单独再打开dex文件了。当然，这种做法也使得 OAT 文件尺寸较大。
- 现在回过头来看OatDexFile。每一个OatDexFile 对应一个DexFile项。OatDexFile中有一个dex_file_offset 成员用于指明与之对应的DexFile 在 OAT 文件里的偏移量。当然，OatDexFile还有其他类似的成员（以offset_做后缀）用于指明其他信息在OAT文件里的偏移量。
APK / JAR
  ├── classes.dex
  ├── classes2.dex
  └── classes3.dex

dex2oat 编译后：

OAT / VDEX
  ├── OatHeader
  ├── OatDexFile[0]  -> 描述 classes.dex
  ├── OatDexFile[1]  -> 描述 classes2.dex
  ├── OatDexFile[2]  -> 描述 classes3.dex
  ├── DexFile 数据   -> 保存 dex 原始内容或 verified/quickened dex
  ├── compiled code  -> dex 方法编译得到的本地机器码
  ├── mapping table  -> dex pc 到 native pc 的映射
  ├── vmap / stack map / GC map
  └── method header / entry point 等 ART 运行时结构
  ART 的 dex2oat 不是简单地把 dex 指令一条条机械替换成机器指令，而是有编译器流水线。概念上类似普通编译器：
Dex bytecode
  -> 解析 method / code_item
  -> 构建中间表示 IR
  -> 做类型、控制流、数据流分析
  -> 做优化
  -> 选择目标架构指令
  -> 寄存器分配
  -> 生成机器码
  -> 写入 oat
  在 ART 里，这套编译器后来主要是 Optimizing Compiler。它会把 dex 方法转换成内部 IR，常见说法是 HGraph / HInstruction 这类结构。之后进行优化，例如：
常量折叠
死代码删除
内联
边界检查消除
空指针检查消除
类型检查优化
循环优化
寄存器分配
指令选择

dex的数据保留可用于：
类加载：
    ART 要知道有哪些 class、super class、interface、method、field。

反射：
    Java 代码可以通过 Class、Method、Field 查询运行时结构。

异常处理：
    抛异常时要根据 dex pc / catch handler 找异常处理逻辑。

调试和栈回溯：
    native pc 需要映射回 dex pc、方法名、行号。

GC：
    ART 需要知道某个 safepoint 上哪些寄存器/栈槽是对象引用。

解释执行 / fallback：
    不是所有方法都一定被 AOT 编译，仍可能解释执行或 JIT 编译。

去优化 deoptimization：
    优化后的机器码需要在某些情况下退回解释器状态。

### zygote的预加载类
在 `frameworks/base`下有一个`preloaded-classes`文件，其内容是希望加载到 `zygote` 进程里的类名（按照JNI格式定义），这些类包含在不同的 boot oat 文件里。图7-5展示了其中的部分内容。
![[Pasted image 20260610100718.png]]
图7-5中 “…” 号是由笔者添加的省略号。由于zygote是Java世界的第一个进程，其他APP进程（包括 system server 进程）均由zygote进程fork而来。所以：
- 这些加载到 zygote 进程里的类也叫预加载类，即所谓的 preloaded classes。
- 根据 linux 进程 fork 的机制，其他 APP 进程从 zygote fork 后，将继承得到这些预加载的类。
## 信号处理和 SignalAction 介绍
### 信号处理
Linux系统中，一个进程可以接收来自操作系统或其他进程发送的信号（Signal）。简单点说，信号就是事件（event），代表某个事件发生了，而接收进程可以对这些事件进行有针对性的处理。

Linux 系统支持POSIX中的标准和实时两大类信号。ART只处理标准信号。
信号由信号 ID（一个正整数）来唯一标示。每一个信号都对应有一个信号处理方法。信号处理方法是指当某个进程接收到一个信号时该如何处理它。进程可以为某些信号设置特定的处理方法。如果不设置的话，操作系统将使用预先规定好的办法来处理这些信号，也就是所谓的默认处理。
一个进程可以阻塞某些信号（block signal）。阻塞的意思是指这些信号只要发生的话还是会由操作系统投递到目标进程的信号队列中，只不过OS不会通知进程进行处理而已。这些被阻塞的信号（pending signal）将存储在目标进程的信号队列中，一旦进程解除它们的阻塞，OS就会通知进程进行处理。
![[Pasted image 20260610101224.png]]
![[Pasted image 20260610101325.png]]
如果想要为某个信号设置信号处理结构体的话，需要使用系统调用`sigaction`，其定义如下。
![[Pasted image 20260610101341.png]]
#### SignalAction 类介绍
现在来看看ART基于上述内容所提供的封装类 SignalAction。由上述代码可知，我们可以为一个SignalAction对象：

- 直接设置一个特殊的信号处理函数。该步骤借助 SetSpecialHandler 函数来完成。
- 设置一个信号处理结构体。该步骤借助SetAction来完成。
使用第一种方法的话必须调用 SetSpecialSignalHandlerFn函数。
#### FaultManager介绍
FaultManager的初始化步骤中涉及FaultManager的构造函数 以及Init函数。先来看 FaultManager 的构造函数，代码如下所示
![[Pasted image 20260610101537.png]]

接着来看Init函数，代码如下所示。
![[Pasted image 20260610101546.png]]
接下来要区分两类信号来源。

一类是**其他进程主动发送的异步信号**。例如：

```
kill -SIGQUIT <pid>
kill -SIGTERM <pid>
kill -SIGKILL <pid>
```

这类确实可以看成一种 IPC，但它携带的信息非常少，基本就是“哪个信号”。实时信号可以排队并携带少量附加值，但你文档中说 ART 主要处理标准信号，所以可以先不考虑实时信号。标准信号一般不适合传复杂数据。

另一类是**当前进程自己触发的同步信号**。例如：

```
访问非法地址        -> SIGSEGV
除零或非法算术       -> SIGFPE
执行非法指令         -> SIGILL
访问未对齐/总线错误  -> SIGBUS
```

这些不是其他进程“通信”过来的，而是当前线程执行过程中出错，由 CPU/内核触发，然后投递给当前进程/线程。ART 里很多信号处理和这类信号有关。

为什么 ART 需要处理信号？因为 ART 运行的是 Java/Dex 代码，但底层实际执行的是 native 机器码、解释器、JIT/AOT 编译代码。ART 需要把某些底层信号转换成 Java 语义，或者借助信号完成运行时控制。

典型用途包括：

```
SIGSEGV / SIGBUS：    
    处理空指针访问、栈溢出、内存保护页触发等。
    ART 可以把某些 fault 转换成 Java NullPointerException 或 StackOverflowError。

SIGQUIT：    
    Android 中常用于触发进程线程栈 dump。    
    比如 ANR 诊断时，系统可能向目标进程发送 SIGQUIT，让进程输出 traces。

SIGPIPE / SIGTERM / SIGABRT 等：    
    根据场景可能由系统默认处理、debuggerd、crash handler 或 runtime 处理。
```

注意这里不是说 ART 会“拦截所有信号”。更准确说，ART 会注册某些 signal handler 或 signal catcher，用来处理它关心的信号。其他信号仍然按系统默认行为、已有 handler 或 crash 机制处理。

## 线程
接着来看`Attach`的代码，如下所示。
![[Pasted image 20260610103256.png]]
Attach 内部又包含三个关键函数，先来看第一个，即Thread的构造函数。
Thread Init的代码如下所示。
![[Pasted image 20260610103352.png]]

InitStackHwm用于设置线程的线程栈。我们先回顾下一个线程的栈空间是怎么设置的。在Android平台上，我们可通过调用pthread_create来创建一个线程，来看看pthread_create的函 数，重点考察其中对线程栈的处理，代码如下所示。
这里再次特别说明，栈只有一个出入口，即栈顶，而栈底是不动的。线程的栈空间由 allocate_thread 分配。

通过上面pthread_create的代码，我们可知 Android 平台上线程栈的创建过程如下。
mmap得到一块内存，其返回值为该内存的低地址（stack_base）。
设置该内存从低地址开始的某段区域（由guard_size）为不可访问。
得到该内存段的高地址，将其作为线程栈的栈底位置传递给 clone 系统调用。
总结上述内容可知，

- 在ART虚拟机中，每一个Thread 对象代表一个线程。
- 每个线程在InitCpu中都会将代表自己的Thread对象的地址设置GDT中，并且将关联的GDT表项的索引保存到FS寄存器里。这么做的目的是当这个线程执行 generatedcode的时候，如果需要调用quick entrypoints 等虚拟机提供的函数时，均可借助图7-8所示的流程进行跳转。
- 而要达到这个目的所必需的前提条件是FS的内容会随着线程切换而做相应的切换。因为FS只有一个，而线程A的Thread对象和线程B的Thread对象不会是同一个，所以FS的内容应该随着线程的切换而相应进行调整。好在这部分工作由操作系统来完成。
这段看起来很底层，但核心意思很简单：

```
ART 生成的机器码经常需要快速找到“当前线程的 art::Thread 对象”。
```
为什么要快速找到当前线程？因为执行 Java 方法时，随时可能需要访问：
当前线程的异常对象；
当前线程的 JNI 环境；
当前线程状态；
当前线程的 suspend 标志；
当前线程的 thread-local allocation buffer；
当前线程的 entrypoints；
当前线程的栈信息；
当前线程的 managed stack。
如果每次都查全局表，太慢。所以 ART 会利用线程本地存储机制，也就是 TLS，让每个 Linux 线程都能用很低成本拿到自己的 `art::Thread*`。
当前 CPU 正在运行线程 A
    FS/TLS -> 线程 A 的 art::Thread

线程切换到线程 B
    内核恢复线程 B 的 FS/TLS
    FS/TLS -> 线程 B 的 art::Thread

接着来看Thread FinishSetup函数，代码如下所示
![[Pasted image 20260610103557.png]]
#### Thread CreatePeer
研究代码之前，笔者先简单介绍下和 Java Thread 有关的一些背景知识。

我们知道，在 Java 世界里，线程的概念包装在 Thread 类里。创建一个 Thread 实例，并start它，则会启动一个操作系统概念中的线程。

通过上面的描述可知，一个 Java Thread实例是需要和操作系统中的某个线程关联到一起的。光有一个JavaThread实例，而没有操作系统里对应的线程来支持它，那这个Thread 对象充其量也就是一块内存罢了。

在Java Thread类中有一个名为 nativePeer的成员变量，这个变量就是该Thread实例所关联的操作系统的线程。当然，出于管理需要， nativePeer并不会直接对应到操作系统里线程ID这样的信息，而是根据不同虚拟机的实现被设置成不同的信息。

下面的CreatePeer的功能包括两个部分：

- 创建一个 Java Thread 实例。
- 把调用线程（操作系统意义的线程，即此处的 art Thread 对象）关联到上述 Java Thread实例的 nativePeer 成员。

简单点说，ART 虚拟机执行到这个地方的时候，代表主线程的操作系统线程已经创建好了，但 Java 层里的主线程 Thread 示例还未准备好。而这个准备工作就由CreatePeer 来完成。
![[Pasted image 20260610103632.png]]

上述代码执行后，我们总结相关信息于图8-3。
![[Pasted image 20260610103700.png]]
在图8-3中：

Java Thread 的nativePeer成员（括号中的为该成员的数据类型）指向一个 ART Thread 对象。
ART Thread 对象中的 tlsPtr.opeer 和 tlsPtr.jpeer 都指向同一个 Java Thread 实例。opeer 的类型为mirror Object＊，jpeer的类型为jobject。以后我们将看到，这两个成员变量 只是使用场景不同。
#### ThreadList 和 ThreadState
Java 虚拟机中往往运行了多个 Java 线程。为了方便管理，ART 设计了一个 ThreadList 类来统一管理这些 Java 线程。这里请读者注意：

- 每一个Java线程都对应为ART虚拟机中的一个Thread对象。
- Native 线程可通过JavaVM::AttachCurrentThread 接口将自己变成一个 Java 线程。而这 就会创建对应的一个 Thread 对象。
Runnable：
    正在执行 Java/Dex/compiled managed code，可能持有 Java 对象引用，GC 需要谨慎处理。

Native：
    正在执行 native/JNI 代码，不在直接执行 managed code，但仍属于 ART 管理线程。

Suspended：
    被 ART 挂起，常用于 GC、debugger、线程暂停。

Waiting / TimedWaiting / Sleeping：
    Java 层等待、sleep、join、park 等状态。

Blocked：
    等待 monitor 锁或其他同步资源。
#### 概念表
Linux 线程：
    操作系统真正调度执行的线程。

Java Thread 对象：
    Java 层看到的 java.lang.Thread 实例。

ART Thread 对象：
    ART native 层用于描述和管理一个 Java 线程的 C++ 对象。

ThreadList：
    ART Runtime 维护的全局线程表，用来统一管理所有已附着到 ART 的线程。

ThreadState：
    ART 给每个线程记录的运行状态，用于 GC、调试、线程挂起、安全点等运行时协调。

Attach：
    把一个已经存在的 native/Linux 线程注册进 ART，让它成为 ART 可管理的 Java 线程。

CreatePeer：
    为当前 ART Thread 创建或绑定对应的 Java Thread 对象。

这里的 `Attach` 很关键。它不是“创建 Linux 线程”的函数。它的语义是：**把当前已经存在的 native 线程附着到 ART Runtime**。
情况 1：Java 代码 new Thread().start()
    Java 层请求创建线程
    ART/native 层创建 pthread
    新 pthread 启动后 attach 到 ART
    创建/绑定 art::Thread 和 java.lang.Thread

情况 2：native 代码自己创建了 pthread
    这个 pthread 起初只是普通 native 线程
    如果它想调用 JNI、访问 Java 对象、调用 Java 方法
    必须调用 AttachCurrentThread
    ART 为它创建 art::Thread 并加入 ThreadList

## App被加载到ART的进程空间
一个 Android App 进程里可以同时存在：
Java/Kotlin 代码：
    编译成 dex，由 ART 解释执行、JIT 执行或 AOT 机器码执行。

Native C/C++ 代码：
    编译成 .so，通过 Linux 动态链接器加载，由 CPU 直接执行。

ART Runtime：
    运行在同一个进程里，负责执行和管理 Java/Kotlin 代码，并协调 Java 与 native 的边界。
所以，App 被启动后，它不是“纯 Java 进程”，也不是“纯 native 进程”。它本质上是一个 Linux 进程，进程地址空间里同时加载了：
app_process / zygote fork 出来的进程基础
libart.so
Android framework 相关 native 库
App 的 dex / oat / vdex
App 自己的 native .so，若有
系统 native .so
Java heap
native heap
线程栈
mmap 映射区

**Java层**：但是“Java 层”不只包括 App 代码，也包括 Android Framework 的 Java 代码。例如：
App 自己的 Activity / Service / ViewModel / Thread 代码
framework.jar 里的 ActivityThread、Handler、Looper、View、Binder Java Stub 等
system_server 里的 Java framework service 代码
**Native层**：native 层同样既可以指 App 自己的 native 代码，也可以指 Android 系统的 native 代码，还可以指 ART 自己的 C++ 实现。
App native 层：
    App 通过 JNI 加载的 libxxx.so
    例如 NDK 写的 C/C++ 音视频、游戏引擎、加密库等。

Framework native 层：
    frameworks/base/core/jni 里的 native 方法实现
    Binder native、Surface、Bitmap、Input、Media 等。

ART native 层：
    libart.so 内部的 Runtime、Thread、ClassLinker、GC、JNI、JIT、interpreter 等。

系统 native 层：
    libc、libbinder、libutils、libandroid_runtime、linker、vendor HAL 等。

一个 App 进程内部仍然会区分 Java 层和 native 层，但这个区分是逻辑上的，不是地址空间隔离。它们共享同一个进程地址空间。Java 层对象主要在 ART Java heap 里，native 层对象主要在 native heap 或 mmap 区里，但它们都属于同一个 Linux 进程
┌────────────────────────────────────────────┐
│ Java/Kotlin 层                              │
│  - Activity / Service / Thread / Handler   │
│  - Framework Java API                      │
│  - App 业务代码                             │
│                                            │
│        通过 ART 执行                       │
│        通过 JNI 调用 native                │
│                                            │
│ ART Runtime 层                              │
│  - libart.so                               │
│  - Runtime / Thread / GC / ClassLinker     │
│  - Interpreter / JIT / AOT entrypoints     │
│                                            │
│ Native 层                                   │
│  - App NDK .so                             │
│  - Android native framework .so            │
│  - libc / libbinder / libandroid_runtime   │
└────────────────────────────────────────────┘
`Thread.start()` 流程。这里的“Java 层”和“ART/native 层”可以这样对应：
Java 层：
    App 或 framework 调用 Thread.start()

进入 framework Java 代码：
    java.lang.Thread.start()

通过 native 方法进入 ART：
    Thread.nativeCreate(...)

ART / native 层：
    ART 创建 pthread
    新 pthread attach 到 ART
    创建或绑定 art::Thread
    设置 Java Thread.nativePeer
    加入 ThreadList
    设置 ThreadState
    回调执行 Java 层的 Thread.run()
关键点是：`Thread.start()` 是 Java 方法，但真正创建 OS 线程必须进入 native 层。Java 语言本身不能直接调用 Linux `clone()` 或 `pthread_create()`；这个动作由 ART/runtime/native 代码完成。文档中也说，Java `Thread` 实例需要和操作系统线程关联，只有 Java `Thread` 对象而没有操作系统线程，它只是内存中的对象；`CreatePeer` 会创建 Java Thread 实例，并把当前 ART Thread 关联到 Java Thread 的 `nativePeer` 成员。
Java Thread.start()
    ↓
进入 ART native 创建 Linux 线程
    ↓
新 Linux 线程 attach 到 ART，成为 art::Thread
    ↓
再回到 Java 层执行 Thread.run()

## 对虚拟机这个词汇的理解
#### ART 虚拟机本身：
    是一组运行在真实 CPU 上的 native 机器码。
    主要来自 libart.so、libart-compiler.so、相关 runtime 库等。

#### ART 的作用：
    不是模拟一台完整的物理机器；
    而是为 Java/Kotlin/Dex 程序提供一个受管理的运行环境。
“虚拟机”这个词容易误导，因为很多人会想到 VMware、QEMU 那种虚拟机。其实虚拟机至少有两类。
一类是**系统虚拟机**，比如 VMware、VirtualBox、QEMU。它们虚拟的是一整台机器，包括 CPU、内存、磁盘、网卡、操作系统等。它们的目标是让一个完整 OS 在另一个环境里运行。
另一类是**进程虚拟机 / 语言虚拟机**，比如 JVM、Dalvik、ART、JavaScript V8、Python VM。这类虚拟机不是虚拟一整台电脑，而是在一个普通进程里为某种语言或中间表示提供执行环境。ART 属于这一类。
ART 是一个用 native 机器码实现的 Java/Dex 语言虚拟机或运行时，它运行在 App 进程中，负责把 dex 程序的 managed 语义映射到真实 CPU、内存、线程和操作系统机制上。

#### 系统虚拟机vs语言虚拟机
- 二者的底层问题高度同构：**都是在真实硬件和上层程序之间构造一个受控执行层**。区别在于系统虚拟机抽象的是“机器”，语言虚拟机抽象的是“程序语言/中间表示的执行语义。
- 系统虚拟机把 guest OS 看到的 CPU、内存、设备、中断、页表、I/O 虚拟化出来；语言虚拟机把  Java/Dex 程序看到的对象、类、方法、线程、异常、GC、同步语义虚拟化出来。前者的 guest 是一个操作系统，后者的 guest 是一种语言或字节码程序。前者处理的是 privileged instruction、EPT/NPT、VMExit、device emulation；后者处理的是 bytecode、IR、JIT/AOT、GC safepoint、JNI、class loading。但抽象层次虽然不同，核心都是：上层程序不能直接裸用真实机器资源，而是通过一个 runtime/hypervisor 受控访问。
系统虚拟机：
    Guest OS 认为自己在控制 CPU、内存、设备。
    Hypervisor 实际控制 CPU、内存、设备，并决定何时陷入、模拟、加速。

语言虚拟机：
    Java/Dex 程序认为自己在使用对象、类、线程、异常、锁。
    ART/JVM 实际控制对象布局、堆、GC、方法分派、线程状态、异常栈展开。

## Heap
当我们使用new或malloc等内存分配方法创建一个对象时，得到的是该对象所在内存的地址，即指针。指针本身的长度根据CPU架构的不同导致是32位长或者是64位长。如果创建1万个对象的话，那么这一万个对象的指针本身所占据的内存空间就很可观了。如何减少指针本身所占据的内存空间呢？ART采用的办法很简单，就是将对象的指针转换成一个位图里的索引，位图里的每一位指向一个唯一的指针。来看图7-12的示例。
![[Pasted image 20260610143634.png]]
在图7-12中：

中间框是一个有n个比特位的位图（如果按字节计算，则该位图长度为 n／8 字节长）。这个位图本身是一块内存，由基地址pbitmap表示。其上下还有两个方框，代表两块连续的内存，起始地址分别是pbase1和pbase2。
先来看pbase1对应的内存块。这块内存中存储的是指针，p0指向对象0（object0），p1指向对象1（object1）。p0和p1本身占据的内存长度为 sizeof(指针)字节。显然，如果有很多个对象的话，内存块1会占用不小的空间。优化的办法很简单，就是将 p0、p1 的值借助位图索引来计算。比如，第x个对象的地址就是 pbase1 + x * sizeof(指针)。
除了可以保存对象的指针外，还可以用位图存储更大块的空间。比如pbase2对应的内存块，其内部又可细分为以4KB为单位的空间。那么，第y个4K内存空间的起始位置就是 pbase2 + y * 4KB。
不管是pbase1还是pbase2所对应的内存，如果我们想知道第x个对象是否存在的话，该怎么处理呢？答案很简单，设置中间那个位图框中第x个索引位的值即可。如果第x个索引位的值为1，则表明第x个对象存在，比如 pbase1 + x * sizeof(指针)处的内存被占用了，否则表示该对象不存在，即 pbase1 + x * sizeof(指针)处的内存空间空闲。

## .art文件
一个包含 `classes.dex` 项的 jar 或 apk 文件经由 **dex2oat** 进行编译处理后实际上会生成两个结果文件，一个是`.oat`文件，另外一个是`.art`文件。图7-15简单展示了这个过程。
![[Pasted image 20260610145208.png]]
图7-15中，当用 dex2oat 对一个 jar 包或 apk 进行编译处理后，其输出文件包含两个文件。

一个是 .oat 文件。 值得再次指出的是，jar 或 apk 中的 classes.dex 内容将被完整拷贝到 oat 文件里。
另外一个文件是.art文件。它就是 ART 虚拟机代码里常提到的 Image 文件。art 文件的格式在官方文档中没有介绍，相关资料也很少。所以学习art文件格式相对会困难一些。art文件和oat 文件密切相关。
根据art文件的来源（比如它是从哪个jar包或 apk包编译得来的），Image分为boot镜像（boot image）和 app镜像（app image）。

来源于某个 apk 的 art 文件称为 App 镜像。
来自 Android 系统里 /system/framework 下那些核心 jar 包的 art 文件统称为 boot 镜像。
这些核心 jar 包包含了 Android 系统最基础和很重要的类。注意，系统核心 jar 包有多个，比如core-oj.jar（oj 是 open jdk 的简称。jdk所包含的类几乎都在其中）、framework.jar、org.apache.http.legacy.jar、okhttp.jar等。由于这些核心类在 ART 虚拟机启动时就必须加载，所以称它们为 boot 镜像文件。
为什么叫 Image？
笔者在很长一段时间内都非常困惑为什么 art 文件会被称为 Image。随着研究的深入，笔者对这个问题有了一个较为粗浅的认识。首先，art 文件加载到虚拟机里都是通过 mmap 的方式来完成的，加载到内存里的位置在 art 文件的 ImageHeader 结构体中有描述。其次，art 文件的内容布局是有严格组织的，这些内容将加载到内存里的不同的位置。最后，这些信息从文件中映射到内存后，可以直接转换成对应的对象。就好像我们事先将对象的信息存储到文件中，后续只不过再将其从文件中还原出来一样。
另外，一般而言，针对核心库的编译都会生成 boot.art 镜像文件，而针对 app 的编译则通过 dex2oat 相关选项来控制是否生成对应的 art 文件。
就本章而言，art 文件结构中的 ImageHeader 最为关键，图7-16展示了它的部分信息。
![[Pasted image 20260610145429.png]]
图7-16展示了art文件格式的部分内容，它分为左中右三个部分。

左边是art文件的组成结构，图中只绘制了位于文件头部的关键数据结构 ImageHeader。
右边是ImageHeader结构体的各个成员变量。magic_数组存储的是art文件格式的魔幻数，取,值为['a', 'r', 't', '\n']，version_数组为art文件格式的版本号，取值为['0', '2', '9', '\0']。image＿begin＿表示该art文件期望自己被映射到内存的什么位置，image_size_则表示映射多大空间到内存。ImageHeader中sections_是一个非常重要的成员，它是一个数组，数组大小固定为kSectionCount（取值为9），数组成员的数据类型为ImageSection。art 文件中包含9个section，每个section存储了不同的信息。ImageSection就是用来描述 一个section在内存里什么位置（基于image_begin_的偏移量）以及该section有多大。 storage_mode_表示文件内容（除ImageHeader外）是否为压缩存储。
中间是art文件加载到内存里的情况。image_begin_是这块内存的起始位置。特别注意，ImageHeader的内容被包括在sections_[kSectionObjects]中（取值为0），即该section从 image_begin_开始）。另外，image_size_只覆盖到 sections_[kSectionImageBitmap-1]， 而 sections_的最后一个元素 sections_[kSectionImageBitmap]则从image_size_之后某 个按页大小对齐的位置处开始。结合上文对HeapBitmap的介绍，读者可知道sections_[kSectionImageBitmap]应该是一个位图空间。

## JNI
本节讨论JNI中最常见的两个类JavaVM和JNIEnv。根据笔者在《深入理解Android卷1》一书中对JNI知识的介绍可知：

JavaVM 在 JNI 层中表示 Java 虚拟机。它的作用有点像 Runtime。只不过 JNI 作为一种规范，它必须设定一个统一的结构，即此处的JavaVM。不同的虚拟机实现里，真实的虚拟机对象可以完全不一样，比如 art 虚拟机中的 Runtime 才是当之无愧的虚拟机。另外，一个 Java 进程只有一个 JavaVM 实例，在 ART 虚拟机中，JavaVM 实际代表的是 JavaVMExt 类。
JNIEnv 代表 JNI 环境，每一个需要和 Java 交互（不管是Java层进入Native层，还是 Native层进入Java层）的线程都有一个独立的 JNIEnv 对象。 同理，JNIEnv 是 JNI 规范里指定的数据结构，不同虚拟机有不同的实现。在 ART 虚拟机中，JNIEnv 实际代表的是 JNIEnvExt 类。
JavaVM 是跟着进程走的，JNIEnv 是跟着线程走的。

...省略了一节没看，原文看开头链接

了解上述JavaVMExt和JNIEnvExt代码后，外界如果通过它们的基类JavaVM和JNIEnv 来操作JNI相关接口时，我们就可以很方便地找到真实的函数实现在哪了。笔者总结如下：

操作JavaVM相关接口时，其实现在java_vm_ext.cc文件的JIT类中。如果需要检查JNI的话，则先通过check_jni.cc的CheckJIT类对应函数处理。最终还是会调用 JIT 类的相关函数。
操作 JNIEnv 相关接口时，其实现在jni_internal.cc的JNI类中。同理，如果需要检查JNI的话，也通过check_jni.cc的CheckJNI类对应函数先处理。

#### Mirror Object
ART源码文件夹中有一个子文件夹叫mirror。这个mirror子文件夹下代码所定义的类都位于mirror命名空间中。mirror的中文含义是镜子，那么，这面镜子里外都是什么呢？

原来，在ART虚拟机的实现中，Java 的某些类在虚拟机层也有对应的 C++ 类，比如图7-20所示的 Mirror Object类家族图谱。

![[Pasted image 20260610150525.png]]
图7-20展示了Mirror Object家族中几个主要的类。其中：

#### ArtFiled, ArtMethod
我们知道，Java 源码中的 class 可以包含成员变量和成员函数，当class 经过 dex2oat 编译转 换后，一个类的成员变量和成员函数的信息将转换为对应的C++类，即 `ArtField` 和 `ArtMethod`，如图7-23所示。
![[Pasted image 20260610152903.png]]
图7-23展示了ArtField和ArtMethod类，它们用于描述类的成员变量和成员函数的信息。其中：

declaring_class_成员变量指向声明该成员的类是谁。
access_flags_成员变量描述该成员的访问权限，比如是public还是private等。
ArtField的 field_dex_idx_为该成员在dex文件中field_ids数组里的索引。field_ids数组的元素的类型可由field_id_item 来描述。
同理，ArtMethod的几个成员变量也和dex文件格式密切相关，如dex_code_item＿offset_为该函数对应字节码在 dex文件里的偏移量，dex_method_idx_为该成员在dex文 件中 method_ids数组里的索引，该数组的元素的数据类型为method_id_item。
![[Pasted image 20260610153033.png]]

![[Pasted image 20260610153144.png]]

#### ArtField
一个 ArtField 对象代表类中的一个成员变量。比如，一个 Java 类 A 中有一个名为 a 的 long 型变量。那么，在 ART 虚拟机中就有一个 ArtField 对象表示这个 a。不过，请读者务必注意， a 这个变量需要的用来存储一个 long 型数据（在Java中，long型数据占据8个字节）的空间在哪里？上面展示的 ArtField 的成员变量也没有看出来哪里有地方存储这 8 个字节。是的，一个 ArtField 对象仅仅是代表一个 Java 类的成员变量，但它自己并不提供空间来存储这个Java 成员变量的内容。

如上所述，一个 ArtField 对象代表类中的一个成员变量。比如，一个 Java 类 A 中有一个名为 a 的 long 型变量。那么，在 ART 虚拟机中就有一个 ArtField 对象表示这个 a。不过，请读者务必注意， a 这个变量需要的用来存储一个 long 型数据（在Java中，long型数据占据8个字节）的空间在哪里？上面展示的 ArtField 的成员变量也没有看出来哪里有地方存储这 8 个字节。是的，一个 ArtField 对象仅仅是代表一个 Java 类的成员变量，但它自己并不提供空间来存储这个Java 成员变量的内容。

#### ArtMethod
![[Pasted image 20260610153448.png]]

一个 ArtMethod 代表一个 Java 类中的成员方法。对一个方法而言（也就是一个函数），它的入口函数地址是最核心的信息。所以，ArtMethod 通过成员 `ptr_size_fields_` 结构体里相关变量直接就能存储这个信息。
上述Class的成员变量较多，如下几个成员变量尤其值得读者关注。我们先介绍它们的情况，下文将详细分析它们的来历和作用。

iftable_：保存了该类所直接实现或间接实现的接口信息。直接实现是指该类自己implements的某个接口。间接实现是指它的继承关系树上有某个祖父类implements了某个接口。另外，一条接口信息包含两个部分，第一部分是接口类所对应的Class对象，第二部分则是该接口类中的接口方法。

vtable_：和iftable＿类似，它保存了该类所有直接定义或间接定义的virtual方法信息。比如，Object类中有耳熟能详的wait、notify、toString等的11个virtual方法。所以， 任意一个派生类（除interface类之外）中都将包含这11个方法。

methods_：methods＿只包含本类直接定义的direct方法、virtual方法和那些拷贝过来 的诸如Miranda这样的方法（下文将介绍它）。一般而言，vtable＿包含的内容要远多于methods_。

embedded_imtable_、embedded_vtable_和fields_为隐含成员变量。其中，前两个变量只在能实例化的类中才存在。实例化是指该类在Java层的对应类可以通过new来创建一个对象。举个反例，基础数据类、抽象类、接口类就属于不能实例化的类。


## 内存管理
![[Pasted image 20260609153732.png]]
堆包含
- MainSpace：512M，用来存放Java对象
- ImageSpace：用来存放系统库
- ZygoteSpace：虚拟内存，
- Non Moving Space
- Large Object Space：也用来存放Java大对象，申请的内存大小大于3k且是基本类型数组或者字符串
MainSpace和Large Object Space虽然加起来1个G，但是实际可用大于512M就会OOM
\proc\self\maps用来存放所有地址信息

Space管理器包含：
- DLMallcocSpace：通过dlmalloc内存分配器来申请和释放内存
- MainMallcocSpace：

Java中创建和加载对象的2种方式：
- 显式加载：class.forName()或者使用ClassLoader.loadClass方式加载对象
- 隐式加载：使用new，反射或者访问静态变量

堆内存的优化：
- 减少加载进堆的数据：减少缓存大小、按需加载数据、转移数据 
- 及时清理加载进堆的数据：业务结束时，内存不足时
- 增加堆的数据