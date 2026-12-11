实验环境ubuntu20.04
## 一、安装LLVM
### 1.添加正确的LLVM14源
sudo apt update
sudo apt install -y wget gnupg ca-certificates software-properties-common
### 2.添加LLVM官方GPG key
wget -qO- https://apt.llvm.org/llvm-snapshot.gpg.key | \
  sudo tee /etc/apt/trusted.gpg.d/apt.llvm.org.asc > /dev/null
### 3.添加ubuntu20.04的LLVM14源
echo "deb http://apt.llvm.org/focal/ llvm-toolchain-focal-14 main" | \
  sudo tee /etc/apt/sources.list.d/llvm-toolchain-focal-14.list

### 4.更新并安装
sudo apt update

sudo apt install -y clang-14 llvm-14 llvm-14-dev lld-14 lldb-14 clang-tools-14 clang-format-14 clang-tidy-14

### 5.验证
clang-14 --version
llvm-config-14 --version

## 二、安装LLVM工具包

### 1.安装工具包
sudo apt update
sudo apt install -y \
  clang-tools-14 \
  clang-tidy-14 \
  clang-format-14 \
  clangd-14

clang-modernize的功能已经迁移到clang-tidy的modernize模块里

## 三、简单的例子
which clang-14
which llvm-as-14
which llvm-dis-14
which opt-14
which llc-14
which llvm-mc-14
先确认工具都正常，然后点安装
sudo apt update
sudo apt install -y clang-14 llvm-14 llvm-14-dev llvm-14-tools lld-14 build-essential
接着创建一个测试程序：
cat > hello.c <<'EOF'
#include <stdio.h>

int main(void) {
    printf("Hello, LLVM pipeline\n");
    return 0;
}
EOF
### 第一步：用 Clang 前端生成 LLVM IR 文本文件。

```
clang-14 -S -emit-llvm hello.c -o hello.ll
```

查看 IR：

```
cat hello.ll
```

你会看到类似：
![[Pasted image 20260611160555.png]]

### 第二步：把文本形式 LLVM IR 编译成 bitcode
llvm-as-14 hello.ll -o hello.bc
file hello.bc

### 第三步：把bitcode再反汇编为文本IR
llvm-dis-14 hello.bc -o hello.dis.ll
cat hello.dis.ll

### 第四步：用 `opt` 对 LLVM IR 做优化。

```
opt-14 -O2 hello.bc -o hello.opt.bc
```

如果你想看优化后的 IR：

```
llvm-dis-14 hello.opt.bc -o hello.opt.llcat hello.opt.ll
```

### 第五步：用 `llc` 把 LLVM bitcode 编译成目标机器汇编。

```
llc-14 hello.opt.bc -o hello.Scat hello.S
```

### 第六步：用 `llvm-mc` 把汇编编译成目标文件。

```
llvm-mc-14 -filetype=obj hello.S -o hello.ofile hello.o
```

### 第七步：链接成可执行文件。

```
clang-14 hello.o -o hello./hello
```

hello.c
  ↓ clang-14 -S -emit-llvm
hello.ll          # 文本 LLVM IR

hello.ll
  ↓ llvm-as-14
hello.bc          # 二进制 LLVM bitcode

hello.bc
  ↓ opt-14 -O2
hello.opt.bc      # 优化后的 bitcode

hello.opt.bc
  ↓ llc-14
hello.S           # 目标机器汇编

hello.S
  ↓ llvm-mc-14
hello.o           # 目标文件

hello.o
  ↓ clang-14 或 gcc 链接
hello             # 可执行文件
`.ll` 和 `.bc` 本质上都是 LLVM IR。区别是：

```
hello.ll  = 文本形式 LLVM IR，适合人阅读、调试、教学
hello.bc  = 二进制形式 LLVM IR，适合工具读取、传输、优化、链接
```
`hello.S` 是目标架构相关的汇编代码
`.o` 是 object file，目标文件。它已经是二进制机器码了，通常是 ELF 格式
`.o` 里面通常包含：

```
机器指令
数据
符号表
重定位信息
未解析的外部引用
调试信息
```
例如你的 `hello.o` 里可能已经有 `main` 函数的机器码，但它里面对 `printf` 的调用还没有完全确定最终地址。因为 `printf` 在 libc 里，不在这个 `.o` 文件里。
在最终可执行程序，链接器会把你的 `.o` 文件、C 运行时启动代码、libc、动态链接信息等组织成最终程序。
可执行文件里有：
程序入口点
最终布局后的代码段和数据段
动态链接器信息
库依赖信息
已处理的符号引用和重定位信息
运行时加载所需的 ELF program headers

#### LLVM的基本设计原则
其IR采用静态单赋值（SSA），具有两个重要特征：
- 代码组织为三地址指令序列
- 寄存器数量无限制

LLVM IR不仅是一种驻留内存的表示，而且可以存储在磁盘上，使得编译器可以超越链接时优化，在安装时，运行时，空闲时进行优化，贯穿程序的全部生命周期

#### LLVM的基础设施
这是指若干项目的集合，一起构成一个完整的编译器：前端，后端，优化器，汇编器，链接器，libc++，compiler-rt，JIT引擎。举例来说，“LLVM是由若干项目组成的”，此句中的“LLVM”是这个含义。
#### 基于LLVM的编译器
这是指部分或者完全地由LLVM基础设施构建的编译器。举例来说，一个编译器可能用LLVM作前端和后端，但是用GCC和GNU系统库执行最终链接。举例来说，“我用LLVM为MIPS平台编译C程序”，此句中的“LLVM”是这个含义。
#### LLVM程序库：
这是指LLVM基础设施的可重用代码部分。举例来说，“我的项目用LLVM的Just-in-Time编译框架生成代码”，此句中的“LLVM”是这个含义。
#### LLVM核心：
中间表示优化和后端算法构成LLVM核心，这是项目最初的起点。“LLVM和Clang是两个不同的项目”，此句中的“LLVM”是这个含义。

#### LLVM IR：
是LLVM编译器的中间表示。“我开发了一个前端，将我自己的语言翻译为LLVM”，此句中的“LLVM”是这个含义。
#### 前端：
这是一个编译阶段，它将计算机编程语言（例如C，C++，Objective-C）翻译为LLVM编译器IR。它包含词法分析器，语法解析器，语义分析器，和LLVM IR代码生成器。Clang项目实现了全部前端相关的步骤，同时提供了插件接口和一个单独的静态分析器工具，用于深度分析。想了解详情，你可翻阅第4章（前端）、第9章（Clang静态分析器）、第10章（Clang工具和LibTooling）。
#### IR：
LLVM IR既有人类可读形式，又有二进制编码形式。很多工具和程序库提供了用于构建、汇编、反汇编IR的接口。LLVM优化器也操作IR，大部分优化在此发生。我们在第5章（LLVM中间表示）详细解释IR。
#### 后端：
这是负责代码生成的编译阶段。它将LLVM IR变换为机器特定的汇编代码或目标代码二进制。寄存器分配、循环转换、窥孔优化、机器特定的优化/转换等属于后端。我们在第6章（后端）展开深入分析。

## LLVM独立工具
- opt：这个工具致力于在IR层次优化程序。输入必须是一个LLVM bitcode（编码的LLVM IR）文件，生成的输出文件也是这种类型。
    
- llc：这个工具通过一个具体的后端将LLVM bitcode变换为目标机器汇编语言文件或目标文件。你可以通过参数选择优化级别，开启调试选项，开或者关目标特定的优化。
    
- llvm-mc：这个工具能够为多种目标格式（例如ELF、MachO、PE）汇编指令和生成目标文件。它也能够反汇编同样的目标，打印输出等价的汇编信息和内部LLVM机器指令数据结构。
    
- lli：这个工具为LLVM IR实现了解释器和JIT编译器。
    
- llvm-link：这个工具连接聚合若干LLVM bitcode，产生单个LLVM bitcode，容纳所有输入。
    
- llvm-as：这个工具将人类可读的LLVM IR文件，称为LLVM汇编，转换为LLVM bitcode。
    
- llvm-dis：这个工具解码LLVM bitcode，生成LLVM汇编。

