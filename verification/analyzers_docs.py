from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import re

from models import SuiteCollector, read_utf8_strict

CJK_RE = re.compile(r"[\u4e00-\u9fff]")


def strip_fenced_code(md_text: str) -> tuple[str, int, bool]:
    """Return (markdown_without_code_bodies, fence_block_count, balanced_fences)."""
    out_lines: list[str] = []
    in_fence = False
    fence_char = ""
    fence_len = 0
    fence_openings = 0
    for line in md_text.splitlines():
        stripped = line.lstrip()
        m = re.match(r"^(`{3,}|~{3,})", stripped)
        if m:
            marker = m.group(1)
            if not in_fence:
                in_fence = True
                fence_char = marker[0]
                fence_len = len(marker)
                fence_openings += 1
                out_lines.append("")
                continue
            if marker[0] == fence_char and len(marker) >= fence_len and re.match(
                r"^(`{3,}|~{3,})\s*$", stripped
            ):
                in_fence = False
                fence_char = ""
                fence_len = 0
                out_lines.append("")
                continue
        out_lines.append("" if in_fence else line)
    return "\n".join(out_lines), fence_openings, (not in_fence)


def strip_inline_code(md_text: str) -> str:
    """Remove inline `...` / ``...`` code spans and fenced code blocks while keeping prose intact."""
    clean_fences, _, _ = strip_fenced_code(md_text)
    return re.sub(r"(`+)(?:(?!\1)[^\n])+\1", " ", clean_fences)


def cjk_stats(md_text: str) -> tuple[int, int, float]:
    """Return (total_cjk_chars, prose_non_ws_chars, prose_cjk_ratio)."""
    prose_only, _, _ = strip_fenced_code(md_text)
    total_cjk = len(CJK_RE.findall(md_text))
    prose_cjk = len(CJK_RE.findall(prose_only))
    prose_non_ws = len(re.sub(r"\s+", "", prose_only))
    ratio = (prose_cjk / prose_non_ws) if prose_non_ws > 0 else 0.0
    return total_cjk, prose_non_ws, ratio


@dataclass
class HeadingNode:
    level: int
    title: str
    line_idx: int
    end_line_idx: int
    body: str


def parse_headings(md_text: str) -> list[HeadingNode]:
    raw_lines = md_text.splitlines()
    clean_text, _, _ = strip_fenced_code(md_text)
    clean_lines = clean_text.splitlines()
    raw_headings: list[tuple[int, str, int]] = []
    for idx, cline in enumerate(clean_lines):
        m = re.match(r"^(#{1,6})\s+(.+?)\s*$", cline)
        if m:
            raw_headings.append((len(m.group(1)), m.group(2).strip(), idx))
    nodes: list[HeadingNode] = []
    for i, (lvl, title, start_idx) in enumerate(raw_headings):
        end_idx = len(raw_lines)
        for next_lvl, _, next_idx in raw_headings[i + 1 :]:
            if next_lvl <= lvl:
                end_idx = next_idx
                break
        body = "\n".join(raw_lines[start_idx:end_idx])
        nodes.append(HeadingNode(lvl, title, start_idx, end_idx, body))
    return nodes


