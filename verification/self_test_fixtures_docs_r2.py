from __future__ import annotations

R2_WORLDS_07_09_SECTIONS: list[str] = [
    "### 世界七：循环与图引擎岛（ReAct、Loop Engineering 与 LangGraph v1.x）",
    "#### 7.1 ReAct 核心闭环（Thought -> Action -> Observation）与停止序列防幻觉陷阱",
    "说白了，**ReAct**（Reasoning + Acting）就是让大模型一边自言自语拆解思路（`Thought`），一边伸手调工具干活（`Action`），再看真实返回结果（`Observation`）决定下一步。"
    "新手最容易翻车的鬼打墙大坑是忘记配置 `stop sequence`（停止序列）：模型会自问自答脑补伪造一段 `Observation:` 抢答交卷，直接把幻觉当成事实继续往下跑！",
    "#### 7.2 ReAct 家族范式选型：ReWOO、Plan-and-Execute 与 Reflexion",
    "单步 ReAct 每调一次工具就要重跑一轮大模型，串行延迟高还烧钱；因此演进出三大流派：先一次性排好完整依赖图再并发拉数据的 **ReWOO**、"
    "先列总蓝图再逐步分派执行的 **Plan-and-Execute**（规划-执行），以及靠自我批改复盘历史翻车教训的 **Reflexion**（反思循环）。",
    "#### 7.3 Loop Engineering（循环工程）四大停机契约与死循环熔断器",
    "真正上线跑生产，靠的不是祈祷模型自觉收手，而是硬核 **Loop Engineering（循环工程）**四大停机契约（Stop Contract）："
    "① 最大步数上限（`max_steps`）；② Token 与美元成本预算红线（budget/cost）；③ 单轮与全局超时熔断（timeout）；"
    "④ 重复动作鬼打墙检测（**Doom-Loop Breaker** 死循环熔断器）加确定性校验与 HITL 人工升级，防止 Agent 原地转圈烧钱。",
    "#### 7.4 长循环上下文工程：Manus KV-Cache 前缀稳定法则与 Ralph Wiggum 外层刷新循环",
    "长任务省钱提速的核心秘密藏在 **Manus KV-Cache 前缀稳定性（Prefix Stability）**：系统提示词绝不塞秒级变动的时间戳，历史记录严格只追加（append-only），"
    "动态增删工具改为状态掩码（mask）而非改写前面定义，避免前缀失效引发缓存雪崩；当单次上下文实在太脏时，启动 **Ralph Wiggum** 新鲜上下文外层循环（Fresh-Context Outer Loop），"
    "靠外部磁盘文件交接状态，每一轮都像满血重启般清爽干活。",
    "#### 7.5 LangGraph v1.x 状态图核心：StateGraph、Reducer 与 create_agent",
    "**LangGraph** v1.x 把控制流显式画成有向状态图（`StateGraph`），靠类型化 State 与归约器（Reducer：`add_messages` 追加消息、`Overwrite` 覆盖重置、`RemoveMessage` 精准瘦身）管控每一拍状态演进；"
    "快速搭标准循环用高层 `create_agent`，需要精准条件分支与状态编排时直接落回 `StateGraph` 或 Functional API（`@entrypoint` / `@task`）。",
    "#### 7.6 持久化时间旅行与人机审批：PostgresSaver、interrupt() 重放陷阱与 Command(resume)",
    "生产级持久化依靠 `PostgresSaver` Checkpointer 把每一步快照落库，支持 Time-Travel（时光倒流回滚重跑）；"
    "高危审批节点调用 `interrupt()` 挂起等待人类通过 `Command(resume=...)` 恢复。千万牢记 **interrupt() 重放（Replay）副作用陷阱**："
    "恢复时会从当前节点开头重新执行一遍，节点内任何发邮件扣款等外部副作用必须做好幂等（Idempotency）或拆分到独立节点，绝不能重复扣两次钱！",
    "#### 7.7 并发流式与 v1.1 recursion_limit=10007 失控陷阱",
    "用 `Send` 原语优雅实现 Map-Reduce 动态并发扇出，结合 7 种 `stream` 流式输出模式实时推送 Token 与节点状态；"
    "同时严防 LangGraph v1.1 的经典烧钱陷阱：默认 `recursion_limit` 从早年保守值一路放宽到 `10007`（或未显式收紧上限），"
    "若漏配显式 `recursion_limit` 与预算熔断器，一个死循环节点就能一夜之间把账单刷爆！",
    "",
    "### 世界八：极简与推理外骨骼岛（PiAgent 与 DeepSeek Harness）",
    "#### 8.1 PiAgent 极简内核：不到 1000 Token 提示与四把瑞士军刀（read / write / edit / bash）",
    "看腻了动辄几万行抽象层的臃肿框架？**PiAgent**（源自 `badlogic/pi-mono`，演进至 `earendil-works/pi` 1.0）反其道而行之："
    "用不到 `<1000` tokens 的极薄系统提示，加上仅仅 4 个核心工具——`read`、`write`、`edit`、`bash`——就能干翻绝大多数复杂编码任务，把上下文空间全留给真实代码和思考。",
    "#### 8.2 模块化栈、Pi Durable 与 JSONL /tree 树状分叉回溯",
    "PiAgent 坚持清晰模块化分层，配合 **Pi Durable** 持久化引擎与追加式 **JSONL `/tree`** 树状会话存储："
    "做实验走岔路不用重头再来，直接敲 `/tree` 回到三步前的健康分支节点另开一条时间线，连带上下文干干净净零污染。",
    "#### 8.3 进程内 TypeScript Extensions 与 Codemode MCP",
    "不同于到处起独立子进程的笨重插件体系，PiAgent 通过进程内 **TypeScript Extensions** 挂钩生命周期事件实现零开销定制；"
    "面对海量工具撑爆上下文的难题，引入 **Codemode MCP** 思路，让模型写极短脚本按需组合工具调用，既瘦身又保精度。",
    "#### 8.4 OpenClaw SDK 嵌入、多租户安全边界与 Pi vs LangGraph 工程权衡",
    "团队可以把 PiAgent 当作嵌入式 **OpenClaw SDK** 塞进自有产品，但上线前务必盯死安全红线：`bash` 工具天然具备系统执行权限，"
    "在**多租户（Multi-Tenant）**场景下绝不能裸跑，必须套上强隔离容器沙箱防逃逸！选型权衡对比（Pi vs LangGraph）："
    "极简本地编码与快速原型首选 PiAgent；复杂企业审批流、可审计图状态机与跨团队持久编排则选 **LangGraph**。",
    "#### 8.5 DeepSeek Harness 推理外骨骼：V3.2 -> V4 的 reasoning_content HTTP 400 铁律",
    "接入 **DeepSeek Harness**（覆盖 V3.2 至 V4 推理模型）时，最隐蔽的断片地雷就是 `reasoning_content` 生命周期管理："
    "在**同一轮工具调用循环内**必须原样保留回传 `reasoning_content` 维持思维链连贯；一旦进入**下一轮新用户提问**，"
    "必须彻底剥离清空上一轮的 `reasoning_content`，否则 API 当场甩你一个冷冰冰的 **HTTP 400** 报错！",
    "#### 8.6 DeepSeek 硬盘上下文缓存、滑动窗口前缀法则与 defer_loading",
    "**DeepSeek** 的 **Context Caching on Disk**（硬盘上下文缓存）按前缀分块命中计费，配合滑动窗口前缀单位法则（如 `64 tokens` 对齐前缀稳定），"
    "大幅砍掉重复长上下文开销；遇到上百个工具定义时，结合 **`defer_loading`**（延迟加载）按需唤醒工具 Schema，既省 Token 又稳缓存命中率。",
    "#### 8.7 strict: true 约束子集、DSML 原始泄漏兜底修复与 1,800+ 合成训练外骨骼",
    "开启 `strict: true` 严格结构化输出时要避开 JSON Schema 受限子集（如 `additionalProperties` 校验限制）；"
    "若偶发底层 **DSML** 原始标记泄漏到正文，外骨骼必须内置容错降级解析兜底修复（fallback repair）；"
    "深究其背后，DeepSeek V3.2/V4 正是通过超过 `1,800+` 套合成训练外骨骼（Synthetic Training Harnesses）千锤百炼出强悍的真实工具泛化力。",
    "",
    "### 世界九：就业实战演武场（初中级 Agent 开发工程师求职与面试实战）",
    "#### 9.1 初中级 Agent 开发工程师（0–3 年）L0–L3 能力雷达矩阵",
    "面向立志成为 **初中级 Agent 开发工程师（Junior-to-Mid Agent Development Engineer，0–3 年）** 的求职者，绝不画饼不吹牛（严禁任何包分配或三天速成之类的营销噱头）："
    "我们拆出清晰可量化的 **L0–L3 能力雷达**——L0 只会调 API 写提示词，L1 熟练驾驭 MCP/Skills/ReAct 协议工具，"
    "L2 掌握 Loop Engineering、LangGraph、PiAgent、DeepSeek Harness 与评测体系，L3 具备生产可观测性、缓存成本优化与安全兜底实战力。",
    "#### 9.2 五路框架选型决策树（5-Way Framework Decision Tree）",
    "面试官最爱问为什么选这个框架而不是背八股！掌握**五路框架决策树**："
    "① 简单确定链路直接**零框架裸写（Zero-Framework）**；② 单体探索闭环用轻量 **ReAct**；③ 复杂审批与持久化状态图上 **LangGraph**；"
    "④ 极简编码与嵌入式扩展选 **PiAgent**；⑤ 跨组织黑盒协作或多角色并行再启用 **MCP + A2A / Multi-Agent**。",
    "#### 9.3 生产可观测性与 Token / Cache 成本核算",
    "把原型变成生产系统必须盯死 **Observability（可观测性）**：打通 OpenTelemetry / LangSmith / Langfuse 全链路 Trace 与 Span 延迟剖析（P95/P99），"
    "精细核算单次任务 Token 消耗、KV Cache 缓存命中率与重试放大倍数，算清每一笔账不让老板背锅。",
    "#### 9.4 告别凭感觉肉眼看：Golden Dataset 黄金评测集 + 确定性断言 + LLM-as-Judge",
    "别再靠肉眼刷两条对话就喊效果不错！构建真枪实弹的工程化评测体系：沉淀覆盖边界与回归用例的 **Golden Dataset（黄金评测集）**，"
    "先跑零成本 **Deterministic（确定性）** Schema/工具调用断言门禁，再用校准防偏置的 **LLM-as-Judge** 裁判量化通过率，每次改提示词都有数据说话。",
    "#### 9.5 三大简历级进阶实战作品集（3 Progressive Resume-Ready Capstones）",
    "按阶梯打磨三个能写进 GitHub 作品集与简历的硬核项目（Capstone），每个项目附架构图、P95 延迟与 Token/Cache 成本复盘及 Eval 通过率报告："
    "① **Zero-Framework Debugger**（零框架 ReAct 调试器，含 stop-sequence 与死循环熔断）；"
    "② **LangGraph HITL Ops Agent**（带 `PostgresSaver` 与 `interrupt()` 审批的生产运维助手）；"
    "③ **Pi SDK Extensible Harness**（基于 PiAgent/DeepSeek Harness 的可扩展外骨骼与离线评测台）。",
    "#### 9.6 四大初中级现场手撕代码题（4 Live Coding Drills）",
    "真枪实弹演练面试高频上机白板手撕代码（Live Coding）："
    "① 手写带 stop-sequence 与步数熔断的 ReAct 控制循环；② 修复 `stdio` MCP Server `stdout` 帧污染 Bug；"
    "③ 修复 LangGraph `interrupt()` 重放重复扣款幂等缺陷；④ 实现 DeepSeek 跨轮 `reasoning_content` 剥离与死循环拦截器。",
    "#### 9.7 SCORE + STAR 面试演武场与系统设计追问拆招",
    "用 **SCORE**（Scope/Constraint/Observability/Reliability/Eval）框架应对 Agent 系统设计白板追问，"
    "用 **STAR** 结构讲清自己在三个实战作品集里如何排查翻车事故、压低 Token 成本并把评测通过率拉升到生产级水准。",
]