下面演示一个clang main.c sum.c -o sum的具体过程
clang -emit-llvm -c main.c -o main.bc
clang -emit-llvm -c sum.c -o sum.bc
使用-c参数生成bitcode
使用-S参数生成ll（人类可读的IR）
$ clang -emit-llvm -S -c main.c -o main.ll
$ clang -emit-llvm -S -c sum.c -o sum.ll
- 为每个LLVM bitcode生成目标特定的目标文件，用系统链接器链接它们以生成程序可执行文件（下图中的A部分）：
$ llc -filetype=obj main.bc -o main.o
$ llc -filetype=obj sum.bc -o sum.o
- 首先，链接这两个LLVM bitcode为一个最终的LLVM bitcode。然后，为这个最终的bitcode生成目标特定的目标文件，通过调用系统链接器生成程序可执行文件（下图中的B部分）：
$ llvm-link main.bc sum.bc -o sum.linked.bc
$ llc -filetype=obj sum.linked.bc -o sum.linked.o
$ clang sum.linked.o -o sum
![[Pasted image 20260612100004.png]]

#### LLVM基础库
LLVM和Clang逻辑被精心地组织成如下的程序库：

- libLLVMCore：包含所有LLVM IR相关的逻辑：IR构造（数据布局、指令、基本块、函数）和IR验证。它也提供Pass管理器。
    
- libLLVMAnalysis：包含若干IR分析Pass，例如别名分析、依赖分析、常量合并、循环信息、内存依赖分析、指令简化等。
    
- libLLVMCodeGen：实现了目标无关的代码生成和机器层次（低层版本LLVM IR）的分析和转换。
    
- libLLVMTarget：通过通用目标抽象，提供对目标机器信息的访问。libLLVMCodeGen实现了通用后端算法，目标特定的逻辑留给了即将介绍的下一个库，而高层抽象为两者提供了交流的通道。
    
- libLLVMX86CodeGen：包含x86目标特定的代码生成信息、转换和分析Pass，它们组成了x86后端。注意，每个机器目标都有自己不同的库，例如LLVMARMCodeGen和LLVMMipsCodeGen，分别实现了ARM和MIPS后端。
    
- libLLVMSupport：包含一组常用的实用工具。错误处理、整数和浮点数处理、命令行解析、调试、文件支持、字符串操作，这些是这个库实现的算法的例子，LLVM的各个组件到处都在使用它们。
    
- libclang：它实现一套C接口（对比C++，LLVM代码的默认实现语言）以暴露Clang的前端功能——诊断报告、AST遍历、代码补全、光标和源代码间映射。C接口相当简单，使得采用其它语言（例如Python）的项目能够容易地使用Clang的功能，尽管用C设计接口是为了更稳定，并让外部项目能够利用它。它仅覆盖内部LLVM组件所用的C++接口的子集。
    
- libclangDriver：它包含一套C++类，编译器驱动器利用它们理解类GCC的命令行参数，以准备编译任务，为外部工具组织适当的参数，以完成编译的不同步骤。根据目标平台，它可以采用不同的编译策略。
    
- libclangAnalysis：这是一系列Clang提供的前端层次分析。它的特性诸如构造CFG和调用图、可达代码、安全格式化字符串，等等。
![[Pasted image 20260612100512.png]]
##### 在LLVM中让字符串引用轻量化[](https://getting-started-with-llvm-core-libraries-zh-cn.readthedocs.io/zh-cn/latest/ch03.html#id10 "此标题的永久链接")

　　LLVM项目有大量的数据结构程序库，支持常见的算法，而字符串在LLVM程序库中占据特殊的位置。C++中的字符串是人们激烈讨论的对象：什么时候我们该用简单的char*，相对C++标准库的string类？为了在LLVM上下文中讨论这个问题，考虑LLVM程序库到处密集地使用字符串引用，以引用LLVM模块的名字、函数的名字、值的名字，等等。有些时候，字符串LLVM句柄包含null字符，致使以const char*指针传递常量字符串引用的方法是行不通的，因为null字符终结C类型的字符串。另一方面，使用const std::string&会频繁地引起额外的堆内存分配，因为string类需要拥有字符缓冲区。在下面的例子中我们会看到以上问题：

bool hasComma(const std::string &a) {
    // code
}
void myfunc() {
    char buffer[40];
    // code to create our string in our own buffer
    hasComma(buffer); // C++ compiler is forced to create a new string object, duplicating the buffer
    hasComma("hello, world!"); // Likewise
}

　　注意我们每次试图在自己的缓冲区创建一个字符串时，我们将付出额外的堆内存分配以复制字符串到string对象的内部缓冲区，它必须拥有自己的缓冲区。第一种情况，字符串分配在栈上；第二种情况，字符串是一个全局常量。对于这些情况，C++缺少一个简单的类，当我们仅仅需要引用一个字符串时，它能够避免不必要的分配。尽管我们严格地对待string对象，消除不必要的堆内存分配，引用一个字符串对象意味着两次间接访问。因为string类已经用一个内部指针存放它的数据，当我们访问实际的数据时，传递一个string对象的指针带来了双引用的额外开销。

　　我们可以使用一个LLVM类以更加高效地处理字符串引用：StringRef。这是一个轻量的类，可以如同const char*那样以值传递，但是它记录字符串的长度，允许null字符。然而，相比string对象，它不拥有缓冲区，因而从不分配堆内存空间，仅仅引用存在于外部的一个字符串。其它C++项目也在探索这种思想：例如Chromium，用StringPiece类实现了相同的想法。

　　LLVM还设计了另一个字符串操作类。LLVM提供Twine类，用以通过若干串联构建新的字符串。它延迟实际的串联，通过仅记录若干字符串的引用，它们将组成最终的产物。这是在前C++11时期设计的，当时字符串串联的代价高。

## 三、使用LLVM编译一个cpp

一个最简单的cpp，hello.cpp
``` c++
#include <iostream>  
  
int main() {  
    std::cout << "Hello World" << std::endl;  
    return 0;  
}
```

编写makefile：
``` makefile
# 可执行的程序名和依赖的 .o 文件  
HELLO = helloworld  
HELLO_OBJECTS = hello.o  
  
# 指定 llvm-config 程序，可指定版本，例如 llvm-config-14  
LLVM_CONFIG ?= llvm-config-14  
  
# 控制编译时是否显示详细命令  
ifndef VERBOSE  
QUIET := @  
endif  
  
# 设置源文件目录  
SRC_DIR ?= $(PWD)  
  
# 获取链接 LLVM 库所需的链接器标志  
LDFLAGS += $(shell $(LLVM_CONFIG) --ldflags)  
# 通用编译标志  
COMMON_FLAGS = -Wall -Wextra  
# C++ 编译器标志：获取 LLVM 头文件路径，并确保禁用 RTTI 以避免链接错误  
CXXFLAGS += $(COMMON_FLAGS) $(shell $(LLVM_CONFIG) --cxxflags) -fno-rtti  
# 预处理器标志：获取 LLVM 预处理需要的选项，并添加当前源文件目录  
CPPFLAGS += $(shell $(LLVM_CONFIG) --cppflags) -I$(SRC_DIR)  
  
# 默认目标  
default: $(HELLO)  
  
# 通用规则：将 .cpp 文件编译为 .o 文件  
%.o : $(SRC_DIR)/%.cpp  
    @echo Compiling $*.cpp  
    $(QUIET)$(CXX) -c $(CPPFLAGS) $(CXXFLAGS) $<  
  
# 链接规则：生成最终可执行文件  
$(HELLO) : $(HELLO_OBJECTS)  
    @echo Linking $@  
    # 注意这里通过 `$(LLVM_CONFIG) --libs` 查询需要链接的 LLVM 库  
    $(QUIET)$(CXX) -o $@ $(CXXFLAGS) $(LDFLAGS) $^ `$(LLVM_CONFIG) --libs` \  
        `$(LLVM_CONFIG) --system-libs`  
  
# 清理规则  
clean:  
    $(QUIET)rm -f $(HELLO) $(HELLO_OBJECTS)  
  
# 防止与同名文件冲突  
.PHONY: default clean
```
执行make后生成了可执行文件helloworld

