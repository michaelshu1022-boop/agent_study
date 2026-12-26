from __future__ import annotations

import re

from analyzers_docs import get_docs_snapshot
from models import SuiteCollector


def run_tier1_docs_a(c: SuiteCollector) -> None:
    snap = get_docs_snapshot(c)
    dp = snap.dp_text or ""

    # --- F5: Product Goal, Positioning & Audience (5 checks) ---
    def _f05_01() -> tuple[bool, str]:
        if snap.dp_text is None:
            return False, snap.dp_err or "Missing DESIGN_PLAN_ZH.md"
        has_h1 = bool(re.search(r"^#\s+\S+", dp, re.M))
        has_proj = bool(re.search(r"agent_study", dp, re.I))
        has_brand = bool(re.search(r"AgentStudy|智能体研习社|智能体.*学习", dp, re.I))
        return (has_h1 and has_proj and has_brand, f"h1={has_h1}, agent_study={has_proj}, brand={has_brand}")

    c.check("T1-F05-01", 1, "F5", "DESIGN_PLAN_ZH.md exists and declares product identity", _f05_01)

    def _f05_02() -> tuple[bool, str]:
        dry_pole = bool(re.search(r"晦涩|枯燥|天书|生啃|碎片化|官方文档|协议规范|技术腔|学术|Spec|RFC", dp, re.I))
        hype_or_bridge = bool(re.search(r"浅尝辄止|噱头|营销号|焦虑|系统化|拆解|实战|直觉|心智模型|桥梁|鸿沟", dp, re.I))
        return (dry_pole and hype_or_bridge, f"dry_specs_pole={dry_pole}, bridge_synthesis={hype_or_bridge}")

    c.check("T1-F05-02", 1, "F5", "Core problem solved — bridging dry protocol specs vs shallow hype", _f05_02)

    def _f05_03() -> tuple[bool, str]:
        has_sec = bool(re.search(r"目标用户|受众|用户画像|学习者|适合谁|Target\s*Audience|Personas?", dp, re.I))
        personas = [
            name for name, pat in (
                ("builders", r"产品工程师|全栈|客户端|后端|软件工程师|一线开发|程序员|Builder|Engineer|Developer"),
                ("indie", r"独立开发者|Indie\s*Hacker|创客|一人公司|个人开发者|Solo"),
                ("leads_pm", r"技术负责人|架构师|产品经理|Tech\s*Lead|\bPM\b|转型|AI\s*探索者"),
            )
            if re.search(pat, dp, re.I)
        ]
        return (has_sec and len(personas) >= 2, f"audience_section={has_sec}, personas={personas}")

    c.check("T1-F05-03", 1, "F5", "Target audience and multiple learner personas defined", _f05_03)

    def _f05_04() -> tuple[bool, str]:
        has_swiftui = bool(re.search(r"\bSwiftUI\b", dp, re.I))
        has_ios = bool(re.search(r"iPhone|iOS|iPad", dp, re.I))
        reasons = [
            tag for tag, pat in (
                ("commute_micro", r"通勤|碎片时间|随时随地|随手|口袋|日常|单手"),
                ("tactile_haptic", r"触觉|震动|Haptic|弹簧|物理手感|手势|sensoryFeedback"),
                ("native_offline", r"离线|本地|原生|低延迟|120Hz|流畅|Native"),
                ("focus_system", r"专注|零干扰|沉浸|Dynamic\s*Type|Widget|小组件|灵动岛"),
            )
            if re.search(pat, dp, re.I)
        ]
        return (has_swiftui and has_ios and len(reasons) >= 3, f"swiftui={has_swiftui}, ios={has_ios}, reasons={reasons}")

    c.check("T1-F05-04", 1, "F5", "Why native iPhone/iPad SwiftUI fits daily micro-learning", _f05_04)

    def _f05_05() -> tuple[bool, str]:
        design_only = bool(re.search(
            r"仅(?:做|限)?设计|设计阶段|纯设计|不实现\s*App|不编写.*(?:业务|应用|Swift).*代码|Design[\s-]*Only|第一轮|第二轮|Round\s*[12]",
            dp, re.I,
        ))
        domains = [
            d for d, pat in (
                ("MCP", r"\bMCP\b"),
                ("Skills", r"Skills?|技能"),
                ("A2A", r"\bA2A\b"),
                ("Harness", r"Harness|外骨骼"),
                ("MultiAgent", r"多智能体|Multi[\s-]*Agent"),
                ("Frontier", r"前沿|Frontier"),
            )
            if re.search(pat, dp, re.I)
        ]
        return (design_only and len(domains) == 6, f"design_only={design_only}, domains={domains}")

    c.check("T1-F05-05", 1, "F5", "Round 1 design-only scope and 6-domain product charter stated", _f05_05)

    # --- F6: Duolingo x Craft Learning Loop & 3-5 Min Micro-Lesson Sizing (5 checks) ---
    def _f06_01() -> tuple[bool, str]:
        duo_n = len(re.findall(r"Duolingo|多邻国", dp, re.I))
        craft_n = len(re.findall(r"\bCraft\b", dp, re.I))
        duo_dna = bool(re.search(r"闯关|路径|火花|微挑战|即时反馈|主动检索|连胜|Quest|Streak", dp, re.I))
        craft_dna = bool(re.search(r"积木|手账|卡片|文档块|折叠|纸感|层次|Block|Card", dp, re.I))
        return (
            duo_n >= 3 and craft_n >= 3 and duo_dna and craft_dna,
            f"duolingo_mentions={duo_n}, craft_mentions={craft_n}, duo_dna={duo_dna}, craft_dna={craft_dna}",
        )

    c.check("T1-F06-01", 1, "F6", "Explicit Duolingo x Craft dual-DNA synthesis", _f06_01)

    def _f06_02() -> tuple[bool, str]:
        worlds = bool(re.search(
            r"(?:九|9)\s*(?:大|个|座)?\s*(?:世界|模块|岛屿|支柱|主题|章节|Worlds?|Pillars?|Modules?)",
            dp, re.I,
        ))
        mc_total = sum(len(v) for v in snap.micro_chapters.values())
        daily = bool(re.search(r"每日|日常|连续|火花|节奏|习惯|Daily|Streak", dp, re.I))
        vault = bool(re.search(r"手账库|知识库|卡片库|收藏|随身|Vault", dp, re.I))
        return (
            worlds and mc_total >= 63 and daily and vault,
            f"9_worlds={worlds}, total_micro_chapters={mc_total} (min 63), daily_momentum={daily}, vault={vault}",
        )

    c.check("T1-F06-02", 1, "F6", "Macro learning journey — 9-world path (>=63 micro-chapters) + daily momentum + Knowledge Vault", _f06_02)

    def _f06_03() -> tuple[bool, str]:
        ok = bool(re.search(r"[23]\s*[~～\-—–至到]\s*5\s*分钟|[23]\s*-\s*5\s*min", dp, re.I))
        return (ok, f"3_to_5_min_micro_lesson_specified={ok}")

    c.check("T1-F06-03", 1, "F6", "3-5 minute micro-lesson sizing contract specified", _f06_03)

    def _f06_04() -> tuple[bool, str]:
        blocks = bool(re.search(r"[34]\s*[~～\-—–至到]\s*[56]\s*(?:张|个|块)?\s*(?:Craft\s*)?(?:积木|卡片|模块|内容块|Blocks?)|积木块|内容积木", dp, re.I))
        chals = bool(re.search(r"1\s*[~～\-—–至到]\s*[23]\s*(?:个|道|次)?\s*(?:微交互|互动|挑战|练习|实操|演练|小测|Quiz|Challenge)|微交互挑战|互动微挑战", dp, re.I))
        return (blocks and chals, f"craft_blocks={blocks}, active_mini_challenges={chals}")

    c.check("T1-F06-04", 1, "F6", "Micro-lesson anatomy — Craft reading blocks + active mini-challenges", _f06_04)

    def _f06_05() -> tuple[bool, str]:
        prog = bool(re.search(r"渐进式披露|Progressive\s*Disclosure|折叠抽屉|展开.*(?:报文|JSON|源码|细节)|掀开引擎盖|点击展开|嵌套子卡", dp, re.I))
        cards = bool(re.search(r"收藏卡|避坑卡|手账卡|随身卡|知识卡|总结卡|速查卡|Takeaway|Field\s*(?:Manual\s*)?Card", dp, re.I))
        return (prog and cards, f"progressive_drawers={prog}, collectible_cards={cards}")

    c.check("T1-F06-05", 1, "F6", "Progressive disclosure drawers and collectible takeaway cards specified", _f06_05)

    # --- F7: Curriculum Pillar 1 — MCP (6 checks) ---
    p_mcp = snap.pillars.get("F7_MCP")
    mcp_body = p_mcp.body if p_mcp else ""
    mcp_chs = snap.micro_chapters.get("F7_MCP", [])

    c.check(
        "T1-F07-01", 1, "F7",
        "Dedicated MCP pillar section with >= 6 finely split micro-chapters",
        lambda: (p_mcp is not None and len(mcp_chs) >= 6, f"found={p_mcp is not None}, micro_chapters={len(mcp_chs)}"),
    )

    c.check(
        "T1-F07-02", 1, "F7",
        "MCP Host / Client / Server 3-tier topology and JSON-RPC 2.0",
        lambda: (
            all(bool(re.search(p, mcp_body, re.I)) for p in (r"\bHost\b", r"\bClient\b", r"\bServer\b", r"JSON-RPC")),
            "Checked Host, Client, Server, JSON-RPC in MCP pillar",
        ),
    )

    def _f07_03() -> tuple[bool, str]:
        prims = all(bool(re.search(p, mcp_body, re.I)) for p in (r"\bResources?\b", r"\bPrompts?\b", r"\bTools?\b"))
        ctrl = bool(re.search(r"应用控制|系统控制|Application[\s-]*controlled|用户控制|User[\s-]*controlled|模型控制|Model[\s-]*controlled|谁握方向盘|谁说了算|控制权", mcp_body, re.I))
        annot = bool(re.search(r"ToolAnnotations|readOnlyHint|destructiveHint", mcp_body, re.I))
        is_err = bool(re.search(r"isError", mcp_body))
        return (prims and ctrl and annot and is_err, f"prims={prims}, ctrl={ctrl}, annotations={annot}, isError={is_err}")

    c.check("T1-F07-03", 1, "F7", "Resources vs Prompts vs Tools control plane + ToolAnnotations & isError: true", _f07_03)

    def _f07_04() -> tuple[bool, str]:
        c_prims = all(bool(re.search(p, mcp_body, re.I)) for p in (r"\bRoots\b", r"\bSampling\b", r"\bElicitation\b"))
        evo = bool(re.search(r"InputRequiredResult|MRTR|Multi[\s-]*Round[\s-]*Trip|SEP-2322|SEP-2577|2026-07-28|2026", mcp_body, re.I))
        return (c_prims and evo, f"roots_sampling_elicitation={c_prims}, 2026_MRTR_evolution={evo}")

    c.check("T1-F07-04", 1, "F7", "Client primitives Roots/Sampling/Elicitation + 2026 MRTR evolution", _f07_04)

    def _f07_05() -> tuple[bool, str]:
        stdio_ok = all(bool(re.search(p, mcp_body, re.I)) for p in (r"\bstdio\b", r"\bstderr\b", r"\bstdout\b"))
        shttp_ok = bool(re.search(r"Streamable\s*HTTP", mcp_body, re.I)) and bool(
            re.search(r"/mcp\b|Mcp-Session-Id|OAuth\s*2\.1", mcp_body, re.I)
        )
        return (stdio_ok and shttp_ok, f"stdio_stdout_stderr={stdio_ok}, streamable_http={shttp_ok}")

    c.check("T1-F07-05", 1, "F7", "stdio stderr framing rule vs /mcp Streamable HTTP", _f07_05)

    def _f07_06() -> tuple[bool, str]:
        tpa = bool(re.search(r"Tool\s*Poisoning|工具投毒", mcp_body, re.I))
        rug = bool(re.search(r"Rug\s*Pull|拔地毯|动态篡改", mcp_body, re.I))
        shad = bool(re.search(r"Shadowing|工具劫持|越权覆盖|同名覆盖|跨服", mcp_body, re.I))
        def_ok = bool(re.search(r"Hash|哈希|Pinning|锁死|沙箱|最小权限|OAuth", mcp_body, re.I))
        return (tpa and rug and shad and def_ok, f"tpa={tpa}, rug_pull={rug}, shadowing={shad}, defense={def_ok}")

    c.check("T1-F07-06", 1, "F7", "MCP security — Tool Poisoning, Rug Pull, Shadowing & Schema Pinning", _f07_06)

    # --- F8: Curriculum Pillar 2 — Agent Skills (5 checks) ---
    p_sk = snap.pillars.get("F8_SKILLS")
    sk_body = p_sk.body if p_sk else ""
    sk_chs = snap.micro_chapters.get("F8_SKILLS", [])

    c.check(
        "T1-F08-01", 1, "F8",
        "Dedicated Agent Skills pillar section with >= 6 finely split micro-chapters",
        lambda: (p_sk is not None and len(sk_chs) >= 6, f"found={p_sk is not None}, micro_chapters={len(sk_chs)}"),
    )

    def _f08_02() -> tuple[bool, str]:
        has_mcp = bool(re.search(r"\bMCP\b", sk_body, re.I)) and bool(
            re.search(r"手脚|工具|连接|原子能力|手术刀|连接器|Hands|API", sk_body, re.I)
        )
        has_sop = bool(re.search(r"SOP|标准作业|肌肉记忆|武功秘籍|秘籍|流程大脑|操作手册|工作流|剧本|Procedural", sk_body, re.I))
        return (has_mcp and has_sop, f"mcp_hands={has_mcp}, skills_sop_brain={has_sop}")

    c.check("T1-F08-02", 1, "F8", "MCP Tools 'hands' vs Agent Skills 'procedural SOP brain'", _f08_02)

    def _f08_03() -> tuple[bool, str]:
        skill_md = bool(re.search(r"SKILL\.md", sk_body))
        fm = bool(re.search(r"\bname\b", sk_body)) and bool(re.search(r"\bdescription\b", sk_body))
        dirs = bool(re.search(r"scripts/", sk_body)) and bool(re.search(r"references/", sk_body))
        return (skill_md and fm and dirs, f"SKILL.md={skill_md}, frontmatter={fm}, scripts_references={dirs}")

    c.check("T1-F08-03", 1, "F8", "SKILL.md folder anatomy and strict YAML frontmatter contract", _f08_03)

    def _f08_04() -> tuple[bool, str]:
        pd = bool(re.search(r"渐进式披露|Progressive\s*Disclosure", sk_body, re.I))
        tiers = bool(re.search(r"100\s*tokens?|目录|名片|元数据", sk_body, re.I)) and bool(
            re.search(r"500\s*行|5,?000\s*tokens?|5k", sk_body, re.I)
        )
        det = bool(re.search(r"确定性|脚本|scripts/|不让.*(?:心算|猜)|Deterministic", sk_body, re.I))
        return (pd and tiers and det, f"progressive_disclosure={pd}, budgets={tiers}, scripts_offload={det}")

    c.check("T1-F08-04", 1, "F8", "3-tier progressive disclosure and deterministic scripts/ offloading", _f08_04)

    def _f08_05() -> tuple[bool, str]:
        loc = bool(re.search(r"\.agents/skills", sk_body))
        prec = bool(re.search(r"优先级|覆盖|地头蛇|项目级|本地|全局|Override|Precedence|Global", sk_body, re.I))
        rules = bool(re.search(r"AGENTS\.md|GEMINI\.md|Always[\s-]*on|常驻规则|紧箍咒", sk_body, re.I))
        return (loc and prec and rules, f"local_path={loc}, precedence={prec}, vs_always_on_rules={rules}")

    c.check("T1-F08-05", 1, "F8", "Project-local .agents/skills/ override precedence vs global vs AGENTS.md", _f08_05)

    # --- F9: Curriculum Pillar 3 — A2A Protocol (5 checks) ---
    p_a2a = snap.pillars.get("F9_A2A")
    a2a_body = p_a2a.body if p_a2a else ""
    a2a_chs = snap.micro_chapters.get("F9_A2A", [])

    c.check(
        "T1-F09-01", 1, "F9",
        "Dedicated A2A pillar section with >= 6 finely split micro-chapters",
        lambda: (p_a2a is not None and len(a2a_chs) >= 6, f"found={p_a2a is not None}, micro_chapters={len(a2a_chs)}"),
    )

    def _f09_02() -> tuple[bool, str]:
        has_mcp = bool(re.search(r"\bMCP\b", a2a_body, re.I))
        contrast = bool(re.search(r"垂直|横向|水平|对等|外包|黑盒|主权|跨组织|跨厂商|不暴露|Opaque|Horizontal|Vertical|Peer", a2a_body, re.I))
        return (has_mcp and contrast, f"mentions_mcp={has_mcp}, opaque_peer_contrast={contrast}")

    c.check("T1-F09-02", 1, "F9", "Vertical MCP vs horizontal A2A opaque peer delegation", _f09_02)

    def _f09_03() -> tuple[bool, str]:
        card = bool(re.search(r"/\.well-known/agent-card\.json", a2a_body))
        legacy = bool(re.search(r"agent\.json", a2a_body))
        sec = bool(re.search(r"JWS|RFC\s*8785|签名|防伪|OAuth|mTLS", a2a_body, re.I))
        return (card and legacy and sec, f"agent_card_json={card}, legacy_agent_json={legacy}, jws_auth={sec}")

    c.check("T1-F09-03", 1, "F9", "Agent Card discovery /.well-known/agent-card.json + legacy agent.json & JWS", _f09_03)

    def _f09_04() -> tuple[bool, str]:
        req_states = ("submitted", "working", "input-required", "auth-required", "completed", "failed", "rejected")
        found = [s for s in req_states if re.search(rf"\b{re.escape(s)}\b", a2a_body, re.I)]
        has_cancel = bool(re.search(r"\bcancell?ed\b", a2a_body, re.I))
        has_ctx = bool(re.search(r"contextId", a2a_body, re.I))
        return (
            len(found) == 7 and has_cancel and has_ctx,
            f"states={len(found) + int(has_cancel)}/8, contextId={has_ctx}",
        )

    c.check("T1-F09-04", 1, "F9", "8-state Task lifecycle, interrupted states, and terminal-is-final + contextId", _f09_04)

    def _f09_05() -> tuple[bool, str]:
        model = all(bool(re.search(rf"\b{k}\b", a2a_body, re.I)) for k in ("Message", "Part", "Artifact"))
        sse = bool(re.search(r"\bSSE\b|Server-Sent\s*Events|Streaming|流式", a2a_body, re.I))
        push = bool(re.search(r"Webhook|Push\s*Notification|PushNotificationConfig|回调|回拨", a2a_body, re.I))
        return (model and sse and push, f"Message_Part_Artifact={model}, SSE={sse}, Push_Webhook={push}")

    c.check("T1-F09-05", 1, "F9", "Message / Part / Artifact data model + SSE streaming vs Push webhooks", _f09_05)
