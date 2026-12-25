---
title: "Compiler-R1：面向智能体编译器自动调优的强化学习框架"
date: 2026-12-25
tags:
  - 论文阅读
  - AI for Compiler
  - 代码性能优化
  - NeurIPS
  - 强化学习
  - 编译器调优
  - LLVM
description: "Compiler-R1 将两阶段 SFT+RL（GRPO/PPO/RPP）与工具调用工作流引入 LLVM Pass 序列自动调优，在 7 个测试集上以每程序 26 秒的平均耗时取得相对 opt -Oz 8.46% 的 IR 指令数缩减，但其收益高度依赖未消融的外部搜索兜底工具与 -Oz 保底协议，且仅在 LLVM 10.0.0 静态 IR 指令数上完成验证。"
---

> **论文信息**  
> Haolin Pan*, Hongyu Lin*, Haoran Luo†, Yang Liu, Kaichun Yao, Libo Zhang, Mingjie Xing†, Yanjun Wu. **Compiler-R1: Towards Agentic Compiler Auto-tuning with Reinforcement Learning**. NeurIPS 2025（CCF-A）.  
> 作者单位：中国科学院大学（University of Chinese Academy of Sciences）、中国科学院软件研究所（Institute of Software Chinese Academy of Sciences）、北京邮电大学（Beijing University of Posts and Telecommunications）、国科大杭州高等研究院（Hangzhou Institute for Advanced Study at UCAS）.  
> [原文主页/arXiv](https://arxiv.org/abs/2506.15701) · 本地 PDF：`E:\6.个人杂事\oppo\AI_for_Compiler_Papers\1_AI_Code_Performance_Optimization\CCF-A-2025-Compiler-R1_Towards_Agentic_Compiler_Auto-tuning_with_Reinforcement_Learning.pdf`

## 0. 核心批判性评估（四大必答问题）

### 0.1 这篇论文的核心贡献是什么？

将论文的“方法创新”与“工程整合”剥离开来，本文的核心贡献可以凝练为以下四点：

1. **首次将 R1 范式的规则奖励强化学习（SFT 冷启动 + 结果/格式复合奖励 + GRPO/PPO/RPP）系统引入 LLM 编译器 Pass 自动调优任务（方法迁移与框架整合）**：区别于此前仅靠监督微调（SFT）一次性预测 Pass 序列的非交互式 LLM 调优方法，Compiler-R1 构建了基于 `<think>` / `<tool_call>` / `<tool_response>` / `<answer>` 结构化轨迹的两阶段训练流水线，并以相对原始未优化程序的 `OverOrig` 作为稠密结果奖励，缓解了 `OverOz` 信号稀疏的问题。
2. **构建了面向交互式编译器调优的推理轨迹数据集（工程与数据贡献）**：基于 CompilerGym 的六个未筛选语料，借助协同 Pass 对（Synergy Pass Pairs）与全局协同图（Global Synergy Graph）的随机游走（每程序采样 100 条候选序列）生成最优标签，进而合成了包含 19,603 条样本的“思维链 + 工具调用”交互数据集（其中 800 条用于 SFT 冷启动，约 19,000 条用于 RL 交互回合训练）。
3. **实证验证了 56 维 AutoPhase 静态统计特征作为 LLM 紧凑输入的有效性（实证贡献）**：在 Experiment 3（100 个 1,800–3,000 token 的留出 IR 函数）中，作者对比了将 56 维 AutoPhase 特征与原始 LLVM IR 作为 Qwen-1.5B SFT 输入的预测效果，表明在 $N=40$ 采样下 AutoPhase（`0.4837` `OverOrig`）与原始 IR（`0.4795`）持平甚至略优，同时大幅压缩上下文长度并屏蔽变量名等无关语法噪声。
4. **在多尺度开源骨干模型上展示了优于非交互 SFT 与经典自动调优器的时间—效果折中（实证贡献）**：基于 Qwen2.5-Instruct（1.5B/3B/7B）在 7 个测试套件（共 335 个程序）上的评测显示，`GRPO-7B` 达到平均 `8.46%` 的 `OverOz` 缩减率与 `96.71%` 的协议成功率，单程序平均耗时 `26s`，显著快于 OpenTuner（`200s`、`6.09%`）、GA（`561s`、`5.17%`）与 CompTuner（`9803s`、`3.52%`），且高于采样 40 次的 `SFT-Qwen-7B`（`55s`、`4.66%`）。

> **阅读分析**：严格来说，本文的底层算法组件均属已有技术的领域组合——协同 Pass 图源自同团队的前作 CFSAT（CGO 2025），特征压缩沿用 AutoPhase（MLSys 2020），两阶段 SFT+GRPO 与标签化工具调用轨迹则直接承袭 DeepSeek-R1 / Search-R1 范式。其真正的新意在于把这些组件拼装成了一个可在 LLVM 编译环境中闭环训练与推理的端到端 RL-LLM 原型，并提供了相对系统的对比与输入表征消融。

### 0.2 现有的 Research Gap 是什么？这篇论文有没有真正解决这个 Gap？

原文在引言中明确界定了当前 LLM 应用于编译器自动调优的两大核心缺口：**（Gap 1）领域专属交互式推理数据集缺失**——缺少包含思维链（CoT）、外部工具调用与编译环境反馈的高质量训练数据；**（Gap 2）既有 SFT 方法缺乏与编译环境的有效交互**——只能开环“盲猜” Pass 序列，无法根据环境反馈自主探索与自适应调整，导致对未见程序的泛化能力弱且推理阶段被迫依赖大量随机采样。此外，传统迭代搜索（OpenTuner/GA/BOCA/CompTuner）开销过高，传统深度 RL（AutoPhase）泛化不足，也是背景中的老问题。

结合全文方法细节与实验证据，对上述缺口的解决程度应分三层客观评判：

- **已解决的部分**：
  1. **非交互式 SFT 推理效率与协议遵循问题**：通过 800 条冷启动轨迹 + 19k RL 交互回合，Compiler-R1 成功教会了中小尺寸开源 LLM（1.5B–7B）按照结构化标签调用编译评测工具并解析返回值，将单次交互的协议执行成功率从 SFT-only 的 `2.72%–41.08%` 提升至最高 `96.71%`（`GRPO-7B`），并摆脱了非交互 SFT 必须依赖 $N=40$ 次随机采样才能转正（$N=1$ 时 `SFT-Qwen-7B` 为 `-14.78%`）的窘境。
  2. **长上下文 LLVM IR 输入的工程压缩**：通过实验初步证实，在中等规模函数上可用 56 维 AutoPhase 特征替代数千 token 的原始 IR，显著降低了 LLM 训练与推理的上下文成本。
- **部分缓解的部分**：
  1. **高质量交互推理数据的稀缺性**：论文确实公开了 19,603 条结构化样本，但从附录 D 的示例可以看出，这些样本的 `<think>` 块本质上是**基于固定模板合成的规则化推理脚手架**（“根据 AutoPhase 特征我先试某序列 → 若 `>0` 则采用 → 若 `<=0` 则调用 `find_best_pass_sequence` → 否则回退 `-Oz`”），并未包含对具体 Pass 语义、控制流/数据流瓶颈或 Pass 间协同机理的深层因果推理。
  2. **搜索开销与优化质量的权衡**：相比动辄数百至数千秒的启发式/贝叶斯调优器，20–26 秒的单程序耗时确实大幅提速，但这一耗时依然比 AutoPhase（1.8–2.2 秒）高出一个数量级，且在 `npb` 套件上仍落后于所有传统搜索基线（`GRPO-7B` 为 `22.44%`，而 OpenTuner 为 `26.19%`、GA 为 `25.63%`）。
- **仍未彻底解决的遗留缺口**：
  1. **真正意义上的“智能体自适应探索与反思”尚未实现**：Compiler-R1 的交互流程本质上是一个**最多两步的硬编码决策树**（猜测 1 次 → `instrcount` 校验 → 失败就一键外包给黑盒搜索工具 `find_best_pass_sequence` → 仍失败则退回 `-Oz`）。LLM 并未根据编译后的新 IR 状态进行多轮逐步 Pass 决策或反思纠错——原文第 10 页结论中也间接承认，“多轮逐 Pass 交互对话”仍属于未来研究方向。
  2. **核心收益归因不清（LLM 决策 vs. 兜底搜索工具）**：当模型初始预测失败时，框架直接把搜索任务转交给 `find_best_pass_sequence`（FBPS）。实验未拆分初始预测成功率与 FBPS 兜底贡献，无法确认最终 `8.46%` 的提升究竟有多少来自 RL 训练出的 LLM 推理能力，又有多少来自外包搜索算法和 `-Oz` 保底规则。
  3. **面向真实性能与现代大程序的泛化缺口**：全文仅在已较陈旧的 LLVM 10.0.0 上以静态 IR 指令数为唯一指标，并截断了超过 10,000 条 IR 指令的程序，距离真实生产级编译器的运行时加速（wall-clock speedup）和大型翻译单元（TU）调优仍有显著距离。

### 0.3 Literature Review 是否全面覆盖当前领域最新研究现况？有没有与其他工作存在重复或重合？

原文 Section 2（Related Work）篇幅极短（不足一页，共 29 篇参考文献），按两条主线组织：2.1 节梳理规则奖励 RL 增强 LLM 推理（DeepSeek-R1、OpenAI o1、Search-R1、Logic-RL、DeepSeekMath、Code-R1、UI-R1），2.2 节梳理编译器自动调优的演进（迭代启发式搜索 OpenTuner/GA/TPE/RIO、监督学习 coreset-NVP、深度 RL AutoPhase、贝叶斯/多阶段学习 BOCA/CompTuner、协同空间搜索 CFSAT，以及早期 LLM 编译器优化 Meta LLM Compiler [8, 9] 与 Italiano & Cummins [17]）。

对照 2024–2026 年 AI 代码性能优化全景，对其覆盖面与重合度的评估如下：

1. **已覆盖的脉络**：对“传统编译器 Phase Ordering（启发式 → 经典 ML/BO → 深度 RL → CompilerGym 生态）”和“2025 年初爆发的 R1-style 规则奖励 RL 迁移潮”两条线进行了基本点名，时间覆盖至 2025 年初（如 2025 年 1 月的 DeepSeek-R1 与 2025 年 CGO 的 CFSAT）。
2. **遗漏的重要研究进展（严格区分时间窗口）**：
   - **提交前已公开但被忽略的相关工作（2024–2025.05，属于真实综述盲区）**：其一，完全未讨论**编译前源码级 AI 代码性能优化**的蓬勃脉络，包括 PIE（ICLR 2024）、Supersonic（IEEE TSE 2024）、EffiBench（NeurIPS 2024）、EffiLearner（NeurIPS 2024）与 SBLLM（ICSE 2025），未能将“调优编译器 Pass”与“重写源代码”两类性能工程范式做边界对话；其二，遗漏了同样将编译器/验证工具闭环嵌入 LLM 优化的紧邻工作，如 LLM-Vectorizer（CGO 2025）；其三，在传统 ML 编译器表征与 Phase Ordering 文献中，略过了 ProGraML、IR2Vec、POSET-RL 等代表性图/程序表示与深度 RL 调优方法，导致 Related Work 显得过于简略。
   - **晚于本文预印本提交窗口的后续进展（2025.05 之后，不构成作者疏漏，但用于明确当下定位）**：包括项目级源码性能优化工作 POLO（IJCAI 2025）、PEACE（ASE 2025）、工业级仓库优化 ECO（OSDI 2026）、SWE-Perf（ICML 2026）、MOA（arXiv 2026）、代码优化综述 Survey（arXiv 2025），以及融合形式化验证的 LLM-VeriOpt（CGO 2026）、Volta（OOPSLA 2026）、T-LLM Compiler（arXiv 2026）与 ProofWright（arXiv 2025）。
3. **与其他工作的重合度与差异化边界**：
   - **与 R1 家族工作（DeepSeek-R1、Search-R1、Code-R1、UI-R1）的重合**：在 RL 训练方法上高度重合，均采用“少量 CoT 工具轨迹 SFT 冷启动 + 格式奖励与结果奖励线性加权 + GRPO/PPO/RPP 在线策略优化”。差异仅在于所对接的外部环境（LLVM `opt` / CompilerGym）与结果奖励定义（`OverOrig`）。
   - **与同团队前作 CFSAT（CGO 2025）[24] 的重合**：3.1 节的协同 Pass 对挖掘与全局协同图构建明确脱胎于 CFSAT 工作流；差异在于 CFSAT 属于传统图引导搜索，而本文将其离线产物转化为 LLM 的 SFT/RL 训练数据（以及可能嵌入在 FBPS 工具中的搜索先验）。
   - **与 Meta LLM Compiler（2023/2024）[8, 9] 的重合与边界**：两者解决完全相同的任务（LLVM IR 指令数缩减的 Pass 序列预测）并使用同一 CompilerGym 基准生态。差异在于 Meta LLM Compiler 侧重在海量 LLVM IR 语料上预训练领域基础模型并直接读入原始 IR 做单次/多采样预测；Compiler-R1 则用 56 维 AutoPhase 特征替代原始 IR、基于通用开源小模型（Qwen2.5-1.5B/3B/7B）开展两阶段交互式 RL 训练。但非常遗憾的是，**本文并未在实验中直接对比 Meta LLM Compiler 或 CFSAT**。

### 0.4 实验方法、假设、流程是否合理？结果能否支持论点？局限性是否在 Discussion / Conclusion 中得到解释？

#### ① 核心假设合理性

- **假设 A：IR 指令数缩减（`OverOz` / `OverOrig`）可代表编译器自动调优的程序性能目标**。该假设在“代码体积优化（Code Size）”研究惯例中常见（CompilerGym 默认基准），但若推广至“程序运行性能优化”则**明显偏弱**：许多真正提升运行时性能的 Pass（如循环展开 `loop-unroll`、函数内联 `inline`、向量化 `loop-vectorize`）反而会增加 IR 指令数。因此本文实验证据实质上仅覆盖**静态 IR 指令精简**，不能直接外推至运行时加速。
- **假设 B：56 维 AutoPhase 静态直方图特征足以支撑最优 Pass 序列推理**。Experiment 3 证明在 1,800–3,000 token 的单函数场景下，AutoPhase 与原始 IR 在 SFT 预测上几乎等价；但该特征丢失了控制流拓扑细节、循环嵌套层级、访存别名模式与函数间调用上下文，将其外推至更复杂的多函数大程序或需要深层语义推理的 Pass 组合时，表征瓶颈尚未得到检验。
- **假设 C：过滤掉 >10,000 条 IR 指令的程序不影响结论代表性**。为了算力可行性剔除大型程序在工程上可理解，但这也使方法避开了真实编译器优化中最棘手的超长模块与编译耗时爆炸场景。

#### ② 实验设计与验证流程合理性

整体上，实验构建了 3 个主实验（主性能对比、交互成功率与消融、输入表征对比），覆盖 7 个测试集、3 种模型尺寸、3 种 RL 算法与 8 个传统/ML 基线，框架清晰，但细查流程后存在**六项显著的方法学缺陷**：

1. **核心工具 `find_best_pass_sequence`（FBPS）完全黑盒且缺乏消融与独立基线**：全文未披露 FBPS 的内部搜索算法、迭代次数上限、超时设置以及在测试集上的触发比例。更关键的是，原文 4.3 节亲口提到 `GRPO-3B` 会跳过 `instrcount` 检查、直接调用 `find_best_pass_sequence` 从而在成功率仅 `45.56%` 时仍获得 `5.12%` 的较高 `OverOz`。这一现象强烈暗示 **FBPS 本身就是极强的优化器**。如果缺少“Standalone FBPS（不带 LLM）”基线以及“Compiler-R1 w/o FBPS（仅凭 LLM 初始预测与 `instrcount`）”消融，就无法剥离 LLM 推理与外包搜索各自的真实贡献。
2. **`-Oz` 兜底机制导致的基线评估不对称**：Compiler-R1 在协议层面（两步失败后默认输出 `['-Oz']`）与评测层面（交互异常回退 `opt -Oz`）享有双重非负保底；反观 Table 1 中的传统自动调优器（GA、TPE、RIO、CompTuner、BOCA、AutoPhase），在 `blas`、`cbench`、`mibench` 等数据集上普遍存在负值（例如 BOCA 在 `blas` 为 `-2.36%`，CompTuner 为 `-3.06%`，AutoPhase PPO-noLSTM 均值为 `-50.35%`）。若对传统基线施加等价的“不如 `-Oz` 则保留 `-Oz`”截断，其平均分将明显抬升，双方差距会收窄。
3. **关键同源与同期强基线缺失**：论文正文引用了 Meta LLM Compiler [8, 9]、coreset-NVP [21] 与同团队前作 CFSAT [24]，但在 Table 1 中**全部缺席**；同时也未包含前沿闭源/开源强推理模型（如 DeepSeek-R1、GPT-4o、o1）配相同工具的零样本/少样本 Agent 基线，难以证明“微调小模型 RL”相较于“通用大模型 + 相同两工具”的性价比优势。
4. **数据集划分细节存在前后矛盾与泄漏隐患**：3.1 节声称训练集由 6 个未筛选数据集组成，4 个筛选基准（`cbench-v1`、`chstone-v0`、`mibench-v1`、`npb-v0`）用于分布外（OOD）评测；但 4.1 节与 Table 1 却扩展到了 7 个测试集，新增了 `blas`、`opencv`、`tensorflow`。原文**既未列出 6 个训练集的具体名称**，也未交代这 3 个新增测试集是独立 OOD 集还是与训练集同源切分，因此难以核实是否存在训练—测试分布重叠。
5. **超参数披露严重不足且解码敏感性极高**：Table 2 暴露出模型对 `Repetition Penalty` 极其脆弱——从 `1.05` 微调至 `1.10`，`GRPO-7B` 的成功率从 `51.92%` 暴涨至 `96.71%`，而 `SFT-7B` 反而从 `36.85%` 暴跌至 `9.50%`，`RL-only 1.5B` 从 `22.55%` 跌至 `8.92%`。然而 Table 1 并未说明各模型取用的是哪个超参配置；同时全文未报告 $w_f, w_a, \alpha$、batch size、learning rate、KL 惩罚系数、GRPO 组采样数 $G$、最大生成长度、训练总时间以及多次随机种子的均值/方差与显著性检验。
6. **评测环境版本较旧、未报告宏/微平均差异与编译语义正确性**：全部实验绑定在较早版本的 LLVM 10.0.0（Legacy Pass Manager），未覆盖现代 LLVM 的 New Pass Manager 与 `-O2/-O3` 运行时优化目标；Table 1 的 `Average` 列经核算为 7 个套件的等权宏平均，其中单个 `npb` 套件（`22.44%`）极大拉高了均值（若剔除 `npb`，`GRPO-7B` 在其余 6 个套件上的均值为 `6.13%`）；此外，原文未报告编译崩溃/超时率，也没有进行编译后二进制的功能正确性测试（仅依赖 LLVM Pass 理论保义假设）。

#### ③ 结果对论点的支撑程度

| 原文核心论点 | 证据强度 | 批判性判定 |
| --- | --- | --- |
| 两阶段 SFT+RL 能显著提升中小 LLM 在固定工具协议下的执行可靠性（优于纯 SFT 和纯 RL） | **强证据** | Table 2 中 SFT-only 最高 `41.08%`、RL-only 最高 `22.55%`，而 SFT+RL 的 `GRPO-1.5B/7B` 达 `83.36%/96.71%`，消融结论扎实（尽管对 Repetition Penalty 高度敏感）。 |
| 在 7 个 LLVM 10.0.0 套件上，Compiler-R1 整体组合系统在 `OverOz%` 与耗时折中上优于非交互 SFT（$N=40$）与经典迭代搜索基线 | **中等证据** | Table 1 端到端数字支持该比较，但受 `-Oz` 兜底不对称、未剥离 FBPS 贡献、以及缺少 Meta LLM Compiler / CFSAT 基线所削弱。 |
| RL 赋予了 LLM 自主理解 Pass 组合交互并自适应探索环境的能力 | **弱证据** | 轨迹被固化为最多两步模板，失败即交由 FBPS 外部搜索；缺乏无 FBPS 消融、多轮迭代反馈与错误案例分析，不足以证明 LLM 真正学到了深层 Pass 协同机理。 |
| 56 维 AutoPhase 特征可作为原始 LLVM IR 的紧凑替代输入 | **中等偏强证据（限定范围内）** | Table 3 在 100 个 1,800–3,000 token 函数的 SFT 预测任务上给出了一致支持，但未在 RL 交互阶段及超长程序上交叉验证。 |

#### ④ Limitation 披露核查

经逐页核查全文（第 1–16 页），**本文没有设置独立的 `Limitations`、`Threats to Validity` 或全局 `Discussion` 章节**（仅在 4.4 节内有一小段针对 Experiment 3 输入表征的局部 `Discussion`）。在 Section 5（Conclusion，第 9–10 页）中：

- **作者间接承认/暗示的局限**：仅在最后一段通过“未来研究方向”含蓄提到三点——需要提升自动调优过程的可解释性、需要进一步发展能**显式理解并利用 Pass 协同关系**的 LLM-RL 智能体、以及探索能够模拟传统 RL 自动调优的**逐轮（turn-by-turn）Pass 应用交互对话**。这间接承认了当前版本在可解释性、显式 Pass 协同推理以及真正多轮交互上的不足。
- **作者完全未提及或回避的实质局限**：① 外部搜索工具 FBPS 的黑盒机制与归因混淆；② 仅以静态 IR 指令数作为单一目标，未测真实执行速度与目标码体积；③ 排除了超过 10,000 条 IR 指令的大程序；④ 依赖陈旧的 LLVM 10.0.0；⑤ `-Oz` 兜底机制与传统基线之间存在评测不对称；⑥ 解码参数（Repetition Penalty）极端敏感与 `GRPO-3B`/`SFT-3B` 性能异常退化；⑦ 缺少多次运行方差/统计显著性检验以及 4×H100 的训练算力开销披露；⑧ 4.5 节还存在一处将 `8.46% OverOz` 误写为 `OverOrig` 的笔误。

---

## 1. 这篇论文究竟解决什么问题？

### 1.1 动机背景与问题定义

现代编译器（如 LLVM、GCC）内置上百种模块化的优化与分析 Pass，人工预设的固定优化流水线（如 `-O2`、`-O3`、`-Oz`）难以适配千差万别的程序结构与硬件特征。**编译器自动调优（Compiler Auto-tuning，亦称 Phase Ordering）**致力于针对特定程序 $P$，自动从候选 Pass 集合 $\mathcal{O}$ 中选择并排序一条 Pass 序列 $s$，在保持程序语义正确的前提下最大化目标优化指标。

在本文设定下，目标编译器为 **LLVM 10.0.0**，动作空间由 124 个 `opt` 变换 Pass 加上 `-Oz` 预设共 125 个动作组成，核心优化指标是相对默认 `-Oz` 流水线的 **LLVM IR 指令数缩减率（`OverOz`）**。该任务的本质难点在于巨大的组合搜索空间与错综复杂的 Pass 间依赖关系（某 Pass 可能为后续 Pass 创造优化机会，也可能相互抵消甚至导致代码膨胀）。

### 1.2 演进脉络与典型示例

原文将编译器自动调优归纳为三代范式，而直面 LLM 落地时遭遇的核心痛点可通过一个典型交互场景来直观理解：

- **第一代（启发式迭代搜索）**：如 OpenTuner、遗传算法（GA）、TPE、RIO，对每个新程序都要在庞大的 Pass 空间里从头反复编译试错，单程序动辄耗时数百至数千秒，难以实用。
- **第二代（传统 ML 与深度 RL）**：如 BOCA、CompTuner、coreset-NVP、AutoPhase，借助代理模型或策略网络加速搜索，但在未见程序（OOD）上的泛化能力依然受限（例如 AutoPhase PPO-LSTM 虽仅需 2.2 秒，平均 `OverOz` 仅 `1.24%`）。
- **第三代（非交互式 LLM SFT 预测）**：直接让微调后的 LLM 一次性输出 Pass 序列，缺少与编译器的反馈闭环。如论文 Figure 3 所示，非交互的 `SFT-Qwen-7B` 在单次尝试（$N=1$）时平均 `OverOz` 低至 **`-14.78%`**（大幅劣于 `-Oz`），必须通过随机采样重试多达 $N=40$ 次并择优，才能勉强达到 `4.66%`（耗时增至 55 秒）。

相比之下，Compiler-R1 给出的典型工作流（详见附录 D）为：接收程序 `example2.ll` 的 56 维 AutoPhase 特征和初始指令数 → 在 `<think>` 中提出初始候选序列 `["--jump-threading", "--dse", "--mem2reg", ...]` → 调用 `instrcount` 工具得到真实反馈 `improvement_over_oz = -0.0427` → 识别到未超越 `-Oz` → 调用 `find_best_pass_sequence` 工具搜得新序列 `["--lower-expect", "--reassociate", ...]`（正向提升 `1.9%`）→ 输出最终 `<answer>`。

### 1.3 核心挑战与本文模块映射表

| 核心挑战 | 具体表现 | Compiler-R1 对应模块 / 机制 | 章节位置 |
| --- | --- | --- | --- |
| 领域交互式推理数据缺失 | 缺少兼具 CoT 推理、工具调用与编译反馈的训练样本 | 基于协同 Pass 对与全局协同图的 19,603 条样本构建管线 + 模拟轨迹合成 | Section 3.1 & 3.2.1 |
| 原始 LLVM IR 过长超出上下文窗口 | 真实 IR 动辄数千至上万 token，且含无关变量名等语法噪声 | 使用 56 维 AutoPhase 静态统计特征 + 初始指令数压缩程序表征（过滤 >10k 指令程序） | Section 3.1 & 4.4 |
| 纯 RL 冷启动难以学会工具协议 | 未经协议初始化的 RL-only 模型成功率仅 `8.92%–22.55%` | Stage 1：用 800 条结构化“思考—调用—反馈—作答”样本做 SFT 冷启动 | Section 3.2.1 |
| 纯 SFT 缺乏环境交互与泛化能力 | 开环预测依赖海量采样，无法依据编译反馈调整策略 | Stage 2：引入 `instrcount` 与 `find_best_pass_sequence` 工具，基于复合奖励开展 GRPO/PPO/RPP 训练 | Section 3.2.2 |
| `OverOz` 奖励在 RL 中稀疏且易不稳定 | 多数探索序列弱于强基线 `-Oz`，梯度信号稀疏 | 结果奖励改用相对未优化原始程序的 `OverOrig`（结合格式奖励 `R_format`） | Section 3.2.2 |

---

## 2. 整体架构与核心方法

Compiler-R1 的整体流程由**基础数据构建（Section 3.1）**与**两阶段训练管线（Section 3.2：SFT 冷启动 + RL 策略优化）**构成，推理阶段由训练完成的 LLM 智能体按照统一协议与 LLVM 编译环境工具交互输出最终 Pass 序列。

### 2.1 基础数据集构建（Section 3.1）

数据构建流程借鉴自同团队的协同搜索工作流（CFSAT），共包含五个步骤：

1. **原始 LLVM IR 语料准备**：从 CompilerGym 聚合多个公开语料，采用受 coreset-NVP 启发的采样策略以保障代表性多样性，并过滤掉超过 **10,000 条 IR 指令**的程序以控制计算成本。训练集包含 6 个未筛选数据集，并预留公开基准用于分布外测试。
2. **协同 Pass 对挖掘（Synergy Pass Pair Identification）**：针对每个训练程序 $P$ 与候选优化 Pass 集合 $\mathcal{O}$，通过嵌套遍历（附录 B Algorithm 1）收集满足如下条件的有序协同 Pass 对 $(A, B) \in \mathcal{O} \times \mathcal{O}$：

$$
SP = \{(A, B) \mid (\text{Count}(\text{Apply}(P, B)) < \text{Count}(P)) \land (\text{Count}(\text{Apply}(P, A, B)) < \text{Count}(\text{Apply}(P, B)))\}
$$

其中 $\text{Apply}(P, B)$ 表示对程序 $P$ 应用 Pass $B$，$\text{Count}(\cdot)$ 表示 IR 指令数。直觉上，若 $B$ 单独使用已能削减指令数，而在 $B$ 之前先施加 $A$ 能使指令数进一步下降，则称 $(A, B)$ 构成正向协同对。

3. **全局协同图构建（Global Synergy Graph）**：汇总所有训练程序上的单程序协同对，构建有向图——节点代表单个 LLVM Pass，有向边 $(A, B)$ 表示该 Pass 对在至少一个程序上呈现协同效应，从而捕捉跨程序的共性 Pass 交互模式。
4. **图引导最优序列选择**：在全局协同图上执行优先偏向协同组合的随机游走，为每个程序 $P$ 生成 **100 条候选 Pass 序列** $S_{\text{cand}}(P)$，并依据其相对于 `opt -Oz` 的指令数缩减率 `OverOz` 选出最优序列 $\text{PassSeq}_{\text{opt}}(P)$ 作为 SFT 目标解：

$$
\text{OverOz}(s, P) = \frac{\text{Count}(\text{Apply}(P, Oz)) - \text{Count}(\text{Apply}(P, s))}{\text{Count}(\text{Apply}(P, Oz))}
$$

5. **紧凑特征提取**：对每个程序提取 **56 维 AutoPhase 统计特征**（见附录 A Table 4，涵盖基本块前驱/后继结构、PHI 节点分布、分支/调用/访存/算术位运算指令计数、常量出现频次、总指令数与非外部函数数等），与程序初始指令数拼接作为 LLM 输入的“问题（Question）”部分。最终构建总计 **19,603 条**训练样本。

> **阅读分析**：审视 Algorithm 1（第 14 页）与 3.1 节可发现两处隐含前提与复现细节缺失：（1）协同对的定义要求 `Count(Apply(P, B)) < Count(P)`，这会系统性漏掉“单个 Pass $B$ 本身不减少指令数、必须前置 $A$ 才能触发后续删减（例如 `mem2reg` 解锁 `gvn`/`dse` 但单独看未必满足特定条件，或规范化 Pass 先行）”的跨步协同关系；（2）随机游走的序列长度分布、边权是否按协同频次加权、以及 `S_cand(P)` 中若 100 条候选全都不优于 `-Oz` 时如何处理，原文均未报告。

### 2.2 Stage 1：冷启动监督微调（SFT，Section 3.2.1）

冷启动阶段使用 **800 条**合成交互轨迹对 Qwen2.5-Instruct（1.5B/3B/7B）进行 SFT，目的是让模型先掌握标准化的输出格式与工具调用协议，避免纯 RL 阶段在庞大词表空间内因无法产出合法工具调用而陷入零奖励陷阱。

框架向 LLM 暴露两个外部工具接口：
- **`instrcount`**：接收目标 IR 文件路径 `filepath` 与候选 `optimization_flags` 列表，在编译环境中执行该 Pass 序列并返回执行状态及相对 `-Oz` 的 `improvement_over_oz`。
- **`find_best_pass_sequence`（FBPS）**：当初始候选序列无效（`improvement_over_oz <= 0`）时由 LLM 调用，接收 `filepath`，内部运行一个引导搜索算法（guided search algorithm），返回搜索到的 `best_pass_sequence` 及其 `improvement_percentage`。

每条 SFT 样本严格遵循统一的系统提示词模板（第 5 页）与标签协议：
1. 输入包含 56 维 `{autophase_features}`、`{initial_inst_count}`、目标 `{filepath}` 以及明确的三分支决策指令。
2. 输出由 `<think>...</think>`、`<tool_call>...</tool_call>`、`<tool_response>...</tool_response>` 和 `<answer>...</answer>` 交替组成，覆盖三种合法轨迹（附录 D.1–D.3）：
   - **路径 1（直接命中）**：提出初始 Pass 序列 → 调用 `instrcount` 返回正增益 → 直接输出该序列。
   - **路径 2（搜索兜底命中）**：初始序列 `instrcount <= 0` → 调用 `find_best_pass_sequence` 返回正增益 → 输出搜索得到的序列。
   - **路径 3（安全回退）**：初始序列与搜索工具均未获得正增益 → 回退输出 `['-Oz']`。

> **阅读分析**：原文未交代 800 条 SFT 样本中上述三种路径的比例配比，也未说明训练时是否对 `<tool_response>` 部分的 token 进行了损失掩码（loss masking，即不计算环境返回文本的交叉熵损失——在工具调用微调与 RL 中这是决定策略质量的关键工程细节）。

### 2.3 Stage 2：基于强化学习的策略优化（RL，Section 3.2.2）

在 SFT 初始化策略之上，Stage 2 让 LLM 智能体在约 **19,000 个交互回合（19k episodes）**上与真实编译模拟环境交互，通过在线策略（on-policy）RL 算法迭代更新 **40 steps**，测试了三种主流算法：**GRPO**、**PPO** 与 **REINFORCE++（RPP）**。

#### 复合奖励函数设计

轨迹结束后的标量总奖励由格式奖励与结果奖励线性组合而成：

$$
R_{\text{final}} = w_f \cdot R_{\text{format}} + w_a \cdot R_{\text{answer}}
$$

- **格式奖励 $R_{\text{format}}$**：检验完整交互轨迹（思考块、工具调用、最终答案）是否严格符合预定义的合法路径（如直接猜对，或校验失败后调用 FBPS 兜底/退回 `-Oz`）：

$$
R_{\text{format}} = \begin{cases} 1.5, & \text{若交互轨迹格式与协议路径合法} \\ 0, & \text{若格式或协议路径不合法} \end{cases}
$$

- **答案结果奖励 $R_{\text{answer}}$**：由最终 `<answer>` 标签中给出的序列 $\text{PassSeq}_{\text{answer}}$ 在目标程序上的 `OverOrig` 缩放得到，即 $R_{\text{answer}} = \alpha \cdot \text{OverOrig}$，其中：

$$
\text{OverOrig} = \frac{\text{Count}(P_{\text{original}}) - \text{Count}(\text{Apply}(P, \text{PassSeq}_{\text{answer}}))}{\text{Count}(P_{\text{original}})}
$$

作者指出，在 RL 训练中选用 `OverOrig`（相对原始未优化 IR 的指令缩减率）而非 `OverOz`（相对 `-Oz` 的缩减率），原因是 `OverOrig` 能够提供**更稠密、更连续一致的奖励信号**，有利于稳定策略梯度优化。

> **阅读分析**：这一奖励设计存在两个值得深入推敲的隐含机制：（1）**训练目标与评测目标存在轻微错位**——评测看的是 `OverOz`（超过 `-Oz` 才算赢），而训练结果奖励用 `OverOrig`；只要策略学会稳妥地输出 `['-Oz']` 或调用 FBPS 兜底，就能拿到满额的 `R_format = 1.5` 加上相当高的基础 `OverOrig`（通常在 `0.40+`），这在一定程度上激励了模型“合规走流程 + 依赖兜底工具”而非冒险探索超越 `-Oz` 的长尾 Pass 组合；（2）**关键超参数缺失**——$w_f$、$w_a$、$\alpha$ 的具体取值、各 RL 算法的 KL 散度系数、clip 范围、batch size 与每步 rollout 数量原文均未报告，大幅提高了精确复现门槛。

---

## 3. 实验设计与结果分析

### 3.1 研究问题（RQ）梳理

原文虽未以 `RQ1/RQ2/RQ3` 编号，但第 4 节清晰围绕三个核心实验问题展开：
- **实验 1（优化性能与效率对比）**：Compiler-R1 相比非交互 SFT 模型与传统/ML 自动调优器，在 `OverOz%` 优化效果与平均调优耗时上表现如何？
- **实验 2（任务成功率、交互效率与消融分析）**：不同 RL 算法、模型规模、两阶段训练消融（SFT-only vs. RL-only vs. SFT+RL）以及解码 `Repetition Penalty` 如何影响协议执行成功率？非交互 SFT 在采样预算 $N \in [1, 50]$ 下与交互式 Compiler-R1 的效率差距有多大？
- **实验 3（输入表征对比）**：在 Pass 序列预测任务中，56 维 AutoPhase 静态统计特征相比原始 LLVM IR 文本会损失多少优化性能？

### 3.2 实验配置、数据集与基线

- **硬件环境**：Intel Xeon Gold 6430 服务器（128 cores，1TB RAM）+ NVIDIA H100 GPU（4×80GB HBM3）。
- **编译环境与动作空间**：LLVM 10.0.0（基于 CompilerGym），包含 124 个 `opt` 变换 Pass + `-Oz` 共 125 个动作（完整列表见附录 C Table 5）。
- **数据集**：训练集源自 6 个未筛选的 CompilerGym 数据集（过滤 >10k IR 指令，具体数据集名称原文未列出）；评测集包含 7 个测试套件——`blas`、`cbench`、`chstone`、`mibench`、`npb`、`opencv`、`tensorflow`，共 **335 个测试程序**。实验 3 单独在超过 10,000 个 LLVM IR 函数上训练 Qwen-1.5B，在 100 个留出函数（每个含 1,800–3,000 IR tokens）上评测。
- **骨干模型与训练规模**：Qwen2.5-Instruct（1.5B、3B、7B）；Compiler-R1 先用 800 条样本 SFT，再用 GRPO/PPO/RPP 在 19k 交互 episodes 上更新 40 steps。
- **对比基线**：
  - 非交互 SFT 基线：`SFT-Qwen-1.5B/3B/7B`（直接预测序列，实验 1 报告 $N=40$ 次推理采样中的最优合法序列，实验 2 扫描 $N=1\sim 50$）。
  - 消融基线：`SFT-only (Cold-start)`（仅 800 条交互协议 SFT）、`RL-only (No SFT)`（Qwen-1.5B 直接在全量 RL 数据上运行 GRPO）。
  - 传统与 ML 自动调优器：`OpenTuner`、`GA`、`TPE`、`RIO`、`CompTuner`、`BOCA`、`AutoPhase (PPO-LSTM)` 与 `AutoPhase (PPO-noLSTM)`。
- **容错协议**：Compiler-R1 遇到严重交互失败（如无法解析或无输出）默认回退至 `opt -Oz`；非交互 SFT 遇到非法预测同样回退 `opt -Oz`。

### 3.3 核心主实验结果（Experiment 1）

下表完整转写自原文 Table 1（第 7 页），展示各方法在 7 个测试套件上的平均 `OverOz%`（越高越好）及每程序平均耗时（秒）：

| 方法类别 | 方法名称 | blas (%) | cbench (%) | chstone (%) | mibench (%) | npb (%) | opencv (%) | tf (%) | Average (%) | 单程序平均耗时 (s) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **Compiler-R1（交互式）** | GRPO-1.5B (Ours) | 1.26 | 4.33 | 5.00 | 1.98 | 8.42 | 4.28 | 1.85 | 3.87 | 20 |
| **Compiler-R1（交互式）** | GRPO-3B (Ours) | 3.14 | 3.77 | 2.97 | 3.84 | 15.42 | 3.77 | 2.96 | 5.12 | 22 |
| **Compiler-R1（交互式）** | **GRPO-7B (Ours)** | **5.27** | 5.52 | **9.08** | **6.67** | 22.44 | **4.52** | **5.72** | **8.46** | 26 |
| **Compiler-R1（交互式）** | PPO-1.5B (Ours) | 2.21 | 4.44 | 1.90 | 2.75 | 6.48 | 3.45 | 1.53 | 3.25 | 20 |
| **Compiler-R1（交互式）** | RPP-1.5B (Ours) | 0.24 | 2.96 | 3.84 | 0.83 | 4.43 | 4.32 | 2.52 | 2.73 | 20 |
| **SFT-only（直接预测，N=40）** | SFT-Qwen-1.5B (N=40) | 0.90 | 1.18 | 0.42 | 1.43 | 11.24 | 3.17 | 3.69 | 3.15 | 29 |
| **SFT-only（直接预测，N=40）** | SFT-Qwen-3B (N=40) | 0.78 | 0.62 | 0.88 | 0.68 | 7.00 | 2.62 | 1.15 | 1.96 | 40 |
| **SFT-only（直接预测，N=40）** | SFT-Qwen-7B (N=40) | 2.29 | 0.40 | 6.31 | 4.63 | 12.89 | 3.78 | 2.31 | 4.66 | 55 |
| **传统/ML 自动调优器** | Opentuner | 1.60 | 1.99 | 6.46 | 3.33 | **26.19** | 1.76 | 1.29 | 6.09 | 200 |
| **传统/ML 自动调优器** | GA | -1.91 | 1.99 | 6.51 | 0.90 | 25.63 | 1.76 | 1.29 | 5.17 | 561 |
| **传统/ML 自动调优器** | TPE | -2.24 | 0.97 | 7.60 | 0.20 | 24.62 | 1.46 | 1.23 | 4.83 | 812 |
| **传统/ML 自动调优器** | RIO | -2.02 | 0.24 | 4.98 | 3.47 | 23.87 | 0.79 | 1.23 | 4.65 | 200 |
| **传统/ML 自动调优器** | CompTuner | -3.06 | -0.65 | 4.38 | -0.45 | 22.99 | 0.44 | 1.01 | 3.52 | 9803 |
| **传统/ML 自动调优器** | BOCA | -2.36 | -0.16 | 3.18 | -0.69 | 22.87 | 1.13 | 1.22 | 3.60 | 2760 |
| **传统/ML 自动调优器** | AutoPhase (PPO-LSTM) | -1.12 | **5.60** | 4.49 | 4.41 | -4.67 | -0.09 | 0.05 | 1.24 | 2.2 |
| **传统/ML 自动调优器** | AutoPhase (PPO-noLSTM) | -4.77 | -79.69 | -80.90 | -107.33 | -76.69 | -2.32 | -0.76 | -50.35 | 1.8 |

核心发现与数据深度解读：
1. **规模缩放效应显著，但仅在 RL 交互框架中呈现单调增长**：在 Compiler-R1（GRPO）下，模型从 1.5B → 3B → 7B 的平均 `OverOz` 单调攀升（`3.87%` → `5.12%` → `8.46%`），而耗时仅从 `20s` 缓增至 `26s`。相反，非交互 `SFT-Qwen` 在 3B 处出现明显回落（`3.15%` → `1.96%` → `4.66%`）。
2. **RL 算法对比（1.5B 维度）**：在同等 1.5B 规模和 `20s` 耗时下，`GRPO-1.5B`（`3.87%`）> `PPO-1.5B`（`3.25%`）> `RPP-1.5B`（`2.73%`），表明无需独立价值网络、依靠组内相对优势估计的 GRPO 在该任务上表现最优。注：原文未报告 3B 与 7B 上的 PPO/RPP 结果。
3. **数据集维度的结构性分化**：`GRPO-7B` 在 `blas`（`5.27%`）、`chstone`（`9.08%`）、`mibench`（`6.67%`）、`opencv`（`4.52%`）、`tf`（`5.72%`）五个套件上均位居第一；但在 `cbench` 上略逊于 `AutoPhase (PPO-LSTM)`（`5.52%` vs. `5.60%`），在 `npb` 上则**落后于全部六个传统搜索调优器**（`22.44%` vs. OpenTuner `26.19%`、GA `25.63%`、TPE `24.62%`、RIO `23.87%`、CompTuner `22.99%`、BOCA `22.87%`）。

> **阅读分析**：将 Table 1 中 `GRPO-7B` 的 7 个套件数字相加求平均：$(5.27 + 5.52 + 9.08 + 6.67 + 22.44 + 4.52 + 5.72) / 7 = 8.46$，证实表中 `Average` 列为**按套件等权的宏平均（Macro-average）**而非按 335 个测试程序等权的微平均。`npb` 单一套件贡献了极高权重，且传统搜索方法在 `npb` 上全部超过 `22.87%`，却因在 `blas` 等数据集上出现负值拉低了总均值。此外，传统调优器的耗时差异悬殊（CompTuner 高达 9,803 秒，即 2.7 小时/程序），原文未说明是否统一限制了搜索预算或各传统基线直接复用了既有默认停止条件。

### 3.4 任务成功率、两阶段消融与采样敏感性（Experiment 2）

下表完整转写自原文 Table 2（第 8 页），衡量各模型在 335 个测试程序上严格遵守交互协议的平均任务成功率（%）：

| Repetition Penalty | GRPO-1.5B (Comp.-R1) | PPO-1.5B (Comp.-R1) | RPP-1.5B (Comp.-R1) | GRPO-3B (Comp.-R1) | GRPO-7B (Comp.-R1) | SFT-1.5B (Abl.) | SFT-3B (Abl.) | SFT-7B (Abl.) | RL-only 1.5B (Abl.) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **1.05** | **83.36** | 65.97 | 71.04 | 45.56 | 51.92 | 26.98 | 4.93 | 36.85 | 22.55 |
| **1.10** | 79.69 | 60.95 | 60.45 | 42.61 | **96.71** | 41.08 | 2.72 | 9.50 | 8.92 |

实验 2 揭示了四项重要规律（含 Figure 3 文本披露数据）：
1. **两阶段 SFT+RL 的必要性**：仅做 800 样本冷启动的 `SFT (Abl.)` 成功率低迷（最高仅 `41.08%`，3B 甚至跌至 `2.72%–4.93%`）；跳过 SFT 直接做 GRPO 的 `RL-only 1.5B` 同样表现不佳（`22.55%` / `8.92%`）。只有两者结合才能实现高可靠交互。
2. **协议合规率与最终优化效果的解耦现象**：`GRPO-3B` 的协议成功率仅 `45.56%`（远低于 `GRPO-1.5B` 的 `83.36%`），但 `OverOz`（`5.12%`）反而高于 `GRPO-1.5B`（`3.87%`）。作者解释称，`GRPO-3B` 经常**跳过 `instrcount` 校验，直接调用 `find_best_pass_sequence`**——这虽触发了协议违规、拉低成功率，但只要搜索工具找到了好序列，依然能在端到端评测中拿到高 `OverOz`。
3. **非交互 SFT 对大采样预算 $N$ 的强依赖（Figure 3）**：在 $N=1$ 时，`SFT-Qwen-7B` 的平均 `OverOz` 为 **`-14.78%`**，随着采样次数增至 $N=40$ 才缓慢爬升至 `4.66%`（仍远低于单轨迹的 `GRPO-7B` `8.46%`）。
4. **对解码超参数 `Repetition Penalty` 的极端敏感**：`1.05` 与 `1.10` 之间仅差 `0.05`，却令 `GRPO-7B` 成功率剧变 `+44.79` 个百分点，同时令 `SFT-7B` 暴跌 `-27.35` 个百分点。原文认为这是因为编译器 Pass 序列中天然允许重复 Pass 或固定标签结构，重复惩罚调参对生成稳定性至关重要。

### 3.5 输入表征对比实验（Experiment 3）

下表完整转写自原文 Table 3（第 8 页），对比 Qwen-1.5B 在 100 个留出 LLVM IR 函数（1,800–3,000 tokens）上分别以 56 维 AutoPhase 特征和原始 LLVM IR 作为输入的平均最大 `OverOrig`：

| 解码策略 / 采样次数 $N$ | AutoPhase 特征（56维） | 原始 LLVM IR 文本 | 差值（AutoPhase − Raw IR） |
| --- | ---: | ---: | ---: |
| Greedy ($N=1$) | 0.4314 | 0.4321 | -0.0007 |
| Sampled ($N=1$) | 0.3609 | 0.3921 | -0.0312 |
| Sampled ($N=10$) | 0.4620 | 0.4643 | -0.0023 |
| Sampled ($N=20$) | 0.4693 | 0.4713 | -0.0020 |
| Sampled ($N=30$) | 0.4690 | 0.4690 | 0.0000 |
| Sampled ($N=40$) | **0.4837** | 0.4795 | +0.0042 |
| Sampled ($N=50$) | 0.4819 | 0.4810 | +0.0009 |

分析结论：
- 在贪心解码（$N=1$）与 $N \ge 10$ 的多次采样下，AutoPhase 特征与原始 LLVM IR 的 `OverOrig` 几乎无差距（在 $N=40$ 时 AutoPhase 为 `0.4837`，反超原始 IR 的 `0.4795`），且两者都在 $N=30\sim 50$ 附近趋于饱和。
- 值得注意的是，在单次随机采样 `Sampled (N=1)` 下，原始 IR（`0.3921`）明显高于 AutoPhase（`0.3609`），且两者的 `Greedy (N=1)`（`0.4314` / `0.4321`）均大幅优于 `Sampled (N=1)`，印证确定性贪心解码在单次直接预测任务上更稳定。

### 3.6 代表性轨迹案例剖析（Appendix D）

原文附录 D（第 15–16 页）给出了三条代表性的 SFT 轨迹，直观暴露了该框架的行为边界：
- **案例 D.1（初始命中）**：对 `example1.ll` 给出初始序列 `["--dse", "--correlated-propagation", ...]`，调用 `instrcount` 返回 `improvement_over_oz = 0.0689655...`（约 `+6.90%`），模型直接将其写入 `<answer>`。
- **案例 D.2（兜底成功）**：对 `example2.ll` 给出初始序列 `["--jump-threading", "--dse", "--mem2reg", ...]`，`instrcount` 返回 `-0.04265...`；随后调用 `find_best_pass_sequence`，工具返回 `["--lower-expect", "--reassociate", ...]` 及 `improvement_percentage = 1.9`，模型采纳后者。
- **案例 D.3（安全回退）**：对 `example3.ll` 初始序列返回 `-0.02564...`，调用 `find_best_pass_sequence` 后工具返回 `improvement_percentage = 0.0`，模型据此安全回退至 `['-Oz']`。

> **阅读分析**：遗憾的是，原文只展示了**合成的 SFT 训练示例轨迹**，没有展示 RL 训练完成后 `GRPO-7B` 在真实测试集上的真实推理日志（例如它到底在多少比例的测试程序上一次命中、多少比例依赖 FBPS、多少比例回退 `-Oz`，以及 RL 之后其 `<think>` 内容是否涌现出超越模板的新推理模式）。

---

## 4. 与相关工作的对比定位

下表将 Compiler-R1 置于“编译器 Pass 自动调优”与“AI 代码性能优化”双重视角下，与代表性前后期工作进行横向定位：

| 代表工作 | 会议/年份 | 优化层级与对象 | 核心方法范式 | 环境反馈机制 | 优化目标 | 验证规模与编译器/环境 | 与 Compiler-R1 的核心区别 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **OpenTuner / GA / BOCA / CompTuner** | PACT'14 / ICSE'21 / TOSEM'24 | 编译器中端（Pass 序列/标志） | 启发式集成搜索 / 贝叶斯优化 / 多阶段学习 | 每轮真实编译评测 | IR 指令数或运行时间 | 需逐程序从头搜索（200–9803s/程序） | 传统黑盒搜索无跨程序泛化先验、耗时极长；Compiler-R1 用 LLM 先验 + 工具交互压缩至 26s |
| **AutoPhase** | MLSys 2020 | 编译器中端（Pass 排序） | 56 维统计特征 + 深度 RL（PPO） | 逐 Pass 单步编译反馈 | IR 指令数 / HLS 周期 | LLVM / CompilerGym（~2s/程序） | 真逐 Pass 多步 MDP，速度极快但 OOD 泛化弱（`1.24%`）；Compiler-R1 复用其 56 维特征但改用 LLM 生成整条序列 |
| **Meta LLM Compiler** | arXiv 2023 / 2024 | 编译器中端（Pass 序列 / 编译器基础模型） | 领域预训练 + SFT（直接读入原始 LLVM IR） | 离线监督预测（无在线工具闭环） | IR 指令数（`OverOz`） | 大规模 LLVM IR 语料与 CompilerGym 基准 | 强在原始 IR 预训练表征；Compiler-R1 免去大规模 IR 预训练、改用 AutoPhase 压缩 + 工具 RL，但未与其直接对比 |
| **CFSAT** | CGO 2025 | 编译器中端（Pass 序列） | 协同 Pass 对 + 全局协同图引导搜索 | 离线+在线图引导编译搜索 | IR 指令数 | LLVM / CompilerGym | 同团队前作，为 Compiler-R1 提供数据构建与协同空间底座；但未纳入本文实验基线 |
| **PIE / Supersonic / EffiLearner / SBLLM** | ICLR'24 / TSE'24 / NeurIPS'24 / ICSE'25 | **编译前源码级**（单函数/竞赛题 C++/Python） | 微调 / 局部 Profiling 反馈 / 进化搜索 + CoT | 真实执行时间、内存与测试用例校验 | 实际运行加速比 / 内存开销 | PIE / EffiBench 等源码级效率基准 | 改写源代码本身并关注真实运行时性能；Compiler-R1 不改源码、只调 LLVM Pass 序列且仅看静态 IR 指令数 |
| **POLO / PEACE / ECO / SWE-Perf / MOA** | IJCAI'25 / ASE'25 / OSDI'26 / ICML'26 / arXiv'26 | **编译前项目/仓库级**（跨函数、真实仓库） | 调用图/静态图、混合编辑、持续生产 Profiling、多智能体 | 仓库测试套件、Callgrind/生产火焰图 | 真实运行时延 / 亿行级内存占用 | 真实开源仓库 / 工业级生产环境 | 面向真实工程系统的多文件语义优化与严格回归测试；与 Compiler-R1 分属“源码级”与“编译选项级”互补层 |
| **LLM-Vectorizer / LLM-VeriOpt** | CGO 2025 / CGO 2026 | 源码/IR 向量化与代码变换 | LLM + 形式化等价验证（如 Alive2） | 编译 + SMT 形式化验证闭环 | 向量化加速 + 严格保义 | 循环内核与真实基准 | 显式引入形式化验证保证语义等价；Compiler-R1 仅依赖 LLVM 内置 Pass 组合的默认保义假设 |
| **Compiler-R1（本文）** | NeurIPS 2025 | 编译器中端（LLVM `opt` Pass 序列） | 56 维特征 + SFT 冷启动 + GRPO/PPO/RPP + 双工具协议 | `instrcount` 校验 + FBPS 外部搜索兜底 | LLVM 10.0.0 静态 IR 指令数（`OverOz`） | 7 个套件 335 程序（过滤 >10k IR 指令） | 首个将 R1 范式工具调用 RL 落到编译器自动调优的工作，定位在“轻量化特征 + 规则化两步交互” |

---

## 5. 值得吸收的方法设计、证据边界与研究启发

### 5.1 值得吸收的方法设计

1. **用稠密基线信号（`OverOrig`）替代稀疏相对信号（`OverOz`）做 RL 奖励**：在性能调优类强化学习中，强默认基线（如 `-Oz` 或 `-O3`）往往导致探索初期绝大多数样本得分为负或为零。用相对未优化原态的 `OverOrig` 提供连续梯度，同时在协议逻辑内以 `OverOz > 0` 门控最终采纳，是一个兼具训练稳定性与评测对齐的实用工程技巧。
2. **SFT 协议冷启动 + RL 策略精炼的两阶段范式**：Table 2 清晰证明，在面向严格语法和工具接口的系统领域（编译器、构建系统、Profiler），让小尺寸 LLM（1.5B–7B）直接从零 RL 探索工具调用协议的样本效率极低；先用数百条高质量格式化轨迹完成冷启动，再接入在线环境反馈做 GRPO，是最具性价比的路径。
3. **以领域统计特征（AutoPhase）替代原始长代码/IR 文本的思路**：对于“全局配置/选项预测”而非“细粒度源码编辑”类的系统优化任务，低维统计特征不仅将上下文压缩两个数量级、允许小模型高吞吐交互，还天然具备对变量命名和排版扰动的不变性。

### 5.2 证据边界与适用局限（编号清单）

1. **指标单一性边界**：所有结论仅对**静态 LLVM IR 指令数缩减**成立，未验证编译产物二进制 `.text` 体积，更不能推论在 `-O2/-O3` 下能够带来真实 CPU 运行时加速。
2. **归因透明度边界**：由于缺少“无 FBPS 工具”消融与“独立运行 FBPS”基线，当前实验无法区分最终 `8.46%` 的提升中，LLM 自主预测与外部搜索工具各自贡献了多大比例。
3. **智能体自主性边界**：交互被严格框定在“单次预测 → `instrcount` →（失败则）FBPS 搜索 →（仍失败则）`-Oz`”的固定模板内，不支持根据编译后新 IR 特征进行多轮迭代修改或 Pass 级错误归因。
4. **程序规模与编译器代际边界**：训练与评测均排除了超过 10,000 条 IR 指令的程序，且固定于较早版本的 LLVM 10.0.0（Legacy Pass Manager），在现代 LLVM（New Pass Manager）和大型工业级 C/C++ 模块上的迁移效果未知。
5. **评测公平性与复现性边界**：Compiler-R1 的双重 `-Oz` 保底与传统调优器允许负值之间存在评测不对称；未与 Meta LLM Compiler、CFSAT、coreset-NVP 或强闭源 LLM Agent 对照；关键超参数（奖励权重、KL 系数、训练步数细节）与统计方差缺失，且成功率对 `Repetition Penalty` 高度脆弱。

### 5.3 对后续研究的启发

1. **迈向真正的“多轮状态感知（Turn-by-Turn）编译智能体”**：取消黑盒一键搜索兜底，让智能体在施加子序列后实时观测更新后的 AutoPhase 特征或关键热区 IR 差异（如未消除的冗余访存、未被向量化的循环），结合 Pass 诊断日志（LLVM Optimization Remarks，`-Rpass-missed`）进行真正因果驱动的多步迭代调优。
2. **从静态 IR 指令数拓展到多目标真实硬件反馈**：结合轻量级仿真/性能计数器（如 `llvm-mca`、gem5 或真机 `perf`）构建“运行时间 + 代码体积 + 编译开销”的多目标奖励函数，并与源码级优化框架（如 SBLLM、POLO、ECO）协同，探索“源码级重写 + 编译 Pass 定制”的跨层联合优化。
3. **建立更严谨的 Agentic 编译器评测规范**：未来同类工作应强制报告**工具调用分布与消融贡献**（LLM 独立命中率 vs. 外部搜索兜底率）、对所有基线施加**统一的默认选项保底规则**、覆盖现代 LLVM New Pass Manager 并在真实运行时与语义正确性测试集上给出多次运行的置信区间。

---

## 6. 原文章节定位

| 原文章节 | 页码 | 核心内容与关键图表 |
| --- | --- | --- |
| **Abstract & Section 1: Introduction** | P.1–P.2 | 问题定义、三代编译器调优演进、LLM 面临的两大挑战与三项贡献概览；**Figure 1**（P.1，任务概览图） |
| **Section 2: Related Work** | P.2–P.3 | 2.1 规则奖励 RL + LLM（DeepSeek-R1 等）；2.2 编译器自动调优（传统启发式、ML/RL、LLM 方法） |
| **Section 3: Methodology: Compiler-R1** | P.3–P.6 | **Figure 2**（P.3，两阶段框架总览图）；3.1 基础数据集构建（式 1 协同对、式 2 `OverOz`、全局协同图、AutoPhase 特征）；3.2.1 SFT 冷启动（双工具定义、P.5 完整训练 Prompt）；3.2.2 RL 策略优化（式 3 格式奖励、式 4 `OverOrig` 结果奖励、PPO/GRPO/RPP） |
| **Section 4: Experiments** | P.6–P.9 | 4.1 实验设置（硬件、7 测试集、125 动作、基线与指标）；4.2 实验 1 主性能对比（**Table 1**，P.7）；4.3 实验 2 成功率与消融分析（**Table 2** 与 **Figure 3**，P.8）；4.4 实验 3 AutoPhase vs. 原始 IR 对比（**Table 3**，P.8，含局部 Discussion）；4.5 实验发现总结（P.9，注：第 680 行将 `OverOz` 误写为 `OverOrig`） |
| **Section 5: Conclusion** | P.9–P.10 | 全文总结与三项未来研究方向（可解释性、显式 Pass 协同理解、逐轮 Pass 对话交互） |
| **References** | P.10–P.12 | 共 29 篇参考文献（[1]–[29]） |
| **Appendix A: AutoPhase Feature Set** | P.13 | **Table 4**（全部 56 维 AutoPhase 静态统计特征中英索引详表） |
| **Appendix B: Synergy Pass Pair Algorithm Details** | P.13–P.14 | **Algorithm 1**（单程序协同 Pass 对枚举伪代码） |
| **Appendix C: LLVM Optimization Passes** | P.13–P.14 | **Table 5**（LLVM 10.0.0 全部 124 个优化 Pass 与 `-Oz` 动作索引表） |
| **Appendix D: Illustrative SFT Answer Trajectories** | P.15–P.16 | D.1 初始序列胜出、D.2 FBPS 兜底胜出、D.3 均失败回退 `-Oz` 三类完整轨迹示例 |
| **Appendix E: Experiment 3 Prompt Templates** | P.16 | E.1 AutoPhase 特征预测 Prompt 模板；E.2 原始 LLVM IR 预测 Prompt 模板 |