## 四：编写一个简单工具分析此cpp
写一个FuncBlockCounter.cpp：
``` c++
#include "llvm/IR/Function.h"
#include "llvm/IR/LLVMContext.h"
#include "llvm/IR/Module.h"
#include "llvm/Support/CommandLine.h"
#include "llvm/Support/Error.h"
#include "llvm/Support/MemoryBuffer.h"
#include "llvm/Support/raw_os_ostream.h"
#include "llvm/Bitcode/BitcodeReader.h"      // LLVM 14 中读取 bitcode 的头文件
#include <iostream>

using namespace llvm;

static cl::opt<std::string> FileName(cl::Positional, cl::desc("Bitcode file"), cl::Required);

int main(int argc, char **argv) {
    cl::ParseCommandLineOptions(argc, argv, "LLVM function basic block counter\n");

    LLVMContext Context;
    // 读取 bitcode 文件到内存缓冲区
    ErrorOr<std::unique_ptr<MemoryBuffer>> MBOrErr = MemoryBuffer::getFile(FileName);
    if (std::error_code EC = MBOrErr.getError()) {
        std::cerr << "Error reading file: " << EC.message() << "\n";
        return -1;
    }

    // 解析 bitcode，返回 Expected<std::unique_ptr<Module>>
    Expected<std::unique_ptr<Module>> ModuleOrErr = parseBitcodeFile(*MBOrErr.get(), Context);
    if (!ModuleOrErr) {
        std::cerr << "Error reading bitcode: " << toString(ModuleOrErr.takeError()) << "\n";
        return -1;
    }

    std::unique_ptr<Module> M = std::move(ModuleOrErr.get());
    raw_os_ostream O(std::cout);

    for (Function &F : *M) {
        if (!F.isDeclaration()) {
            O << F.getName() << " has " << F.size() << " basic block(s).\n";
        }
    }

    return 0;
}
```
然后编写makefile：
```
CXX = clang++-14
CXXFLAGS = -std=c++17 $(shell llvm-config-14 --cxxflags)
LDFLAGS = $(shell llvm-config-14 --ldflags --libs --system-libs) -lstdc++

TARGET = FuncBlockCounter  
SRC = FuncBlockCounter.cpp  
  
all: $(TARGET)  
  
$(TARGET): $(SRC)  
    $(CXX) $(CXXFLAGS) -o $@ $^ $(LDFLAGS)  
  
clean:  
    rm -f $(TARGET)
    
```
假设你有一个 C/C++ 源文件，例如 `test.c`：

```c

#include <stdio.h>
int add(int a, int b) {
    return a + b;
}
int main() {
    int x = add(3, 4);
    printf("%d\n", x);
    return 0;
}
```
使用 **clang-14** 生成 LLVM bitcode（`.bc` 文件）：
clang-14 -c -emit-llvm test.c -o test.bc
#### 运行你的分析工具
./FuncBlockCounter test.bc
**预期输出**（取决于你的源文件）：
add has 1 basic block(s).
main has 3 basic block(s).

## 五、编译器前端

下面展示一个暴露clang前端能力的小demo，首先安装
sudo apt update
sudo apt install -y clang-14 llvm-14 llvm-14-dev libclang-14-dev build-essential
第二步，创建一个被分析的 C 文件：

```C
mkdir -p ~/libclang-demo
cd ~/libclang-demo

cat > sample.c <<'EOF'
int square(int x) {
    int y = x * x;
    return y;
}

int add(int a, int b) {
    return a + b;
}

int main(void) {
    int v = square(5);
    int w = add(v, 3);
    return w;
}
EOF
```

第三步，创建一个使用 libclang 的前端程序。这个程序会读取 `sample.c`，调用 libclang 解析它，然后遍历 AST，打印函数声明、变量声明、参数声明和函数调用。

```C
cat > libclang_frontend.cpp <<'EOF'
#include <clang-c/Index.h>

#include <iostream>
#include <string>
#include <vector>

/* libclang返回字符串通常不直接返回Std::string或者char *而是CXString，比如clang_getCursorSpelling(cursor)
clang_getCursorKindSpelling(kind)
clang_getTypeSpelling(type)
clang_getFileName(file)
 这个函数是将CXString转换为 std::string被释放原来的std::string*/
static std::string to_string_and_dispose(CXString s) {
    const char *cstr = clang_getCString(s);
    std::string result = cstr ? cstr : "";
    clang_disposeString(s);
    return result;
}

## 判断文件是否来自于主文件而不是printf等
static bool is_from_main_file(CXCursor cursor) {
    CXSourceLocation loc = clang_getCursorLocation(cursor);
    return clang_Location_isFromMainFile(loc);
}

## AST 节点 → 源码位置 → 文件名、行号、列号
static void print_location(CXCursor cursor) {
    CXSourceLocation loc = clang_getCursorLocation(cursor);

    CXFile file;
    unsigned line = 0;
    unsigned column = 0;
    unsigned offset = 0;

    clang_getExpansionLocation(loc, &file, &line, &column, &offset);

    std::string filename = file ? to_string_and_dispose(clang_getFileName(file)) : "<unknown>";
    std::cout << filename << ":" << line << ":" << column;
}

/*遍历AST节点，`CXCursorKind` 表示 AST 节点的类别。例如：
 CXCursor_FunctionDecl  函数声明CXCursor_ParmDecl      函数参数声明CXCursor_VarDecl       局部变量或全局变量声明CXCursor_CallExpr      函数调用表达式CXCursor_ReturnStmt     return 语句 */

static enum CXChildVisitResult ast_visitor(
    CXCursor cursor,
    CXCursor parent,
    CXClientData client_data
) {
    (void)parent;
    (void)client_data;

    if (!is_from_main_file(cursor)) {
        return CXChildVisit_Continue;
    }

    CXCursorKind kind = clang_getCursorKind(cursor);

    bool interesting =
        kind == CXCursor_FunctionDecl ||
        kind == CXCursor_ParmDecl ||
        kind == CXCursor_VarDecl ||
        kind == CXCursor_CallExpr ||
        kind == CXCursor_ReturnStmt;

    if (interesting) {
        std::string kind_name = to_string_and_dispose(clang_getCursorKindSpelling(kind));
        std::string spelling = to_string_and_dispose(clang_getCursorSpelling(cursor));
        std::string type_name = to_string_and_dispose(clang_getTypeSpelling(clang_getCursorType(cursor)));

        std::cout << "[" << kind_name << "]";

        if (!spelling.empty()) {
            std::cout << " name=" << spelling;
        }

        if (!type_name.empty() && type_name != "Invalid") {
            std::cout << " type=" << type_name;
        }

        std::cout << " at ";
        print_location(cursor);
        std::cout << "\n";
    }

    return CXChildVisit_Recurse;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        std::cerr << "usage: " << argv[0] << " <source.c> [clang-args...]\n";
        std::cerr << "example: " << argv[0] << " sample.c -std=c11\n";
        return 1;
    }

    const char *source_file = argv[1];

//准备编译参数
    std::vector<const char *> clang_args;
    clang_args.push_back("-std=c11");

    for (int i = 2; i < argc; ++i) {
        clang_args.push_back(argv[i]);
    }

//创建 libclang 的索引上下文
    CXIndex index = clang_createIndex(
        0,  // excludeDeclarationsFromPCH
        0   // displayDiagnostics
    );
//声明一个完整的编译单元
    CXTranslationUnit tu = nullptr;

//调用clang前端解析源码，构造CXTranslationUnit
    CXErrorCode err = clang_parseTranslationUnit2(
        index,
        source_file,
        clang_args.data(),
        static_cast<int>(clang_args.size()),
        nullptr,
        0,
        CXTranslationUnit_DetailedPreprocessingRecord,
        &tu #输出参数
    );

    if (err != CXError_Success || tu == nullptr) {
        std::cerr << "failed to parse translation unit, error code = " << err << "\n";
        clang_disposeIndex(index);
        return 1;
    }

//获取并输出诊断
    unsigned diag_count = clang_getNumDiagnostics(tu);

    for (unsigned i = 0; i < diag_count; ++i) {
        CXDiagnostic diag = clang_getDiagnostic(tu, i);
        CXString formatted = clang_formatDiagnostic(
            diag,
            clang_defaultDiagnosticDisplayOptions()
        );

        std::cerr << to_string_and_dispose(formatted) << "\n";
        clang_disposeDiagnostic(diag);
    }

    if (diag_count > 0) {
        std::cerr << "diagnostics: " << diag_count << "\n";
    }
#获取AST根节点，并遍历
    CXCursor root = clang_getTranslationUnitCursor(tu);
    clang_visitChildren(root, ast_visitor, nullptr);

    clang_disposeTranslationUnit(tu);
    clang_disposeIndex(index);

    return 0;
}
EOF
```
上述代码的解析：
sample.c
  ↓
libclang 调用 Clang 前端
  ↓
生成 Translation Unit
  ↓
获得 AST 根节点 CXCursor
  ↓