R2_DUAL_DEVICE_AND_DUAL_TRACK_SECTIONS: list[str] = [
    "",
    "## 七、双设备跨代兼容规范（iPad Pro 10.5\" @ iPadOS 17.7 + iPhone 17 @ iOS 26）",
    "- **最低部署基准（Deployment Target）**：从第一轮的 `iOS 18.0+` 正式下调至 **`iOS 17.0 / iPadOS 17.0+`**（`IPHONEOS_DEPLOYMENT_TARGET = 17.0`，`TARGETED_DEVICE_FAMILY = \"1,2\"`，Swift 6 严格并发），全面覆盖新老两代双设备学习场景。",
    "- **老设备目标：iPad Pro 10.5\"（2017）**：搭载 `A10X Fusion` 芯片与 `4 GB RAM`，`2224×1668` @2x（`1112×834 pt` 横屏 / `834×1112 pt` 竖屏），120Hz ProMotion，经典 **Touch ID Home 键**（底部 `0pt` 安全区无 Home Indicator），最高止步 **iPadOS 17.7**。支持经典 **Split View / Slide Over 分屏**（通过 `horizontalSizeClass` `.compact` 与状态提升 state hoisting 避免分屏拖动丢进度），诚实标注该机型**不支持 Stage Manager 台前调度，且无灵动岛（NO Dynamic Island）**。",
    "- **新旗舰目标：iPhone 17（2025）**：搭载 `A19` 芯片与 `8 GB RAM`，6.3 英寸 `2622×1206` @3x（`402×874 pt`），1–120Hz ProMotion 全天候显示（Always-On Display），配备 **Dynamic Island 灵动岛**（顶部 `safeAreaInset` 安全区避让）、Action Button 与 Camera Control，预装 **iOS 26**。",
    "- **双层 `#available` 渐进增强阶梯与 iOS 17.0 基线兜底**：",
    "  - `iOS 17.0` 基线全量可用：`@Observable`、`NavigationStack`、`NavigationSplitView`、`TabView` + `.tabItem`、`SwiftData`、`TipKit`、`PhaseAnimator`、`KeyframeAnimator`、`.symbolEffect`、`.contentTransition(.numericText())`、`Color.resolve(in:)`、`@Entry`、交互式 `WidgetKit`（`Button(intent:)` / `.invalidatableContent()`）与 `ActivityKit` 锁屏实时活动。",
    "  - `#available(iOS 18.0, *)` 渐进增强：`Tab` / `TabSection` / `.tabViewStyle(.sidebarAdaptable)`、`ControlWidget`（Action Button 快捷启动）、`MeshGradient`、`.navigationTransition(.zoom)`、`Image.widgetAccentedRenderingMode(_:)` 与 `.toolbarVisibility(_:for:)`，老系统优雅回退基线方案。",
    "  - `#available(iOS 26.0, *)` 旗舰增强：`.glassEffect(_:in:)`、`GlassEffectContainer`、`.safeAreaBar()`、`ConcentricRectangle()` 与 `.tabBarMinimizeBehavior(.onScrollDown)`，在 iPadOS 17.7 上安全降级为校准暖纸/炭黑卡片材质。",
    "",
    "## 八、诚实“一源双轨”定制页面 UI、Lottie 动效、定制小组件与手机灵动岛规范",
    "- **共享单一源头（Single Source）**：跨主 App 与扩展共享纯 SwiftUI 扩展安全的 `SharedDesignTokens` 与同一份矢量主稿。",
    "- **轨道 A — 主 App 定制页面 UI 与 `LottieMotionKit`（仅限主 App / MAIN APP ONLY）**：",
    "  - 引入唯一受控第三方依赖 `https://github.com/airbnb/lottie-spm.git`（`lottie-ios >= 4.6.1`，Apache-2.0）。",
    "  - 资产 hygiene 红线：统一采用 `.lottie` v2 纯矢量格式，单包 `<= 40–45 KB`，**严禁嵌入任何位图 PNG（0 embedded PNGs）**；默认 `RenderingEngineOption.automatic`（CoreAnimation 优先硬件加速），通过 `ColorValueProvider` + `color.resolve(in:)` 实时绑定浅色/深色语义令牌；开启 `accessibilityReduceMotion`（减弱动态效果）时自动回退至对应静态关键帧（static keyframe fallback）；在 A10X `4 GB` 机型上限制内存缓存上限 `<= 12` 枚。",
    "  - 五大定制核心 Lottie 动效槽位：`mastery_stamp`（通关钢印）、`streak_flame`（研习火花）、`shield_crystallize`（护盾结晶）、`packet_flow`（协议封包粒子流）、`clinic_diagnosis`（急诊脉搏诊断），并在主 App 内提供**组件与灵动岛定制工作室（Customizer Studio）**实时预览皮肤与动效。",
    "- **轨道 B — 系统扩展 `AgentStudyWidget` 与 `AgentStudyLiveActivity`（ZERO Lottie / ZERO `UIViewRepresentable` 铁律）**：",
    "  - **严禁在 `AgentStudyWidget`、`AgentStudyLiveActivity`、WidgetKit 或灵动岛扩展中引入、运行或嵌入 `Lottie`、`LottieView`、`LottieMotionKit` 或 `UIViewRepresentable`**！扩展层坚持 100% 纯 SwiftUI 定制卡片与导出矢量静态关键帧徽章，严守 Apple 系统资源红线：**`~30 MB` Jetsam 内存上限**、**`4 KB`（安全目标 `<= 2.5 KB`）ActivityKit 载荷上限**、**`<= 160 pt` 锁屏卡片高度**、**`8h` 活跃 / `12h` 锁屏最长寿命**、**`<= 2s` 数据更新过渡动效**（由 SpringBoard 原生驱动 `Text/ProgressView(timerInterval:)`、`.contentTransition(.numericText())`、`.symbolEffect`、`.invalidatableContent()`）与 **`40–70/day` 时间线刷新预算**。",
    "  - **全 6 种定制小组件族（Custom Widgets）**：完整覆盖桌面 `systemSmall`（小号研习火花卡）、`systemMedium`（中号微课进度与 FSRS 翻卡）、`systemLarge`（大号九大世界雷达与每日急诊），以及锁屏 `accessoryCircular`（圆形掌握度环）、`accessoryRectangular`（矩形闪卡速览）与 `accessoryInline`（行内倒计时），支持 `AppIntent` 交互翻卡与 iOS 18+ **Tinted / Accented 着色模式（`widgetAccentedRenderingMode`）**及 **StandBy 待机显示**。",
    "  - **手机专属灵动岛（Phone-Specific Dynamic Island）4 形态 × 4 学习工作流**：基于 `ActivityKit` / `StudySessionAttributes` / `LiveActivityIntent` 精细定制 **Compact Leading/Trailing（紧凑双侧）**、**Minimal（极简圆标）**、**Expanded（长按展开）** 与 **Lock Screen & StandBy（锁屏与待机）** 四大形态，服务 `microLessonPomodoro`（3–5 分钟微课番茄钟）、`emergencyClinic30s`（30 秒急诊抢救倒计时）、`traceDebugRunner`（ReAct/LangGraph/PiAgent/DeepSeek 轨迹步进器）与 `dailyStreakRescue`（深夜研习火花护盾抢救）。",
    "  - **iPad Pro 10.5\"（iPadOS 17.7）优雅降级方案**：由于 iPad 无灵动岛硬件，系统自动将实时学习状态降级为**锁屏 Live Activity 卡片 + 解锁顶栏通知横幅**，并在主 App 底部常驻可折叠的**应用内悬浮学习胶囊（In-App Floating Live Study Pill）**，保证老设备学习节奏一秒不断档。",
]

