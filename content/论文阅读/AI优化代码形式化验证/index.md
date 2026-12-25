---
title: "方向二：AI 生成性能优化代码的形式化验证（14 篇深度阅读笔记）"
date: 2026-12-25
tags:
  - 论文阅读
  - AI for Compiler
  - 形式化验证
  - 索引
description: "覆盖 LLVM 翻译验证（Alive2/Dynamo/Trivet/Revive）、张量/MLIR/SIMD/GPU 等价性验证（TensorRight/HEC/Minotaur/Volta/ProofWright）与 LLM+验证闭环（LLM-Vectorizer/EquiBench/ProbeGen/Verified Learning/T-LLM Compiler）的 14 篇深度批判性阅读笔记索引。"
---

本目录收录 **AI for Compiler 方向二（AI 生成性能优化代码的形式化验证 / 等价性检查 / 编译器翻译验证）** 的 **14 篇**核心论文深度阅读笔记（覆盖 PLDI、OOPSLA、POPL、USENIX ATC、CGO、EMNLP 及 2025–2026 最新 arXiv 前沿工作）。每篇笔记均在正文最前面设 **`## 0. 核心批判性评估（四大必答问题）`**，严格区分形式化健全性边界（有界 vs 无界、TCB 信任基、前置条件强弱）与工程自动化贡献。

## 论文导航总表

| # | CCF 等级 | 会议/年份 | 论文与深度笔记链接 | 验证层级与底层引擎 | 核心能力与定位 |
| :-: | :-: | :--- | :--- | :--- | :--- |
| 1 | **CCF-A** | OOPSLA 2026 | [[CCF-A-2026-Volta-机器学习GPU算子的形式化等价性检查\|Volta：面向机器学习 GPU 算子的自动化形式化等价性检查]] | GPU PTX 级 · 符号等价检查 | 首个面向手工/编译器/LLM 优化 GPU 算子的 PTX 自动化等价验证器 |
| 2 | **CCF-A** | POPL 2025 | [[CCF-A-2025-TensorRight-张量计算图重写的自动化形式化验证\|TensorRight：张量计算图重写的自动化形式化验证]] | 张量计算图级 · SMT + 符号维度 | 自动化证明 XLA 等张量图重写规则在任意张量形状下成立 |
| 3 | **CCF-A** | USENIX ATC 2025 | [[CCF-A-2025-HEC-基于等价饱和的代码变换等价性验证\|HEC：基于等价饱和（e-graph）的代码变换形式化等价性验证]] | MLIR 级 · 等价饱和（e-graph） | 利用多面体/高层重写与等价饱和验证循环分块、融合等高层变换 |
| 4 | **CCF-A** | OOPSLA 2024 | [[CCF-A-2024-Minotaur-面向SIMD的合成超优化与验证\|Minotaur：结合 Alive2 验证的 SIMD 合成超优化器]] | LLVM IR SIMD · 合成 + Alive2 | 基于 Alive2 护航的 SIMD 窥孔合成超优化器与 LLVM 集成 |
| 5 | **CCF-A** | OOPSLA 2024 | [[CCF-A-2024-翻译验证中局部内存动态分配与释放建模\|Dynamo：面向编译器翻译验证的局部内存动态分配与释放建模]] | C IR $\rightarrow$ x86 汇编 · 确定化乘积图 + 区间 SMT | 攻克黑盒 IR-to-Assembly 翻译验证中的 VLA、`alloca`、变参与栈参建模 |
| 6 | **CCF-A** | PLDI 2021 | [[CCF-A-2021-Alive2-LLVM有界翻译验证核心基础设施\|Alive2：LLVM 编译优化有界翻译验证的核心理论与实现]] | LLVM IR 级 · Z3 SMT 有界精化 | 完整支持 UB/`undef`/`poison` 的现代 LLVM 翻译验证事实标准底座 |
| 7 | **CCF-B** | CGO 2025 | [[CCF-B-2025-LLM-Vectorizer-基于LLM与Alive2验证的循环向量化\|LLM-Vectorizer：基于大语言模型与 Alive2 形式化验证的循环向量化器]] | C/AVX2 $\rightarrow$ LLVM IR · FSM Agent + 定制 Alive2 | 率先用 C 级预展开与空间拆分扩展 Alive2 验证 GPT-4 生成 AVX2 代码 |
| 8 | **CCF-B** | EMNLP 2025 | [[CCF-B-2025-EquiBench-基于等价性检查的大模型程序语义推理基准\|EquiBench：通过程序等价性检查评测大语言模型的程序语义推理能力]] | C/CUDA/x86/Python · 2,400 对基准 | 评测 19 个前沿大模型，实证“纯 LLM 静态判等价依赖语法捷径、极不可靠” |
| 9 | **arXiv** | arXiv 2026 | [[arXiv-2026-Trivet-结合LLM与Lean的自动化LLVM翻译验证\|Trivet：结合大语言模型与 Lean 的自动化 LLVM 翻译验证]] | LLVM IR（纯整数）· LLM + 脚手架 + Lean 4 内核 | 突破 Alive2 符号位宽、无界循环消除与位爆破超时，147/148 内核认证 |
| 10 | **arXiv** | arXiv 2026 | [[arXiv-2026-Revive-面向真实系统的交互式翻译验证\|Revive：面向真实世界系统的交互式编译器翻译验证]] | LLVM IR `-O3` · ITV 策略搜索 + 重放内核 | 较 Alive2 多验 503.2%，首次在 Linux（57K 函数）与 QEMU（55K）系统级验证 |
| 11 | **arXiv** | arXiv 2026 | [[arXiv-2026-T-LLM-Compiler-可信LLM代码优化与验证框架\|T-LLM Compiler：可信的 LLM 代码优化与形式化验证协同框架]] | C 循环级 · Syntax + CBMC (`cvc5`) + LLM Verifier | 华为毕昇团队：LLM 源码变换解锁 `-O3` 编译器，实证 Alive2/CBMC 局限 |
| 12 | **arXiv** | arXiv 2026 | [[arXiv-2026-VerifiedLearning-面向编译优化的形式化控制LLM架构\|Verified Learning：引入形式化控制闭环的 LLM 引导编译优化架构]] | LLVM IR（惰性化）· LoRA LLM + Alive2 运行时控制 | 实证生成与验证解耦架构，揭示纯 SFT+外挂验证的保守欠变换现象 |
| 13 | **arXiv** | arXiv 2025 | [[arXiv-2025-ProofWright-面向CUDA算子的智能体形式化验证\|ProofWright：面向 LLM 生成 CUDA 算子的智能体形式化验证框架]] | PyTorch $\rightarrow$ CUDA · VerCors Agent + Rocq/MLRocq | 经验驱动注解指南将 CUDA 内存/线程安全验证提至 74%，语义等价 14% |
| 14 | **arXiv** | arXiv 2025 | [[arXiv-2025-ProbeGen-利用大模型证伪程序等价性\|ProbeGen：利用大语言模型与执行反馈证伪程序等价性]] | Python 函数级 · 白盒执行反馈树搜索 | 免除预期断言生成，证伪 18.7% 通过单测的隐蔽不等价样本 |