递归遍历 AST 中的函数、变量、调用表达式、return 语句等节点
CXTranslationUnit  表示一个完整的编译单元
CXCursor           表示 AST 中的一个节点
CXCursorKind       表示节点类型
CXType             表示类型
CXSourceLocation   表示源码位置
CXDiagnostic       表示诊断信息
CXString           表示 libclang 返回的字符串


第四步，编译这个 libclang 前端程序。

这里不需要像书里那样链接一长串 `-lclangFrontend -lclangAST -lclangSema ...`。因为我们用的是稳定的 C API，只需要链接 `libclang`：

```
clang++-14 -std=c++14 libclang_frontend.cpp -o libclang_frontend \  -I/usr/lib/llvm-14/include \  -L/usr/lib/llvm-14/lib \  -Wl,-rpath,/usr/lib/llvm-14/lib \  -lclang
```

第五步，运行你的前端程序：

```
./libclang_frontend sample.c
```

你应该看到类似输出：

```
[FunctionDecl] name=square type=int (int) at sample.c:1:5
[ParmDecl] name=x type=int at sample.c:1:16
[VarDecl] name=y type=int at sample.c:2:9
[ReturnStmt] at sample.c:3:5
[FunctionDecl] name=add type=int (int, int) at sample.c:6:5
[ParmDecl] name=a type=int at sample.c:6:13
[ParmDecl] name=b type=int at sample.c:6:20
[ReturnStmt] at sample.c:7:5
[FunctionDecl] name=main type=int (void) at sample.c:10:5
[VarDecl] name=v type=int at sample.c:11:9
[CallExpr] name=square type=int at sample.c:11:13
[VarDecl] name=w type=int at sample.c:12:9
[CallExpr] name=add type=int at sample.c:12:13
[ReturnStmt] at sample.c:13:5
```

#### 实现一个简单诊断

创建有错误的测试文件：
```
cat > hello.c <<'EOF'
int main() {
  printf("hello, world!\n")
}
EOF
```

编写诊断程序
```cpp
cat > diagnostics_reader.cpp <<'EOF'
#include <clang-c/Index.h>

#include <iostream>
#include <string>

static std::string to_string_and_dispose(CXString s) {
    const char *cstr = clang_getCString(s);
    std::string result = cstr ? cstr : "";
    clang_disposeString(s);
    return result;
}

static const char *severity_to_string(CXDiagnosticSeverity severity) {
    switch (severity) {
        case CXDiagnostic_Ignored:
            return "Ignored";
        case CXDiagnostic_Note:
            return "Note";
        case CXDiagnostic_Warning:
            return "Warning";
        case CXDiagnostic_Error:
            return "Error";
        case CXDiagnostic_Fatal:
            return "Fatal";
        default:
            return "Unknown";
    }
}

int main(int argc, char **argv) {
    if (argc < 2) {
        std::cerr << "usage: " << argv[0] << " <source-file> [clang-args...]\n";
        std::cerr << "example: " << argv[0] << " hello.c -std=c11\n";
        return 1;
    }

    const char *file_name = argv[1];

    CXIndex index = clang_createIndex(
        0,  // excludeDeclarationsFromPCH
        0   // displayDiagnostics
    );

    const char **clang_args = nullptr;
    int clang_arg_count = 0;

    if (argc > 2) {
        clang_args = const_cast<const char **>(&argv[2]);
        clang_arg_count = argc - 2;
    }

    CXTranslationUnit tu = clang_parseTranslationUnit(
        index,
        file_name,
        clang_args,
        clang_arg_count,
        nullptr,
        0,
        CXTranslationUnit_None
    );

    if (tu == nullptr) {
        std::cerr << "failed to parse translation unit: " << file_name << "\n";
        clang_disposeIndex(index);
        return 1;
    }

    unsigned diagnostic_count = clang_getNumDiagnostics(tu);

    std::cout << "Diagnostic count: " << diagnostic_count << "\n";

    for (unsigned i = 0; i < diagnostic_count; ++i) {
        CXDiagnostic diagnostic = clang_getDiagnostic(tu, i);

        CXDiagnosticSeverity severity = clang_getDiagnosticSeverity(diagnostic);
        CXString category = clang_getDiagnosticCategoryText(diagnostic);
        CXString message = clang_getDiagnosticSpelling(diagnostic);

        CXSourceLocation loc = clang_getDiagnosticLocation(diagnostic);

        CXString file;
        unsigned line = 0;
        unsigned column = 0;

        clang_getPresumedLocation(loc, &file, &line, &column);

        std::cout
            << "Severity: " << static_cast<int>(severity)
            << " (" << severity_to_string(severity) << ")"
            << " File: " << clang_getCString(file)
            << " Line: " << line
            << " Col: " << column
            << " Category: \"" << clang_getCString(category) << "\""
            << " Message: " << clang_getCString(message)
            << "\n";

        clang_disposeString(file);
        clang_disposeString(message);
        clang_disposeString(category);
        clang_disposeDiagnostic(diagnostic);
    }

    clang_disposeTranslationUnit(tu);
    clang_disposeIndex(index);

    return 0;
}
EOF
```
编译clang++-14 -std=c++14 diagnostics_reader.cpp -o diagnostics_reader \
  -I/usr/lib/llvm-14/include \
  -L/usr/lib/llvm-14/lib \
  -Wl,-rpath,/usr/lib/llvm-14/lib \
  -lclang
  运行
  ./diagnostics_reader hello.c -std=c11
  结果
Diagnostic count: 2
Severity: 2 (Warning) File: hello.c Line: 2 Col: 3 Category: "Semantic Issue" Message: implicitly declaring library function 'printf' with type 'int (const char *, ...)'
Severity: 3 (Error) File: hello.c Line: 2 Col: 27 Category: "Parse Issue" Message: expected ';' after expression

#### 词法分析
![[Pasted image 20260612131500.png]]

先创建实验目录：

```
mkdir -p ~/libclang-lex-democd ~/libclang-lex-demo
```

创建书里的 `min.c`：

```
cat > min.c <<'EOF'int min(int a, int b) {  if (a < b)    return a;  return b;}EOF
```

用 Clang 自带前端 dump token：

```
clang-14 -cc1 -dump-tokens min.c
```

你会看到类似：

```
int 'int'        Loc=<min.c:1:1>identifier 'min'        Loc=<min.c:1:5>l_paren '('     Loc=<min.c:1:8>int 'int'       Loc=<min.c:1:9>identifier 'a'  Loc=<min.c:1:13>comma ','       Loc=<min.c:1:14>int 'int'       Loc=<min.c:1:16>identifier 'b'  Loc=<min.c:1:20>r_paren ')'     Loc=<min.c:1:21>l_brace '{'     Loc=<min.c:1:23>if 'if'         Loc=<min.c:2:3>l_paren '('     Loc=<min.c:2:6>identifier 'a'  Loc=<min.c:2:7>less '<'        Loc=<min.c:2:9>identifier 'b'  Loc=<min.c:2:11>r_paren ')'     Loc=<min.c:2:12>return 'return' Loc=<min.c:3:5>...
```

如果你不想直接调用 `-cc1`，也可以通过 driver 传参数：

```
clang-14 -Xclang -dump-tokens -fsyntax-only min.c
```

这里你看到的 `less`、`l_paren`、`r_paren`、`return` 是 Clang 内部 token kind。Clang internals 文档也说明，`TokenKind` 表示 lexer 分类后的 token 类型，例如 `tok::starequal`、`tok::ampamp` 以及关键字 token。

然后做词法错误实验：

```
cat > lex.c <<'EOF'int a = 08000;EOF
```

用 Clang 检查：

```
clang-14 -fsyntax-only lex.c
```

你应该看到类似：

```
lex.c:1:10: error: invalid digit '8' in octal constantint a = 08000;        ^1 error generated.
```

如果你运行上一节写的 `diagnostics_reader`：

```
./diagnostics_reader lex.c -std=c11
```

会看到类似：

```
Severity: 3 (Error) File: lex.c Line: 1 Col: 10 Category: "Lexical or Preprocessor Issue" Message: invalid digit '8' in octal constant
```

这说明这个错误是在词法/预处理阶段被 Clang 前端发现的。你的程序不是自己判断 `08000` 错误，而是读取 Clang 自动产生的 `CXDiagnostic`。

接下来写 libclang tokenizer。先确认依赖：

```
sudo apt updatesudo apt install -y clang-14 llvm-14 llvm-14-dev libclang-14-dev build-essential
```

创建测试输入：

```
cat > token_input.c <<'EOF'#include <stdio.h>// A simple function.int main(void) {  int x = 42;  printf("hello, world! x=%d\n", x);  return 0;}EOF
```