PILLAR_TITLE_PATTERNS: dict[str, re.Pattern[str]] = {
    "F7_MCP": re.compile(
        r"(?:\bMCP\b|Model\s*Context\s*Protocol|模型上下文协议)", re.I
    ),
    "F8_SKILLS": re.compile(
        r"(?:Agent\s*Skills?|SKILL\.md|(?:模块|世界|支柱|章|篇|单元|岛|阁|Pillar|Module|World|Chapter|Domain)[^#\n]{0,26}(?:Skills?|技能)|(?:Skills?|技能)(?:标准|体系|包|秘籍|机制|系统|规范|工程))",
        re.I,
    ),
    "F9_A2A": re.compile(
        r"(?:\bA2A\b|Agent2Agent|Agent-to-Agent|跨智能体(?:协作|通信|协议|外交)?)", re.I
    ),
    "F10_HARNESS": re.compile(
        r"(?:Agent\s*Harness|\bHarness\b|智能体外骨骼|运行时外骨骼|控制外骨骼|钢铁外骨骼)", re.I
    ),
    "F11_MULTI_AGENT": re.compile(
        r"(?:Multi[\s-]*Agent|多智能体|多\s*Agent|智能体(?:编排|团队|协作|集群|特战队))", re.I
    ),
    "F12_FRONTIER": re.compile(
        r"(?:Frontier|前沿(?:Agent|智能体|议题|专题|无人区|探索|方向|技术|主题|话题|领域)?)", re.I
    ),
    "F24_REACT_LOOP_LANGGRAPH": re.compile(
        r"(?:ReAct|LangGraph|Loop\s*Engineering|循环与图引擎|循环工程|图引擎|状态图)", re.I
    ),
    "F25_PI_DEEPSEEK": re.compile(
        r"(?:Pi\s*Agent|PiAgent|pi-mono|DeepSeek(?:\s*Harness)?|极简与推理|推理外骨骼)", re.I
    ),
    "F26_CAREER_ARENA": re.compile(
        r"(?:就业|求职|职业|面试|演武场|初中级|Agent\s*(?:开发)?工程师|Career|Interview|Capstone|实战演武)", re.I
    ),
}

ROUND1_PILLAR_KEYS: tuple[str, ...] = (
    "F7_MCP",
    "F8_SKILLS",
    "F9_A2A",
    "F10_HARNESS",
    "F11_MULTI_AGENT",
    "F12_FRONTIER",
)

ROUND2_PILLAR_KEYS: tuple[str, ...] = (
    "F24_REACT_LOOP_LANGGRAPH",
    "F25_PI_DEEPSEEK",
    "F26_CAREER_ARENA",
)

GOVERNANCE_EXCLUDE_RE = re.compile(
    r"(?:三(?:大|个)?(?:\s*SwiftUI\s*)?技能(?:治理|协同|护栏|分工|映射|落地|架构)|Three[\s-]*Skill|工程治理|实现护栏|后续实现|Round\s*2)",
    re.I,
)

F10_EXCLUDE_WORLD08_RE = re.compile(
    r"(?:Pi\s*Agent|PiAgent|pi-mono|DeepSeek|推理外骨骼|极简.*外骨骼|World\s*0?8|世界八|世界\s*8)",
    re.I,
)

F8_EXCLUDE_WORLD09_RE = re.compile(
    r"(?:World\s*0?9|世界九|世界\s*9|就业|求职|面试|演武场|Career|Interview)",
    re.I,
)

META_HEADING_EXCLUDE_RE = re.compile(
    r"^(?:本章小结|模块小结|本节总结|模块总结|课程小结|世界小结|导读|概览|设计意图|学习目标|Overview|Summary|Takeaways?)$",
    re.I,
)


