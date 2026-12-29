import Foundation

/// Handcrafted multi-chapter engineering scenario synthesis bank (`7 units × 3 = 21` questions)
/// powering `UnitMasteryExamEngine` without borrowing unrelated sibling flashcards as distractors.
internal enum UnitMasterySynthesisCatalog: Sendable {
    private struct QuestionSeed: Sendable {
        let id: String
        let chapterID: String
        let chapterCode: String
        let knowledgePointTitle: String
        let prompt: String
        let correctOption: String
        let distractorA: String
        let distractorB: String
        let explanation: String
    }

    static func questions(for pillar: PillarID) -> [UnitExamQuestion] {
        seeds(for: pillar).map { buildQuestion(from: $0) }
    }

    private static func buildQuestion(from seed: QuestionSeed) -> UnitExamQuestion {
        let tagged = [
            (text: seed.correctOption, isCorrect: true),
            (text: seed.distractorA, isCorrect: false),
            (text: seed.distractorB, isCorrect: false)
        ]
        let shuffleSeed = LessonExerciseRandomizer.sessionSeed(lessonID: seed.id, attemptCount: 6)
        let shuffled = LessonExerciseRandomizer.seededShuffle(tagged, seed: shuffleSeed)
        let correctIndex = shuffled.firstIndex(where: \.isCorrect) ?? 0
        return UnitExamQuestion(
            id: seed.id,
            chapterID: seed.chapterID,
            chapterCode: seed.chapterCode,
            prompt: seed.prompt,
            options: shuffled.map(\.text),
            correctIndex: correctIndex,
            explanation: seed.explanation,
            knowledgePointTitle: seed.knowledgePointTitle
        )
    }

    private static func seeds(for pillar: PillarID) -> [QuestionSeed] {
        switch pillar {
        case .llmFoundations: unit1Seeds
        case .agenticWorkflows: unit2Seeds
        case .reflectionPattern: unit3Seeds
        case .toolUseMcp: unit4Seeds
        case .evalsErrorAnalysis: unit5Seeds
        case .planningMultiAgent: unit6Seeds
        case .productionEngineering: unit7Seeds
        }
    }

    // MARK: - Unit 1: LLM Foundations (ch-01-01 ... ch-01-08)

    private static let unit1Seeds: [QuestionSeed] = [
        QuestionSeed(
            id: "syn-u1-q1", chapterID: "ch-01-04", chapterCode: "1.4",
            knowledgePointTitle: "Structured Outputs 与截断守卫综合",
            prompt: "线上账单抽取接口偶发 JSON 解析失败，监控显示部分响应因触发长度上限被截断，同时字段类型仍存在业务越界。哪套组合修复方案最可靠？",
            correctOption: "启用 strict JSON Schema 约束解码，先校验 finish_reason 再执行业务范围与类型复核",
            distractorA: "提高 temperature 并在系统提示词中重复强调输出合法 JSON，遇到解析失败直接静默丢弃",
            distractorB: "把 max_tokens 调至窗口上限并改用正则提取大括号子串，跳过 finish_reason 状态判断",
            explanation: "strict JSON Schema 保证语法结构，但截断检测需靠 finish_reason，金额与日期等业务边界仍需应用层代码复核。"
        ),
        QuestionSeed(
            id: "syn-u1-q2", chapterID: "ch-01-02", chapterCode: "1.2",
            knowledgePointTitle: "长上下文衰减与角色边界隔离综合",
            prompt: "多轮客服 API 在第 25 轮后开始无视早期安全规则，且偶发被用户输入中的伪造指令劫持。应如何重构每次请求的 messages 组装策略？",
            correctOption: "固定静态 System 规则于首位、严守角色边界隔离，并对早期长历史做摘要裁剪控制水位",
            distractorA: "把用户最新提问直接拼入 System 角色以抬高注意力权重，同时完整保留全部 25 轮原始报文",
            distractorB: "只在首轮发送一次 System 提示词，后续轮次仅传最新一条 User 消息来依赖服务端记住状态",
            explanation: "LLM API 本身无状态，必须每轮重传 messages；通过静态 System 首位固定、严守角色边界并压缩早期历史才能同时防衰减与防注入。"
        ),
        QuestionSeed(
            id: "syn-u1-q3", chapterID: "ch-01-07", chapterCode: "1.7",
            knowledgePointTitle: "多模态视觉、序列化与成本分档综合",
            prompt: "财务团队要批量解析 10 万份扫描表格发票并输出结构化台账，既要避免版面错行又要压低 Token 账单。哪种管线设计性价比最高？",
            correctOption: "用多模态视觉模型直读版面，紧凑序列化结构化载荷，并按难易度采用两阶段模型路由",
            distractorA: "先用纯文本 OCR 压成无排版字符串，再将美化缩进的完整 JSON 交给旗舰模型复核",
            distractorB: "把每张发票按最高分辨率切图全部送入推理模型直出报告，通过关闭缓存确保每次独立计算",
            explanation: "扫描表格依赖视觉模型保留行列空间关系，紧凑 JSON 消除空白 Token，两阶段大小模型路由则能显著压缩批量账单。"
        )
    ]