创建 `tokenizer.cpp`：

```Cpp
cat > tokenizer.cpp <<'EOF'
#include <clang-c/Index.h>

#include <fstream>
#include <iostream>
#include <string>
#include <vector>

static std::string to_string_and_dispose(CXString s) {
    const char *cstr = clang_getCString(s);
    std::string result = cstr ? cstr : "";
    clang_disposeString(s);
    return result;
}

static const char *token_kind_to_string(CXTokenKind kind) {
    switch (kind) {
        case CXToken_Punctuation:
            return "PUNCTUATION";
        case CXToken_Keyword:
            return "KEYWORD";
        case CXToken_Identifier:
            return "IDENTIFIER";
        case CXToken_Literal:
            return "LITERAL";
        case CXToken_Comment:
            return "COMMENT";
        default:
            return "UNKNOWN";
    }
}

static unsigned get_file_size(const char *path) {
    std::ifstream input(path, std::ios::binary | std::ios::ate);

    if (!input) {
        std::cerr << "failed to open file: " << path << "\n";
        return 0;
    }

    std::streampos size = input.tellg();

    if (size < 0) {
        return 0;
    }

    return static_cast<unsigned>(size);
}

static void print_token_location(CXTranslationUnit tu, CXToken token) {
    CXSourceLocation loc = clang_getTokenLocation(tu, token);

    CXFile file;
    unsigned line = 0;
    unsigned column = 0;
    unsigned offset = 0;

    clang_getExpansionLocation(loc, &file, &line, &column, &offset);

    std::string filename = file
        ? to_string_and_dispose(clang_getFileName(file))
        : "<unknown>";

    std::cout << filename << ":" << line << ":" << column;
}

static void print_diagnostics(CXTranslationUnit tu) {
    unsigned diagnostic_count = clang_getNumDiagnostics(tu);

    for (unsigned i = 0; i < diagnostic_count; ++i) {
        CXDiagnostic diagnostic = clang_getDiagnostic(tu, i);

        CXString formatted = clang_formatDiagnostic(
            diagnostic,
            clang_defaultDiagnosticDisplayOptions()
        );

        std::cerr << to_string_and_dispose(formatted) << "\n";

        clang_disposeDiagnostic(diagnostic);
    }
}

int main(int argc, char **argv) {
    if (argc < 2) {
        std::cerr << "usage: " << argv[0] << " <source-file> [clang-args...]\n";
        std::cerr << "example: " << argv[0] << " token_input.c -std=c11\n";
        return 1;
    }

    const char *file_name = argv[1];

    unsigned file_size = get_file_size(file_name);

    if (file_size == 0) {
        std::cerr << "empty file or failed to read file size\n";
        return 1;
    }

    std::vector<const char *> clang_args;
    clang_args.push_back("-std=c11");

    for (int i = 2; i < argc; ++i) {
        clang_args.push_back(argv[i]);
    }

    CXIndex index = clang_createIndex(
        0,  // excludeDeclarationsFromPCH
        0   // displayDiagnostics
    );

    CXTranslationUnit tu = clang_parseTranslationUnit(
        index,
        file_name,
        clang_args.data(),
        static_cast<int>(clang_args.size()),
        nullptr,
        0,
        CXTranslationUnit_None
    );

    if (tu == nullptr) {
        std::cerr << "failed to parse translation unit: " << file_name << "\n";
        clang_disposeIndex(index);
        return 1;
    }

    print_diagnostics(tu);

    CXFile file = clang_getFile(tu, file_name);

    if (file == nullptr) {
        std::cerr << "failed to get CXFile for: " << file_name << "\n";
        clang_disposeTranslationUnit(tu);
        clang_disposeIndex(index);
        return 1;
    }

    CXSourceLocation loc_start = clang_getLocationForOffset(tu, file, 0);
    CXSourceLocation loc_end = clang_getLocationForOffset(tu, file, file_size);
    CXSourceRange range = clang_getRange(loc_start, loc_end);

    CXToken *tokens = nullptr;
    unsigned num_tokens = 0;

    clang_tokenize(tu, range, &tokens, &num_tokens);

    std::cout << "Token count: " << num_tokens << "\n";

    for (unsigned i = 0; i < num_tokens; ++i) {
        CXTokenKind kind = clang_getTokenKind(tokens[i]);
        std::string spelling = to_string_and_dispose(
            clang_getTokenSpelling(tu, tokens[i])
        );

        std::cout
            << token_kind_to_string(kind)
            << "(" << spelling << ")"
            << " at ";

        print_token_location(tu, tokens[i]);

        std::cout << "\n";
    }

    clang_disposeTokens(tu, tokens, num_tokens);
    clang_disposeTranslationUnit(tu);
    clang_disposeIndex(index);

    return 0;
}
EOF
```

编译：

```
clang++-14 -std=c++14 tokenizer.cpp -o tokenizer \  -I/usr/lib/llvm-14/include \  -L/usr/lib/llvm-14/lib \  -Wl,-rpath,/usr/lib/llvm-14/lib \  -lclang
```

运行：

```
./tokenizer token_input.c -std=c11
```

你会看到类似输出：

```
Token count: 31PUNCTUATION(#) at token_input.c:1:1IDENTIFIER(include) at token_input.c:1:2PUNCTUATION(<) at token_input.c:1:10IDENTIFIER(stdio) at token_input.c:1:11PUNCTUATION(.) at token_input.c:1:16IDENTIFIER(h) at token_input.c:1:17PUNCTUATION(>) at token_input.c:1:18COMMENT(// A simple function.) at token_input.c:3:1KEYWORD(int) at token_input.c:4:1IDENTIFIER(main) at token_input.c:4:5PUNCTUATION(() at token_input.c:4:9KEYWORD(void) at token_input.c:4:10PUNCTUATION()) at token_input.c:4:14PUNCTUATION({) at token_input.c:4:16KEYWORD(int) at token_input.c:5:3IDENTIFIER(x) at token_input.c:5:7PUNCTUATION(=) at token_input.c:5:9LITERAL(42) at token_input.c:5:11PUNCTUATION(;) at token_input.c:5:13IDENTIFIER(printf) at token_input.c:6:3PUNCTUATION(() at token_input.c:6:9LITERAL("hello, world! x=%d\n") at token_input.c:6:10PUNCTUATION(,) at token_input.c:6:32IDENTIFIER(x) at token_input.c:6:34PUNCTUATION()) at token_input.c:6:35PUNCTUATION(;) at token_input.c:6:36KEYWORD(return) at token_input.c:7:3LITERAL(0) at token_input.c:7:10PUNCTUATION(;) at token_input.c:7:11PUNCTUATION(}) at token_input.c:8:1
```

#### 预处理
```
词法分析：
  源码文本 → token 序列

预处理：
  token 序列 + 预处理指令
    → 处理 #include
    → 处理 #define
    → 展开宏
    → 处理 #if/#ifdef 条件编译
    → 产生交给 parser 的 token 流
```

