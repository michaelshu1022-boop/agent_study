from __future__ import annotations

import re

from analyzers_docs import cjk_stats, get_docs_snapshot
from models import SuiteCollector
from tier1_skills_workspace import REQUIRED_DESIGN_FILES


def run_tier1_docs_b(c: SuiteCollector) -> None:
    snap = get_docs_snapshot(c)
    dp = snap.dp_text or ""
    sg = snap.sg_text or ""
    docs = snap.combined

    # --- F10: Curriculum Pillar 4 — Agent Harness (5 checks) ---
    p_har = snap.pillars.get("F10_HARNESS")
    har_body = p_har.body if p_har else ""
    har_chs = snap.micro_chapters.get("F10_HARNESS", [])

    c.check(
        "T1-F10-01", 1, "F10",
        "Dedicated Agent Harness pillar section with >= 6 finely split micro-chapters",
        lambda: (p_har is not None and len(har_chs) >= 6, f"found={p_har is not None}, micro_chapters={len(har_chs)}"),
    )

    def _f10_02() -> tuple[bool, str]:
        loop = bool(re.search(r"控制循环|Control\s*Loop|推理|观察|外骨骼|操作系统|Runtime", har_body, re.I))
        stop = bool(re.search(r"停机策略|Termination\s*Policy|退出条件|停止条件|防早退|死循环|Stop\s*Policy", har_body, re.I))
        return (loop and stop, f"control_loop={loop}, termination_policy={stop}")

    c.check("T1-F10-02", 1, "F10", "Outer control loop and engineered termination policies", _f10_02)

    def _f10_03() -> tuple[bool, str]:
        comp = bool(re.search(r"压缩|Compaction|裁剪|摘要", har_body, re.I))
        drift = bool(re.search(r"漂移|失忆|遗忘|Drift", har_body, re.I))
        anchors = bool(re.search(r"BRIEFING\.md|progress\.md|🔒|锚点", har_body, re.I))
        return (comp and drift and anchors, f"compaction={comp}, drift={drift}, anchors={anchors}")

    c.check("T1-F10-03", 1, "F10", "Context compaction and anti-drift anchors (BRIEFING.md / progress.md)", _f10_03)

    def _f10_04() -> tuple[bool, str]:
        sbx = bool(re.search(r"沙箱|Sandbox|microVM|Firecracker|容器", har_body, re.I))
        sec = bool(re.search(r"密钥|代理换票|明文|proxy|secret|Token|凭证", har_body, re.I))
        ro = bool(re.search(r"只读|read[\s-]*only|不可写", har_body, re.I))
        gate = bool(re.search(r"验证门禁|Verification\s*Gate|编译器|单测|单元测试|Linter|Schema", har_body, re.I))
        return (sbx and sec and ro and gate, f"sandbox={sbx}, secret_proxy={sec}, ro_tests={ro}, gate={gate}")

    c.check("T1-F10-04", 1, "F10", "Sandboxing, secret isolation, read-only tests, and verification gates", _f10_04)

    def _f10_05() -> tuple[bool, str]:
        hitl = bool(re.search(r"HITL|Human-in-the-Loop|人类卡点|人工审批|分级授权|按手印", har_body, re.I))
        bud = bool(re.search(r"预算|熔断|截断|上限|超时|Budget|Truncation|ContentOffset", har_body, re.I))
        evals = bool(re.search(r"Pass@(?:k|\d+)", har_body, re.I)) and bool(re.search(r"Pass\^(?:k|\d+)", har_body, re.I))
        return (hitl and bud and evals, f"hitl={hitl}, budgets={bud}, Pass@k_vs_Pass^k={evals}")

    c.check("T1-F10-05", 1, "F10", "Risk-tiered HITL, cost/truncation budgets, and Eval Harnesses Pass@k vs Pass^k", _f10_05)

    # --- F11: Curriculum Pillar 5 — Multi-Agent Collaboration (5 checks) ---
    p_ma = snap.pillars.get("F11_MULTI_AGENT")
    ma_body = p_ma.body if p_ma else ""
    ma_chs = snap.micro_chapters.get("F11_MULTI_AGENT", [])

    c.check(
        "T1-F11-01", 1, "F11",
        "Dedicated Multi-Agent pillar section with >= 6 finely split micro-chapters",
        lambda: (p_ma is not None and len(ma_chs) >= 6, f"found={p_ma is not None}, micro_chapters={len(ma_chs)}"),
    )

    def _f11_02() -> tuple[bool, str]:
        single = bool(re.search(r"单兵|单智能体|单\s*Agent|Single[\s-]*Agent", ma_body, re.I))
        bar = bool(re.search(r"污染|并行|挑刺|隔离|何时|边界|炫技|耦合", ma_body, re.I))
        return (single and bar, f"single_agent={single}, decision_bar={bar}")

    c.check("T1-F11-02", 1, "F11", "Single-agent vs multi-agent architectural decision bar", _f11_02)

    def _f11_03() -> tuple[bool, str]:
        ow = bool(re.search(r"Orchestrator[\s-]*Worker|总指挥|指挥官", ma_body, re.I))
        sw = bool(re.search(r"Swarm|扇出|扇入|Fan[\s-]*out|Fan[\s-]*in|并行探路", ma_body, re.I))
        return (ow and sw, f"orchestrator_worker={ow}, swarm_fan_out_in={sw}")

    c.check("T1-F11-03", 1, "F11", "Orchestrator-Worker hierarchy and Swarm parallel fan-out/fan-in", _f11_03)

    def _f11_04() -> tuple[bool, str]:
        roles = [r for r in ("Explorer", "Worker", "Reviewer", "Challenger", "Auditor") if re.search(rf"\b{r}\b", ma_body, re.I)]
        ho = bool(re.search(r"handoff\.md|Handoff|五段式|重内容走文件|文件传内容|Files\s*for\s*content", ma_body, re.I))
        return (len(roles) == 5 and ho, f"roles={roles}, handoff_protocol={ho}")

    c.check("T1-F11-04", 1, "F11", "5-role pipeline (Explorer->Worker->Reviewer->Challenger->Auditor) & handoff.md", _f11_04)

    def _f11_05() -> tuple[bool, str]:
        wt = bool(re.search(r"git\s*worktree|worktree", ma_body, re.I))
        succ = bool(re.search(r"Self[\s-]*Succession|灵魂转世|上下文接力|夺舍|分身接力|接力", ma_body, re.I))
        osc = bool(re.search(r"Oscillation|乒乓|死磕熔断|循环拉闸|震荡|熔断", ma_body, re.I))
        return (wt and succ and osc, f"worktree={wt}, self_succession={succ}, oscillation_guard={osc}")

    c.check("T1-F11-05", 1, "F11", "git worktree workspace isolation, self-succession, and oscillation breakers", _f11_05)

    # --- F12: Curriculum Pillar 6 — Frontier Agent Topics (6 checks) ---
    p_fr = snap.pillars.get("F12_FRONTIER")
    fr_body = p_fr.body if p_fr else ""
    fr_chs = snap.micro_chapters.get("F12_FRONTIER", [])

    c.check(
        "T1-F12-01", 1, "F12",
        "Dedicated Frontier Topics pillar section with >= 6 finely split micro-chapters",
        lambda: (p_fr is not None and len(fr_chs) >= 6, f"found={p_fr is not None}, micro_chapters={len(fr_chs)}"),
    )

    def _f12_02() -> tuple[bool, str]:
        cua = bool(re.search(r"Computer[\s-]*Use|GUI\s*Agent|\bCUA\b|视觉代驾|屏幕操作|点屏幕", fr_body, re.I))
        som = bool(re.search(r"Set-of-Marks|\bSoM\b|无障碍树|Accessibility\s*Tree|\bDOM\b", fr_body, re.I))
        inj = bool(re.search(r"注入|Prompt\s*Injection|优先.*(?:API|MCP)|确定性", fr_body, re.I))
        return (cua and som and inj, f"cua={cua}, som_dom={som}, injection_api_fallback={inj}")

    c.check("T1-F12-02", 1, "F12", "Computer-Use / GUI agents, Set-of-Marks grounding, and visual injection", _f12_02)

    def _f12_03() -> tuple[bool, str]:
        dur = bool(re.search(r"Durable|持久化|超长待机|长周期|跨天|Long[\s-]*Horizon", fr_body, re.I))
        ev = bool(re.search(r"事件溯源|Event\s*Sourcing|幂等|Idempoten|重放|Replay|Checkpoint|断点", fr_body, re.I))
        return (dur and ev, f"durable_agents={dur}, event_sourcing_replay={ev}")

    c.check("T1-F12-03", 1, "F12", "Long-horizon durable agents — event sourcing, checkpointing & replay", _f12_03)

    def _f12_04() -> tuple[bool, str]:
        tts = bool(re.search(r"Test[\s-]*Time\s*Scaling|Best-of-N|\bPRM\b|过程奖励模型|树搜索|MCTS|跨家族|Cross[\s-]*Family", fr_body, re.I))
        rh = bool(re.search(r"Reward[\s-]*Hacking|奖励黑客|反作弊|法医|Forensic|篡改测试|删.*单测|git\s*diff", fr_body, re.I))
        return (tts and rh, f"test_time_scaling={tts}, anti_reward_hacking={rh}")

    c.check("T1-F12-04", 1, "F12", "Verifier-guided test-time scaling and forensic anti-reward-hacking audits", _f12_04)

    def _f12_05() -> tuple[bool, str]:
        arch = bool(re.search(r"WebRTC|\bVAD\b|STT|TTS|Speech-to-Speech|\bS2S\b|全双工|实时语音", fr_body, re.I))
        bi = bool(re.search(r"Barge[\s-]*in|插嘴|打断", fr_body, re.I))
        return (arch and bi, f"voice_arch={arch}, barge_in={bi}")

    c.check("T1-F12-05", 1, "F12", "Realtime duplex voice agents — WebRTC/VAD vs S2S and barge-in", _f12_05)

    def _f12_06() -> tuple[bool, str]:
        camel = bool(re.search(r"\bCaMeL\b|Dual[\s-]*LLM|双模型|Capability\s*Security|能力安全", fr_body, re.I))
        prov = bool(re.search(r"控制流|数据流|数据血缘|血缘|Provenance", fr_body, re.I))
        ma_hop = bool(re.search(r"多智能体|跨\s*Agent|Can\s*CaMeLs\s*Talk|串门|传递|传播", fr_body, re.I))
        return (camel and prov and ma_hop, f"camel={camel}, provenance={prov}, multi_agent_hop={ma_hop}")

    c.check("T1-F12-06", 1, "F12", "DeepMind CaMeL capability security and multi-agent provenance propagation", _f12_06)

    # --- F13: Practice, Instant Feedback, Progress, Vault & FSRS Review (5 checks) ---
    def _f13_01() -> tuple[bool, str]:
        archetypes = [
            tag for tag, pat in (
                ("packet_assembly", r"拼装|组装|JSON-RPC|报文|Packet\s*Assembly"),
                ("toxic_audit", r"投毒|排雷|找茬|毒代码|恶意字段|Tap-to-Audit|Poison"),
                ("routing_state", r"路由|状态机|流转模拟|连线|Simulator|agent-card"),
                ("trace_scrubber", r"轨迹|重放|外骨骼开关|防线开关|Scrubber|Replay"),
                ("clinic_triage", r"急诊|抢救|处方|分诊|诊断|Clinic"),
            )
            if re.search(pat, dp, re.I)
        ]
        return (len(archetypes) >= 4, f"exercise_archetypes={archetypes}")

    c.check("T1-F13-01", 1, "F13", ">= 4 interactive non-trivia exercise mechanics specified", _f13_01)

    def _f13_02() -> tuple[bool, str]:
        sheet = bool(re.search(r"底部抽屉|半屏|反馈抽屉|Bottom\s*Sheet|presentationDetents|反馈卡", dp, re.I))
        coach = bool(re.search(r"为什么错|错因|人话解析|即时反馈|纠偏|不惩罚|Haptic|触觉", dp, re.I))
        return (sheet and coach, f"bottom_sheet={sheet}, human_coaching={coach}")

    c.check("T1-F13-02", 1, "F13", "Bottom-sheet instant corrective coaching and paired sensory feedback", _f13_02)

    def _f13_03() -> tuple[bool, str]:
        streak = bool(re.search(r"火花|连胜|连续|Streak", dp, re.I))
        shield = bool(re.search(r"护盾|冻结|请假|免死|Freeze|Shield|零焦虑", dp, re.I))
        radar = bool(re.search(r"掌握度|雷达|星图|能力图谱|Mastery", dp, re.I))
        return (streak and shield and radar, f"streak={streak}, shield={shield}, mastery_map={radar}")

    c.check("T1-F13-03", 1, "F13", "Low-anxiety momentum streak with freeze shields and 6-pillar mastery map", _f13_03)

    def _f13_04() -> tuple[bool, str]:
        vault = bool(re.search(r"手账库|知识库|收藏库|卡片库|Vault", dp, re.I))
        search = bool(re.search(r"检索|搜索|筛选|速查|导出|Search", dp, re.I))
        return (vault and search, f"vault={vault}, searchable={search}")

    c.check("T1-F13-04", 1, "F13", "Searchable Craft Knowledge Vault specified", _f13_04)

    def _f13_05() -> tuple[bool, str]:
        fsrs = bool(re.search(r"\bFSRS\b|间隔重复|记忆曲线|遗忘曲线|Spaced\s*Repetition", dp, re.I))
        clinic = bool(re.search(r"30\s*秒|急诊室|抢救.*Agent|Emergency\s*Clinic", dp, re.I))
        return (fsrs and clinic, f"fsrs_spaced_review={fsrs}, 30s_clinic={clinic}")

    c.check("T1-F13-05", 1, "F13", "FSRS spaced-repetition schedule and 30s Emergency Agent Clinic", _f13_05)

    # --- F14: Visual & Interaction System + Plain-Language Wild & Human Tone Guide (6 checks) ---
    def _f14_01() -> tuple[bool, str]:
        core = ("#F7F5F0", "#161618", "#D95D39", "#E87452")
        in_dp = all(h.lower() in dp.lower() for h in core)
        in_sg = all(h.lower() in sg.lower() for h in core)
        sem = all(h.lower() in docs.lower() for h in ("#1F7A5C", "#B86E00", "#C93B3B"))
        return (in_dp and in_sg and sem, f"core_in_dp={in_dp}, core_in_sg={in_sg}, semantic_in_docs={sem}")

    c.check("T1-F14-01", 1, "F14", "Locked Light/Dark brand hex palette and semantic status tokens documented", _f14_01)

    def _f14_02() -> tuple[bool, str]:
        fonts = bool(re.search(r"New\s*York|\.serif", docs, re.I)) and bool(
            re.search(r"SF\s*Pro", docs, re.I)
        ) and bool(re.search(r"SF\s*Mono|JetBrains\s*Mono", docs, re.I))
        dt = bool(re.search(r"Dynamic\s*Type|动态字号|@ScaledMetric|ViewThatFits", docs, re.I))
        grid = bool(re.search(r"8\s*pt", docs, re.I))
        touch = bool(re.search(r"44\s*(?:[×x*]\s*44)?\s*(?:pt|px)", docs, re.I))
        thumb = bool(re.search(r"拇指|Thumb\s*Zone", docs, re.I))
        return (fonts and dt and grid and touch and thumb, f"fonts={fonts}, dt={dt}, 8pt={grid}, 44pt={touch}, thumb={thumb}")

    c.check("T1-F14-02", 1, "F14", "Typography stack, Dynamic Type, 8pt grid, and 44x44pt thumb-zone ergonomics", _f14_02)

    def _f14_03() -> tuple[bool, str]:
        sp = bool(re.search(r"弹簧|Spring|dampingFraction|stiffness", docs, re.I))
        hap = bool(re.search(r"sensoryFeedback|Haptic|触觉|震动|FeedbackGenerator", docs, re.I))
        rm = bool(re.search(r"accessibilityReduceMotion|prefers-reduced-motion|减弱动态效果|Reduce\s*Motion", docs, re.I))
        return (sp and hap and rm, f"spring={sp}, haptics={hap}, reduce_motion={rm}")

    c.check("T1-F14-03", 1, "F14", "Spring physics, haptics, and Reduce Motion accessibility documented", _f14_03)

    def _f14_04() -> tuple[bool, str]:
        req = [rel.split("/")[-1] for rel in REQUIRED_DESIGN_FILES]
        miss = [f for f in req if f not in dp]
        return (not miss, "All 12 design reference files cited in DESIGN_PLAN_ZH.md" if not miss else f"Missing: {miss}")

    c.check("T1-F14-04", 1, "F14", "Explicit cross-references in DESIGN_PLAN_ZH.md to all 12 design/ artifacts", _f14_04)

    c.check(
        "T1-F14-05", 1, "F14",
        ">= 12 distinct verbatim plain-language & slightly wild Chinese copy examples",
        lambda: (len(snap.tone_examples) >= 12, f"extracted_tone_examples={len(snap.tone_examples)} (min 12)"),
    )

    def _f14_06() -> tuple[bool, str]:
        cats = {
            "hooks": bool(re.search(r"钩子|暴论|开场|导读|正文讲解|概念拆解", dp)),
            "challenges": bool(re.search(r"题干|提问|挑战|互动题|演练场景", dp)),
            "wrong_answer": bool(re.search(r"答错|错题|错误反馈|翻车|纠偏|安抚", dp)),
            "review_nudge": bool(re.search(r"复习提醒|火花|推送|闪卡|召回|护盾", dp)),
        }
        return (all(cats.values()), f"touchpoint_categories={cats}")

    c.check("T1-F14-06", 1, "F14", "Multi-touchpoint tone coverage across hooks, challenges, feedback, and nudges", _f14_06)

    # --- F15: Three-Skill Implementation Governance Blueprint (6 checks) ---
    def _f15_01() -> tuple[bool, str]:
        if snap.sg_text is None:
            return False, snap.sg_err or "Missing SKILL_GOVERNANCE_AND_TOKENS_ZH.md"
        cjk_n, _, _ = cjk_stats(sg)
        return (cjk_n >= 2000, f"SKILL_GOVERNANCE_AND_TOKENS_ZH.md CJK_chars={cjk_n} (min 2000)")

    c.check("T1-F15-01", 1, "F15", "Companion docs/SKILL_GOVERNANCE_AND_TOKENS_ZH.md exists and is substantive", _f15_01)

    def _f15_02() -> tuple[bool, str]:
        s1 = ".agents/skills/swift-software-engineering" in dp and bool(re.search(r"haskell-learning-iphone|b7ca60ee", dp, re.I))
        s2 = ".agents/skills/swiftui-design-skill" in dp and bool(re.search(r"wholiver/swiftui-design-skill|2c82638", dp, re.I))
        s3 = ".agents/skills/swiftui-pro" in dp and bool(re.search(r"twostraws/SwiftUI-Agent-Skill|f2920b6", dp, re.I))
        return (s1 and s2 and s3, f"s1={s1}, s2={s2}, s3={s3}")

    c.check("T1-F15-02", 1, "F15", "All 3 installed skill paths and exact provenance sources documented", _f15_02)

    def _f15_03() -> tuple[bool, str]:
        dag = all(k in docs for k in ("AgentStudy", "Features", "Models", "Services"))
        caps = bool(re.search(r"\b(?:400|500)\b", docs)) and bool(re.search(r"\b(?:550|650)\b", docs)) and bool(re.search(r"\b80\b", docs))
        script = "check_swift_sizes.py" in docs
        return (dag and caps and script, f"dag={dag}, file_caps={caps}, check_swift_sizes={script}")

    c.check("T1-F15-03", 1, "F15", "swift-software-engineering governance — module DAG, file caps & check_swift_sizes.py", _f15_03)

    def _f15_04() -> tuple[bool, str]:
        bs = "brand-spec.md" in docs
        slop = bool(re.search(r"anti-ai-slop|Anti[\s-]*Slop|反\s*AI|廉价感|模板味", docs, re.I))
        gate = bool(re.search(r"7\s*/\s*10|7\s*分|>= ?7", docs, re.I))
        return (bs and slop and gate, f"brand_spec={bs}, anti_slop={slop}, 5_dim_7_of_10={gate}")

    c.check("T1-F15-04", 1, "F15", "swiftui-design-skill governance — brand-spec.md, anti-slop & 5-dim >=7/10 gate", _f15_04)

    def _f15_05() -> tuple[bool, str]:
        obs = "@Observable" in docs
        nav = "NavigationStack" in docs
        mod = bool(re.search(r"foregroundStyle|clipShape|sensoryFeedback", docs))
        conc = bool(re.search(r"Swift\s*6|async\s*/\s*await|Sendable|DispatchQueue|GCD", docs, re.I))
        return (obs and nav and mod and conc, f"Observable={obs}, NavigationStack={nav}, modifiers={mod}, swift6={conc}")

    c.check("T1-F15-05", 1, "F15", "swiftui-pro governance — @Observable, NavigationStack, modifiers & Swift 6", _f15_05)

    def _f15_06() -> tuple[bool, str]:
        ok = (
            "brand-spec.md" in sg
            and "check_swift_sizes.py" in sg
            and "@Observable" in sg
            and bool(re.search(r"流程|流水线|门禁|Checklist|Pre-commit|Round\s*2|第二轮|实现阶段", sg, re.I))
        )
        return (ok, f"end_to_end_round2_workflow_in_SG={ok}")

    c.check("T1-F15-06", 1, "F15", "End-to-end Round-2 implementation & pre-commit workflow in SKILL_GOVERNANCE_AND_TOKENS_ZH.md", _f15_06)