    // MARK: - Unit 2: Agentic Workflows (ch-02-01 ... ch-02-08)

    private static let unit2Seeds: [QuestionSeed] = [
        QuestionSeed(
            id: "syn-u2-q1", chapterID: "ch-02-02", chapterCode: "2.2",
            knowledgePointTitle: "自主度光谱与业务风险分级综合",
            prompt: "企业要落地两类应用：一类是规则清晰的发票入账提取，另一类是高风险核心配置修改。如何对照自主度光谱与人机边界选型？",
            correctOption: "发票入账用低自主确定性工作流，核心配置修改采用 Copilot 共享状态由人工确认后再落盘",
            distractorA: "两类场景统一交给高自主后台 Autopilot 自由规划步骤，并在夜间无人值守窗口直接覆写主库",
            distractorB: "发票入账交给单次长提示词一次直出，核心配置修改改为无审批多步循环直到自检通过为止",
            explanation: "遵循最低够用原则：流程清晰的任务优先低自主确定性工作流，高风险写操作需保留人类审批门禁（Copilot/HITL）。"
        ),
        QuestionSeed(
            id: "syn-u2-q2", chapterID: "ch-02-05", chapterCode: "2.5",
            knowledgePointTitle: "任务拆解、并行加速与模块化综合",
            prompt: "一个竞品调研工作流需要同时抓取 6 个独立信源、提取关键事实并汇总成报告，目前串行单次提示耗时长且经常漏项。应如何改造架构？",
            correctOption: "拆分为抓取、抽取、校验与汇总模块，6 路信源并行拉取并按环节替换最合适的模型与工具",
            distractorA: "保留单次超长提示词，将 6 个网页全文拼接在同一段上下文里要求模型一次性输出完整报告",
            distractorB: "强制 6 个信源按固定顺序串行调用同一旗舰模型，每步都把前序全部原始网页继续往下透传",
            explanation: "将任务递归拆解为清晰积木块，对无依赖子任务做并行扇出并按环节模块化选型，可同时提升质量与端到端吞吐。"
        ),
        QuestionSeed(
            id: "syn-u2-q3", chapterID: "ch-02-08", chapterCode: "2.8",
            knowledgePointTitle: "研究助手实战与 Trace 客观评测综合",
            prompt: "端到端研究助手上线首周偶发漏引用或提及禁词，团队争论该先换更贵模型还是先调提示词语气。按工程纪律第一步该怎么做？",
            correctOption: "保留每步完整 Trace 定位失效环节，并补齐正则违禁词与引用校验等客观脚本形成评测基线",
            distractorA: "只记录最终回答隐藏中间 Trace，直接将全部节点升级到最贵旗舰模型后靠人工抽看几条放行",
            distractorB: "先花两周重写系统提示词润色文风，等用户反馈不再投诉后再补建自动化回归测试与日志",
            explanation: "构建研究助手的核心习惯是全程留存 Trace、先查真实失败步骤，并用确定性脚本对客观规则建立可复现评测基线。"
        )
    ]

    // MARK: - Unit 3: Reflection Pattern (ch-03-01 ... ch-03-08)

