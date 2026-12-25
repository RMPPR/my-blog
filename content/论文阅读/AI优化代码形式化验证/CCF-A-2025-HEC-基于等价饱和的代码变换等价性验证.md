---
title: "HEC：基于等价饱和（e-graph）的代码变换形式化等价性验证"
date: 2026-12-25
tags:
  - 论文阅读
  - AI for Compiler
  - 形式化验证
  - USENIX ATC
  - 等价饱和
  - MLIR
  - 等价性检查
description: "马里兰大学与太平洋西北国家实验室发表于 USENIX ATC 2025 的 MLIR 等价性验证框架 HEC，通过“统一数据流/控制流图表示 + 62 条静态数据通路代数规则 + Z3 校验的运行时动态循环变换规则”在 egg e-graph 中联合验证数据通路与控制流变换（展开、分块、融合、合并），可在 40 分钟内处理超 10 万行 MLIR 并捕获 mlir-opt 两类真实误编译 Bug（循环边界检查错误与融合 RAW 依赖违规），但在任意非线性/嵌套展开扩展性、规则完备性、跨工具基线实证对比及局限性章节披露上存在明显短板。"
---

> **论文信息**  
> Jiaqi Yin\*, Zhan Song\*, Nicolas Bohm Agostini†, Antonino Tumeo†, Cunxi Yu\*. **HEC: Equivalence Verification Checking for Code Transformation via Equality Saturation**. USENIX ATC 2025（CCF-A；pp. 1181–1196；arXiv:2506.02290v2）.  
> 作者单位：马里兰大学帕克分校（University of Maryland, College Park）、太平洋西北国家实验室（Pacific Northwest National Laboratory）.  
> [原文主页/arXiv](https://arxiv.org/abs/2506.02290) · 本地 PDF：`E:\6.个人杂事\oppo\AI_for_Compiler_Papers\2_Formal_Verification_of_Optimized_Code\CCF-A-2025-HEC_Equivalence_Verification_Checking_for_Code_Transformation_via_Equality_Saturation.pdf`

## 0. 核心批判性评估（四大必答问题）

### 0.1 这篇论文的核心贡献是什么？

HEC（Holistic Equivalence Checking）将基于 `egg` 的等价饱和（Equality Saturation / e-graph）引入 **MLIR（`affine` 与 `arith` 方言）源码级/IR 级代码变换验证**，核心贡献包括：

1. **【方法创新】面向 MLIR 的混合静态—动态 e-graph 重写机制**：传统 e-graph 重写规则须在编译期静态写死，难以刻画循环展开因子、分块因子与动态生成变量名等运行时参数；HEC 将 62 条带位宽/符号信息的静态数据通路与门级代数规则（如德摩根律、移位乘法等价）与运行时按需生成、由 Z3 SMT 校验前置条件的**动态控制流重写规则**（Unrolling、Tiling、Fusion、Coalescing）统一在同一 e-graph 闭环内，实现了数据通路与控制流变换的联合等价验证。
2. **【工程设计】统一 MLIR 控制流与数据流的图表示及多轮逆向回溯机制**：通过全局变量重命名、将 `affine.for` 拆分为 `loopvalue` 与顺序敏感 `block` 节点、为无返回值操作（如 `affine.store`）引入伪输出端，自动消解循环不变式外提等无关指令重排，并通过伪 `combine` 节点与 e-graph 逆转换器（inverter）支持多轮嵌套循环归约（如先展开 2 倍再展开 3 倍的 4 循环逐层合回）。
3. **【实证与 Bug 发现】在 PolyBenchC MLIR（LLVM 18.0.0 `mlir-opt`）上验证扩展性并捕获两类真实编译器 Bug**：在 12 个 PolyBenchC/PolyBench-NN 基准上验证单层/组合分块与展开（多数在 1 分钟内完成），数据通路合成基准上 40 分钟内处理最高 108,012 行 MLIR；同时发现了 `mlir-opt` 的两类真实误编译——① **循环边界检查错误**（当动态循环上界小于下界时，展开后的尾循环意外多执行一次，见于 `Jacobi_1d` 与 `Seidel_2d`）；② **循环融合写后读（RAW）依赖违规**（融合后破坏数组前向拷贝依赖导致语义改变）。

### 0.2 现有的 Research Gap 是什么？这篇论文有没有真正解决这个 Gap？

**既有 Research Gap**：编译器与高层次综合（HLS）优化往往同时交织控制流变换（循环展开、分块、融合）与数据通路/算术变换（位运算化简、代数重组）。但既有等价验证工具普遍“顾此失彼”——例如多面体仿射验证器（PolyCheck、ISA）只验仿射迭代空间与控制流、不处理数据通路逻辑改写；RTL/门级等价验证工具只验数据通路；面向 LLVM IR 的 Alive2 偏重低层标量/有界展开而缺少对高层 MLIR `affine` 循环结构的原生态支持；面向 MLIR 的 MLIR-TV（CAV'22）则不支持 `affine` 方言。

对 HEC 填补该 Gap 的程度分三层评估：

- **已解决的部分**：针对 MLIR `affine` + `arith` 构成的规则仿射循环与位宽算术混合变换，成功验证了“动态规则生成（Z3 校验前置条件）+ 静态 e-graph 饱和（`egg` 负责组合等价类）”这一混合范式的工程可行性，并用 `mlir-opt` 两个真实 Bug 证明了其检错价值。
- **部分缓解的部分**：
  1. **控制流与数据通路“联合验证”的实证呈现**：虽然第 2 节用图 1（Listing 1–4）展示了循环外提、德摩根律、分块与展开在同一框架下的表示，但第 5 节定量实验却把控制流评估（§5.1–§5.2）与数据通路评估（§5.3）**完全分开评测**，几乎没有给出复杂真实基准上“数据通路+控制流同时激进混合改写”的大规模定量数据。
  2. **可扩展性**：在纯数据通路基准上呈现近线性扩展（108k LoC 用 2,305s），但在嵌套循环展开（图 8–9）下仍呈明显的**指数级时间增长**，部分大因子配置（如高因子组合）直接超时标 `X`。
- **仍未彻底解决的遗留缺口**：
  1. **高度依赖人工预先形式化的固定变换模板**：HEC 目前仅支持 Unrolling、Tiling、Fusion、Coalescing 少数几类已知仿射循环模板；如果优化器或 **LLM** 发明了模板库之外的变换（如循环交换 interchange、循环歪斜 skewing、向量化 vectorization、非仿射 `scf.while`/动态分支、复杂指针别名），HEC 会因规则缺失而直接误报“不等价”（不完备性 / False Negatives）。
  2. **健全性论证高度依赖手工前提，缺乏端到端形式化证明**：作者声称静态规则“天然正确（sound by construction）”且动态规则条件经 Z3 验证，但表 1 甚至出现了 `a*b*c = a*(b*c)`（浮点不满足结合律！而 PolyBenchC 核心全是 `f64` 浮点数组），且并未在 Coq/Lean/Agda 中证明图表示编码、伪输出端、动态规则模板及 RAW 检查条件本身的健全性（例如表 2 中 Unrolling 条件仅检查迭代次数公式与循环体复制，在 Listing 9/10 这类非整除边界或含副作用/浮点舍入场景下的严密性依赖于实现细节，正文未给出完整的内存别名与浮点语义模型）。

### 0.3 Literature Review 是否全面覆盖当前领域最新研究现况？有没有与其他工作存在重复或重合？

原文未设立独立的 Related Work 章节，相关文献分散在 §1、§3（Background）与 §5 开头（共 61 篇参考文献），主要覆盖：HLS/MLIR 编译优化（CIRCT、HeteroCL、ScaleHLS、SODA、POLSCA、SEER ASPLOS'24）、等价饱和与 e-graph 逻辑/数据通路优化（`egg`、Babble、E-Syn、E-Morphic、Coward et al.）以及传统等价验证工具（CompCert、Alive/Alive2、PolyCheck、ISA、MLIR-TV CAV'22）。

结合 2024–2026 年该领域最新进展，其文献综述存在较明显的**结构性遗漏**：

1. **缺少独立且系统的 Related Work 章节**，导致对比粒度粗糙；对同在 MLIR / 编译器翻译验证前沿的 **TensorRight (POPL 2025)**、**Minotaur (OOPSLA 2024)**、**Local Memory TV (OOPSLA 2024)**、**VeLLVM / Lean-MLIR** 以及更系统的基于关系逻辑/SMT 的循环等价验证（如 Churchill et al. PLDI'19、Gupta et al. OOPSLA'20）均未深入覆盖。
2. **完全未涉及 AI/LLM 代码优化验证脉络**：未提及 **LLM-Vectorizer (CGO 2025)**、**Volta (OOPSLA 2026)**、**Trivet (2026)**、**Revive (2026)** 等同期前沿（其中 Volta 与 Revive 发表在 HEC 之后，但 LLM-Vectorizer 与早期翻译验证工作已存在）。

**重合度与差异化边界**：
- 与 **Coward et al. (ARITH'22 / DAC'23 / Datapath Verification)** 及 **SEER (ASPLOS 2024)** 均使用 `egg` e-graph 结合 MLIR/RTL 进行数据通路等价变换或优化探索，静态规则部分与该脉络高度重合；HEC 的差异化在于将其用于“验证而非搜索优化”，并增加了运行时动态规则生成器以支持 `affine.for` 循环变换。
- 与 **MLIR-TV (Bang et al., CAV 2022)** 目标层级一致（均为 MLIR 翻译验证），但 MLIR-TV 基于 SMT 面向 `linalg`/`tensor` 方言且不支持 `affine` 循环，而 HEC 基于 e-graph + 轻量 Z3 前置条件校验专攻 `affine` + `arith` 方言。

### 0.4 实验方法、假设、流程是否合理？结果能否支持论点？局限性是否在 Discussion / Conclusion 中得到解释？

#### ① 核心假设合理性

- **“将 Z3 仅用于校验动态变换模式条件，而把组合化简交给 e-graph 饱和”假设（工程直觉合理）**：实测 Z3 条件校验不足 1 秒，避免了把完整循环语义编码为巨型 SMT 公式导致的求解器卡死。
- **“默认集成的 62 条静态规则与动态变换模板本身 100% 健全（assume all integrated rewriting rules and transformation patterns are correct）”假设（存在隐患）**：PolyBenchC 基准（2MM、GEMM、LU、Jacobi 等）是 `f64` 双精度浮点计算，而静态代数结合律在 IEEE-754 浮点下并不成立；同时表 2 中 Tiling 的条件 `n2 = min(%1+k1, %2)` 存在明显印刷笔误（应为 `min(%1+k1, n1)`），且 Fusion 的 `No memory RAW violation` 检查未交代如何应对复杂多维仿射下标或指针别名（`memref` aliasing）。

#### ② 实验设计与验证流程合理性

- **零定量基线对比（严重短板）**：虽然 §5 提到了 CompCert、Alive2、PolyCheck 与 MLIR-TV，但仅以“MLIR-TV 不支持 affine 方言”为由，**全文没有任何一张表或图将 HEC 与任何既有工具（如 PolyCheck、将 MLIR 降级至 LLVM IR 后用 Alive2、或直接 Z3 编码）进行定量对比**。事实上，PolyCheck 本身正是面向 PolyBenchC 仿射循环变换的经典验证工具，完全可以在相同 PolyBenchC 变换上对比耗时与覆盖率。
- **控制流与数据通路割裂评测，未验证最核心的“联合”主张**：§5.1–§5.2 只测了纯 `mlir-opt` 控制流变换（Unrolling / Tiling），§5.3 只测了自生成的 150+ 纯数据通路合成基准（且未公布这 150 个合成基准的构造规则与具体变换复杂度，也未公开为何标称 108,012 行却在图 10 横轴只画到 90,000），**全篇定量实验竟然没有一组“同时施加控制流变换 + 数据通路改写”的联合压测数据**！
- **Loop Fusion 与 Loop Coalescing 缺少大规模定量表**：表 2 列出了 4 类动态规则（Unrolling、Tiling、Fusion、Coalescing），但表 4 仅评测了 Tiling（T2~64）与 Unrolling（U8~U64 及组合），Fusion 仅在 §5.4 给出 1 个 10 行人工小例（Listing 11–12），Coalescing 甚至在实验部分完全没有定量评估。
- **表 4 中 Bug 案例数据标注存在歧义**：表 4 为 `Jacobi_1d` 和 `Seidel_2d` 标注了 `Loop Boundary Bug Identified`，同时又列出了完整的 T2~64 到 U16-U8 的运行时间和 e-class 数量，但未清晰说明是所有 U 配置都报错停止还是修复边界后测得的通过耗时；此外图 8 中有若干被标 `X` 的超时项，但正文未明确说明设定的超时上限究竟是 20 分钟还是 40 分钟，也未披露重复运行次数与内存占用（测试机配置了 1024 GB 超大内存！）。

#### ③ 结果对论点的支撑程度

- **强证据支撑**：HEC 确实能自动验证 PolyBenchC 上由 `mlir-opt` 生成的常见单层/组合分块与展开变换（多数 6–30 秒完成），并实际发现了 `mlir-opt` 中循环展开边界检查 Bug（Listing 9–10）与融合 RAW 违规案例（Listing 11–12）。
- **弱证据支撑**：对“联合验证多域（控制流+数据通路）变换”的核心卖点缺乏联合定量实验支撑；对“超越现有验证工具”缺乏任何横向基线数据；10 万行线性扩展仅在未披露生成细节的纯数据通路合成基准上成立，嵌套展开实为指数级增长。

#### ④ Limitation 披露核查

原文 **未设立独立的 Discussion 或 Limitations 章节**，§6（Conclusions）仅 10 行纯正面总结，**在 Conclusion 中完全没有解释任何局限性**！全篇仅在 §4.3 末尾用一小段（Completeness and Soundness）简要承认基于重写规则的系统天生不完备（缺失规则或饱和截断会导致假阴性），并在 §5.2 轻描淡写提及嵌套大因子展开呈指数耗时（并以“PPA 约束下硬件很少用大展开因子”淡化）。
- **原文完全未披露或未解释的实质局限**：① 仅限于 MLIR `affine` + `arith` 静态规则循环，无法处理动态边界、数据依赖分支、`scf.while`、函数调用与非仿射指针别名；② 未讨论浮点非结合律与整数溢出/未定义行为（UB）的语义精度；③ 未解释为何缺乏定量基线对比及联合变换定量实验；④ 未披露 1024 GB RAM 测试机上的真实内存占用瓶颈（e-graph 内存爆炸是 `egg` 最著名的工程瓶颈）。

---

## 1. 这篇论文究竟解决什么问题？

在后摩尔时代的编译器优化与高层次综合（HLS）流程中（如 MLIR、CIRCT、ScaleHLS、HeteroCL），代码经常经历多轮**源码到源码 / IR 到 IR 变换**：既包含循环展开（Unrolling）、分块（Tiling）、融合（Fusion）、合并（Coalescing）等**控制流变换**，也包含德摩根律、移位乘除转换、结合分配律等**数据通路与门级变换**。然而，即便是官方的 `mlir-opt` 编译器也可能引入隐蔽误编译，而传统验证工具往往只能覆盖控制流或数据通路中的单一维度。

HEC 利用 **e-graph（等价图）与等价饱和（Equality Saturation）** 能够在一个紧凑图结构中同时编码指数级等价表达式的特性，提出了一套面向 MLIR 的混合静态—动态重写验证框架，把程序等价性判定转化为：“将原程序 $P_A$ 与变换后程序 $P_B$ 编码进同一个 e-graph，经静态与动态规则饱和后，判断二者根节点 $n_A, n_B$ 是否归入同一个等价类（e-class）”。

## 2. 整体架构与核心方法

HEC 整体分为三大步骤（原文图 3，§4）：

### 2.1 步骤一：MLIR 统一图表示（§4.1）

将 MLIR（如经 Polygeist 从 C 转得的 `affine`/`arith` IR）转换为桥接 e-graph 与规则生成器的中间图结构：
1. **全局唯一变量与操作索引**：按全局出现顺序重命名跨作用域同名 SSA 变量并编号算子，保留操作名、数据类型（如 `i1`、`f64`）与张量维度。
2. **循环拆解为 `loopvalue` + 顺序敏感 `block`**：`loopvalue` 封装循环起止边界、步长与循环变量名；`block` 仅连接循环体内**未被后续消费的孤立输出节点**（为无返回值的 `affine.store` 补加伪输出节点），且保持节点间顺序敏感。这一设计天然在进入 e-graph 前就自动统一了循环不变式外提（如 Listing 1 与 Listing 2）等不改变数据流的指令移动。

### 2.2 步骤二：混合静态—动态重写规则集（§4.2）

- **静态规则（62 条）**：基于 `egg` 预编译的位宽与符号敏感的数据通路/门级代数等价规则（表 1，如 $a \ll b \Leftrightarrow a \times 2^b$、$\neg(a \land b) \Leftrightarrow \neg a \lor \neg b$、$\neg a \Leftrightarrow a \oplus \text{True}$）。
- **动态规则生成器**：因为循环展开因子、分块因子与新引入循环变量名在运行前未知，静态规则无法枚举任意输入参数。HEC 在运行时分析图表示中的 `for` 节点，匹配预定义控制流变换模式，并用 **Z3 SMT 求解器**验证变换前置数学条件（通常耗时 `<1s`），验证通过后即时生成定制的双向重写规则 `lhs <=> rhs` 并注入 e-graph：

| 动态控制流模式（表 2） | 核心等价条件（由 Z3 校验） |
| :--- | :--- |
| **Unrolling（循环展开）** | 迭代总数守恒 $\lceil(n_2-m_1)/k_2\rceil = \lceil(n_2-m_2)/k_2\rceil + \lceil(n_1-m_1)/k_1\rceil \times (k_1/k_2)$，且主循环体为原循环体 $k_1/k_2$ 倍复制 |
| **Tiling（循环分块）** | 外层步长 $k_1 = f \cdot k_2$，内层上界裁剪为 $\min(\%1 + k_1, n_1)$ |
| **Fusion（循环融合）** | 融合体按步长倍数复制原两循环体，且两循环体间不存在跨迭代内存写后读（RAW）依赖违规 |
| **Coalescing（循环合并）** | 嵌套变量 `%1, %2` 分别以 `(floordiv %3 n2)` 与 `(mod %3 n2)` 替换 |

### 2.3 步骤三：多轮迭代验证与 `Combine` 归约（§4.3）

HEC 按拓扑序自底向上构建初始 e-graph（Algorithm 1），先运行静态规则；若两程序未合入同一 e-class，则调用动态规则生成器，插入伪 `Combine` 节点成对绑定相邻候选循环，经 e-graph 饱和将多个展开/尾循环逐轮归约合并，并借助逆转换器（inverter）将更新后的 e-graph 转回图表示进入下一轮，直至两程序归入同一 e-class（判定等价）或无法生成新动态规则（判定不等价）。

## 3. 实验设计与结果分析

实验运行在 Intel Xeon Gold 6418H（48 核、4.0 GHz）、1024 GB RAM 服务器上，使用 LLVM 18.0.0 `mlir-opt` 对 11 个 PolyBenchC 核函数与 1 个 PolyBench-NN `CNN_forward` 核函数施加变换。

### 3.1 控制流变换验证结果摘录（原文表 4）

| 基准 | 验证结论 | T2~64 耗时 | U8 耗时 | U32 耗时 | U64 耗时 | U16-U8 嵌套耗时 | U16-U8 e-class 数 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| **2MM** | 通过 | 7.3 s | 6.8 s | 10.9 s | 25.3 s | 173.8 s | 5,069 |
| **LU** | 通过 | 6.9 s | 6.7 s | 9.6 s | 21.4 s | 155.1 s | 4,718 |
| **GEMM** | 通过 | 6.8 s | 6.9 s | 8.5 s | 17.3 s | 101.5 s | 4,078 |
| **ATAX** | 通过 | 6.8 s | 9.5 s | 10.6 s | 27.4 s | 215.0 s | 5,599 |
| **BiCG** | 通过 | 22.2 s | 20.1 s | 24.0 s | 37.8 s | 191.3 s | 5,143 |
| **CNN_forward** | 通过 | 8.1 s | 7.4 s | 8.6 s | 11.5 s | 45.3 s | 2,591 |
| **Jacobi_1d** | **捕获边界 Bug** | 6.9 s | 6.9 s | 11.2 s | 28.9 s | 221.3 s | 5,936 |
| **Seidel_2d** | **捕获边界 Bug** | 14.5 s | 15.8 s | 22.0 s | 51.0 s | 380.1 s | 6,723 |

- **嵌套展开扩展性（§5.2，图 8–9）**：e-graph 饱和占端到端耗时 90% 以上；由于嵌套展开使代码规模按展开因子平方增长，验证耗时呈指数上升，大多数在 20 分钟内完成，极高因子组合触发超时。
- **纯数据通路扩展性（§5.3，图 10）**：在 150+ 个自生成数据通路基准上，e-node 数量与代码行数呈线性关系，最大基准 **108,012 行 MLIR** 在 **2,305 秒（约 38.4 分钟）**内完成验证。

### 3.2 捕获的两类 `mlir-opt` 真实编译器 Bug（§5.4）

1. **循环边界检查错误（Listing 9–10）**：原循环范围为 `affine.for %arg2 = %0+10 to %0*2`。当 `%0 = 5` 时范围是 `15 -> 10`，原循环不执行；但经 `mlir-opt` 按因子 2 展开后，尾循环上界变为 `%0 + (%0 floordiv 2)*2` 到 `%0*2`，当 `%0 = 5` 时变为 `9 -> 10` 从而**错误地多执行了一次迭代**（所有 `%0 < 10` 均触发）。HEC 在验证迭代空间公式时直接捕获该错误（并定位到 `Jacobi_1d` 与 `Seidel_2d`）。
2. **循环融合内存 RAW 违规（Listing 11–12）**：第一个循环将 `arg0[i-1]` 依次拷贝到 `arg0[i]`（使全数组变为 `arg0[0]`），第二个循环再全部加 1（结果全为 `arg0[0]+1`）；错误融合为单循环后，每轮先拷贝再加 1 导致后一轮读到已加 1 的值，结果变成递增序列 `arg0[0]+1, arg0[0]+2, ...`。HEC 的动态融合规则 RAW 检查成功将其判定为不等价。

## 4. 与相关工作的对比定位

| 工具 | 抽象层级 | 核心验证引擎 | 控制流覆盖 | 数据通路覆盖 | 相对 HEC 的定位 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **HEC (USENIX ATC 2025)** | MLIR (`affine`+`arith`) | `egg` e-graph + 局部 Z3 条件校验 | Unroll / Tile / Fuse / Coalesce | 62 条静态代数/门级规则 | 首次用“动态+静态 e-graph”在 MLIR 联合验证控制流与数据通路 |
| **MLIR-TV (CAV 2022)** | MLIR (`linalg`/`tensor`) | 全程 SMT 翻译验证 | 不支持 `affine` 循环 | 张量/算术运算 | 面向 MLIR 高层张量方言，无法验证 HLS 常用 `affine` 变换 |
| **PolyCheck (PLDI 2016)** | C / 多面体模型 | 动态迭代空间等价检测 | 仿射循环变换 | 不支持数据通路重写 | 动态校验而非全输入形式化等价 |
| **Alive2 (PLDI 2021)** | LLVM IR | 符号执行 + Z3 SMT | 有界循环展开 | 位向量/内存/UB 精化 | 面向低层 LLVM IR 标量/SIMD，对大展开循环易 SMT 超时 |
| **TensorRight (POPL 2025)** | 高层张量图 DSL | 聚合图语义 + Z3 SMT | 张量广播/切片/归约 | 代数算子重写 | 面向任意形状的张量图重写规则，不涉及仿射循环 IR |

## 5. 值得吸收的方法设计、证据边界与研究启发

### 5.1 值得吸收的方法设计

1. **“局部 Z3 证明变换合法性 + e-graph 负责组合等价归约”的混合分工**：把 SMT 限制在毫秒级的局部模式前置条件校验上，把多步变换交错组合交给 e-graph 的同余闭包，是化解传统全程序 SMT 爆炸的一条非常优雅的中间路线。
2. **运行时动态规则生成（Dynamic Rule Generation）**：突破了经典 e-graph 难以表达变参循环展开/分块的表达力瓶颈，对任何基于 e-graph 的循环优化或验证系统都具启发意义。

### 5.2 证据边界与局限清单

1. **缺乏横向基线对比与“控制流+数据通路联合变换”的定量压测**：实验未将 HEC 与 PolyCheck/Alive2 等对比，且两大类变换在评估中完全拆分。
2. **模板封闭导致不完备**：仅覆盖 4 类固定仿射循环模式，对于 LLM 生成的非常规代码重构（算法替换、非仿射索引、条件分支、跨函数调用）极易假阴性拒收。
3. **语义建模深度有限**：未严密处理 IEEE-754 浮点非结合律、整数溢出/未定义行为（UB）与复杂指针别名，且未报告 1024 GB 内存环境下的真实内存峰值。
4. **嵌套展开呈指数级耗时**，且 Conclusion 完全未披露任何局限性。

### 5.3 对后续研究的启发

对于“AI 生成性能优化代码的形式化验证”，HEC 展示了一个极具潜力的方向：**用 LLM 替代手工编写动态重写模式与中间等价引理，再由 Z3 + e-graph 校验每一步的局部合法性**。如果能把 HEC 的 `egg` 框架与更严密的语义模型（如显式区分精确整数与 `-ffast-math` 浮点、支持 `scf`/`vector` 方言）结合，便有望验证 LLM 生成的复杂循环变换与算子融合。

## 6. 原文章节定位

| 阅读内容 | 原论文位置 |
| :--- | :--- |
| 摘要、引言与五大贡献 | §1，pp. 1–2 |
| 循环外提/德摩根律/分块混合示例与静态规则局限 | §2，pp. 2–3，图 1 |
| 源码等价性、MLIR 与 e-graph 形式化定义 | §3，pp. 3–4，图 2 |
| HEC 总体框架与 MLIR 图表示转换 | §4.1，pp. 4–6，图 3–4，Listing 5 |
| 62 条静态规则与 Z3 校验的动态循环规则 | §4.2，pp. 6–8，表 1–2，图 5 |
| E-graph 构建算法、多轮 `Combine` 归约与健全/完备讨论 | §4.3，pp. 8–9，Algorithm 1，图 6–7 |
| PolyBenchC 控制流与嵌套展开扩展性评估 | §5.1–§5.2，pp. 9–12，表 3–4，图 8–9 |
| 10 万行数据通路扩展性与两类 `mlir-opt` Bug 剖析 | §5.3–§5.4，pp. 12–13，图 10，Listing 9–12 |
| 结论与参考文献 | §6，pp. 13–16 |
