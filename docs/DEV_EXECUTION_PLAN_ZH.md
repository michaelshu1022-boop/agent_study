# AgentStudy（智能体研习社）开发执行路线图（P0 → P7）

- **项目名称**：`agent_study`（产品名：**AgentStudy / 智能体研习社**）
- **仓库地址**：`https://github.com/michaelshu1022-boop/agent_study`
- **锁定主视觉风格**：**新风格 A · `Arc 流体画框 × Raycast 极客命令台`**（`design/style-arc-raycast.{html,png}`）
- **双实机兼容与验证矩阵**：
  - **最低部署基线（Deployment Target）**：`IPHONEOS_DEPLOYMENT_TARGET = 17.0`（`iOS 17.0 / iPadOS 17.0+`，`TARGETED_DEVICE_FAMILY = "1,2"`，Swift 6 严格并发）
  - **API 渐进门控写法说明**：代码中统一使用 `#available(iOS 18.0, *)` 与 `#available(iOS 26.0, *)` 判定系统能力，在 `iOS 26.2` 实机上自动完整启用全部 iOS 26 特性，在 `iPadOS 17.7` 老设备上自动走原生 iOS 17 降级路径（零运行时符号崩溃）。
  - **老设备实机标杆**：**iPad Pro 10.5"（2017，A10X / 4GB RAM，实机系统 `iPadOS 17.7`）** — 实体 Touch ID `0pt` 底安全区、Split View & Slide Over、外接键盘 `⌘K`/`Space`、无灵动岛降级
  - **旗舰实机标杆**：**iPhone 17（A19 / 8GB RAM，实机系统 `iOS 26.2`）** — `402×874 pt`、灵动岛 4 态、Always-On Display、StandBy、Action Button、液态玻璃渐进增强
- **工程质量三大本地技能护栏**：`.agents/skills/swift-software-engineering`（单向 DAG + 文件 `150–400` 行目标 / `>650` 行失败 / `body <= 80` 行 + JSON 数据解耦）、`.agents/skills/swiftui-design-skill`（反 AI 廉价感 + 五维 `>= 8/10` 高标）、`.agents/skills/swiftui-pro`（`@MainActor @Observable` + Swift 6 + 两级 `#available` + 全量无障碍）。

---

## 世界级工作室质量宪章（Apple Design Award 验收标准 · 每阶段强制执行）

从 `P0` 到 `P7` 的每一个阶段，均须同时满足以下五条硬性工艺标准，不达标不进入下一阶段：

1. **极致稳定性（Stability）**：Swift 6 严格并发零数据竞争告警；单向依赖 DAG 零循环引用；所有本地 JSON 解码具备容错与清晰降级态（不因单条数据缺失闪退）；系统扩展严格零 Lottie / 零 UIKit，内存稳守 `< 24 MB`（安全低于 Apple `30 MB` Jetsam 强杀线）。
2. **满帧流畅性（120Hz Fluidity）**：针对 120Hz ProMotion 屏幕优化渲染路径——所有 JSON 解码、倒排索引与 FSRS 计算均置于后台 `actor` 执行；高频手势与动画状态严格下沉至叶子视图，严禁污染根 `@Observable` 导致整树重绘；界面静止态 CPU 占用 `0%`。
3. **高定 UI 质感（Editorial & Spatial Craft）**：忠实落地 **`Arc 流体画框 × Raycast 极客命令台`** 视觉语言——9 大世界柔和流体画框包裹高对比悬浮卡片、8pt 精准空间栅格、同心圆角、Display P3 双模校准色（零纯黑 `#000000`、零廉价紫蓝霓虹）、五维设计评审目标 **`>= 8/10`**。
4. **丝滑物理动效（Kinetic UX Polish）**：全应用统一有阻尼感的物理弹簧曲线与 `.sensoryFeedback()` 触觉节奏；动效服务于空间因果关系（切世界画框流体换色、微课卡片轻压下沉、底栏与抽屉跟手回弹），并 100% 尊重 `accessibilityReduceMotion` 零眩晕降级。
5. **零歧义高质感中文文案（Precision Copywriting）**：面向用户的每一句标题、按钮、状态标签与提示语都必须**表意单一、直白利落、零机翻腔、零概念混淆**——区分“术语原名（等宽标注）”与“通俗人话解释”，绝不出现含糊其辞或自相矛盾的描述。

---

## 阶段总览（P0 → P7）