    private static let unit3Seeds: [QuestionSeed] = [
        QuestionSeed(
            id: "syn-u3-q1", chapterID: "ch-03-05", chapterCode: "3.5",
            knowledgePointTitle: "外部反馈驱动 V1 → V2 实质跃升综合",
            prompt: "生成数据分析图表与 SQL 的 Agent 在纯文本自我反思 3 轮后，依然反复产出坐标轴重叠的图与符号相反的销售额。根因与破局方案是什么？",
            correctOption: "纯自省缺乏真实环境观测，应把渲染图喂给 VLM 审稿并将 SQL 实际查询前几行回传触发修订",
            distractorA: "把反思提示词扩写到千字并要求模型按 1–5 分给自己打分，直到自评拿到满分再输出最终稿",
            distractorB: "将最大反思轮次从 3 轮拉高到 12 轮并调高采样温度，靠多轮文本重写自然逼近正确答案",
            explanation: "纯自我反思很快见顶；接入真实外部信号（VLM 看渲染图、执行 SQL 看真实 DataFrame）才是驱动 V1 → V2 跃升的关键。"
        ),
        QuestionSeed(
            id: "syn-u3-q2", chapterID: "ch-03-04", chapterCode: "3.4",
            knowledgePointTitle: "二元 Rubric 与确定性校验组合综合",
            prompt: "营销文案反思流水线需要同时把关“零竞品词、不超过 10 词”与“卖点清晰度”。如何设计评测器才能避免打分漂移与位置偏差？",
            correctOption: "竞品词与词数交给正则和代码确定性校验，卖点清晰度用二元 Rubric 清单并随机交换对照位",
            distractorA: "所有维度统一交给同一个 LLM 裁判按 1–5 分综合打分，并固定把 V2 放在选项二方便横向对比",
            distractorB: "先用字符串截断强行砍掉第 10 词后的文本，再把残缺句子送给文本模型做单次主观打分放行",
            explanation: "能用代码精确判定的规则绝不交给 LLM 估猜；主观维度采用细粒度二元 Rubric 并消除 A/B 位置偏差，结果才稳定可复现。"
        ),
        QuestionSeed(
            id: "syn-u3-q3", chapterID: "ch-03-08", chapterCode: "3.8",
            knowledgePointTitle: "生产级反思护栏与防退化机制综合",
            prompt: "生产环境开启 Reflection 后偶发 V2 改坏原本正确的 V1，且个别样本陷入反复改写耗尽预算。上线前必须补齐哪组护栏？",
            correctOption: "配置最大轮次上限与通过即停条件，量化验证 V2 优于 V1 才采纳，并沉淀教训供跨轮复用",
            distractorA: "取消轮次上限要求模型改到零告警为止，且默认用最后一轮产物直接覆盖 V1 简化状态管理",
            distractorB: "将每轮反思中间草稿全部清空不留日志，仅在端到端超时报错时回退到空字符串兜底返回",
            explanation: "生产反思闭环必须有界（max_rounds + 早停）且防退化（验证 V2 > V1 才替换，否则回退保留更优版本）。"
        )
    ]

    // MARK: - Unit 4: Tool Use, Sandboxes & MCP (ch-04-01 ... ch-04-08)

