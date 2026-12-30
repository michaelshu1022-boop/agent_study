# AgentStudy

面向 iOS 17.0+ / iPadOS 17.0+（适配 iPad Pro 10.5" `iPadOS 17.7` 与 iPhone 17 `iOS 26.2`）的原生 SwiftUI（Swift 6）智能体工程学习应用，提供沉浸式学习路径、6 类 IT 工程交互题型、个人知识笔记、FSRS 间隔复习与 10 种动态熊猫连胜桌面小组件。

## 核心体验

- **4 标签定制底部导航栏**：`课程` / `练习` / `笔记` / `我的`（iPhone 定制无框胶囊栏 + iPad 自适应分栏侧边栏），首页即主学习路径，每屏保持单一明确行动焦点。
- **熊猫定级引导（Placement Onboarding）**：首次启动由品牌熊猫伴学伙伴引导完成 3 步快速定级与节奏设置，支持零基础起步或跳过已掌握单元直接进入进阶路线。
- **6 类 IT 工程实战题型**：摒弃泛娱乐配对题，全部 56 节微课均采用代码片段拼装（Parsons）、代码行内填空、真实 Bug 行定位、运行轨迹预测、参数护栏模拟与流水线编排 6 种工程题型，配合 `#141923` 深色语法高亮代码卡与一键运行输出预览。
- **10 种动态熊猫连胜小组件（Panda Streak Widget）**：取代传统闪卡小组件，提供 4 种连胜里程碑、2 种晚间提醒与冰霜护盾、1 种连胜中断重燃与 3 种失联表情（2 天 / 5 天 / 7+ 天幽灵熊猫），支持时间线自动演化、小号/中号全出血渐变卡片、锁屏组件、iPhone 17 灵动岛四态、iPad 学习悬浮窗及「小组件设置」工坊实时试看与固定表情。

## 工程结构

- `AgentStudy/`：主应用源码与离线资源（3 个阶段、7 个课程单元共 56 节课程 JSON、56 张复习闪卡 JSON、5 套 Lottie 矢量动画 JSON、15 套熊猫角色与连胜表情图片资产、38 套 Display P3 色彩资产）
- `AgentStudyWidget/`：纯 SwiftUI 10 态熊猫连胜桌面小组件、锁屏组件、控制中心快捷组件与灵动岛 Live Activity 扩展（零 UIKit / 零 Lottie）
- `AgentStudy.xcodeproj/`：可直接用 Xcode 打开的工程文件（含 `Package.resolved` 与共享 Scheme）
- `project.yml`：XcodeGen 工程配置源文件

## 课程路线（7 单元 · 56 节微课 · 56 张闪卡）

以 DeepLearning.AI / Andrew Ng *Agentic AI* 五大核心模块为主干，前置第 1 单元 LLM 与 API 基础入门，收尾第 7 单元 2026 生产工程、记忆与安全补完，按 **3 + 3 + 1 三阶段**递进：

### 第 1 阶段 · 基础与核心模式
1. **01 · LLM 与 API 入门**（基础必修）— 大模型推理机制、Token 计费、上下文窗口、Prompt 角色边界与 JSON Schema 结构化输出
2. **02 · Agentic 工作流入门**（核心必修 · DLAI M1）— 自治光谱、任务拆解、四大 Agentic 设计模式与端到端多步研究工作流
3. **03 · Reflection 反思模式**（核心必修 · DLAI M2）— 反思闭环、外部执行反馈驱动的 SQL 与多模态图表迭代、V1→V2 客观验证

### 第 2 阶段 · 工具、评测与协作
4. **04 · 工具调用、沙盒与 MCP**（进阶实战 · DLAI M3）— Function Calling、`aisuite` 跨模型接口、代码隔离执行、HITL 人工审批与 MCP 协议
5. **05 · 评测与误差分析**（进阶实战 · DLAI M4）— 2×2 评测矩阵、代码级断言与 LLM-as-Judge、Trace/Span 误差归因与组件级 F1 调优
6. **06 · 规划、CodeAct 与多智能体**（进阶实战 · DLAI M5）— 动态规划、CodeAct 代码即行动（DuckDB）、多智能体分工、A2A 协议与协同防循环

### 第 3 阶段 · 生产工程与求职
7. **07 · 生产工程、记忆与安全**（生产补完 · 2026）— 四层记忆架构与 KV-Cache 优化、LangGraph 持久化状态机、OWASP ASI01–ASI10 安全护栏、CaMeL 隔离与工程面试实战

## 快速运行

1. 克隆或拉取最新代码：
   ```bash
   git pull origin main
   open AgentStudy.xcodeproj
   ```
2. 等待 Xcode 自动解析 `airbnb/lottie-spm`（`4.6.1`）依赖（如因网络未自动完成，点击菜单 `File → Packages → Resolve Package Versions`）。
3. 选中 `AgentStudy` Scheme 及目标真机/模拟器，按 `⌘R` 编译运行。
