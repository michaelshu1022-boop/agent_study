# AgentStudy

面向 iOS 17.0+ / iPadOS 17.0+（适配 iPad Pro 10.5" `iPadOS 17.7` 与 iPhone 17 `iOS 26.2`）的原生 SwiftUI（Swift 6）智能体工程学习应用，提供沉浸式学习路径、6 类 IT 工程交互题型、个人知识笔记、FSRS 间隔复习与 10 种动态熊猫连胜桌面小组件。

## 核心体验

- **4 标签定制底部导航栏**：`课程` / `练习` / `笔记` / `我的`（iPhone 定制无框胶囊栏 + iPad 自适应分栏侧边栏），首页即主学习路径，每屏保持单一明确行动焦点。
- **熊猫定级引导（Placement Onboarding）**：首次启动由品牌熊猫伴学伙伴引导完成 3 步快速定级与节奏设置，支持零基础起步或跳过已掌握单元直接进入进阶路线。
- **6 类 IT 工程实战题型**：摒弃泛娱乐配对题，全部 56 节微课均采用代码片段拼装（Parsons）、代码行内填空、真实 Bug 行定位、运行轨迹预测、参数护栏模拟与流水线编排 6 种工程题型，配合 `#141923` 深色语法高亮代码卡与一键运行输出预览。
- **10 种动态熊猫连胜小组件（Panda Streak Widget）**：取代传统闪卡小组件，提供 4 种连胜里程碑、2 种晚间提醒与冰霜护盾、1 种连胜中断重燃与 3 种失联表情（2 天 / 5 天 / 7+ 天幽灵熊猫），支持时间线自动演化、小号/中号全出血渐变卡片、锁屏组件、iPhone 17 灵动岛四态、iPad 学习悬浮窗及「小组件设置」工坊实时试看与固定表情。

## 工程结构

- `AgentStudy/`：主应用源码与离线资源（3 个阶段、8 个课程单元共 56 节课程 JSON、36 张复习闪卡 JSON、5 套 Lottie 矢量动画 JSON、15 套熊猫角色与连胜表情图片资产、38 套 Display P3 色彩资产）
- `AgentStudyWidget/`：纯 SwiftUI 10 态熊猫连胜桌面小组件、锁屏组件、控制中心快捷组件与灵动岛 Live Activity 扩展（零 UIKit / 零 Lottie）
- `AgentStudy.xcodeproj/`：可直接用 Xcode 打开的工程文件（含 `Package.resolved` 与共享 Scheme）
- `project.yml`：XcodeGen 工程配置源文件

## 课程路线（8 单元 · 56 节微课）

1. **01 · LLM Foundations**（基础必修）— 大模型基础、Token、上下文窗口、Prompt、结构化输出
2. **02 · Agent Core Architecture**（核心必修）— Agent Loop、Planning、Reasoning、Tool Calling、状态管理
3. **03 · Tools & Environment**（核心必修）— Function Calling、API、代码执行、浏览器、文件系统、MCP 与 Agent Skills
4. **04 · Memory & Context Engineering**（核心必修）— 短期/长期记忆、RAG、上下文压缩、KV-Cache 与状态持久化
5. **05 · Agentic Workflow**（进阶编排）— Reflection、ReAct、Planning、Routing、Human-in-the-Loop 与持久化工作流
6. **06 · Multi-Agent Systems**（进阶编排）— Orchestrator、Subagents、Swarm、A2A / AG-UI 通信协议与任务分解
7. **07 · Agent Evaluation & Reliability**（生产工程）— Benchmark、OpenTelemetry Tracing、Observability、Guardrails 与故障恢复
8. **08 · Production Agent Engineering**（生产工程）— 沙盒部署、并发限流、权限安全（OWASP ASI01–ASI10）、成本优化与持续运行

## 快速运行

1. 克隆或拉取最新代码：
   ```bash
   git pull origin main
   open AgentStudy.xcodeproj
   ```
2. 等待 Xcode 自动解析 `airbnb/lottie-spm`（`4.6.1`）依赖（如因网络未自动完成，点击菜单 `File → Packages → Resolve Package Versions`）。
3. 选中 `AgentStudy` Scheme 及目标真机/模拟器，按 `⌘R` 编译运行。