    private static let unit4Seeds: [QuestionSeed] = [
        QuestionSeed(
            id: "syn-u4-q1", chapterID: "ch-04-05", chapterCode: "4.5",
            knowledgePointTitle: "破坏性工具防线与有界调用循环综合",
            prompt: "客服邮件 Agent 同时拥有查单、起草与“批量删除历史工单 / 发起退款”工具，且偶发在工具报错后死循环重试。生产上线应补齐哪些防线？",
            correctOption: "对删除与退款强制人工审批（HITL）及幂等键，并为工具循环设置 max_turns 熔断上限",
            distractorA: "在 System Prompt 里叮嘱模型谨慎删除即可放行自动执行，同时取消轮次限制确保任务必达",
            distractorB: "把所有读写接口合并为一个通用超级工具减少切换，遇到异常时在客户端无限退避自动重试",
            explanation: "模型只负责提出工具调用请求，宿主代码必须对破坏性操作加装 HITL 审批与幂等保护，并用 max_turns 防止死循环。"
        ),
        QuestionSeed(
            id: "syn-u4-q2", chapterID: "ch-04-06", chapterCode: "4.6",
            knowledgePointTitle: "代码执行沙盒与工具 Schema 契约综合",
            prompt: "数据分析 Agent 需要动态生成并执行 Python 脚本汇总用户上传的 CSV，团队讨论直接在主业务容器里用 exec() 跑脚本。最稳妥的替代方案是什么？",
            correctOption: "将生成代码放进 Firecracker/gVisor 隔离沙盒并封锁出口网络与宿主机密钥，再经结构化契约回传结果",
            distractorA: "保留在宿主机进程内执行 exec()，仅在运行前用正则屏蔽 os.system 字符串并关闭详细审计日志",
            distractorB: "把宿主机全部环境变量、外网访问权限与生产数据库主密码直接注入执行上下文，以便模型生成脚本后直连主库省去契约接口",
            explanation: "任意生成代码必须在微虚机或强隔离沙盒中运行，严禁继承宿主机环境变量与外网直连，避免单次越权拖垮主服务。"
        ),
        QuestionSeed(
            id: "syn-u4-q3", chapterID: "ch-04-07", chapterCode: "4.7",
            knowledgePointTitle: "MCP 传输规范与 Skills 渐进披露综合",
            prompt: "团队同时维护本地 stdio MCP 服务和远程 HTTP MCP 网关，并接入了 40 份 Agent Skills。以下哪组落地实践完全符合现行工程规范？",
            correctOption: "本地 stdio 日志写 stderr；远程 2026-07-28 HTTP 用 SEP-2243 头路由；Skills 按三层渐进加载",
            distractorA: "本地 stdio 用 print() 将日志输出到 stdout 排障；远程网关绑定固定会话；启动时全量加载 40 份技能正文",
            distractorB: "本地与远程 MCP 均放弃 JSON-RPC 改为手工拼接自由文本报文，并按业务时段人工轮换裁剪一半 Agent Skills 文档以压缩上下文",
            explanation: "stdio 的 stdout 专供 JSON-RPC 帧，日志必须走 stderr；2026-07-28 远程 HTTP 转向无状态与 SEP-2243 头路由；Skills 则靠三层渐进加载避免上下文膨胀。"
        )
    ]

    // MARK: - Unit 5: Evals & Error Analysis (ch-05-01 ... ch-05-08)

    private static let unit5Seeds: [QuestionSeed] = [
        QuestionSeed(
            id: "syn-u5-q1", chapterID: "ch-05-03", chapterCode: "5.3",
            knowledgePointTitle: "误差归因表与 Sprint ROI 决策综合",
            prompt: "上线首周的发票与客服流水线端到端通过率仅 62%，产品直觉想先花一周打磨回复语气。按误差分析流程团队应如何决策排期？",
            correctOption: "抽检失败 Trace 建立跨组件误差归因表，优先把唯一 Sprint 投入错误占比最高的真实瓶颈模块",
            distractorA: "跳过人工审阅 Trace，直接按产品直觉先改写语气提示词并全量升级更大模型再观察下周客诉",
            distractorB: "把单条失败 Trace 只粗略归给最后一个输出环节，等所有低占比边角问题修完再动核心模块",
            explanation: "误差分析要求先读真实失败 Trace 并公平归因到具体组件，按失败占比排序锁定 ROI 最高的瓶颈投入工程 Sprint。"
        ),
        QuestionSeed(
            id: "syn-u5-q2", chapterID: "ch-05-05", chapterCode: "5.5",
            knowledgePointTitle: "组件级 F1、安全白名单与四级阶梯综合",
            prompt: "研究助手搜索环节频繁召回仿冒域名（如 trusted.gov.evil.com）且查全率偏低，导致后续写稿失真。如何同时补强评测与修复搜索组件？",
            correctOption: "建立组件级 Precision/Recall/F1 评测，改用解析后精确域名后缀匹配白名单，并优先调优查询参数",
            distractorA: "继续用子串 in 判断域名是否包含白名单关键词，同时跳过组件级评测直接微调下游写稿大模型",
            distractorB: "只监控最终文章可读性主观均分，通过关闭域名白名单放开全网抓取来单方面推高 Recall 指标",
            explanation: "子串 in 易被仿冒域名绕过，必须解析 host 做精确后缀匹配；针对搜索瓶颈应单独测 F1 并先调非 LLM 检索参数。"
        ),
        QuestionSeed(
            id: "syn-u5-q3", chapterID: "ch-05-08", chapterCode: "5.8",
            knowledgePointTitle: "延迟成本账本与 Pass^k 发布门禁综合",
            prompt: "生产交易 Agent 单次成功率 90%，4 次采样 Pass@4 达 99.99%，但连续 4 次稳定全过率 Pass^4 仅 65.6%，且延迟偏高。发版前应如何推进？",
            correctOption: "按“先质量、再速度、后压价”顺序，用 Pass^k 作发版门禁先拉高单次稳度，再基于分步账本做并行与降本",
            distractorA: "以 Pass@4 接近 100% 为由直接全量发版，随后第一时间换成最小便宜模型把单次成本压到最低",
            distractorB: "在未拆解各步骤耗时与费用占比前直接全局砍掉检索与反思环节，用牺牲准确率换取更低首字延迟",
            explanation: "生产可靠性看连续稳定率 Pass^k 而非赌一次成功的 Pass@k；优化顺序应坚持先达质量门禁，再看耗时成本账本提速降价。"
        )
    ]