R2_TONE_EXAMPLES: list[str] = [
    "> 16.【开场钩子·ReAct】别忘了给 ReAct 配 stop sequence 刹车片，不然模型会一边自问自答一边脑补假 Observation 自己给自己发满分奖状！",
    "> 17.【开场钩子·Loop】没有四大停机契约和死循环熔断器的 Loop Engineering，本质上就是一台通宵帮你刷爆 API 信用卡的自动碎纸机！",
    "> 18.【开场钩子·LangGraph】LangGraph 的 interrupt() 恢复时会从节点头重放一遍，把发邮件和扣款塞在同一个节点里，恭喜你直接喜提双倍背锅！",
    "> 19.【开场钩子·PiAgent】PiAgent 用不到 1000 token 和 read/write/edit/bash 四把螺丝刀就能干大活，给臃肿框架狠狠上了一堂瘦身课！",
    "> 20.【开场钩子·DeepSeek】调 DeepSeek Harness 时同轮工具调用记得原样带回 reasoning_content，换新问题必须清空剥离，不然 HTTP 400 当场教做人！",
    "> 21.【挑战题干·就业】面试官让你白板画五路框架选型决策树，别上来就背八股——先问清楚要不要持久化审批、需不需要多智能体隔离！",
    "> 22.【挑战题干·双设备】iPad Pro 10.5 寸还停在 iPadOS 17.7 没灵动岛，你打算怎么优雅降级成锁屏卡片加应用内悬浮学习胶囊？",
    "> 23.【答错反馈·Lottie】哎呀警报拉响！千万别把 Lottie 塞进 AgentStudyWidget 小组件和灵动岛扩展里，30 MB 内存红线一碰当场被系统一刀切掉！",
    "> 24.【答错反馈·Eval】只凭肉眼看两条输出就喊效果不错可不行，赶紧建好 Golden Dataset 黄金评测集加上确定性断言与 LLM-as-Judge 裁判！",
    "> 25.【复习提醒·灵动岛】iPhone 17 灵动岛正在疯狂闪烁火花抢救倒计时啦，三分钟刷完一节 LangGraph 微课就能续命今日连胜！",
]