```
cat > libclang_pp.cpp <<'EOF'
#include <clang-c/Index.h>

#include <iostream>
#include <string>
#include <vector>

static std::string to_string_and_dispose(CXString s) {
    const char *cstr = clang_getCString(s);
    std::string result = cstr ? cstr : "";
    clang_disposeString(s);
    return result;
}

static void print_location(CXCursor cursor) {
    CXSourceLocation loc = clang_getCursorLocation(cursor);

    CXFile file;
    unsigned line = 0;
    unsigned column = 0;
    unsigned offset = 0;

    clang_getExpansionLocation(loc, &file, &line, &column, &offset);

    std::string filename = file
        ? to_string_and_dispose(clang_getFileName(file))
        : "<unknown>";

    std::cout << filename << ":" << line << ":" << column;
}

static bool is_from_main_file(CXCursor cursor) {
    CXSourceLocation loc = clang_getCursorLocation(cursor);
    return clang_Location_isFromMainFile(loc);
}

static enum CXChildVisitResult visitor(
    CXCursor cursor,
    CXCursor parent,
    CXClientData client_data
) {
    (void)parent;
    (void)client_data;

    if (!is_from_main_file(cursor)) {
        return CXChildVisit_Continue;
    }

    CXCursorKind kind = clang_getCursorKind(cursor);

    bool interesting =
        kind == CXCursor_MacroDefinition ||
        kind == CXCursor_MacroExpansion ||
        kind == CXCursor_InclusionDirective;

    if (!interesting) {
        return CXChildVisit_Recurse;
    }

    std::string kind_name =
        to_string_and_dispose(clang_getCursorKindSpelling(kind));

    std::string spelling =
        to_string_and_dispose(clang_getCursorSpelling(cursor));

    std::cout << "[" << kind_name << "]";

    if (!spelling.empty()) {
        std::cout << " " << spelling;
    }

    std::cout << " at ";
    print_location(cursor);
    std::cout << "\n";

    return CXChildVisit_Recurse;
}

static void print_diagnostics(CXTranslationUnit tu) {
    unsigned n = clang_getNumDiagnostics(tu);

    for (unsigned i = 0; i < n; ++i) {
        CXDiagnostic d = clang_getDiagnostic(tu, i);
        CXString s = clang_formatDiagnostic(
            d,
            clang_defaultDiagnosticDisplayOptions()
        );

        std::cerr << to_string_and_dispose(s) << "\n";
        clang_disposeDiagnostic(d);
    }
}

int main(int argc, char **argv) {
    if (argc < 2) {
        std::cerr << "usage: " << argv[0] << " <source-file> [clang-args...]\n";
        std::cerr << "example: " << argv[0] << " pp.c -std=c11 -I.\n";
        return 1;
    }

    const char *source_file = argv[1];

    std::vector<const char *> clang_args;
    clang_args.push_back("-std=c11");

    for (int i = 2; i < argc; ++i) {
        clang_args.push_back(argv[i]);
    }

    CXIndex index = clang_createIndex(0, 0);

    CXTranslationUnit tu = nullptr;

    CXErrorCode err = clang_parseTranslationUnit2(
        index,
        source_file,
        clang_args.data(),
        static_cast<int>(clang_args.size()),
        nullptr,
        0,
        CXTranslationUnit_DetailedPreprocessingRecord,
        &tu
    );

    if (err != CXError_Success || tu == nullptr) {
        std::cerr << "failed to parse translation unit, error code = "
                  << err << "\n";
        clang_disposeIndex(index);
        return 1;
    }

    print_diagnostics(tu);

    CXCursor root = clang_getTranslationUnitCursor(tu);
    clang_visitChildren(root, visitor, nullptr);

    clang_disposeTranslationUnit(tu);
    clang_disposeIndex(index);

    return 0;
}
EOF
```
编译
clang++-14 -std=c++14 libclang_pp.cpp -o libclang_pp \
  -I/usr/lib/llvm-14/include \
  -L/usr/lib/llvm-14/lib \
  -Wl,-rpath,/usr/lib/llvm-14/lib \
  -lclang
运行 include 例子：

```
./libclang_pp include_demo.c -std=c11 -I.
```

预期输出类似：

```
[InclusionDirective] myheader.h at include_demo.c:1:1
[MacroExpansion] VALUE_FROM_HEADER at include_demo.c:4:10
```

#### 语法分析
个AST节点表示声明、语句、类型。因此，有三个表示AST的核心类：Decl、Stmt、Type。在Clang中，每个C或C++语言结构都表示为一个C++类，它们必须继承上述核心类之一。下图说明了其部分类层级。例如，IfStmt类（表示一个完整的if语句体）直接继承Stmt类。另一方面，FunctionDecl和VarDecl——用以存放函数和变量的声明或定义—继承多个类，并且只是间接继承Decl。
![[Pasted image 20260612135504.png]]
示例，编写一个c++文件
```
cat > hello.cpp <<'EOF'
#include <iostream>

class Foo {
public:
  int add(int a, int b) {
    return a + b;
  }

  static int mul(int a, int b) {
    return a * b;
  }
};

int free_function(int x) {
  return x + 10;
}

int main() {
  Foo f;
  std::cout << f.add(1, 2) << "\n";
  return free_function(Foo::mul(3, 4));
}
EOF
```
你可以先用 Clang 自带 AST dump 看一下 AST：

```
clang-14 -Xclang -ast-dump -fsyntax-only hello.c
```

如果输出太多，只看函数声明：

```
clang-14 -Xclang -ast-dump -fsyntax-only hello.c | grep FunctionDecl
```

C++ 文件：

```
clang++-14 -Xclang -ast-dump -fsyntax-only hello.cpp | grep -E "FunctionDecl|CXXMethodDecl|CXXRecordDecl"
```
创建 `ast_traverse.cpp`：
```C
cat > ast_traverse.cpp <<'EOF'
#include <clang-c/Index.h>

#include <iostream>
#include <string>
#include <vector>

static std::string to_string_and_dispose(CXString s) {
    const char *cstr = clang_getCString(s);
    std::string result = cstr ? cstr : "";
    clang_disposeString(s);
    return result;
}

static std::string cursor_kind_name(CXCursor cursor) {
    return to_string_and_dispose(
        clang_getCursorKindSpelling(clang_getCursorKind(cursor))
    );
}

static std::string cursor_spelling(CXCursor cursor) {
    return to_string_and_dispose(clang_getCursorSpelling(cursor));
}

static std::string type_spelling(CXType type) {
    return to_string_and_dispose(clang_getTypeSpelling(type));
}

static bool is_from_main_file(CXCursor cursor) {
    CXSourceLocation loc = clang_getCursorLocation(cursor);
    return clang_Location_isFromMainFile(loc);
}

static void print_location(CXCursor cursor) {
    CXSourceLocation loc = clang_getCursorLocation(cursor);

    CXString file_name;
    unsigned line = 0;
    unsigned column = 0;

    clang_getPresumedLocation(loc, &file_name, &line, &column);

    std::cout << clang_getCString(file_name)
              << ":" << line
              << ":" << column;

    clang_disposeString(file_name);
}

static bool is_function_like(CXCursor cursor) {
    CXCursorKind kind = clang_getCursorKind(cursor);

    return kind == CXCursor_FunctionDecl ||
           kind == CXCursor_CXXMethod ||
           kind == CXCursor_Constructor ||
           kind == CXCursor_Destructor ||
           kind == CXCursor_FunctionTemplate;
}

static void print_function_like_cursor(CXCursor cursor) {
    CXCursorKind kind = clang_getCursorKind(cursor);

    std::cout << cursor_kind_name(cursor) << " ";

    print_location(cursor);

    std::cout << " declares ";

    std::string name = cursor_spelling(cursor);

    if (name.empty()) {
        name = "<anonymous>";
    }

    std::cout << name;

    if (kind == CXCursor_CXXMethod) {
        if (clang_CXXMethod_isStatic(cursor)) {
            std::cout << " [static]";
        }

        if (clang_CXXMethod_isConst(cursor)) {
            std::cout << " [const]";
        }

        if (clang_CXXMethod_isVirtual(cursor)) {
            std::cout << " [virtual]";
        }
    }

    CXType result_type = clang_getCursorResultType(cursor);
    std::string result_type_name = type_spelling(result_type);

    if (!result_type_name.empty() && result_type_name != "Invalid") {
        std::cout << " -> " << result_type_name;
    }

    int num_args = clang_Cursor_getNumArguments(cursor);

    if (num_args >= 0) {
        std::cout << " args=(";

        for (int i = 0; i < num_args; ++i) {
            CXCursor arg = clang_Cursor_getArgument(cursor, i);

            if (i > 0) {
                std::cout << ", ";
            }

            std::string arg_name = cursor_spelling(arg);
            std::string arg_type = type_spelling(clang_getCursorType(arg));

            std::cout << arg_type;

            if (!arg_name.empty()) {
                std::cout << " " << arg_name;
            }
        }

        std::cout << ")";
    }

    std::cout << "\n";
}

static enum CXChildVisitResult visit_node(
    CXCursor cursor,
    CXCursor parent,
    CXClientData client_data
) {
    (void)parent;
    (void)client_data;

    if (!is_from_main_file(cursor)) {
        return CXChildVisit_Continue;
    }

    if (is_function_like(cursor)) {
        print_function_like_cursor(cursor);

        /*
         * FunctionDecl / CXXMethod 的子树是函数体、参数、语句等。
         * 这里我们的目标只是枚举函数/方法本身，因此不深入它们的子节点。
         */
        return CXChildVisit_Continue;
    }

    return CXChildVisit_Recurse;
}

static void print_diagnostics(CXTranslationUnit tu) {
    unsigned n = clang_getNumDiagnostics(tu);

    for (unsigned i = 0; i < n; ++i) {
        CXDiagnostic d = clang_getDiagnostic(tu, i);

        CXString s = clang_formatDiagnostic(
            d,
            clang_defaultDiagnosticDisplayOptions()
        );

        std::cerr << clang_getCString(s) << "\n";

        clang_disposeString(s);
        clang_disposeDiagnostic(d);
    }
}

int main(int argc, char **argv) {
    if (argc < 2) {
        std::cerr << "usage: " << argv[0] << " <source-file> [clang-args...]\n";
        std::cerr << "example for C:   " << argv[0] << " hello.c -std=c11\n";
        std::cerr << "example for C++: " << argv[0] << " hello.cpp -std=c++14\n";
        return 1;
    }

    const char *source_file = argv[1];

    std::vector<const char *> clang_args;

    for (int i = 2; i < argc; ++i) {
        clang_args.push_back(argv[i]);
    }

    CXIndex index = clang_createIndex(
        0,  // excludeDeclarationsFromPCH
        0   // displayDiagnostics
    );

    CXTranslationUnit tu = nullptr;

    CXErrorCode err = clang_parseTranslationUnit2(
        index,
        source_file,
        clang_args.data(),
        static_cast<int>(clang_args.size()),
        nullptr,
        0,
        CXTranslationUnit_None,
        &tu
    );

    if (err != CXError_Success || tu == nullptr) {
        std::cerr << "failed to parse translation unit, error code = "
                  << err << "\n";
        clang_disposeIndex(index);
        return 1;
    }

    print_diagnostics(tu);

    CXCursor root = clang_getTranslationUnitCursor(tu);
    clang_visitChildren(root, visit_node, nullptr);

    clang_disposeTranslationUnit(tu);
    clang_disposeIndex(index);

    return 0;
}
EOF
```