def extract_micro_chapters(pillar: HeadingNode, pillar_num: int) -> list[tuple[str, str]]:
    """4-strategy non-brittle micro-chapter extractor requiring >= 60 non-whitespace chars."""
    clean_body, _, _ = strip_fenced_code(pillar.body)
    raw_lines = pillar.body.splitlines()
    clean_lines = clean_body.splitlines()

    def slice_blocks(line_indices: list[tuple[int, str]]) -> list[tuple[str, str]]:
        items: list[tuple[str, str]] = []
        for pos, (lno, label) in enumerate(line_indices):
            next_lno = line_indices[pos + 1][0] if pos + 1 < len(line_indices) else len(raw_lines)
            chunk = "\n".join(raw_lines[lno:next_lno]).strip()
            if raw_lines[lno].lstrip().startswith("#"):
                body_below = "\n".join(raw_lines[lno + 1 : next_lno]).strip()
                if len(re.sub(r"\s+", "", body_below)) < 45:
                    continue
            if len(re.sub(r"\s+", "", chunk)) >= 60:
                items.append((label, chunk))
        return items

    # Strategy S1: Decimal/code node IDs (e.g. 1.1..1.15, M1.1, Sub-node 1.1, 1.1节...)
    dec_pat = re.compile(
        rf"^(?:#{{3,6}}\s+|[-*+]\s+|\d+\.\s+|\|\s*)?(?:\*\*)?"
        rf"(?:Sub-?node\s*|Micro-?(?:node|lesson|chapter)\s*|Node\s*|微课\s*|节点\s*|小节\s*|课时\s*|关卡\s*|[MWP])?"
        rf"(?:\d+\.)?0?{pillar_num}\s*[.\-]\s*(1[0-5]|0?[1-9])(?!\d)(.*)$",
        re.I,
    )
    s1_hits: list[tuple[int, str]] = []
    seen_sub_ids: set[int] = set()
    for i, cl in enumerate(clean_lines[1:], start=1):
        m = dec_pat.match(cl.strip())
        if m:
            sub_id = int(m.group(1))
            if sub_id not in seen_sub_ids:
                seen_sub_ids.add(sub_id)
                s1_hits.append((i, cl.strip()[:80]))
    s1_chapters = slice_blocks(s1_hits)

    # Strategy S2: Child ATX headings at pillar.level + 1 (or pillar.level + 2 under a sub-group)
    s2_best: list[tuple[str, str]] = []
    for child_lvl in (pillar.level + 1, pillar.level + 2):
        if child_lvl > 6:
            continue
        child_pat = re.compile(rf"^#{{{child_lvl}}}\s+(.+?)\s*$")
        hits: list[tuple[int, str]] = []
        for i, cl in enumerate(clean_lines[1:], start=1):
            m = child_pat.match(cl)
            if m and not META_HEADING_EXCLUDE_RE.match(m.group(1).strip()):
                hits.append((i, m.group(1).strip()))
        cand = slice_blocks(hits)
        if len(cand) > len(s2_best):
            s2_best = cand

    # Strategy S3: Ordinal lesson labels (第1节, 第一课, 微课 01, 关卡 1, Lesson 1)
    ord_pat = re.compile(
        r"^(?:#{3,6}\s+|[-*+]\s+|\|\s*)?(?:\*\*)?"
        r"(?:第\s*(?:[一二三四五六七八九十]+|\d{1,2})\s*[节课讲关站步单元]|"
        r"(?:微课|节点|小节|关卡|课时|Lesson|Micro-?(?:lesson|node|chapter)|Sub-?node)\s*#?0?\d{1,2}(?!\d))",
        re.I,
    )
    s3_hits: list[tuple[int, str]] = []
    for i, cl in enumerate(clean_lines[1:], start=1):
        if ord_pat.match(cl.strip()):
            s3_hits.append((i, cl.strip()[:80]))
    s3_chapters = slice_blocks(s3_hits)

    # Strategy S4: Structured Markdown Table Rows (>= 3 cells, substantive body)
    s4_chapters: list[tuple[str, str]] = []
    in_lesson_table = False
    table_hdr_re = re.compile(
        r"(?:微课|小节|节点|章节|课时|关卡|核心知识|知识点|Lesson|Node|Sub-?chapter|Topic)", re.I
    )
    for cl in clean_lines[1:]:
        s = cl.strip()
        if s.startswith("|") and s.endswith("|"):
            cells = [c.strip() for c in s.strip("|").split("|")]
            if len(cells) >= 3:
                if all(re.match(r"^:?-{2,}:?$", c) for c in cells if c):
                    continue
                if not in_lesson_table and table_hdr_re.search(s):
                    in_lesson_table = True
                    continue
                if in_lesson_table and len(re.sub(r"\s+", "", s)) >= 60:
                    s4_chapters.append((cells[0] or cells[1], s))
        elif in_lesson_table and s != "":
            in_lesson_table = False

    return max([s1_chapters, s2_best, s3_chapters, s4_chapters], key=len)