    // MARK: - Unit 6: Planning, CodeAct & Multi-Agent (ch-06-01 ... ch-06-08)

    private static let unit6Seeds: [QuestionSeed] = [
        QuestionSeed(
            id: "syn-u6-q1", chapterID: "ch-06-02", chapterCode: "6.2",
            knowledgePointTitle: "动态 JSON 计划与 CodeAct 选型综合",
            prompt: "面对用户多变的跨表零售查询需求，团队纠结该让规划器输出自由文本、严格 JSON 计划还是沙盒化 CodeAct。哪项架构选型最合理？",
            correctOption: "常规工具编排用严格四字段 JSON 计划；复杂多步组合计算在隔离沙盒内用 CodeAct，并保留异常人话兜底",
            distractorA: "让规划模型用纯自然语言输出自由步骤再靠正则逐行拆解调用，遇到跨表复杂计算直接在宿主机容器内无沙盒运行生成脚本",
            distractorB: "所有简单问答也一律生成 Python 代码交由无隔离解释器执行，查询报错时把原始堆栈直接返回给客户",
            explanation: "JSON 计划结构清晰易于确定性执行器解析；复杂逻辑可用沙盒化 CodeAct，并需对数据库或执行异常做好友好兜底。"
        ),
        QuestionSeed(
            id: "syn-u6-q2", chapterID: "ch-06-07", chapterCode: "6.7",
            knowledgePointTitle: "复合失效率、强类型路由与 Swarm 防环综合",
            prompt: "把 6 个单步准确率 92% 的专员串联，并允许专员间自由 Handoff，结果端到端成功率骤降且出现反复互相转单与丢单号。应如何重构？",
            correctOption: "精简不必要串联环节，路由改用强类型枚举契约，并为 Handoff 加装 maxHops/环路熔断与必填摘要 Schema",
            distractorA: "继续细拆成 12 个更小专员分摊职责，通过把完整 30 轮原始聊天记录全量转发来期望自然避免丢信息",
            distractorB: "用裸 json.loads() 解析自由路由文本并调高采样温度，依靠模型随机性自行跳出互相转交的死循环",
            explanation: "串联节点越多复合成功率 p^n 衰减越快；生产多智能体必须收敛深度、使用强类型路由并配齐跳数/环路熔断与结构化交接摘要。"
        ),
        QuestionSeed(
            id: "syn-u6-q3", chapterID: "ch-06-08", chapterCode: "6.8",
            knowledgePointTitle: "跨系统 A2A v1.0 与 AG-UI 协议边界综合",
            prompt: "某应用既需要把前端界面与后端 Agent 实时状态双向同步，又要调用外部合作方的黑盒合规审阅 Agent 完成长耗时任务。应如何组合协议？",
            correctOption: "前后端共享状态用 AG-UI 事件流；跨组织黑盒协作经 A2A agent-card 发现并走 Task 状态机",
            distractorA: "要求外部合作方公开全部内部提示词与记忆库，统一并入本地同一 Supervisor 进程直接读写共享内存状态",
            distractorB: "用前端定时轮询静态 JSON 文件同步进度，并在需要追加审核时把已达终态的 A2A 任务直接改回 working 复用",
            explanation: "AG-UI 专注前后端实时协同与共享状态；A2A v1.0 面向跨组织黑盒 Agent 发现与不可逆终态 Task 生命周期管理。"
        )
    ]

