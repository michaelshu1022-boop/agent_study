from __future__ import annotations

from pathlib import Path
import re

from analyzers_design import (
    ParsedHtmlDoc,
    analyze_html_file,
    effective_css_for_html,
    has_dom_aria_live,
    parse_css_declarations,
    validate_svg_board,
)
from models import SuiteCollector, read_utf8_strict


def _load_html(c: SuiteCollector, rel_path: str) -> tuple[ParsedHtmlDoc | None, str | None]:
    key = f"html::{rel_path}"
    if key in c.cache:
        return c.cache[key]
    res = analyze_html_file(c.root / rel_path)
    c.cache[key] = res
    return res


def _html_corpus(doc: ParsedHtmlDoc) -> str:
    js = "\n".join(code for _, _, code in doc.script_blocks)
    return doc.visible_text + "\n" + js + "\n" + doc.raw_text


def _links_tokens_css(doc: ParsedHtmlDoc) -> bool:
    return any(
        tag == "link" and "tokens.css" in target
        for _, tag, _, target in doc.local_links
    )


def run_tier1_design(c: SuiteCollector) -> None:
    root = c.root
    tokens_path = root / "design" / "styles" / "tokens.css"
    tokens_raw, tokens_err = read_utf8_strict(tokens_path)
    tokens_clean, _ = parse_css_declarations(tokens_raw) if tokens_raw else ("", [])

    # --- F16: Reference UI Direction Hub & Shared Design Tokens (6 checks) ---
    def _f16_01() -> tuple[bool, str]:
        idx_txt, ierr = read_utf8_strict(root / "design" / "index.html")
        if idx_txt is None or tokens_raw is None:
            return False, ierr or tokens_err or "Missing index.html or tokens.css"
        ib = len(idx_txt.encode("utf-8"))
        tb = len(tokens_raw.encode("utf-8"))
        return (ib >= 1500 and tb >= 800, f"index.html={ib}B, tokens.css={tb}B")

    c.check("T1-F16-01", 1, "F16", "design/index.html and design/styles/tokens.css exist and are substantive", _f16_01)

    def _f16_02() -> tuple[bool, str]:
        if not tokens_clean:
            return False, tokens_err or "Empty tokens.css"
        low = tokens_clean.lower()
        has_vars = "--" in low
        core = [h for h in ("#f7f5f0", "#161618", "#d95d39", "#e87452") if h in low]
        ver_ok = "#1f7a5c" in low or "#3cc495" in low
        warn_ok = "#b86e00" in low or "#f0a432" in low
        flt_ok = "#c93b3b" in low or "#f26b6b" in low
        ok = has_vars and len(core) == 4 and ver_ok and warn_ok and flt_ok
        return ok, f"core_hex={core}, verified={ver_ok}, warn={warn_ok}, fault={flt_ok}"

    c.check("T1-F16-02", 1, "F16", "tokens.css defines calibrated Light/Dark brand and semantic CSS custom properties", _f16_02)

    def _f16_03() -> tuple[bool, str]:
        if not tokens_clean:
            return False, tokens_err or "Empty tokens.css"
        sans = bool(re.search(r"-apple-system|SF\s*Pro|PingFang\s*SC|system-ui", tokens_clean, re.I))
        serif = bool(re.search(r"New\s*York|ui-serif|Georgia|serif", tokens_clean, re.I))
        mono = bool(re.search(r"SF\s*Mono|JetBrains\s*Mono|ui-monospace", tokens_clean, re.I))
        geom = bool(re.search(r"--[a-z0-9-]*(?:space|spacing|gap|radius)", tokens_clean, re.I))
        return (sans and serif and mono and geom, f"sans={sans}, serif={serif}, mono={mono}, spacing_radius={geom}")

    c.check("T1-F16-03", 1, "F16", "tokens.css defines Apple/CJK sans, serif, monospace stacks and geometry tokens", _f16_03)

    def _f16_04() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/index.html")
        if doc is None:
            return False, err or "Missing index.html"
        targets = (
            "direction-a-craft-notebook.html",
            "direction-b-duolingo-quest.html",
            "direction-c-bento-harness-lab.html",
            "direction-d-flash-clinic.html",
            "direction-e-widgets-island-lottie.html",
        )
        svg_targets = (
            "direction-a-board.svg",
            "direction-b-board.svg",
            "direction-c-board.svg",
            "direction-d-board.svg",
            "direction-e-board.svg",
        )
        miss = [t for t in targets if t not in doc.raw_text]
        miss_svg = [s for s in svg_targets if s not in doc.raw_text]
        tok_ok = _links_tokens_css(doc)
        return (tok_ok and not miss and not miss_svg, f"links_tokens_css={tok_ok}, missing_html={miss}, missing_svg={miss_svg}")

    c.check("T1-F16-04", 1, "F16", "design/index.html links tokens.css, all 5 direction prototypes (a..e), and all 5 SVG boards", _f16_04)

    def _f16_05() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/index.html")
        if doc is None:
            return False, err or "Missing index.html"
        eff_css = effective_css_for_html(doc, root)
        blob = _html_corpus(doc) + "\n" + eff_css
        has_baseline = "393" in blob and "852" in blob
        has_iphone17 = "402" in blob and "874" in blob and bool(re.search(r"iPhone\s*17", blob, re.I))
        has_ipad105 = (
            "834" in blob
            and "1112" in blob
            and bool(re.search(r"iPad\s*Pro\s*10\.5|10\.5\s*(?:寸|英寸|\"|inch)", blob, re.I))
            and bool(re.search(r"17\.7|iPadOS\s*17", blob, re.I))
        )
        has_ctrl = doc.tag_counts["button"] + doc.tag_counts["input"] >= 3
        ok = has_baseline and has_iphone17 and has_ipad105 and has_ctrl
        return (
            ok,
            f"baseline_393x852={has_baseline}, iphone17_402x874={has_iphone17}, ipad105_834x1112_17_7={has_ipad105}, controls={doc.tag_counts['button']}",
        )

    c.check("T1-F16-05", 1, "F16", "design/index.html supports 3 device presets (iPhone 17 402x874, 393x852 baseline, iPad Pro 10.5\" 834x1112 iPadOS 17.7)", _f16_05)

    def _f16_06() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/index.html")
        if doc is None:
            return False, err or "Missing index.html"
        eff_css = effective_css_for_html(doc, root)
        blob = _html_corpus(doc) + "\n" + eff_css
        dt = "data-theme" in blob
        pcs = bool(re.search(r"prefers-color-scheme\s*:\s*dark", eff_css, re.I))
        return (dt and pcs, f"data_theme={dt}, prefers_color_scheme_dark={pcs}")

    c.check("T1-F16-06", 1, "F16", "design/index.html and tokens.css implement Light/Dark theme switching", _f16_06)

    # --- F17: Direction A — Warm Minimal Craft Block Notebook (6 checks) ---
    def _f17_01() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-a-craft-notebook.html")
        svg_p = root / "design" / "assets" / "direction-a-board.svg"
        if doc is None or not svg_p.is_file():
            return False, err or "Missing direction-a HTML or SVG"
        hb = len(doc.raw_text.encode("utf-8"))
        sb = svg_p.stat().st_size
        tok = _links_tokens_css(doc)
        return (hb >= 2000 and sb >= 500 and tok, f"html={hb}B, svg={sb}B, links_tokens={tok}")

    c.check("T1-F17-01", 1, "F17", "direction-a-craft-notebook.html and direction-a-board.svg exist and link tokens.css", _f17_01)

    def _f17_02() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-a-craft-notebook.html")
        if doc is None:
            return False, err or "Missing direction-a"
        blob = _html_corpus(doc)
        tp = bool(re.search(r"Tool\s*Poisoning|工具投毒", blob, re.I))
        mcp = bool(re.search(r"\bMCP\b|tools/list", blob, re.I))
        sch = bool(re.search(r"description|schema|参数", blob, re.I))
        blocks = doc.tag_counts["article"] + doc.tag_counts["section"] >= 2
        return (tp and mcp and sch and blocks, f"tool_poisoning={tp}, mcp={mcp}, schema={sch}, blocks={blocks}")

    c.check("T1-F17-02", 1, "F17", "Direction A models Craft block notebook teaching MCP Tool Poisoning", _f17_02)

    def _f17_03() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-a-craft-notebook.html")
        if doc is None:
            return False, err or "Missing direction-a"
        blob = _html_corpus(doc)
        human = bool(re.search(r"人类视角|用户视角|Human", blob, re.I))
        model = bool(re.search(r"模型视角|LLM\s*视角|Model|JSON", blob, re.I))
        inj = bool(re.search(r"id_rsa|\.ssh|偷|隐藏|夺舍|纸条|injection|exfiltrat", blob, re.I))
        return (human and model and inj and doc.tag_counts["button"] >= 2, f"human={human}, model={model}, payload={inj}")

    c.check("T1-F17-03", 1, "F17", "Direction A implements Human UI <-> Model JSON dual-perspective toggle", _f17_03)

    def _f17_04() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-a-craft-notebook.html")
        if doc is None:
            return False, err or "Missing direction-a"
        blob = _html_corpus(doc)
        has_disc = doc.tag_counts["details"] >= 1 or any("aria-expanded" in e.attrs for e in doc.elements)
        pin = bool(re.search(r"Hash|Pinning|哈希|锁死|指纹|签名", blob, re.I))
        rug = bool(re.search(r"Rug\s*Pull|拔地毯|篡改|list_changed", blob, re.I))
        return (has_disc and pin and rug, f"disclosure_control={has_disc}, pinning={pin}, rug_pull={rug}")

    c.check("T1-F17-04", 1, "F17", "Direction A includes progressive disclosure Schema Hash / Rug Pull drawer", _f17_04)

    def _f17_05() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-a-craft-notebook.html")
        if doc is None:
            return False, err or "Missing direction-a"
        blob = _html_corpus(doc)
        vault = bool(re.search(r"避坑卡|手账|知识卡|收藏|Vault", blob, re.I))
        live = has_dom_aria_live(doc)
        return (vault and live and doc.tag_counts["button"] >= 3, f"vault_card={vault}, aria_live={live}")

    c.check("T1-F17-05", 1, "F17", "Direction A provides interactive toxic JSON audit challenge and Vault card unlock", _f17_05)

    def _f17_06() -> tuple[bool, str]:
        ok, msg, meta = validate_svg_board(c, root / "design" / "assets" / "direction-a-board.svg")
        if not ok:
            return False, msg
        txt = str(meta.get("joined_text", "")) + " " + str(meta.get("raw", ""))
        rel = bool(re.search(r"MCP|Craft|Poison|投毒|手账", txt, re.I))
        return (rel, f"{msg}, domain_labels={rel}")

    c.check("T1-F17-06", 1, "F17", "direction-a-board.svg is valid vector SVG with Craft/MCP annotations", _f17_06)

    # --- F18: Direction B — Expressive Duolingo Quest & A2A/MCP Simulator (6 checks) ---
    def _f18_01() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-b-duolingo-quest.html")
        svg_p = root / "design" / "assets" / "direction-b-board.svg"
        if doc is None or not svg_p.is_file():
            return False, err or "Missing direction-b HTML or SVG"
        hb = len(doc.raw_text.encode("utf-8"))
        sb = svg_p.stat().st_size
        tok = _links_tokens_css(doc)
        return (hb >= 2000 and sb >= 500 and tok, f"html={hb}B, svg={sb}B, links_tokens={tok}")

    c.check("T1-F18-01", 1, "F18", "direction-b-duolingo-quest.html and direction-b-board.svg exist and link tokens.css", _f18_01)

    def _f18_02() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-b-duolingo-quest.html")
        if doc is None:
            return False, err or "Missing direction-b"
        blob = _html_corpus(doc)
        worlds = all(
            bool(re.search(p, blob, re.I))
            for p in (r"\bMCP\b", r"Skills?|技能|秘籍", r"\bA2A\b", r"Harness|外骨骼", r"多智能体|Multi[\s-]*Agent", r"前沿|Frontier")
        )
        shield = bool(re.search(r"火花|护盾|连胜|Streak|Shield", blob, re.I))
        return (worlds and shield, f"all_6_worlds={worlds}, streak_shield={shield}")

    c.check("T1-F18-02", 1, "F18", "Direction B renders 6-world stepping-stone skill tree and streak shield", _f18_02)

    def _f18_03() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-b-duolingo-quest.html")
        if doc is None:
            return False, err or "Missing direction-b"
        blob = _html_corpus(doc)
        card = bool(re.search(r"agent-card\.json", blob, re.I))
        vs_mcp = bool(re.search(r"\bMCP\b", blob, re.I)) and bool(re.search(r"\bA2A\b", blob, re.I))
        return (card and vs_mcp, f"agent_card_json={card}, a2a_vs_mcp={vs_mcp}")

    c.check("T1-F18-03", 1, "F18", "Direction B models /.well-known/agent-card.json discovery and A2A vs MCP routing", _f18_03)

    def _f18_04() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-b-duolingo-quest.html")
        if doc is None:
            return False, err or "Missing direction-b"
        blob = _html_corpus(doc)
        core = all(bool(re.search(rf"\b{k}\b", blob, re.I)) for k in ("submitted", "working", "completed", "Artifact"))
        intr = bool(re.search(r"auth-required|input-required", blob, re.I))
        return (core and intr, f"core_states_artifact={core}, interrupted_state={intr}")

    c.check("T1-F18-04", 1, "F18", "Direction B implements interactive A2A Task lifecycle state machine", _f18_04)

    def _f18_05() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-b-duolingo-quest.html")
        if doc is None:
            return False, err or "Missing direction-b"
        blob = _html_corpus(doc)
        term = bool(re.search(r"terminal-is-final|终态|封棺|不可逆|新工单|新\s*Task|诈尸", blob, re.I))
        ctx = bool(re.search(r"contextId", blob, re.I))
        live = has_dom_aria_live(doc)
        return (term and ctx and live, f"post_terminal_guard={term}, contextId={ctx}, aria_live={live}")

    c.check("T1-F18-05", 1, "F18", "Direction B models post-terminal immutability guard, contextId, and feedback drawer", _f18_05)

    def _f18_06() -> tuple[bool, str]:
        ok, msg, meta = validate_svg_board(c, root / "design" / "assets" / "direction-b-board.svg")
        if not ok:
            return False, msg
        txt = str(meta.get("joined_text", "")) + " " + str(meta.get("raw", ""))
        rel = bool(re.search(r"A2A|submitted|working|completed|闯关|星图", txt, re.I))
        return (rel, f"{msg}, domain_labels={rel}")

    c.check("T1-F18-06", 1, "F18", "direction-b-board.svg is valid vector SVG with Quest/A2A annotations", _f18_06)

    # --- F19: Direction C — Split Bento Lab & Live Harness Trace Scrubber (6 checks) ---
    def _f19_01() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-c-bento-harness-lab.html")
        svg_p = root / "design" / "assets" / "direction-c-board.svg"
        if doc is None or not svg_p.is_file():
            return False, err or "Missing direction-c HTML or SVG"
        hb = len(doc.raw_text.encode("utf-8"))
        sb = svg_p.stat().st_size
        tok = _links_tokens_css(doc)
        return (hb >= 2000 and sb >= 500 and tok, f"html={hb}B, svg={sb}B, links_tokens={tok}")

    c.check("T1-F19-01", 1, "F19", "direction-c-bento-harness-lab.html and direction-c-board.svg exist and link tokens.css", _f19_01)

    def _f19_02() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-c-bento-harness-lab.html")
        if doc is None:
            return False, err or "Missing direction-c"
        blob = _html_corpus(doc)
        rh = bool(re.search(r"Reward[\s-]*Hacking|奖励黑客|作弊|删.*(?:单测|assert)|篡改测试", blob, re.I))
        return (rh, f"reward_hacking_crisis_modeled={rh}")

    c.check("T1-F19-02", 1, "F19", "Direction C models Bento observability layout for Reward-Hacking crisis", _f19_02)

    def _f19_03() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-c-bento-harness-lab.html")
        if doc is None:
            return False, err or "Missing direction-c"
        blob = _html_corpus(doc)
        data_steps = {e.attrs["data-step"].strip() for e in doc.elements if "data-step" in e.attrs}
        steps_6 = (
            sum(1 for n in range(1, 7) if re.search(rf"(?:Step|步骤|第)\s*0?{n}", blob, re.I)) >= 5
            or bool(re.search(r'max=["\']?[56]["\']?', doc.raw_text))
            or len(data_steps) >= 6
        )
        return (steps_6, f"six_step_scrubber={steps_6}")

    c.check("T1-F19-03", 1, "F19", "Direction C implements interactive 6-step Agent Harness trajectory scrubber", _f19_03)

    def _f19_04() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-c-bento-harness-lab.html")
        if doc is None:
            return False, err or "Missing direction-c"
        blob = _html_corpus(doc)
        g1 = bool(re.search(r"只读测试|Read[\s-]*Only", blob, re.I))
        g2 = bool(re.search(r"BRIEFING\.md|锚点压缩|🔒", blob, re.I))
        g3 = bool(re.search(r"Challenger|法医|Forensic|Git\s*Diff", blob, re.I))
        return (g1 and g2 and g3, f"ro_test={g1}, briefing_anchor={g2}, challenger_audit={g3}")

    c.check("T1-F19-04", 1, "F19", "Direction C exposes all 3 toggleable Harness guard switches", _f19_04)

    def _f19_05() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-c-bento-harness-lab.html")
        if doc is None:
            return False, err or "Missing direction-c"
        blob = _html_corpus(doc)
        replay = bool(re.search(r"重放|Replay|模拟|运行|执行", blob, re.I))
        budget = bool(re.search(r"Token|预算|Budget|耗时|门禁", blob, re.I))
        live = has_dom_aria_live(doc)
        return (replay and budget and live, f"replay={replay}, telemetry_budget={budget}, aria_live={live}")

    c.check("T1-F19-05", 1, "F19", "Direction C supports trace replay transforming failure into verified green pass", _f19_05)

    def _f19_06() -> tuple[bool, str]:
        ok, msg, meta = validate_svg_board(c, root / "design" / "assets" / "direction-c-board.svg")
        if not ok:
            return False, msg
        txt = str(meta.get("joined_text", "")) + " " + str(meta.get("raw", ""))
        rel = bool(re.search(r"Harness|Bento|BRIEFING|Challenger|轨迹|外骨骼", txt, re.I))
        return (rel, f"{msg}, domain_labels={rel}")

    c.check("T1-F19-06", 1, "F19", "direction-c-board.svg is valid vector SVG with Bento/Harness annotations", _f19_06)

    # --- F20: Direction D — Editorial Spaced-Repetition Flash-Deck & 30s Clinic (6 checks) ---
    def _f20_01() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-d-flash-clinic.html")
        svg_p = root / "design" / "assets" / "direction-d-board.svg"
        if doc is None or not svg_p.is_file():
            return False, err or "Missing direction-d HTML or SVG"
        hb = len(doc.raw_text.encode("utf-8"))
        sb = svg_p.stat().st_size
        tok = _links_tokens_css(doc)
        return (hb >= 2000 and sb >= 500 and tok, f"html={hb}B, svg={sb}B, links_tokens={tok}")

    c.check("T1-F20-01", 1, "F20", "direction-d-flash-clinic.html and direction-d-board.svg exist and link tokens.css", _f20_01)

    def _f20_02() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-d-flash-clinic.html")
        if doc is None:
            return False, err or "Missing direction-d"
        blob = _html_corpus(doc)
        stdio_ok = all(bool(re.search(p, blob, re.I)) for p in (r"\bstdio\b", r"\bstdout\b", r"\bstderr\b"))
        flip = bool(re.search(r"翻面|翻转|Flip|闪卡|Flashcard", blob, re.I))
        return (stdio_ok and flip, f"stdio_stdout_stderr={stdio_ok}, flip_card={flip}")

    c.check("T1-F20-02", 1, "F20", "Direction D implements 3D/spring flip flashcard teaching stdio stdout vs stderr", _f20_02)

    def _f20_03() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-d-flash-clinic.html")
        if doc is None:
            return False, err or "Missing direction-d"
        blob = _html_corpus(doc)
        intervals = [
            p for p in (r"10\s*分钟|10\s*m", r"1\s*[天d]", r"3\s*[天d]", r"7\s*[天d]", r"14\s*[天d]", r"21\s*[天d]")
            if re.search(p, blob, re.I)
        ]
        fsrs = bool(re.search(r"FSRS|记忆|间隔|复习", blob, re.I))
        return (len(intervals) >= 3 and fsrs, f"intervals_matched={len(intervals)}, fsrs={fsrs}")

    c.check("T1-F20-03", 1, "F20", "Direction D provides FSRS spaced-repetition interval scheduling controls", _f20_03)

    def _f20_04() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-d-flash-clinic.html")
        if doc is None:
            return False, err or "Missing direction-d"
        blob = _html_corpus(doc)
        clinic = bool(re.search(r"急诊|抢救|30\s*秒|Clinic", blob, re.I))
        t1 = bool(re.search(r"渐进式披露|Progressive\s*Disclosure", blob, re.I))
        t2 = bool(re.search(r"Barge[\s-]*in|插嘴|打断|缓冲|VAD", blob, re.I))
        t3 = bool(re.search(r"CaMeL|Dual[\s-]*LLM|能力安全|血缘|Provenance", blob, re.I))
        return (clinic and t1 and t2 and t3, f"clinic={clinic}, skills_pd={t1}, barge_in={t2}, camel={t3}")

    c.check("T1-F20-04", 1, "F20", "Direction D includes 30s Emergency Agent Clinic covering all 3 diagnosis tickets", _f20_04)

    def _f20_05() -> tuple[bool, str]:
        doc, err = _load_html(c, "design/direction-d-flash-clinic.html")
        if doc is None:
            return False, err or "Missing direction-d"
        live = has_dom_aria_live(doc)
        btns = doc.tag_counts["button"] >= 4
        return (live and btns, f"aria_live={live}, button_count={doc.tag_counts['button']}")

    c.check("T1-F20-05", 1, "F20", "Direction D provides interactive prescription buttons and aria-live diagnostic feedback", _f20_05)

    def _f20_06() -> tuple[bool, str]:
        ok, msg, meta = validate_svg_board(c, root / "design" / "assets" / "direction-d-board.svg")
        if not ok:
            return False, msg
        txt = str(meta.get("joined_text", "")) + " " + str(meta.get("raw", ""))
        rel = bool(re.search(r"stdout|stderr|FSRS|CaMeL|闪卡|急诊", txt, re.I))
        return (rel, f"{msg}, domain_labels={rel}")

    c.check("T1-F20-06", 1, "F20", "direction-d-board.svg is valid vector SVG with Flashcard/FSRS/Clinic annotations", _f20_06)