def extract_pillar_slices(md_text: str) -> dict[str, HeadingNode | None]:
    """Locate the 9 dedicated curriculum pillar sections (H2 or H3) in monotonic order."""
    headings = [h for h in parse_headings(md_text) if h.level in (2, 3)]
    result: dict[str, HeadingNode | None] = {k: None for k in PILLAR_TITLE_PATTERNS}
    last_line = -1
    for idx, (key, pat) in enumerate(PILLAR_TITLE_PATTERNS.items(), start=1):
        candidates = [
            h
            for h in headings
            if h.line_idx > last_line
            and pat.search(h.title)
            and not (key == "F8_SKILLS" and (GOVERNANCE_EXCLUDE_RE.search(h.title) or F8_EXCLUDE_WORLD09_RE.search(h.title)))
            and not (key == "F10_HARNESS" and F10_EXCLUDE_WORLD08_RE.search(h.title))
            and sum(1 for p in PILLAR_TITLE_PATTERNS.values() if p.search(h.title)) <= 2
        ]
        if not candidates:
            continue
        with_lessons = [c for c in candidates if len(extract_micro_chapters(c, idx)) >= 3]
        if with_lessons:
            chosen = with_lessons[0]
        else:
            substantial = [c for c in candidates if len(c.body.strip()) >= 400]
            chosen = substantial[0] if substantial else candidates[0]
        result[key] = chosen
        last_line = chosen.line_idx
    return result


WILD_COLLOQUIAL_LEXICON: tuple[str, ...] = (
    "人话", "大白话", "说白了", "暴论", "野性", "底裤", "夺舍", "插排", "烟花", "封棺",
    "诈尸", "外包", "大管家", "管家", "接线员", "螺丝刀", "武功秘籍", "秘籍", "紧箍咒",
    "外骨骼", "刹车片", "安全笼", "铁笼", "照妖镜", "菜市场", "特种部队", "特种兵",
    "掀桌子", "找茬", "乒乓球", "插嘴", "打断", "死磕", "翻车", "原地去世", "原地",
    "忽悠", "背地里", "偷偷", "手欠", "拍大腿", "满血", "防身", "刺客", "老狗", "撞大运",
    "急诊室", "抢救", "暴走", "小纸条", "暗号", "地头蛇", "裸奔", "拔地毯", "拆包",
    "套娃", "幻觉交卷", "按手印", "灵魂转世", "算命", "背台词", "排水沟", "专用车道",
    "乖巧", "坏人", "黑客", "懵了", "刻进DNA", "刻进 DNA", "别迷信", "千万别", "干脏活",
    "嘴强王者", "意大利面", "方向盘", "防伪钢印", "急刹车", "冷场", "甩锅", "兜底", "踩坑",
    "死循环", "鬼打墙", "断片", "八股", "背锅", "裸写", "瘦身", "卡脖子", "偷跑",
    "小药丸", "登岛", "真枪实弹", "烧钱", "自问自答", "救命", "续命", "真家伙", "白板",
)


def extract_wild_tone_examples(md_text: str) -> list[str]:
    """Extract distinct verbatim Chinese UI/teaching copy examples (12..360 CJK chars)."""
    clean_text, _, _ = strip_fenced_code(md_text)
    candidates: list[str] = []

    for line in clean_text.splitlines():
        s = line.strip()
        if s.startswith(">"):
            body = re.sub(r"^>+\s*", "", s).strip()
            if 12 <= len(CJK_RE.findall(body)) <= 360:
                candidates.append(body)

    for pat in (
        re.compile(r"“([^”\n]{14,360})”"),
        re.compile(r"「([^」\n]{14,360})」"),
        re.compile(r"『([^』\n]{14,360})』"),
        re.compile(r'"([^"\n]{14,360})"'),
    ):
        for m in pat.finditer(clean_text):
            snippet = m.group(1).strip()
            if len(CJK_RE.findall(snippet)) >= 12:
                candidates.append(snippet)

    for line in clean_text.splitlines():
        s = line.strip()
        if s.startswith("|") and s.endswith("|") and "---" not in s:
            cells = [c.strip() for c in s.strip("|").split("|")]
            if len(cells) >= 2:
                for cell in cells[-2:]:
                    if len(CJK_RE.findall(cell)) >= 14 and any(
                        tok in cell for tok in ("！", "？", "——", "别", "就像", "好比", "哥", "你", "✅")
                    ):
                        candidates.append(cell)

    unique: list[str] = []
    seen_fps: list[str] = []
    for cand in candidates:
        fp = "".join(re.findall(r"[\u4e00-\u9fffa-zA-Z0-9]", cand))
        if len(fp) < 14:
            continue
        if any(fp in prev or prev in fp for prev in seen_fps):
            continue
        seen_fps.append(fp)
        unique.append(cand)
    return unique