    // MARK: - Unit 7: Production Engineering, Memory & Security (ch-07-01 ... ch-07-08)

    private static let unit7Seeds: [QuestionSeed] = [
        QuestionSeed(
            id: "syn-u7-q1", chapterID: "ch-07-02", chapterCode: "7.2",
            knowledgePointTitle: "四层记忆、KV-Cache 与背压限流综合",
            prompt: "高并发长会话 Agent 上线后账单飙升 6 倍、首字延迟抖动且突发流量易拖垮下游 API。应优先实施哪套生产优化组合？",
            correctOption: "按四层记忆分层检索、冻结静态系统与工具前缀并将动态时间下沉尾部以保 KV-Cache，同时加装并发舱壁与限流",
            distractorA: "把每轮秒级时间戳和随机请求 ID 放进 System Prompt 开头方便追踪，并将全部历史会话塞进工作内存免去检索",
            distractorB: "每次请求动态增删 Tools 列表来缩短单次输入，同时取消下游超时与并发上限避免高并发时触发限流拒绝",
            explanation: "KV-Cache 要求前缀逐字节稳定，动态变量必须后置且勿频改工具列表；配合分层记忆与并发舱壁/背压才能稳成本抗高并发。"
        ),
        QuestionSeed(
            id: "syn-u7-q2", chapterID: "ch-07-03", chapterCode: "7.3",
            knowledgePointTitle: "LangGraph 重放幂等、CaMeL 与推理外骨骼综合",
            prompt: "一套集成 LangGraph 审批中断、外部网页摘要与 DeepSeek 推理工具调用的系统，先后遇到恢复重复扣款、网页注入越权与工具回合 400 报错。正确修复组合是什么？",
            correctOption: "扣款拆入幂等节点并设 recursion_limit；用 CaMeL 隔离规划与不可信解析；同回合保留 reasoning_content 并清洗 DSML",
            distractorA: "把扣款写在 interrupt() 前加 try/catch 挡重放；靠提示词劝模型忽略网页注入；每轮删掉 reasoning_content 省体积",
            distractorB: "直接取消 LangGraph 人工审批中断彻底回避重放问题；仅靠关键词黑名单过滤外部网页注入内容；改用纯文本提示让模型手工拼接 DSML 标记触发工具调用",
            explanation: "LangGraph interrupt() 恢复会重跑当前节点，副作用必须幂等独立；间接注入靠 CaMeL 权限隔离；DeepSeek 同回合工具循环须完整回传 reasoning_content。"
        ),
        QuestionSeed(
            id: "syn-u7-q3", chapterID: "ch-07-08", chapterCode: "7.8",
            knowledgePointTitle: "SCORE 系统设计、STAR 复盘与工程作品集综合",
            prompt: "面试官先后要求你白板设计生产客服 Agent 架构，并复盘一次真实线上故障。如何组织回答才能展现成熟 Agent 工程师的硬核功底？",
            correctOption: "白板按 SCORE（范围/编排/监控/容错/成本）逐维落地，故障按 STAR 讲清止血、归因、根治与可复现 Eval 门禁",
            distractorA: "白板只画通用模块流程图并反复强调全链路升级为最强旗舰模型，故障复盘则笼统归咎于大模型偶发幻觉且省略具体量化指标与回归用例",
            distractorB: "把架构设计与线上事故都套用同一套模糊概念，略过延迟成本账本、权限隔离与 Pass^k 压测直接承诺零出错",
            explanation: "系统设计用 SCORE 五维覆盖边界、编排、可观测、容错与经济账，事故复盘用 STAR 与量化评测门禁证明工程闭环能力。"
        )
    ]
}