| 阶段 | 阶段名称 | 核心交付物 | 关键验收门禁（DoD） |
| :--- | :--- | :--- | :--- |
| **`P0`** | 工程脚手架、双端基线与 `Arc × Raycast` 设计底座 | 双 Target 工程（`AgentStudy` + `AgentStudyWidget`）、`SharedDesignTokens`、9 世界 Arc 空间色、`DesignSystem`、`Models`、JSON 加载器 | `iOS 17.0` 基线 + `iOS 26.2` SDK 零警告编译；两台真机冷启动进入导航壳且 Split View 不丢状态 |
| **`P1`** | 核心学习闭环 MVP + Act I 首批 2 支柱（14 节） | 9 界星图、5 文件微课阅读器、随身手账库、`⌘K` 全局命令台、`mcp.json` + `skills.json` | 完整走通“选世界 → 微课 → 练习 → 温柔拆解 → 铸卡 → `⌘K` 秒搜”；单文件全 `<= 400`L |
| **`P2`** | 协议与外骨骼交互靶场 + World 03–06（28 节） | 毒 Schema 揪凶、A2A 8 态模拟器、Harness 6 步轨迹重放器、`a2a` / `agent-harness` / `multi-agent` / `frontier-topics` JSON | 全部协议状态机与判题器单元测试 100% PASS；累计 6 支柱 42 节闭环 |
| **`P3`** | 生产框架与求职实战 + World 07–09（21 节，63 节封板） | `react-loop-langgraph` / `pi-deepseek-harness` / `career-interview-arena` JSON、9 维与 `L0–L3` 求职雷达、4 道手撕题与 SCORE 演练 | 11/11 课程 JSON 解码测试全绿；63 节微课与 63 张手账卡零硬编码文本 |
| **`P4`** | FSRS 间隔复习、3D 闪卡、30s 急诊室与本地持久化 | SwiftData 持久化、`FSRSScheduler`、火花护盾自动挡刀、3D 翻卡 + 30 秒急诊台 | FSRS 演化、跨日护盾、每日封顶单测全绿；全离线可用 |
| **`P5`** | 主 App `LottieMotionKit` 定制动效与定制工坊（轨道 A） | 隔离封装 `airbnb/lottie-spm >= 4.6.1`、5 套纯矢量 `.lottie`（`<= 45 KB`）、`CustomizationStudio` | iPad Pro 10.5" 4GB 内存无泄漏（缓存 `<= 12`）；静止态 0% CPU；五维设计评审全 `>= 7/10` |
| **`P6`** | 定制 6 家族小组件 + iPhone 17 (`iOS 26.2`) 灵动岛 + iPadOS 17.7 降级（轨道 B） | `AgentStudyWidget` 6 尺寸 + `AppIntent` + `ControlWidget`、4 态×4 场景灵动岛、iPad 悬浮伴学胶囊 | 扩展零 Lottie/UIKit 链接；内存 `< 24 MB`；载荷 `<= 2.5 KB`；双真机实测全通 |
| **`P7`** | 双真机打磨、无障碍与性能压测、六步发布前门禁 | `iPadOS 17.7` + `iOS 26.2` 全场景回归、`AX5`/VoiceOver/Reduce Motion、六步提交前门禁全量签收 | `check_swift_sizes.py --strict-all` PASS；零 Swift 6 并发告警；法医级测试零作弊 |

---

## 分阶段详细执行方案

### P0：工程脚手架、双端基线与 `Arc × Raycast` 设计底座
- **目标**：搭好不可破坏的单向依赖 DAG、双 Target 工程边界与统一视觉底座，确保后续业务零返工。
- **核心任务**：
  1. **工程结构与双 Target 配置**：使用 XcodeGen (`project.yml`) 或原生 Xcode 工程建立 `AgentStudy`（主 App）与 `AgentStudyWidget`（WidgetKit + ActivityKit 扩展，`APPLICATION_EXTENSION_API_ONLY = YES`），配置 App Group（如 `group.com.agentstudy.shared`），`IPHONEOS_DEPLOYMENT_TARGET = 17.0`，开启 Swift 6 Strict Concurrency；仅在主 App 引入 `airbnb/lottie-spm`（`>= 4.6.1`）。
  2. **双模共享令牌层（`AgentStudy/SharedDesignTokens/`）**：落地 `Assets.xcassets` 20 个核心色集 + **9 大世界 Arc 流体空间色（`WorldSpaceTheme`）**，通过纯 SwiftUI `SharedDesignTokens` 暴露（零 `UIColor` / 零 `UIKit`）。
  3. **`Arc × Raycast` 设计系统组件（`AgentStudy/DesignSystem/`）**：落地 `ArcSpaceFrameContainer`（流体外框 + 悬浮纸卡/暗夜命令板）、`CraftBlockCardView`、`RaycastSquircleIconView`（6 枚精工圆角图标）、`CommandBarTriggerView`（顶部 `⌘ 搜协议/报错/面试题…` 入口）。
  4. **自适应双端根壳（`AgentStudy/App/`）**：基于 `@Environment(\.horizontalSizeClass)` 搭建 iPhone `NavigationStack` + 底部 4 栏（`iOS 17` `.tabItem` 回退 + `#available(iOS 18.0, *)` `Tab` + `#available(iOS 26.0, *)` `.tabBarMinimizeBehavior`）与 iPad `NavigationSplitView`，**导航与会话状态提升至尺寸类分支之上**，保障 iPad Pro 10.5" Split View 缩放零丢状态。
  5. **纯值领域模型与 JSON 仓库（`Models/` + `Services/`）**：定义 `CurriculumManifest`、`MicroChapter`、`CraftBlock`、`QuizChallenge`、`FlashcardItem`、`StudySessionAttributes`（含 `worldSpaceThemeID`，序列化 `<= 2.5 KB` 单测）及异步 `CurriculumRepository`。