#### 语义检查
语义分析这一节的关键是：Clang 不只是把代码解析成 AST，还会在构造 AST 的过程中做名字解析、类型检查、重定义检查、函数调用检查等。Clang 的 `Sema` 类在官方 doxygen 中就被描述为“implements semantic analysis and AST building for C”，也就是语义分析和 AST 构建是紧密交织的
创建 `min.c`：

```
cat > min.c <<'EOF'int min(int a, int b) {  if (a < b)    return a;  return b;}EOF
```

先用 Clang 输出声明上下文：

```
clang-14 -fsyntax-only -Xclang -print-decl-contexts min.c
```

你可能会看到类似：

```
[translation unit] ...
    <typedef> __int128_t
    <typedef> __uint128_t
    <typedef> __builtin_va_list
    [function] min(a, b)
        <parameter> a
        <parameter> b
```

接着做语义错误实验。创建 `sema.c`：

```
cat > sema.c <<'EOF'int a[4];int a[5];EOF
```

运行：

```
clang-14 -fsyntax-only sema.c
```

你应该看到类似：

```
sema.c:2:5: error: redefinition of 'a' with a different type: 'int[5]' vs 'int[4]'
int a[5];
    ^
sema.c:1:5: note: previous definition is here
int a[4];
    ^
1 error generated.
```

这个错误不是词法错误，也不是语法错误。词法层面，`int`、`a`、`[`、`4`、`]` 都是合法 token。语法层面，`int a[4];` 和 `int a[5];` 都是合法声明。错误出在语义层面：同一个作用域里，名字 `a` 被声明了两次，而且类型不一致。
下面做一个更有“语义分析”味道的 libclang 工具。它会打印：

```
1. 函数声明及其类型2. 变量声明及其类型3. DeclRefExpr，即变量/函数名引用4. 每个引用绑定到了哪个声明
```

这能展示 Clang 已经完成了名字解析。例如源码里有两个 `a`，一个是全局变量，一个是函数参数；语义分析会判断某个 `a` 到底引用哪一个声明。

创建测试文件 `binding.c`：
```
cat > binding.c <<'EOF'
int a = 100;

int add(int a, int b) {
  int c = a + b;
  return c;
}

int main(void) {
  int x = 1;
  int y = add(x, a);
  return y;
}
EOF
```

写工具 `sema_viewer.cpp`：
```cpp
cat > sema_viewer.cpp <<'EOF'
#include <clang-c/Index.h>

#include <iostream>
#include <string>
#include <vector>

static std::string to_string_and_dispose(CXString s) {
    const char *cstr = clang_getCString(s);
    std::string result = cstr ? cstr : "";
    clang_disposeString(s);
    return result;
}

static std::string cursor_kind_name(CXCursor cursor) {
    return to_string_and_dispose(
        clang_getCursorKindSpelling(clang_getCursorKind(cursor))
    );
}

static std::string cursor_spelling(CXCursor cursor) {
    return to_string_and_dispose(clang_getCursorSpelling(cursor));
}

static std::string type_spelling(CXType type) {
    return to_string_and_dispose(clang_getTypeSpelling(type));
}

static bool is_from_main_file(CXCursor cursor) {
    CXSourceLocation loc = clang_getCursorLocation(cursor);
    return clang_Location_isFromMainFile(loc);
}

static std::string location_string(CXCursor cursor) {
    CXSourceLocation loc = clang_getCursorLocation(cursor);

    CXString file_name;
    unsigned line = 0;
    unsigned column = 0;

    clang_getPresumedLocation(loc, &file_name, &line, &column);

    std::string file = to_string_and_dispose(file_name);

    return file + ":" + std::to_string(line) + ":" + std::to_string(column);
}

static void print_diagnostics(CXTranslationUnit tu) {
    unsigned n = clang_getNumDiagnostics(tu);

    for (unsigned i = 0; i < n; ++i) {
        CXDiagnostic d = clang_getDiagnostic(tu, i);

        CXString formatted = clang_formatDiagnostic(
            d,
            clang_defaultDiagnosticDisplayOptions()
        );

        std::cerr << to_string_and_dispose(formatted) << "\n";

        clang_disposeDiagnostic(d);
    }
}

static void print_decl(CXCursor cursor) {
    std::cout << "[DECL] "
              << cursor_kind_name(cursor)
              << " name=" << cursor_spelling(cursor)
              << " type=" << type_spelling(clang_getCursorType(cursor))
              << " loc=" << location_string(cursor)
              << "\n";
}

static void print_ref(CXCursor cursor) {
    CXCursor referenced = clang_getCursorReferenced(cursor);

    std::cout << "[REF]  "
              << cursor_kind_name(cursor)
              << " name=" << cursor_spelling(cursor)
              << " type=" << type_spelling(clang_getCursorType(cursor))
              << " loc=" << location_string(cursor);

    if (!clang_Cursor_isNull(referenced)) {
        std::cout << "  --> refers to "
                  << cursor_kind_name(referenced)
                  << " name=" << cursor_spelling(referenced)
                  << " type=" << type_spelling(clang_getCursorType(referenced))
                  << " decl_loc=" << location_string(referenced);
    }

    std::cout << "\n";
}

static enum CXChildVisitResult visit_node(
    CXCursor cursor,
    CXCursor parent,
    CXClientData client_data
) {
    (void)parent;
    (void)client_data;

    if (!is_from_main_file(cursor)) {
        return CXChildVisit_Continue;
    }

    CXCursorKind kind = clang_getCursorKind(cursor);

    switch (kind) {
        case CXCursor_FunctionDecl:
        case CXCursor_ParmDecl:
        case CXCursor_VarDecl:
            print_decl(cursor);
            break;

        case CXCursor_DeclRefExpr:
        case CXCursor_CallExpr:
            print_ref(cursor);
            break;

        default:
            break;
    }

    return CXChildVisit_Recurse;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        std::cerr << "usage: " << argv[0] << " <source-file> [clang-args...]\n";
        std::cerr << "example: " << argv[0] << " binding.c -std=c11\n";
        return 1;
    }

    const char *source_file = argv[1];

    std::vector<const char *> clang_args;
    for (int i = 2; i < argc; ++i) {
        clang_args.push_back(argv[i]);
    }

    CXIndex index = clang_createIndex(0, 0);

    CXTranslationUnit tu = nullptr;

    CXErrorCode err = clang_parseTranslationUnit2(
        index,
        source_file,
        clang_args.data(),
        static_cast<int>(clang_args.size()),
        nullptr,
        0,
        CXTranslationUnit_None,
        &tu
    );

    if (err != CXError_Success || tu == nullptr) {
        std::cerr << "failed to parse translation unit, error code = "
                  << err << "\n";
        clang_disposeIndex(index);
        return 1;
    }

    print_diagnostics(tu);

    CXCursor root = clang_getTranslationUnitCursor(tu);
    clang_visitChildren(root, visit_node, nullptr);

    clang_disposeTranslationUnit(tu);
    clang_disposeIndex(index);

    return 0;
}
EOF
```
运行：

