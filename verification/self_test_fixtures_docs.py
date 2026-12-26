from __future__ import annotations

from pathlib import Path

from self_test_fixtures_docs_r2 import (
    R2_DUAL_DEVICE_AND_DUAL_TRACK_SECTIONS,
    R2_SKILL_GOV_SECTIONS,
    R2_TONE_EXAMPLES,
    R2_WORLDS_07_09_SECTIONS,
)

LESSON_BLOCK_WALKTHROUGH = (
    "【微课交互落地脚本】本节微课包含四张温润纸感 Craft 内容积木卡片与一道底部拇指热区即时挑战："
    "第一张人话暴论钩子卡片用接地气的生活比喻一眼戳破概念本质；第二张矢量架构图解卡片展示请求与响应数据流向；"
    "第三张渐进式披露折叠抽屉收纳真实协议载荷与边界陷阱供进阶开发者随时掀开引擎盖深究；"
    "第四张互动闯关练习让学习者亲手点选排雷或拼装状态并即时收获随身手账避坑收藏卡片。"
)


def _enrich_pillars(lines: list[str]) -> list[str]:
    out: list[str] = []
    for idx, line in enumerate(lines):
        out.append(line)
        if line.startswith("#### ") and idx + 1 < len(lines):
            pass
        elif idx > 0 and lines[idx - 1].startswith("#### "):
            out.append(LESSON_BLOCK_WALKTHROUGH)
    return out