- **P0 验收标准**：
  - `xcodebuild` 在 `iOS 17.0` 部署目标与 `iOS 26.2` SDK 下双 Target 零错误、零 Swift 6 并发告警；
  - `check_swift_sizes.py --strict-all` 全绿；
  - `otool -L` / 依赖检查确认 `AgentStudyWidget` 零 `Lottie`、零 `UIKit` 链接。

### P1：核心学习闭环 MVP + Act I 首批 2 支柱（World 01–02，14 节微课）
- **目标**：最快跑出可天天上手刷的真学习闭环，验证 Duolingo 节奏 × Craft 手感 × Raycast 检索。
- **核心任务**：
  1. **`Features/PathMap/`（9 界星图）**：实现世界切换器（切换时同步更新 Arc 流体空间画框色）、蜿蜒踏脚石节点（已通关 / 当前焦点 / 预览态）、低焦虑研习火花与护盾顶栏。
  2. **`Features/MicroLesson/`（5 文件绿地拆解）**：落地 `MicroLessonRunnerView`、`CraftContentBlockCardView`、`DualPerspectivePayloadCardView`（`[人类 UI]` ↔ `[模型 JSON]` X 光切换）、`ProgressiveDisclosureDrawerView`、`MicroLessonTakeawaySheetView` 与 `MicroLessonSessionStore`。
  3. **`Features/CraftDeck/`（随身手账库 + Raycast `⌘K` 命令台）**：支持毫秒级预建索引搜索手账卡、标签筛选、`[极简人话版]` ↔ `[标准协议报文版]` 翻转；在 `iPadOS 17.7+` 原生绑定 `.keyboardShortcut("k", modifiers: .command)` 与 `⌘1`–`⌘5`。
  4. **首批真实课程数据**：落地 `curriculum-manifest.json`、`mcp.json`（World 01，`1.1–1.7`）、`skills.json`（World 02，`2.1–2.7`）与首批 `flashcards.json`。
- **P1 验收标准**：
  - 端到端走通 `MCP 1.7 工具投毒` 全流程并铸造手账卡 `#07`，按 `⌘K` 秒搜 `isError` / `SKILL.md` 即刻命中；
  - 零硬编码长文案进 `.swift`；全部视图 `var body <= 80` 行、单文件 `<= 400` 行。

### P2：硬核交互靶场与核心协议支柱（World 03–06，28 节微课）
- **目标**：交付差异化壁垒最高的协议/状态机/外骨骼微交互实验引擎，彻底区别于普通背题软件。
- **核心任务**：
  1. **`InteractiveLabs/` 核心引擎与 `Features/PracticeLab/`**：
     - **协议报文拼装器**：免打字词条胶囊点选拼装 JSON-RPC / `SKILL.md` / `AgentCard`；
     - **毒 Schema & Diff 揪凶器**：逐行点选隔离恶意 `description` 或被篡改单测；
     - **A2A 八态 `Task` 模拟器**：完整覆盖 8 态、`/.well-known/agent-card.json` + v0.2 兼容、`completed` 终态强发触发 `terminal-is-final` 柔和回弹与 `contextId` 续单；
     - **Harness 6 步轨迹解剖台**：轨迹拖动轴 + 3 枚外骨骼护栏开关（8 组合因果真值表）+ 轨迹重放（游标状态局部化至叶子视图，避免高刷卡顿）；
     - **零红心惩罚半屏拆解抽屉（`CoachingFeedbackSheetView`）**：三段式“老兵拆招”+ SF Symbols + 语义色 + `.sensoryFeedback()`。
  2. **Act I–II 剩余 4 支柱数据**：落地 `a2a.json`、`agent-harness.json`、`multi-agent.json`、`frontier-topics.json`（累计 6 支柱 42 节微课 + `#01–#42` 手账卡）。
