![[Pasted image 20261208161930.png]]
RAM（Random Access Memory，随机存取存储器）中的 Random Access，并不是指随机访问数据，而是指可以通过地址直接访问任意存储位置，无须像磁带一样顺序查找。

SRAM 和 DRAM 都属于易失性存储器（Volatile Memory），断电后数据都会丢失。

## **二、SRAM 和 DRAM：最根本的区别**

要理解两者的区别，需要深入到硬件层面，看看一个 bit 究竟是如何被存储的。

### **1. SRAM（Static Random Access Memory）**

静态随机存取存储器。

SRAM 通常使用6个晶体管组成一个存储单元，通过两个交叉耦合的反相器形成稳定的电路状态，从而保存一个 bit。
![[Pasted image 20261208162104.png]]
只要保持供电，这两个反相器就能维持彼此的状态，不需要周期性刷新。

这就是 Static（静态）的含义。

SRAM 的特点是访问速度快、延迟低，但是每个 bit 需要较多晶体管，导致存储密度低、单位容量成本高。

**因此 CPU 的 L1、L2、L3 Cache 通常都使用 SRAM。**
### **2. DRAM（Dynamic Random Access Memory）**

动态随机存取存储器。

DRAM 的设计要简单得多，通常只需要一个晶体管和一个电容器，就能存储一个 bit，即 1T1C 结构。
![[Pasted image 20261208162156.png]]

但电容有一个问题：即使保持供电，电荷也会逐渐泄漏。

因此，DRAM 必须定期执行 Refresh（刷新），读取并恢复存储单元中的电荷状态。
这就是 Dynamic（动态）的含义。

DRAM 的优点是只需要一个晶体管和一个电容就能保存一个 bit，因此可以实现很高的存储密度和较低的单位容量成本。

**因此计算机的 Main Memory（主存）通常使用 DRAM。**

### **SRAM 与 DRAM 对比**

|特性|SRAM|DRAM|
|---|---|---|
|英文全称|Static RAM|Dynamic RAM|
|典型存储单元|6个晶体管|1个晶体管 + 1个电容|
|是否需要刷新|否|是|
|断电是否丢失|是|是|
|访问延迟|低|高|
|存储密度|低|高|
|单位容量成本|高|低|
|主要用途|CPU Cache|主存、显存|

你可能会想，既然 SRAM 更快，为什么不直接用 SRAM 做主存？

答案主要是芯片面积和成本。如果全部使用 SRAM 实现几十 GB 的主存，硬件资源消耗将非常大。

这也是整个存储器层次结构存在的根本原因之一。
## **六、什么是图形 RAM（GDDR、VRAM）？**

图形 RAM 通常指 GPU 使用的显存技术。不过 VRAM 和 GDDR 需要区分：

- **VRAM（Video RAM）**：现代语境下通常泛指显存，历史上也指一种特定的双端口存储器技术。
    
- **GDDR（Graphics Double Data Rate）**：专门面向图形处理等高带宽场景设计的一系列 DRAM 标准。
    

GDDR 本质上仍然是 DRAM，只是它的设计目标与普通 DDR 不同。

CPU 和 GPU 的工作特点存在很大区别。
![[Pasted image 20261208162545.png]]
## **七、LPDDR 和 HBM 又是什么？**

这两个概念在移动端性能优化和 AI 计算中也非常重要。

### **LPDDR（Low Power DDR）**

低功耗双倍数据速率内存。

它同样属于 DRAM，主要优化目标是降低功耗，包括降低工作电压、优化低功耗状态以及减少待机功耗等。

主要用于手机、平板电脑和其他移动设备。

对于 Android 系统性能优化而言，LPDDR 尤其值得关注，因为手机不仅需要考虑 Execution Time，还需要考虑 Energy Consumption。

减少不必要的 Cache Miss 和 DRAM 数据搬运，不仅可能提升性能，也可能降低功耗。

### **HBM（High Bandwidth Memory）**

高带宽存储器。

HBM 通过将多层 DRAM 芯片垂直堆叠，并利用高密度互连实现非常宽的数据接口。

![[Pasted image 20261208162709.png]]
![[Pasted image 20261208163014.png]]
你日常接触的硬件，实际上已经包含了这三种存储技术：

| 硬件                 | 存储技术          |
| ------------------ | ------------- |
| CPU L1/L2/L3 Cache | SRAM          |
| 电脑内存条              | DDR SDRAM     |
| 手机运行内存             | LPDDR DRAM    |
| 独立显卡显存             | GDDR 或 HBM    |
| 电脑固态硬盘 SSD         | NAND Flash    |
| 手机内部存储 UFS         | NAND Flash    |
| U盘、SD卡             | NAND Flash    |
| BIOS/UEFI 固件芯片     | 通常是 NOR Flash |
假设某种 NAND Flash 的结构如下，仅用于说明原理：

|结构|假设大小|作用|
|---|---|---|
|Page（页）|16 KiB|基本读取、编程单位|
|Block（擦除块）|4 MiB|基本擦除单位|
|Die（晶粒）|若干 GB|包含大量 Block|

最关键的问题在于：**NAND Flash 不能像 SRAM 或 DRAM 一样随意覆盖已经写入的数据。**

假设你要修改某个已经写入的 Page 中的一个字节。

DRAM 可以直接写入对应位置，而 NAND Flash 通常需要将更新后的数据写入另一个已经擦除的 Page，将旧 Page 标记为无效，之后再统一回收旧空间。

这就是 SSD 和手机存储控制器需要实现复杂管理机制的原因。
![[Pasted image 20261208163403.png]]
这个过程大致是：

1. **Flash → DRAM**：操作系统通过文件映射、按需分页等机制，将程序所需的页面加载到主存中。
    
2. **DRAM → SRAM**：CPU 访问指令和数据时，通过 Cache 层次结构加载相应的 Cache Line。
    
3. **SRAM → Register**：CPU 获取操作数，执行实际的计算指令。
    
4. **Register → SRAM → DRAM**：程序产生的临时计算结果可以逐步写回主存。
    
5. **DRAM → Flash**：需要持久化的数据通过文件系统和存储控制器最终写入闪存。
    

这里还存在不同的地址转换机制，值得结合你的 Android 系统知识区分。

|管理机制|管理对象|管理者|
|---|---|---|
|虚拟地址 → 物理地址|DRAM 内存页面|OS + MMU|
|物理地址 → Cache Set/Tag|Cache Line|CPU Cache 硬件|
|逻辑存储地址 → Flash 物理位置|NAND Flash 存储页|FTL|

三种机制都涉及地址映射，但是处于完全不同的硬件和软件层次。

通常，删除文件时只是修改文件系统中的相关元数据，将逻辑存储空间标记为可以重新使用。文件系统还可以通过 DISCARD/TRIM 等机制通知存储控制器相关数据已经无效。

Git at Google+1

底层 NAND Flash 中的旧数据不一定立即消失，而可能等到后续 Garbage Collection（垃圾回收）时才被物理擦除。

因此：

- 下载文件：产生实际的数据写入。
    
- 删除文件：产生一定的元数据写入，但不一定立即擦除文件对应的物理块。
    
- 重新下载：通常需要重新分配存储位置并写入。
    
- 读取文件：通常不会消耗 P/E Cycle，但极大量的重复读取也可能产生 Read Disturb（读干扰）。
    

这也是为什么逻辑删除、物理擦除、安全删除是三个不同的概念。
![[Pasted image 20261208163938.png]]