PROHIBITION_CUE_RE = re.compile(
    r"(?:(?<!门)禁|忌|拒|杜绝|严禁|绝不|切勿|避免|不用|不使用|不编造|摒弃|抛弃|弃用|而非|代替|替代|反例|黑名单|不采用|假指标|假数据|"
    r"零(?:容忍|纯黑|廉价|模板|\s*[`'\"“「]?(?:#000|Inter|Roboto|UIColor|99\.9))|"
    r"❌|✗|🚫|\b(?:NEVER|NO|NOT|BAN|BANNED|AVOID|FORBID|FORBIDDEN|DISALLOW|DISALLOWED|ANTI[\s-]*SLOP)\b|"
    r"\bZERO\s+[`'\"]?(?:#000|Inter|Roboto|pure\s*black))",
    re.I,
)


def verify_banned_token_only_prohibited(
    md_text: str, token_pattern: re.Pattern[str], window: int = 240
) -> tuple[bool, int, list[str]]:
    """Ensure token appears >= 1 time in anti-slop docs AND every hit sits near a prohibition cue."""
    matches = list(token_pattern.finditer(md_text))
    violations: list[str] = []
    for m in matches:
        lo = max(0, m.start() - window)
        hi = min(len(md_text), m.end() + window)
        ctx = md_text[lo:hi]
        lo_bound = max(0, m.start() - 450)
        hi_bound = min(len(md_text), m.end() + 450)
        p_lo = md_text.rfind("\n\n", lo_bound, m.start())
        p_hi = md_text.find("\n\n", m.end(), hi_bound)
        para_ctx = md_text[(lo_bound if p_lo == -1 else p_lo) : (hi_bound if p_hi == -1 else p_hi)]
        if not (PROHIBITION_CUE_RE.search(ctx) or PROHIBITION_CUE_RE.search(para_ctx)):
            violations.append(ctx.replace("\n", " ")[:140])
    return (len(matches) >= 1 and len(violations) == 0), len(matches), violations


@dataclass
class DocsSnapshot:
    dp_path: Path
    sg_path: Path
    dp_text: str | None
    dp_err: str | None
    sg_text: str | None
    sg_err: str | None
    combined: str
    pillars: dict[str, HeadingNode | None]
    micro_chapters: dict[str, list[tuple[str, str]]]
    tone_examples: list[str]


def get_docs_snapshot(collector: SuiteCollector) -> DocsSnapshot:
    cached = collector.cache.get("docs_snapshot")
    if cached is not None:
        return cached
    dp_path = collector.root / "docs" / "DESIGN_PLAN_ZH.md"
    sg_path = collector.root / "docs" / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md"
    dp_text, dp_err = read_utf8_strict(dp_path)
    sg_text, sg_err = read_utf8_strict(sg_path)
    combined = (dp_text or "") + "\n" + (sg_text or "")
    pillars = extract_pillar_slices(dp_text) if dp_text else {k: None for k in PILLAR_TITLE_PATTERNS}
    micro_chapters: dict[str, list[tuple[str, str]]] = {}
    for idx, key in enumerate(PILLAR_TITLE_PATTERNS, start=1):
        node = pillars.get(key)
        micro_chapters[key] = extract_micro_chapters(node, idx) if node is not None else []
    tone_examples = extract_wild_tone_examples(dp_text) if dp_text else []
    snap = DocsSnapshot(
        dp_path=dp_path,
        sg_path=sg_path,
        dp_text=dp_text,
        dp_err=dp_err,
        sg_text=sg_text,
        sg_err=sg_err,
        combined=combined,
        pillars=pillars,
        micro_chapters=micro_chapters,
        tone_examples=tone_examples,
    )
    collector.cache["docs_snapshot"] = snap
    return snap