R2_SKILL_GOV_SECTIONS: list[str] = [
    "",
    "## 五、第二轮（Round 2）双设备基准、诚实“一源双轨”与 6 大冲突裁决扩展",
    "3. **冲突 #3（更新）最低部署基准与双层 `#available` 阶梯（iOS 17.0 / iPadOS 17.0+）**：将 `AgentStudy` 最低部署目标从第一轮的 `iOS 18.0+` 正式下调至 **`iOS 17.0 / iPadOS 17.0+`**（`IPHONEOS_DEPLOYMENT_TARGET = 17.0`，`TARGETED_DEVICE_FAMILY = \"1,2\"`），以同时适配老设备 **iPad Pro 10.5\"（iPadOS 17.7，A10X 4 GB RAM，Touch ID，无灵动岛）** 与旗舰 **iPhone 17（iOS 26，402×874，灵动岛）**。针对 `swiftui-pro` 推荐的新特性，统一采用 `#available(iOS 18.0, *)`（`Tab`/`ControlWidget`/`MeshGradient`/`widgetAccentedRenderingMode`）与 `#available(iOS 26.0, *)`（`.glassEffect`/`.safeAreaBar`/`ConcentricRectangle`）双层条件渐进增强，绝不牺牲 iPadOS 17.7 编译与运行稳定性。",
    "4. **冲突 #4 极简 4 工具内核 vs 复杂图状态机课程 JSON 映射**：扩展 `Resources/Curriculum/` 至 11 个独立 JSON 文件（原有 6 大世界 + `react-loop-langgraph.json`、`pi-deepseek-harness.json`、`career-interview-arena.json` + `curriculum-manifest.json` + `flashcards.json`），所有 9 大支柱 63 节微课均维持零 `.swift` 硬编码。",
    "5. **冲突 #5 iPad 分屏紧凑态与 Touch ID 底部安全区调和**：遵循 `horizontalSizeClass` 与状态提升避免 Split View 丢进度，并按真实安全区适配 Touch ID `0pt` 底部与 iPhone 17 灵动岛顶部。",
    "6. **冲突 #6 受控 `Lottie` 主 App 特例 vs 扩展层零 `Lottie` 铁律（一源双轨）**：允许主 App 引入唯一受控第三方依赖 `https://github.com/airbnb/lottie-spm.git`（`>= 4.6.1`）封装在 `LottieMotionKit` 内（`.lottie <= 40–45 KB`，0 PNG，CoreAnimation 优先，`ColorValueProvider` + `color.resolve(in:)`，`accessibilityReduceMotion` 静态关键帧回退，A10X 缓存 `<= 12`）；但在 **`AgentStudyWidget` 与 `AgentStudyLiveActivity` 系统扩展中严禁引入或运行 `Lottie`、`LottieView`、`LottieMotionKit` 或 `UIViewRepresentable`（ZERO Lottie / ZERO UIKit）**，仅共享 `SharedDesignTokens`，严格控制在 `~30 MB` 内存与 `4 KB`（安全目标 `<= 2.5 KB`）载荷上限以内。",
    "- **Round 2 12 文件外部原型映射**：`design/index.html`、`design/styles/tokens.css`、`direction-a..d` HTML+SVG，以及新增的 `design/direction-e-widgets-island-lottie.html` 与 `design/assets/direction-e-board.svg`。",
]