- **P2 验收标准**：
  - 所有协议状态机与判题器均由纯 `Sendable` 引擎驱动并通过 100% 单元测试；
  - iPad Pro 10.5" (`iPadOS 17.7`) 120Hz 拖动轨迹轴无掉帧。

### P3：生产框架与初中级 Agent 开发工程师求职实战（World 07–09，21 节，63 节全量封板）
- **目标**：把产品从“协议科普”升级为“能带去面试拿初中级 Agent 工程师 Offer 的实战训练营”。
- **核心任务**：
  1. **Act III 3 份高密度课程 JSON**：
     - `react-loop-langgraph.json`（World 07：`ReAct` 闭环与停止序列、`Loop Engineering` 停机契约与 KV-Cache 前缀、`LangGraph v1.x` `StateGraph`/`PostgresSaver`/`interrupt()` 副作用防坑）；
     - `pi-deepseek-harness.json`（World 08：`PiAgent` 4 工具极简闭环与 `/tree` 会话树、`DeepSeek Harness` `reasoning_content` 续传与 DSML 泄漏修复）；
     - `career-interview-arena.json`（World 09：初中级 `L1–L2` 岗位能力树、成本账本与 `Pass^k` 评测、3 阶作品集路线、4 道手撕 Live Coding 题、SCORE 系统设计 + STAR 翻车复盘）。
  2. **专项交互扩展与求职能力雷达**：在 `PracticeLab` 补充 LangGraph 断点重放 / DeepSeek `reasoning_content` 排错 / 4 道手撕 Live Coding 积木拼装，并在个人页交付 **9 维能力雷达 + `L0–L3` 求职就绪度看板**。
- **P3 验收标准**：
  - 11/11 课程 JSON 一次性全量解码单测通过，63 节微课与 `#01–#63` 手账卡 100% 对齐设计方案。

### P4：FSRS 间隔复习引擎、3D 闪卡、30s 急诊室与本地持久化
- **目标**：落地长期记忆留存闭环与零焦虑日常习惯机制。
- **核心任务**：
  1. **本地持久化（`Services/PersistenceStore.swift`）**：基于 SwiftData 存储学习进度、已解锁手账卡、FSRS 卡片状态、研习火花与护盾库存（全离线，零强制登录）。
  2. **FSRS 调度引擎（`Services/FSRSScheduler.swift`）**：实现 `1d → 3d → 7d → 21d → 60d` 稳定性演化、首触信心胶囊（`10分钟后重来` / `3天后巩固` / `14天后刻进DNA`）、每日防积压封顶（`5 张闪卡 + 1 局急诊`）与周末/发版日自动消耗《火花护盾》。
  3. **闪卡与急诊室 UI（`Features/ReviewStreak/`）**：物理阻尼 3D 翻卡（`Reduce Motion` 自动切 `0.18s` 淡入，iPad 支持 `Space` 翻卡）+ 30 秒暴走 Agent 急诊室（支持无障碍关闭倒计时压力）。
- **P4 验收标准**：
  - FSRS 演化、护盾自动挡刀、防积压封顶 100% 单元测试覆盖；开启飞行模式可完整使用全部功能。

### P5：主 App `LottieMotionKit` 定制动效与定制工坊（轨道 A）
- **目标**：在不破坏性能与老设备内存的前提下，赋予页面顶级的定制矢量动效与质感。
- **核心任务**：
  1. **隔离封装 `AgentStudy/LottieMotionKit/`**：全仓唯一允许 `import Lottie` 的模块；默认 `.coreAnimation` 渲染引擎、使用 iOS 17.0 原生 `Color.resolve(in:)` 动态映射浅色/暗色与 Arc 空间色（零 `UIColor`、避开 `GradientValueProvider` 黑屏坑）、强制 `LRUAnimationCache <= 12` 适配 iPad Pro 10.5" 4GB 内存。
  2. **5 套纯矢量 `.lottie` v2 资产**：制作并接入 `mastery_stamp.lottie`（`<= 45 KB`）、`streak_flame.lottie`（`<= 25 KB`）、`shield_crystallize.lottie`（`<= 30 KB`）、`packet_flow.lottie`（`<= 35 KB`）、`clinic_diagnosis.lottie`（`<= 30 KB`），`0` 内嵌 PNG，开启 `accessibilityReduceMotion` 时直接定格 `"reducedMotion"` 静态关键帧。
  3. **应用内定制工坊（`Features/CustomizationStudio/`）**：实时预览 9 界空间皮肤、6 家族小组件与 4 态灵动岛，点击同步写入 App Group 配置 JSON 并节流刷新 `WidgetCenter`。
