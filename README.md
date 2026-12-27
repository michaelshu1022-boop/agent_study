# AgentStudy

面向 iOS 17.0+ / iPadOS 17.0+（适配 iPad Pro 10.5" `iPadOS 17.7` 与 iPhone 17 `iOS 26.2`）的原生 SwiftUI（Swift 6）智能体工程学习应用，采用清晰直观的学习路径、知识笔记、互动练习与间隔复习体验。

## 工程结构

- `AgentStudy/`：主应用源码与离线资源（3 个阶段、8 个课程单元共 56 节课程 JSON、36 张复习闪卡 JSON、5 套 Lottie 矢量动画 JSON、38 套 Display P3 色彩资产）
- `AgentStudyWidget/`：纯 SwiftUI 桌面小组件、锁屏组件、控制中心快捷组件与灵动岛 Live Activity 扩展（零 UIKit / 零 Lottie）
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