```
./sema_viewer binding.c -std=c11
```

你会看到类似输出：
```
[DECL] FunctionDecl name=add type=int (int, int) loc=binding.c:3:5
[DECL] ParmDecl name=a type=int loc=binding.c:3:13
[DECL] ParmDecl name=b type=int loc=binding.c:3:20
[DECL] VarDecl name=c type=int loc=binding.c:4:7
[REF]  DeclRefExpr name=a type=int loc=binding.c:4:11  --> refers to ParmDecl name=a type=int decl_loc=binding.c:3:13
[REF]  DeclRefExpr name=b type=int loc=binding.c:4:15  --> refers to ParmDecl name=b type=int decl_loc=binding.c:3:20
[REF]  DeclRefExpr name=c type=int loc=binding.c:5:10  --> refers to VarDecl name=c type=int decl_loc=binding.c:4:7
[DECL] FunctionDecl name=main type=int (void) loc=binding.c:8:5
[DECL] VarDecl name=x type=int loc=binding.c:9:7
[DECL] VarDecl name=y type=int loc=binding.c:10:7
[REF]  CallExpr name=add type=int loc=binding.c:10:11  --> refers to FunctionDecl name=add type=int (int, int) decl_loc=binding.c:3:5
[REF]  DeclRefExpr name=x type=int loc=binding.c:10:15  --> refers to VarDecl name=x type=int decl_loc=binding.c:9:7
[REF]  DeclRefExpr name=a type=int loc=binding.c:10:18  --> refers to VarDecl name=a type=int decl_loc=binding.c:1:5
[REF]  DeclRefExpr name=y type=int loc=binding.c:11:10  --> refers to VarDecl name=y type=int decl_loc=binding.c:10:7
```
#### 组合使用
创建主程序
```cpp
cat > combined_frontend.cpp <<'EOF'
#include "clang/AST/ASTConsumer.h"
#include "clang/AST/ASTContext.h"
#include "clang/AST/Decl.h"
#include "clang/AST/PrettyPrinter.h"
#include "clang/AST/RecursiveASTVisitor.h"
#include "clang/Basic/SourceManager.h"
#include "clang/Frontend/CompilerInstance.h"
#include "clang/Frontend/FrontendAction.h"
#include "clang/Tooling/CommonOptionsParser.h"
#include "clang/Tooling/Tooling.h"

#include "llvm/Support/CommandLine.h"
#include "llvm/Support/Error.h"
#include "llvm/Support/raw_ostream.h"

#include <memory>
#include <string>

using namespace clang;
using namespace clang::tooling;
using namespace llvm;

static cl::OptionCategory FrontendDemoCategory("combined-frontend-demo options");

class SummaryVisitor : public RecursiveASTVisitor<SummaryVisitor> {
public:
    explicit SummaryVisitor(ASTContext &Context)
        : Context(Context), SM(Context.getSourceManager()) {}

    bool VisitFunctionDecl(FunctionDecl *FD) {
        if (!isInMainFile(FD->getLocation())) {
            return true;
        }

        printLocation(FD->getLocation());
        outs() << " FunctionDecl name=" << FD->getNameAsString()
               << " return=" << FD->getReturnType().getAsString()
               << " params=(";

        for (unsigned i = 0; i < FD->getNumParams(); ++i) {
            ParmVarDecl *P = FD->getParamDecl(i);

            if (i > 0) {
                outs() << ", ";
            }

            outs() << P->getType().getAsString();

            if (!P->getName().empty()) {
                outs() << " " << P->getNameAsString();
            }
        }

        outs() << ")\n";
        return true;
    }

    bool VisitVarDecl(VarDecl *VD) {
        if (!isInMainFile(VD->getLocation())) {
            return true;
        }

        if (isa<ParmVarDecl>(VD)) {
            return true;
        }

        printLocation(VD->getLocation());
        outs() << " VarDecl name=" << VD->getNameAsString()
               << " type=" << VD->getType().getAsString()
               << "\n";

        return true;
    }

    bool VisitCallExpr(CallExpr *CE) {
        if (!isInMainFile(CE->getExprLoc())) {
            return true;
        }

        printLocation(CE->getExprLoc());
        outs() << " CallExpr";

        if (const FunctionDecl *Callee = CE->getDirectCallee()) {
            outs() << " callee=" << Callee->getNameAsString()
                   << " return=" << Callee->getReturnType().getAsString();
        } else {
            outs() << " callee=<indirect>";
        }

        outs() << " args=" << CE->getNumArgs() << "\n";
        return true;
    }

private:
    ASTContext &Context;
    SourceManager &SM;

    bool isInMainFile(SourceLocation Loc) const {
        if (Loc.isInvalid()) {
            return false;
        }

        SourceLocation ExpansionLoc = SM.getExpansionLoc(Loc);
        return SM.isWrittenInMainFile(ExpansionLoc);
    }

    void printLocation(SourceLocation Loc) const {
        PresumedLoc PLoc = SM.getPresumedLoc(Loc);

        if (PLoc.isInvalid()) {
            outs() << "<invalid>";
            return;
        }

        outs() << PLoc.getFilename()
               << ":" << PLoc.getLine()
               << ":" << PLoc.getColumn();
    }
};

class CombinedASTConsumer : public ASTConsumer {
public:
    void HandleTranslationUnit(ASTContext &Context) override {
        SourceManager &SM = Context.getSourceManager();
        TranslationUnitDecl *TU = Context.getTranslationUnitDecl();

        outs() << "=== Pretty-printed declarations from main file ===\n";

        PrintingPolicy Policy(Context.getLangOpts());
        Policy.SuppressTagKeyword = false;

        for (Decl *D : TU->decls()) {
            SourceLocation Loc = D->getLocation();

            if (Loc.isInvalid()) {
                continue;
            }

            SourceLocation ExpansionLoc = SM.getExpansionLoc(Loc);

            if (!SM.isWrittenInMainFile(ExpansionLoc)) {
                continue;
            }

            if (isa<FunctionDecl>(D) || isa<VarDecl>(D) || isa<RecordDecl>(D)) {
                D->print(outs(), Policy);
                outs() << "\n\n";
            }
        }

        outs() << "=== Semantic summary from AST traversal ===\n";

        SummaryVisitor Visitor(Context);
        Visitor.TraverseDecl(TU);

        outs() << "\n=== AST Context Stats ===\n";
        Context.PrintStats();

        outs() << "\n=== Identifier Table Stats ===\n";
        Context.Idents.PrintStats();
    }
};

class CombinedFrontendAction : public ASTFrontendAction {
public:
    std::unique_ptr<ASTConsumer>
    CreateASTConsumer(CompilerInstance &CI, StringRef InFile) override {
        (void)CI;

        errs() << "Processing file: " << InFile << "\n";
        return std::make_unique<CombinedASTConsumer>();
    }
};

int main(int argc, const char **argv) {
    auto ExpectedParser =
        CommonOptionsParser::create(argc, argv, FrontendDemoCategory);

    if (!ExpectedParser) {
        errs() << "Failed to parse command line options:\n";
        errs() << toString(ExpectedParser.takeError()) << "\n";
        return 1;
    }

    CommonOptionsParser &OptionsParser = ExpectedParser.get();

    ClangTool Tool(
        OptionsParser.getCompilations(),
        OptionsParser.getSourcePathList()
    );

    return Tool.run(
        newFrontendActionFactory<CombinedFrontendAction>().get()
    );
}
EOF
```

```创建makefile
cat > Makefile <<'EOF'
LLVM_CONFIG ?= llvm-config-14
CXX ?= clang++-14

CXXFLAGS := -std=c++14 -fno-rtti $(shell $(LLVM_CONFIG) --cxxflags)
LDFLAGS := $(shell $(LLVM_CONFIG) --ldflags) -Wl,-rpath,$(shell $(LLVM_CONFIG) --libdir)
LDLIBS := -lclang-cpp $(shell $(LLVM_CONFIG) --libs --system-libs)

PROJECT := combined_frontend
SRC := combined_frontend.cpp

all: $(PROJECT)

$(PROJECT): $(SRC)
	$(CXX) $(CXXFLAGS) $< -o $@ $(LDFLAGS) $(LDLIBS)

clean:
	rm -f $(PROJECT)
EOF
```

编译后运行：./combined_frontend test.c -- -std=c11


## LLVM IR

