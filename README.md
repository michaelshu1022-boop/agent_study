# AgentStudy（智能体研习社）

> 原生 iOS / iPadOS **SwiftUI** 智能体工程微研习与随身协议手账 App（当前阶段：**完整设计定稿、项目本地技能基建与多方向交互参考原型**，零应用源码）。

- **目标设备与系统基线**：`iOS 17.0 / iPadOS 17.0+`（Swift 6 严格并发），同一二进制完整适配 **iPad Pro 10.5"（iPadOS 17.7）** 与 **iPhone 17（iOS 26）**
- **最终拍板主视觉风格**：**新风格 A · `Arc 流体画框 × Raycast 极客命令台（空间换色 × 顶级开发者工具美学）`**
- **核心学习体验**：Duolingo `3–5 分钟` 微闯关闭环 × Craft 结构化积木阅读与随身手账库 × 说人话带点野性的中文口吻 × 诚实“一源双轨”定制动效（主 App `LottieMotionKit` × 扩展零 Lottie 定制小组件与手机灵动岛）
- **职业成长目标**：**9 大支柱 × 7 节 = 63 节超细微课**（MCP、Agent Skills、A2A、Agent Harness、多智能体协同、前沿无人区、ReAct / Loop Engineering / LangGraph v1.x、PiAgent / DeepSeek Harness、初中级 Agent 开发工程师求职实战）

---

## 最终定版主视觉：`Arc 流体画框 × Raycast 极客命令台`

![Arc 流体画框 × Raycast 极客命令台 参考图](./design/assets/style-arc-raycast.png)

- 交互式参考板：[design/style-arc-raycast.html](./design/style-arc-raycast.html)
- 2x 高清参考图：[design/assets/style-arc-raycast.png](./design/assets/style-arc-raycast.png)

---

## 仓库目录导航

### 1. 中文设计方案与工程治理宪章（`docs/`）
- [`docs/DESIGN_PLAN_ZH.md`](./docs/DESIGN_PLAN_ZH.md) — 产品目标、四大受众画像、Duolingo × Craft 学习闭环、**9 大支柱 63 节微课大纲**、五大微交互题型、FSRS 间隔复习、双端 OS 兼容、一源双轨动效/小组件/灵动岛规范、**最终拍板 `Arc × Raycast` 视觉决议（第 5.8 节）**、34 条接地气带点野性中文文案范例
- [`docs/SKILL_GOVERNANCE_AND_TOKENS_ZH.md`](./docs/SKILL_GOVERNANCE_AND_TOKENS_ZH.md) — 三大本地 SwiftUI 技能治理宪章、模块单向依赖 DAG、文件体积红线、三端同源 Token 字典、六大跨技能冲突裁决表与提交前验证 SOP

### 2. 项目本地 SwiftUI 技能（`.agents/skills/`）
- [`.agents/skills/swift-software-engineering/`](./.agents/skills/swift-software-engineering/SKILL.md) — 改编自 `haskell-learning-iphone`（原项目零修改），含单向模块依赖矩阵（`references/module-boundaries.md`）与单文件行数守门脚本（`scripts/check_swift_sizes.py`）
- [`.agents/skills/swiftui-design-skill/`](./.agents/skills/swiftui-design-skill/SKILL.md) — 安装自 [`Wholiver/swiftui-design-skill`](https://github.com/Wholiver/swiftui-design-skill) @ `2c82638ebd3c801d9d2d12b5f2d6c20495939995`
- [`.agents/skills/swiftui-pro/`](./.agents/skills/swiftui-pro/SKILL.md) — 安装自 [`twostraws/SwiftUI-Agent-Skill`](https://github.com/twostraws/SwiftUI-Agent-Skill)（`swiftui-pro`）@ `f2920b63995263f57b3e198674e89a602efba6d2`

### 3. 外部 UI/UX 交互原型与多风格参考板（`design/`）
- **最终定版主视觉**：[`design/style-arc-raycast.html`](./design/style-arc-raycast.html) / [`design/assets/style-arc-raycast.png`](./design/assets/style-arc-raycast.png)
- **多方向交互原型总控画廊（三设备视口切换）**：[`design/index.html`](./design/index.html) + [`design/styles/tokens.css`](./design/styles/tokens.css)
- **五大核心交互方向（全部支持离线自包含单文件预览）**：
  - 方向 A《手账实验室 · MCP 工具投毒》：[`design/direction-a-craft-notebook.html`](./design/direction-a-craft-notebook.html)
  - 方向 B《闯关星图与 A2A/MCP 协议模拟器》：[`design/direction-b-duolingo-quest.html`](./design/direction-b-duolingo-quest.html)
  - 方向 C《外骨骼解剖台 · Harness 轨迹重放》：[`design/direction-c-bento-harness-lab.html`](./design/direction-c-bento-harness-lab.html)
  - 方向 D《FSRS 3D 闪卡与 30s 急诊室》：[`design/direction-d-flash-clinic.html`](./design/direction-d-flash-clinic.html)
  - 方向 E《手机灵动岛、定制小组件与 Lottie 双轨工坊》：[`design/direction-e-widgets-island-lottie.html`](./design/direction-e-widgets-island-lottie.html)
- **其余多风格探索归档参考图**：
  - 独立 `(Not Boring)` 风格：[`design/assets/style-nb-not-boring.png`](./design/assets/style-nb-not-boring.png)
  - 精致新粗野潮流志：[`design/assets/style-neo-zine.png`](./design/assets/style-neo-zine.png)
  - 硬件工坊 / 3D 釉面小插排 / 精装社论 / B+ 字符积木：[`design/assets/style-01-hardware-patchbay.png`](./design/assets/style-01-hardware-patchbay.png)、[`design/assets/style-02-playful-bot-circuit.png`](./design/assets/style-02-playful-bot-circuit.png)、[`design/assets/style-03-editorial-atelier.png`](./design/assets/style-03-editorial-atelier.png)、[`design/assets/agent-study-ui-layout-icons-reference.png`](./design/assets/agent-study-ui-layout-icons-reference.png)

### 4. 架构规范与黑盒验收套件
- [`PROJECT.md`](./PROJECT.md)、[`TEST_INFRA.md`](./TEST_INFRA.md)、[`TEST_READY.md`](./TEST_READY.md)
- [`verification/run_e2e_suite.py`](./verification/run_e2e_suite.py) — 纯 Python 3 标准库四层端到端黑盒校验套件与对抗变异自检（`--self-test`）