## 跨论文技术图谱与核心研究结论

1. **纯 LLM 绝对不能直接当验证裁判**：EquiBench（EMNLP 2025）证明即便是 o4-mini/o3-mini/R1 在 CUDA 与 DCE 等价判断上仍严重依赖表面语法相似性；T-LLM Compiler（Table 4）中允许 LLM 推翻 CBMC 拒绝直接酿成 5 起错误放行。**唯一可信范式是将 LLM 严格限制为“非可信提案器（提优化、提反例、提不变量、提策略）”，把裁决权彻底锁死在形式化内核或确定性执行器中。**
2. **Alive2 的统治地位与“后 Alive2 时代”的四大突围方向**：Alive2（PLDI 2021）支撑了 Minotaur、LLM-Vectorizer、Verified Learning 等一众闭环系统，但其**有界展开、固定位宽、嵌套循环超时与 Z3 TCB 缺陷**已成核心瓶颈。2025–2026 年的突围正沿着四条互补路径展开：
   - **架构分治与可重放内核**：`Revive`（ITV 切割+归纳，系统级 Linux/QEMU）与 `Trivet`（Lean 4 脚手架+LLM 填洞，符号位宽与极小 TCB）；
   - **高层/领域等价表示**：`TensorRight`（张量图符号维度）、`HEC`（MLIR e-graph 等价饱和）；
   - **后端与异构 GPU 延伸**：`Dynamo`（IR-to-x86 汇编动态局部内存）、`Volta`（PTX 数值等价）与 `ProofWright`（CUDA 并发分离逻辑安全）；
   - **高速白盒证伪前置防线**：`ProbeGen`（执行反馈差分探针）与 `Trivet` 反例分支。
3. **面向真实 AI 编译优化落地的终极拼图（开放研究机会）**：
   - **分层验证漏斗**：`单元测试/ProbeGen 快证伪` $\rightarrow$ `Alive2/HEC/Volta 快速自动验证` $\rightarrow$ `ITV/Trivet (LLM 辅助策略搜索 + 小内核认证)` 攻克深层循环与非线性难题；
   - **验证信号进入训练期（RLVR）**：避免 Verified Learning 的保守退化，将形式化通过率与真实硬件加速比共同作为强化学习奖励；
   - **防“验证作弊”硬门禁**：对自动推断前置条件的智能体（如 ProofWright）强制检查宿主契约弱化充分性，对 ITP 智能体（如 Trivet）强制标准公理与定理防篡改审计。