- **P5 验收标准**：
  - iPad Pro 10.5" (A10X / 4GB) 连续切换动效无内存飙升，静止页 CPU `0%`；
  - `swiftui-design-skill` 五维评审全部界面 `>= 7/10`。

### P6：定制 6 家族小组件 + iPhone 17（`iOS 26.2`）专属灵动岛 + iPadOS 17.7 优雅降级（轨道 B）
- **目标**：打通系统级高黏性触点，把 `Arc × Raycast` 风格无缝延伸到桌面、锁屏与灵动岛。
- **核心任务**：
  1. **6 家族定制小组件（`AgentStudyWidget/`）**：
     - `systemSmall`（火花 + 金句卡）、`systemMedium`（交互翻卡 + `⌘K` 快捷搜手账样式）、`systemLarge`（每日作战台）、`accessoryCircular` / `accessoryRectangular` / `accessoryInline`（锁屏组）；
     - 接入 `FlipFlashcardIntent`、`NextFlashcardIntent`、`CheckOffDailyGoalIntent`（iOS 17.0+ 交互式小组件）；
     - `#available(iOS 18.0, *)` 适配 Tinted 着色模式与 iPhone 17 Action Button `ControlWidget`；`#available(iOS 26.0, *)` 适配 `iOS 26.2` 液态玻璃小组件渲染。
  2. **手机专属灵动岛（`AgentStudyLiveActivity`）**：
     - 覆盖 Compact（左翼空间渐变微标 + 右翼倒计时）/ Minimal / Expanded（Arc 流体渐变进度轨 + 2 枚 `LiveActivityIntent` 交互键）/ Lock Screen & StandBy（`<= 160 pt`，Raycast 命令式巡房卡）× 4 研习工作流；
     - 响应 iPhone 17 Always-On `@Environment(\.isLuminanceReduced)` 自动降亮停闪。
  3. **iPad Pro 10.5" (`iPadOS 17.7`) 优雅降级**：
     - 同一 `Activity<StudySessionAttributes>` 在锁屏呈献实时活动卡片与解锁横幅，并在主 App 内提供「悬浮伴学胶囊（In-App Floating Live Study Pill）」。
- **P6 验收标准**：
  - 扩展目标零 Lottie / 零 UIKit 链接，运行峰值内存 `< 24 MB`（安全低于 `30 MB` Jetsam 线），`StudySessionAttributes` 载荷实测 `<= 2.5 KB`；
  - 在 **iPhone 17 (`iOS 26.2`)** 灵动岛四态、StandBy、Always-On、Action Button 与 **iPad Pro 10.5" (`iPadOS 17.7`)** 桌面/锁屏组件全部实测通过。

### P7：双真机回归压测、无障碍验收与最终六步门禁（Hardening & Release QA）
- **目标**：确保代码可长期维护、双真机丝滑稳定、无任何隐藏技术债或合规漏洞。
- **核心任务**：
  1. **执行六步提交前硬门禁**：`check_swift_sizes.py --strict-all`、11 份 JSON 完整性校验、单向 DAG 与零 Lottie 扩展二进制审计、`swiftui-pro` 十一维静态扫描、`swiftui-design-skill` 反 AI Slop 七问与五维评审、防作弊法医级全套单元测试回归。
  2. **无障碍与极端环境走查**：Dynamic Type `AX5` 零截断、`accessibilityReduceMotion` 全程零眩晕、VoiceOver 图标按钮中文朗读、色盲三通道编码复核。
  3. **两台目标真机实测签收**：
     - **iPad Pro 10.5"（`iPadOS 17.7`）**：Split View 1/3–1/2–2/3 实时拖动不丢答题状态、外接键盘 `⌘K`/`⌘1..5`/`Space`、120Hz ProMotion 帧率与 4GB 内存稳定；
     - **iPhone 17（`iOS 26.2`）**：灵动岛四态切换、`iOS 26.2` 液态玻璃（`.glassEffect`）与底栏折叠细节、Always-On 暗化、StandBy、Action Button 一键启动急诊室。
- **P7 验收标准**：
  - 零崩溃、零 Swift 6 并发警告、零超限巨石文件、双真机全项签收，可随时打 TestFlight 或真机长期安装使用。