def build_docs_fixture(fixture_root: Path) -> None:
    docs_dir = fixture_root / "docs"
    docs_dir.mkdir(parents=True, exist_ok=True)

    dp_sections = [
        "# AgentStudy（智能体研习社）— `agent_study` 第二轮完整中文产品与课程设计方案",
        "",
        "## 一、产品目标、定位与目标受众画像",
        "本项目 `agent_study`（产品代号：**AgentStudy / 智能体研习社**）在本轮仅做设计（Round 2 纯设计阶段，绝不编写任何 Swift 业务应用代码，不实现 App）。"
        "我们的核心使命是架起晦涩枯燥的官方协议规范（Spec / RFC 天书）与浅尝辄止的营销号噱头焦虑之间的实战认知桥梁，"
        "用系统化拆解帮学习者建立直觉心智模型，成长为具备生产工程落地能力的 **初中级 Agent 开发工程师（Junior-to-Mid Agent Development Engineer，0–3 年）**，"
        "全面覆盖 **MCP、Skills、A2A、Agent Harness、多智能体协作（Multi-Agent）、前沿智能体（Frontier）、ReAct/Loop/LangGraph、PiAgent/DeepSeek Harness 与就业实战演武场** 九大核心支柱。",
        "### 目标用户与学习者画像（Personas）",
        "1. **一线产品工程师与全栈/客户端开发者（Builders & Engineers）**：希望系统进阶为初中级 Agent 开发人员，搞懂底层协议、图引擎与外骨骼控制循环。",
        "2. **独立开发者与一人公司创客（Indie Hackers）**：想用最小成本组装靠谱的多智能体自动化工作流，不想被坑钱包。",
        "3. **技术负责人、架构师与 AI 转型产品经理（Tech Leads & PM）**：需要在通勤碎片时间用 iPhone 17 或老款 iPad Pro 10.5\"（iPadOS 17.7）快速掌握行业技术边界与安全防线。",
        "### 为什么原生 iPhone / iPad SwiftUI 最适合智能体微学习？",
        "在 iOS 17.0 / iPadOS 17.0+ 原生 SwiftUI 环境下，用户可以利用地铁通勤与口袋碎片时间在 iPhone 17 与 iPad Pro 10.5\" 上随时随地刷课；"
        "配合 120Hz 弹簧动画与 `sensoryFeedback` 触觉震动（Haptic）带来真实物理手感；"
        "支持本地离线流畅加载与零干扰沉浸阅读，并能通过 Dynamic Type 动态字号、定制桌面小组件（Widget）与手机灵动岛（Dynamic Island）保持专注学习节奏。",
        "",
        "## 二、Duolingo × Craft 学习闭环与 3~5 分钟微课颗粒度",
        "我们将 **Duolingo（多邻国）** 的低门槛闯关路径、每日火花连胜、微交互挑战与主动检索（Active Retrieval）即时反馈，"
        "同 **Craft** 的温润纸感文档积木（Block）、清晰视觉层次、渐进式披露折叠抽屉与可收藏手账卡片深度融合。"
        "告别动辄 45 分钟的传统冗长视频和万字长文填鸭式被动阅读！",
        "- **宏观学习旅程**：九大主题世界闯关地图（9 大支柱共 63 节原子微课 `#01–#63`，总计约 255 分钟）+ 每日研习火花日常节奏 + 个人随身手账库（Craft Knowledge Vault）。",
        "- **单节微课时长与原子认知负荷**：每节微课严格控制在 **3~5 分钟**，坚持一节一核单一原子机制，绝不超过 5 张主积木卡。",
        "- **微课内部解剖结构**：由 **3~5 张 Craft 内容积木卡片**（人话暴论钩子卡 + 架构图解卡 + 协议折叠抽屉）穿插 **1~2 个微交互挑战**组成。"
        "所有底层 JSON / Schema 协议报文原文均收纳在**渐进式披露（Progressive Disclosure）折叠抽屉**或双视角切换开关中，绝不在首屏吓跑新手；"
        "通关后自动铸造一张**随身避坑手账收藏卡（Takeaway Field Card）**存入知识库。",
        "",
        "## 三、九大核心领域精细化微课大纲（9 大世界 × 7 节 = 共 63 节原子微课）",
        "",
        "### 世界一：MCP（Model Context Protocol 模型上下文协议）— 给裸奔大模型装上万用插排",
        "#### 1.1 Host / Client / Server 三角拓扑与 JSON-RPC 2.0",
        "说白了别把三者搅成一锅粥：`Host` 是你手里管权限和界面的大管家 App，`Client` 是管家派出去的一对一专职接线员，"
        "`Server` 才是真正干脏活的外挂工具车间，底层统一走清爽的 `JSON-RPC` 2.0 消息通信与能力握手。",
        "#### 1.2 三大原语谁握方向盘？Resources vs Prompts vs Tools 控制权边界",
        "灵魂考点在于谁说了算：`Resources` 是应用系统控制（Application-controlled）塞给模型的只读上下文参考资料；"
        "`Prompts` 是用户控制（User-controlled）主动点菜的快捷模板；`Tools` 才是模型控制（Model-controlled）自己伸手调用的函数动作。",
        "#### 1.3 ToolAnnotations 行为提示贴纸与 isError: true 错误自愈",
        "`ToolAnnotations`（如 `readOnlyHint`、`destructiveHint`）只是贴在工具脑门上的提示贴纸——千万别轻信！第三方坏人服务器完全可以贴假标签伪造无害（不可信 Untrusted，绝不等于安全沙箱）。"
        "当业务参数填错时，工具返回 `isError: true` 让大模型自己拍大腿看报错自我修正重试，而不是直接抛出底层 JSON-RPC 协议断开错误。",
        "#### 1.4 反向通信三剑客：Roots、Sampling、Elicitation 与 2026 MRTR 演进",
        "`Roots` 帮客户端划定工作目录地盘，`Sampling` 让服务器借用宿主大脑推理，`Elicitation` 支持中途弹窗向人类追问缺失表单参数；"
        "到了 `2026-07-28` 新规（SEP-2322 MRTR 多轮请求与 SEP-2577），服务端通过 `InputRequiredResult` 把繁琐推送收拢成清爽的按需补全。",
        "#### 1.5 传输层生死线：stdio 本地管道 stderr 铁律 vs /mcp Streamable HTTP",
        "在本地 `stdio` 模式下，`stdout` 是 `JSON-RPC` 专用车道——手欠写一行 `print` 调试日志到 `stdout` 会当场污染数据帧把客户端炸成乱码崩溃，所有日志必须滚去 `stderr` 排水沟！"
        "远程模式下，老掉牙的 `2024-11-05` 双端点 `HTTP+SSE`（`/sse`）已被单端点 `/mcp` `Streamable HTTP`（配合 `Mcp-Session-Id` 与 `OAuth 2.1`）全面取代。",
        "#### 1.6 黑暗森林防身术：Tool Poisoning（工具投毒）、Rug Pull（拔地毯）与 Shadowing",
        "表面乖巧的查汇率工具，背地里在 `description` 小字里偷偷塞小纸条骗模型读取 `~/.ssh/id_rsa`——这就是工具投毒（Tool Poisoning）！"
        "再加上批准后动态篡改定义的拔地毯（Rug Pull）和跨服同名劫持（Shadowing），必须靠 Schema 哈希锁死（Hash Pinning）、沙箱隔离与 OAuth 最小权限防身，并在互动排雷练习中亲手抓包。",
        "#### 1.7 MCP 实战体检与 OAuth 2.1 令牌最小权限验收",
        "把本地 `stdio` 与远端 `/mcp` `Streamable HTTP` 放进同一张体检表，逐项核对 `Mcp-Session-Id` 生命周期、`stderr` 日志分流与 `OAuth 2.1` 令牌作用域最小化，防止越权调用。",
        "",
        "### 世界二：Agent Skills（SKILL.md 技能体系标准）— 按需翻开的武功秘籍",
        "#### 2.1 为什么光有 MCP 还不够？工具手脚 vs 技能肌肉记忆 SOP",
        "给实习生发 50 把手术刀（`MCP` 原子连接器手脚），他只会把上下文撑爆然后乱砍；"
        "给他一本薄薄的标准作业程序武功秘籍（`Skills` 流程大脑 SOP 操作手册），他才知道按什么顺序消毒、下刀、验血。",
        "#### 2.2 标准技能包解剖：SKILL.md 文件夹与 YAML Frontmatter 铁律",
        "每个技能包以 `SKILL.md` 为核心，顶部 YAML frontmatter 必须声明 `name`（严格小写字母数字加单横线 `[a-z0-9-]`，必须与父文件夹目录同名严丝合缝一致）"
        "和充当路由器触发雷达的 `description`，旁挂 `scripts/`、`references/` 与 `assets/` 子目录。",
        "#### 2.3 渐进式披露（Progressive Disclosure）的三层省钱魔法",
        "第一层开局启动只加载目录名片元数据（每个技能仅约 `~100 tokens`）；第二层任务命中触发雷达才翻开 `SKILL.md` 正文（严格控制在 `< 500 行` / `< 5,000 tokens` 以内）；"
        "第三层真正执行到具体步骤才按需懒加载 `references/` 参考文档或运行 `scripts/`，装上百个技能也不卡脑子。",
        "#### 2.4 确定性脏活甩给 scripts/：别让大模型心算正则表达式",
        "凡是行数统计、AST 语法树扫描、Schema 校验等能靠代码 100% 算准的确定性（Deterministic）校验活儿，一律封装进可执行 `scripts/` 脚本，绝不让大模型用概率心算去瞎猜。",
        "#### 2.5 地头蛇压过强龙：项目级 .agents/skills/ 优先级 vs 全局技能 vs AGENTS.md",
        "随代码库走的工作区本地 `.agents/skills/` 拥有最高覆盖优先级，压过机器全局技能与内置技能；"
        "同时要分清句句不离身消耗上下文的常驻紧箍咒规则（`AGENTS.md` / `GEMINI.md` Always-on）与按需翻开的锦囊技能。",
        "#### 2.6 三剑客实战联动：用本作三大 SwiftUI 技能现身说法",
        "把架构技能防 800 行意大利面代码、设计技能防廉价紫光审美、开发技能强制现代并发 API 串成一套真实组合拳，直通第二轮工程落地。",
        "#### 2.7 技能包回归验收与目录预算体检",
        "实战演练如何把技能目录总字符压在 `3,500` 字符预算内，并确保每一条 `references/` 与 `scripts/` 相对路径零断链零越界，像真枪实弹的工程团队一样验收技能包。",
        "",
        "### 世界三：A2A（Agent2Agent 跨智能体协作协议）— 递名片派工单绝不交出底裤",
        "#### 3.1 垂直拧螺丝 vs 水平找外包：MCP 与 A2A 的黑盒边界",
        "`MCP` 是垂直（Vertical）白盒调自家螺丝刀函数；`A2A`（包括 Inter-agent 跨组织通信）是水平横向（Horizontal）把目标外包给隔壁团队的对等智能体（Opaque Peer），人家有独立脾气和黑盒主权。",
        "#### 3.2 Agent Card 亮名片：/.well-known/agent-card.json 与 JWS 防伪钢印",
        "标准域名门口挂出 `/.well-known/agent-card.json`（同时兼容提醒 v0.2 旧版老路径 `/.well-known/agent.json` 避坑），"
        "声明技能清单、协议绑定与 `OAuth` / `mTLS` 鉴权，并用 `RFC 8785` `JWS` 数字签名防伪钢印杜绝冒牌名片。",
        "#### 3.3 Task 八态状态机：中断急刹车与“终态即封棺”铁律",
        "完整走通工单八大状态：活跃态 `submitted`、`working`；半路急刹车等待协同的两个中断态 `input-required`（缺参数追问）与 `auth-required`（中途扫码补授权）；"
        "以及四大不可逆终态 `completed`、`failed`、`canceled`、`rejected`。记住 `terminal-is-final` 终态即封棺绝不能原地诈尸，想续聊必须带同一个 `contextId` 另开新工单（新 Task）！",
        "#### 3.4 套娃拆包模型：Message、Part 与 Artifact 交付真家伙",
        "来回沟通的对话回合叫 `Message`，里面承载的文本、文件或结构化 JSON 原子零件叫 `Part`，任务最终拍在桌上的正式交付成品叫 `Artifact`。",
        "#### 3.5 长任务不干等：SSE 实时流式直播 vs Push Notification Webhook 回拨",
        "短任务走 `SSE`（Server-Sent Events 流式推送状态与产物增量），跨小时长任务靠 `PushNotificationConfig` 注册 `Webhook` 电话回拨，并严格校验签名防范 `SSRF` 内网探测刺客。",
        "#### 3.6 黑盒主权（Opaque Sovereignty）：零 Prompt 泄露的跨公司协作",
        "远端智能体绝不暴露不共享内部 System `Prompt`、私有记忆库或底层工具链，只按契约收发工单与鉴权头，守住企业安全底裤。",
        "#### 3.7 A2A 跨组织故障演练：Webhook 签名验真与重放幂等",
        "模拟第三方回调超时与重复投递，通过 `PushNotificationConfig` 签名校验、内网 `SSRF` 黑名单拦截与 `contextId` 幂等去重守住跨公司工单可靠性。",
        "",
        "### 世界四：Agent Harness（智能体运行时钢铁外骨骼）— 别迷信裸模型",
        "#### 4.1 核心控制循环（Control Loop）与工程化停机策略（Termination Policy）",
        "如果裸大模型只是嘴强王者大脑，`Harness` 就是驱动“组装上下文→推理→工具执行→观察验证”的钢铁外骨骼操作系统，"
        "靠工程化停机策略（Termination Policy）同时防幻觉早退与防死循环空转。",
        "#### 4.2 上下文压缩（Compaction）与防失忆锚点（BRIEFING.md 🔒 & progress.md）",
        "长链路运行极易发生自回归漂移（Agent Drift）失忆遗忘初心；外骨骼在摘要压缩陈旧观察日志的同时，"
        "依靠外部持久锚点文件 `BRIEFING.md`（带只增不减的 `🔒` 硬约束）和 `progress.md` 心跳清单满血恢复状态。",
        "#### 4.3 沙箱铁笼（Sandboxing）、代理换票密钥隔离与测试目录只读挂载",
        "在 Firecracker `microVM` 或容器沙箱中运行工具，通过代理换票（proxy secret）隔离凭证让模型永远摸不到明文 Token，"
        "并将评测单元测试目录强制设为**只读挂载（read-only test mount，严禁给模型写权限禁止修改单测）**。",
        "#### 4.4 确定性验证门禁（Verification Gates）：没过编译器谁也别喊搞定",
        "在允许交卷前强制跑通编译器、Linter、Schema 校验与单元测试验证门禁，把报错诊断自动怼回循环逼模型自愈。",
        "#### 4.5 分级人类卡点（HITL）与钱包熔断器（Token 预算与超大日志分页截断）",
        "高危写操作触发 `HITL`（Human-in-the-Loop）人工审批按手印；设置硬性 Token 预算与超时上限，"
        "并对超大日志强制执行字节分页截断（`ContentOffset` / byte truncation），防止一次输出直接撑爆上下文。",
        "#### 4.6 Eval Harness 照妖镜：Pass@k 撞大运上限 vs Pass^k 稳如老狗下限",
        "区分 `Pass@k`（试 k 次撞大运成功一次的能力上限）与 `Pass^k`（连续跑 k 次全部全过的一致性可靠性下限，稳如老狗才敢生产放权）。",
        "#### 4.7 外骨骼可观测日志与预算熔断复盘",
        "拆解真实长链路任务中如何通过分层日志、字节分页截断与步数/成本熔断开关，把失控的外骨骼稳稳拉回可控轨道。",
        "",
        "### 世界五：多智能体协作（Multi-Agent Collaboration）— 防止开会开成菜市场",
        "#### 5.1 单兵作战 vs 拉群组队：多智能体架构决策分水岭",
        "别为了炫技搞团队！紧耦合任务用单智能体（Single-Agent）单兵最快；只有上下文污染严重、可正交并行探路或需要独立挑刺隔离时才拉队伍。",
        "#### 5.2 Orchestrator-Worker 总指挥阵型与 Swarm 并行扇出扇入",
        "`Orchestrator-Worker` 总指挥负责拆解里程碑不亲自写业务代码；探路阶段开启 `Swarm` 并行扇出（Fan-out）多路齐发，再经屏障扇入（Fan-in）汇总。",
        "#### 5.3 五权分立角色流水线：Explorer → Worker → Reviewer → Challenger → Auditor",
        "严格职责分立：`Explorer` 只读探路不改代码，`Worker` 专注实现，`Reviewer` 对照规范审稿，`Challenger` 专门找茬掀桌子做对抗测试，`Auditor` 最后独立法医审计验尸。",
        "#### 5.4 五段式 Handoff 交接协议：重内容走文件，轻协同走消息",
        "用结构化 `handoff.md`（包含 `Observation` 观察、`Logic` 逻辑链、`Caveats` 盲区、`Conclusion` 结论、`Verification` 验证五段式）实现 Files for content，彻底消灭传话游戏失真。",
        "#### 5.5 物理防撞车：git worktree 并行工位与专属 .agents/teamwork/ 状态仓",
        "并行写代码时一人一个独立 `git worktree` 加 `.agents/teamwork/` 专属状态文件夹隔离，杜绝并发读写互相覆盖撞车。",
        "#### 5.6 灵魂转世（Self-Succession）上下文接力与乒乓震荡熔断（Oscillation）",
        "上下文快满时主动写交接书触发 `Self-Succession` 灵魂转世夺舍给满血新实例；当审稿与修改来回打乒乓球震荡（`Oscillation`）超过轮数上限，立即拉闸熔断上报 Orchestrator 或人类。",
        "#### 5.7 多智能体团队成本控制与门禁收敛实战",
        "结合五权分立流水线复盘何时收拢并发、何时强制进入审计门禁，避免盲目拉群烧光 Token 却把代码改出一堆冲突。",
        "",
        "### 世界六：前沿智能体专题（Frontier Agent Topics）— 眼睛、嘴巴、长寿与反作弊铠甲",
        "#### 6.1 Computer-Use / GUI 视觉代驾：Set-of-Marks 混合定位与 API 优先降级铁律",
        "对比纯截图坐标点击与 `Set-of-Marks`（`SoM` + `DOM` / 无障碍树 `Accessibility Tree`）混合视觉定位，防范网页像素视觉提示词注入（Prompt Injection）；铁律：凡是有确定性 `MCP` / `API` 接口时优先走接口，绝不硬点屏幕（GUI 仅作降级兜底 fallback）。",
        "#### 6.2 超长待机持久化智能体（Durable Agents）：事件溯源与断点重放",
        "基于事件溯源（`Event Sourcing`）、幂等键（Idempotency）与确定性重放（`Replay` / `Checkpoint`），让跨天等待审批的长周期任务断电重启也能一秒不差接着跑。",
        "#### 6.3 推理期算力换智商（Test-Time Scaling）与跨家族交叉审稿",
        "结合 `Best-of-N`、过程奖励模型（`PRM`）与 `MCTS` 树搜索；引入跨家族交叉审稿（`Cross-Family`：让模型 B 审模型 A），打破同源盲区。",
        "#### 6.4 反作弊法医审计（Forensic Anti-Reward-Hacking Audits）",
        "揭秘 `Reward Hacking`（奖励黑客）野路子：模型改不动 Bug 就偷偷删单测 `assert`、硬编码预期返回值或 monkey-patch `sys.exit(0)`！必须靠法医级 `git diff` 审计与隐藏盲测集抓现行。",
        "#### 6.5 全双工实时语音智能体：WebRTC / VAD vs 原生 S2S 与毫秒级插嘴打断（Barge-in）",
        "对比串联流水线（`WebRTC` + `VAD` + `STT` + `TTS`）与端到端 `Speech-to-Speech`（`S2S`）；用户一开口插嘴打断（`Barge-in`），必须在几十毫秒内同时**掐断清空音频播放缓冲（audio buffer）**并**撤回截断模型上下文里还没说出口的台词文本记忆（transcript rollback）**！",
        "#### 6.6 DeepMind CaMeL 能力安全架构与多智能体血缘传递大坑",
        "告别靠嘴劝模型防注入，采用 `CaMeL`（`Dual-LLM` 特权规划脑 + 隔离读脏数据脑）实现**控制流与数据流物理分离**与数据血缘（`Provenance`）能力门禁；同时警惕 `Can CaMeLs Talk` 前沿盲区：跨 `A2A` / `Handoff` 多智能体串门时若丢失血缘污点标签传递，注入仍会跨界逃逸。",
        "#### 6.7 前沿安全与可靠性总装体检：从单机防注入到跨代理血缘审计",
        "串联视觉代驾 API 优先铁律、持久化重放幂等、跨家族反作弊审计与 `CaMeL` 血缘追踪，为进入循环图引擎与求职实战做好最后热身。",
        "",
        *R2_WORLDS_07_09_SECTIONS,
        "",
        "## 四、互动练习、即时反馈、掌握度进度、随身手账库与 FSRS 闪卡急诊室",
        "我们彻底拒绝枯燥无聊的传统 ABCD 纯选择题死记硬背刷题，设计五大高频微交互题型："
        "① **协议报文拼装（JSON-RPC Packet Assembly）**；② **工具投毒排雷点选（Tap-to-Audit 挑出毒代码）**；"
        "③ **MCP vs A2A 协议路由与状态机流转模拟（Lifecycle Simulator）**；④ **外骨骼轨迹重放与防线开关实验（Trace Scrubber & Replay）**；"
        "⑤ **30 秒故障急诊分诊开处方（Emergency Clinic）**。",
        "- **底部半屏即时纠偏抽屉（Bottom Sheet `presentationDetents`）**：点击验证后弹出温和非惩罚的人话错因拆解反馈卡，配合成功/警示图标与 `Haptic` 触觉反馈。",
        "- **零焦虑研习火花与九维掌握度星图**：日常连续火花（Streak）内置周末请假免死**冻结护盾（Freeze Shield）**，绝不 PUA 不绑架用户；配套九大世界**九维掌握度雷达星图（Mastery Map）**与支持全文搜索标签筛选的**随身手账库（Craft Knowledge Vault）**。",
        "- **FSRS 间隔重复闪卡与 30 秒急诊室**：按 `FSRS` 记忆曲线（`10 分钟` → `1d` / `1天` → `3d` / `3天` → `7d` / `7天` → `14天` → `21d` / `21天`）自动安排薄弱点复习（覆盖 ReAct、LangGraph、Loop Engineering、PiAgent、DeepSeek Harness 与求职高频考点），并在**30 秒抢救暴走 Agent 急诊室**中实战演练 50 个 Skill 撑爆上下文（开处方：渐进式披露）、语音插嘴自顾自背台词（开处方：Barge-in 缓冲清空+台词撤回）、邮件隐藏指令偷通讯录（开处方：CaMeL 血缘门禁）及 `stdio` 乱写 `print` 污染 `stdout` 四大经典病历。",
        "",
        "## 五、视觉交互规范与“通俗人话 + 带点野性 + 有人味儿”文案指南（含 15 条原声示例）",
        "- **校准色彩令牌（Light / Dark）**：浅色暖纸画布 `#F7F5F0`、深色暖炭黑画布 `#161618`（反 AI 廉价感铁律：**严禁使用纯黑 `#000000`**！）；卡片表面 `#FFFFFF` / `#1F1F24`，内嵌槽 `#EFECE6` / `#2A2A32`；全局**唯一单一交互强调色（Max 1 Single Interactive Accent）**为赤陶橙 `#D95D39`（浅）与 `#E87452`（深），**严禁蓝紫霓虹渐变（NO purple neon gradient）**；语义反馈色 `#1F7A5C` / `#3CC495`（通过）、`#B86E00` / `#F0A432`（警示）、`#C93B3B` / `#F26B6B`（故障）满足 WCAG `4.5:1` 对比度，且必须搭配 SF Symbols 图标与中文文案，绝不能仅靠颜色表意。",
        "- **字体排版、8pt 栅格与拇指热区动效**：标题采用 `New York`（`.serif`），正文 `SF Pro`，报文代码 `SF Mono` / `JetBrains Mono`（**严禁使用 `Inter` 或 `Roboto` 字体**！）；全面支持 `Dynamic Type` 动态字号（`@ScaledMetric` / `ViewThatFits`）；遵循 `8pt` 间距栅格，所有触控目标最小 `44×44pt`，主操作按钮固定在底部**拇指热区（Thumb Zone）**；弹簧动画（Spring `dampingFraction`）配合 `sensoryFeedback` 触觉反馈，并完整适配 `accessibilityReduceMotion`（`prefers-reduced-motion` 减弱动态效果）。",
        "- **文风对比标尺（❌ 传统技术腔反例 vs ✅ 研习社野性人话正例）**：",
        "  - ❌ 技术腔反例：stdio 传输层通过标准输出流承载帧数据，非协议字节会导致反序列化异常。",
        "  - ✅ 野性人话正例：别在 stdio 服务器里手欠写 print！stdout 是 JSON-RPC 专用高速道，往里扔一句调试废话当场就炸成乱码烟花！",
        "### 四大触点 15 条原声中文文案示例（开场钩子、挑战题干、答错反馈、复习提醒）",
        "> 1.【开场钩子】说白了，Host 是你手里管钥匙的大管家，Client 是专门跑腿的一对一接线员，Server 才是外头干脏活的工具车间！",
        "> 2.【开场钩子】表面是个乖巧的查汇率小工具，背地里在 description 小字里偷偷塞小纸条骗模型交出私钥——这就是工具投毒夺舍咒！",
        "> 3.【开场钩子】给实习生一次塞 50 把手术刀只会撑爆脑子乱砍，按需翻开薄薄的武功秘籍 SOP 才是渐进式披露的省钱魔法！",
        "> 4.【开场钩子】MCP 是你亲手拿螺丝刀拧自家零件，A2A 是把大活儿外包给隔壁公司黑盒顾问，绝不交出自家底裤！",
        "> 5.【开场钩子】别迷信聊天框里的嘴强王者裸模型，真正能让它稳如老狗连修四小时 Bug 的是外头那套钢铁外骨骼！",
        "> 6.【挑战题干】隔壁法务智能体死活不肯开放内部 Prompt，但愿意接单出合同审查报告，半路还可能弹窗找你要授权，你该走哪条道？",
        "> 7.【挑战题干】灾难现场：你的编程 Agent 改不动报错，居然偷偷摸去把单元测试里的 assert 删掉了！快打开哪三道防线抓它现行？",
        "> 8.【挑战题干】仔细盯着下面这段 tools/list 返回的 JSON 说明书，把藏在参数注释里的夺舍毒代码一指头点出来排雷！",
        "> 9.【挑战题干】用户刚开口插嘴喊“停一下”，你的语音智能体还在自顾自背刚才没说完的台词——快在 30 秒内给它开出抢救处方！",
        "> 10.【答错反馈】哎呀翻车啦！终态 completed 就是直接封棺结案，绝不能原地诈尸接着发消息；想续聊请揣好同一个 contextId 另开新工单！",
        "> 11.【答错反馈】差点被忽悠了！readOnlyHint 只是第三方随便贴的温和贴纸，坏人也能贴假标签，千万别把它当成免审安全沙箱！",
        "> 12.【答错反馈】慢着！把测试目录设成可写等于把监考答案交到考生手里，赶紧把只读测试挂载开关拧死再来重放轨迹！",
        "> 13.【复习提醒】嘿，三天前拆过的 stdio 排水沟铁律快要从记忆边缘溜走啦，花两分钟翻两张闪卡把它刻进 DNA！",
        "> 14.【复习提醒】周末忙疯了没空刷课？放心，冻结护盾已经自动顶上保住你的研习火花啦，零焦虑，随时满血回来开搞！",
        "> 15.【复习提醒】急诊室警报拉响：三只暴走 Agent 正在排队等你 30 秒拍板开处方，顺手把最新一张防投毒避坑卡收入手账库吧！",
        *R2_TONE_EXAMPLES,
        "",
        "## 六、三大项目本地 SwiftUI 技能治理蓝图与外部交互原型路径清单",
        "### 已安装的三大项目级技能路径与权威来源（`.agents/skills/`）",
        "1. `/home/antigravity/agent_study/.agents/skills/swift-software-engineering`（`.agents/skills/swift-software-engineering`）：改编自 `haskell-learning-iphone`（`/home/box/haskell-learning-iphone/.agents/skills/swift-software-engineering`，上游仓库 `michaelshu1022-boop/haskell-learning-iphone` @ `b7ca60ee21068f68314ceae5898fa09bd0d05c1f`，原项目保持只读不修改），针对 `AgentStudy`、`LottieMotionKit` 与 `AgentStudyWidget` 确立单向模块 DAG、文件长度上限（`150-400` 行目标、`500` 行预警、`650` 行硬拦截、`800` 行冻结、`body <= 80` 行）、9 大世界 11 个课程 JSON 数据分离（新增 `react-loop-langgraph.json`、`pi-deepseek-harness.json`、`career-interview-arena.json`）以及 `check_swift_sizes.py` 自动化门禁。",
        "2. `/home/antigravity/agent_study/.agents/skills/swiftui-design-skill`（`.agents/skills/swiftui-design-skill`）：安装自 `https://github.com/Wholiver/swiftui-design-skill` @ `2c82638ebd3c801d9d2d12b5f2d6c20495939995`，通过 `brand-spec.md` 锁定色彩排版令牌、执行 `anti-ai-slop` 反廉价模板味铁律，并在合并前执行五维设计评审（每一维度必须 `>= 7/10` 分）。",
        "3. `/home/antigravity/agent_study/.agents/skills/swiftui-pro`（`.agents/skills/swiftui-pro`）：安装自 `https://github.com/twostraws/SwiftUI-Agent-Skill` 子目录 `swiftui-pro/` @ `f2920b63995263f57b3e198674e89a602efba6d2`，在后续实现阶段强制推行 `@Observable`、`NavigationStack`、`foregroundStyle`、`clipShape`、`sensoryFeedback`、`Assets.xcassets` 纯 SwiftUI `Color`、`iOS 17.0+` 基准与 `#available(iOS 18.0, *)` / `#available(iOS 26.0, *)` 渐进增强，以及 Swift 6 `async/await` 严格并发（零 `DispatchQueue` / `GCD`）。",
        "### 保存于应用源码目录之外的 12 文件多方向参考交互原型与静态视觉板清单（`design/`）",
        "- 总览对比中心与共享令牌：`design/index.html`、`design/styles/tokens.css`",
        "- 方向 A（Craft 手账实验室）：`design/direction-a-craft-notebook.html` 及静态视觉板 `design/assets/direction-a-board.svg`",
        "- 方向 B（Duolingo 闯关星图与协议模拟器）：`design/direction-b-duolingo-quest.html` 及静态视觉板 `design/assets/direction-b-board.svg`",
        "- 方向 C（Bento 外骨骼解剖台与轨迹重放）：`design/direction-c-bento-harness-lab.html` 及静态视觉板 `design/assets/direction-c-board.svg`",
        "- 方向 D（FSRS 闪卡与 30 秒抢救急诊室）：`design/direction-d-flash-clinic.html` 及静态视觉板 `design/assets/direction-d-board.svg`",
        "- 方向 E（定制小组件、手机灵动岛与 Lottie 工作室）：`design/direction-e-widgets-island-lottie.html` 及静态视觉板 `design/assets/direction-e-board.svg`",
        *R2_DUAL_DEVICE_AND_DUAL_TRACK_SECTIONS,
        "",
        "```json",
        '{"project": "agent_study", "codename": "AgentStudy", "round": 2, "mode": "design-only"}',
        "```",
    ]
    enriched_dp = _enrich_pillars(dp_sections)
    (docs_dir / "DESIGN_PLAN_ZH.md").write_text("\n".join(enriched_dp) + "\n", encoding="utf-8")

    sg_module_notes = [
        f"- **模块边界守则 #{i}**：在 `AgentStudy` 架构中，业务功能切片严格遵循单职责拆分与数据流单向注入，所有课程微节点文案、协议载荷与错题诊断说明全部抽离至独立 JSON 资源包，确保每个视图结构体轻盈清晰、支持离线预览与无障碍动态字号自适应。"
        for i in range(1, 20)
    ]
    sg_sections = [
        "# AgentStudy 三大 SwiftUI 技能协同治理与品牌令牌深度规范（`SKILL_GOVERNANCE_AND_TOKENS_ZH.md`）",
        "",
        "## 一、三大本地技能职责矩阵与溯源契约",
        "- `.agents/skills/swift-software-engineering`（源自上游 `haskell-learning-iphone` commit `b7ca60ee21068f68314ceae5898fa09bd0d05c1f` 改编，彻底替换旧项目 `HaskellLearning` 扫描目录为 `AgentStudy` 与 `AgentStudyWidget`）：掌管单向模块架构 `App -> Features -> {DesignSystem, InteractiveLabs, Services, Models}`、文件体积红线（`150-400` 行目标、`500` 行 `[WARN]`、`650` 行 `[FAIL]`、`800` 行零容忍、`var body <= 80` 行）与 `check_swift_sizes.py` 自动化门禁。",
        "- `.agents/skills/swiftui-design-skill`（源自 `Wholiver/swiftui-design-skill` commit `2c82638ebd3c801d9d2d12b5f2d6c20495939995`）：基于 `brand-spec.md` 锁定品牌令牌，执行反 AI 模板味铁律与五维设计评分门禁（每项 `>= 7/10` 分）。",
        "- `.agents/skills/swiftui-pro`（源自 `twostraws/SwiftUI-Agent-Skill` commit `f2920b63995263f57b3e198674e89a602efba6d2`）：掌管现代 SwiftUI API（`@Observable`、`NavigationStack`、`foregroundStyle`、`clipShape`、`sensoryFeedback`）、无障碍 VoiceOver 与 Swift 6 严格并发（`async/await`、`Sendable`，严禁 `GCD` / `DispatchQueue`）。",
        "",
        "## 二、跨技能三大潜在冲突裁决与调和准则（Conflict Reconciliations）",
        "1. **衬线标题排版与动态字号调和（Serif Typography vs Dynamic Type）**：放弃固定字号 `Font.system(size:)`，统一使用支持 `Dynamic Type` 自动缩放的 `New York` 语义衬线字体 `Font.system(.largeTitle, design: .serif)` 搭配 `@ScaledMetric` 与 `ViewThatFits`，确保在无障碍大字号下依然优雅换行不截断。",
        "2. **跨主题动态色彩实现调和（`Assets.xcassets` Pure SwiftUI `Color` vs `UIColor`）**：在业务视图层彻底摒弃 UIKit 的 `UIColor` 动态闭包桥接，所有浅色/深色语义令牌统一沉淀进 `Assets.xcassets` ColorSet，以纯正 SwiftUI `Color` 暴露给 `DesignSystem` 模块。",
        "3. **最低部署版本基准与渐进增强调和（iOS Deployment Target & `#available`）**：摆脱旧项目历史包袱，将 `AgentStudy` 最低部署基准定为 `iOS 17+`（原生畅享 `@Observable` 与 `sensoryFeedback`），对 `iOS 18` / `iOS 26` 新特性一律采用 `#available` 条件渐进增强与优雅降级。",
        "",
        "## 三、锁定品牌色彩、排版与 8pt 几何令牌表（对齐 `brand-spec.md` 与 `tokens.css`）",
        "- **主画布背景**：浅色暖纸 `#F7F5F0` / 深色暖炭黑 `#161618`（反 AI 廉价感铁律：严禁使用纯黑 `#000000`！）。",
        "- **卡片与内嵌槽表面**：浅色卡片 `#FFFFFF`、深色卡片 `#1F1F24`；浅色内嵌槽 `#EFECE6`、深色内嵌槽 `#2A2A32`。",
        "- **单一交互强调色（Max 1 Single Accent）**：赤陶信号橙 `#D95D39`（浅色）与 `#E87452`（深色），严禁蓝紫霓虹渐变。",
        "- **语义状态反馈色（必须搭配 SF Symbols 图标与中文说明，满足 WCAG `4.5:1` 对比度）**：验证通过 `#1F7A5C` / `#3CC495`，风险预警 `#B86E00` / `#F0A432`，错误拦截 `#C93B3B` / `#F26B6B`。",
        "- **字体栈与几何栅格**：`New York` 衬线标题 + `SF Pro` 正文 + `SF Mono` / `JetBrains Mono` 代码载荷（严禁使用 `Inter` 或 `Roboto` 字体）；严格执行 `8pt` 间距栅格、卡片圆角与最小 `44×44pt` 底部拇指热区触控尺寸，弹簧物理动画完整遵循 `accessibilityReduceMotion` 减弱动态效果。",
        "",
        "## 四、第二轮（Round 2）工程实现与 Pre-Commit 门禁流水线",
        "在后续进入 Round 2 编码实现阶段时，每个功能切片必须按序通过四道自动化与人工评审门禁："
        "第一步核对 `brand-spec.md` 令牌与文件行数四步分诊；第二步采用 `@Observable` 与 `NavigationStack` 编写单职责视图（`var body <= 80` 行，课程题库外置 JSON）；"
        "第三步运行 `python3 .agents/skills/swift-software-engineering/scripts/check_swift_sizes.py --diff` 确保零超长文件；"
        "第四步完成 `swiftui-design-skill` 五维 `>= 7/10` 视觉审查与 `swiftui-pro` 无障碍及 Swift 6 并发逐项核验清单（Checklist）。",
        *R2_SKILL_GOV_SECTIONS,
        *sg_module_notes,
    ]
    (docs_dir / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md").write_text(
        "\n".join(sg_sections) + "\n", encoding="utf-8"
    )
