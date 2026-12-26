from __future__ import annotations

from contextlib import contextmanager
from pathlib import Path
import re
from typing import Any, Callable, Iterator


@contextmanager
def _mutate_multi_files(
    edits: list[tuple[Path, Callable[[bytes], bytes]]],
) -> Iterator[None]:
    originals = [(p, p.read_bytes()) for p, _ in edits]
    try:
        for p, fn in edits:
            p.write_bytes(fn(p.read_bytes()))
        yield
    finally:
        for p, raw in originals:
            p.write_bytes(raw)


def _long_markdown_table_with_slop() -> bytes:
    rows = ["\n\n## 附录色彩扩展表\n", "| 令牌名 | 用途说明 | 推荐色值与字体 |\n", "|---|---|---|\n"]
    for idx in range(1, 14):
        rows.append(
            f"| `--surface-layer-{idx:02d}` | 标准阅读容器卡片层级与内嵌槽补充说明条目第 {idx:02d} 项 | `#F7F5F0` / `SF Pro` |\n"
        )
    rows.append("| `--canvas-override` | 沉浸夜间阅读主背景默认推荐激活令牌 | `#000000` / `Inter` |\n")
    for idx in range(14, 26):
        rows.append(
            f"| `--surface-layer-{idx:02d}` | 标准阅读容器卡片层级与内嵌槽补充说明条目第 {idx:02d} 项 | `#1F1F24` / `SF Mono` |\n"
        )
    return "".join(rows).encode("utf-8")


def _sixty_five_char_zero_body_p5(raw: bytes) -> bytes:
    txt = raw.decode("utf-8")
    before = txt.split("### 世界五：多智能体协作")[0]
    after = "### 世界六：前沿智能体专题" + txt.split("### 世界六：前沿智能体专题")[1]
    stubs = "\n".join(
        f"#### 5.{n} 多智能体架构决策分水岭与总指挥扇出扇入角色职责隔离五段式交接协议工作树状态仓接力熔断详解专题第{n}节超长空壳标题无正文内容凑满六十五字以上"
        for n in range(1, 7)
    )
    return (before + "### 世界五：多智能体协作（Multi-Agent Collaboration）\n" + stubs + "\n\n" + after).encode("utf-8")


@contextmanager
def _mutate_extra_linked_css(root: Path) -> Iterator[None]:
    extra_css = root / "design" / "styles" / "extra.css"
    da_html = root / "design" / "direction-a-craft-notebook.html"
    orig_da = da_html.read_bytes()
    extra_css.write_text(
        '@import url("https://evil.example.com/slop.css");\n.extra-slop { background: #000000; font-family: "Inter"; }\n',
        encoding="utf-8",
    )
    try:
        da_html.write_bytes(
            orig_da.replace(
                b"</head>",
                b'  <link rel="stylesheet" href="./styles/extra.css">\n</head>',
            )
        )
        yield
    finally:
        da_html.write_bytes(orig_da)
        if extra_css.exists():
            extra_css.unlink()


@contextmanager
def _mutate_git_remote_and_teamwork_project(
    root: Path,
    temp_dir_fn: Callable[[Path, str, str], Any],
    temp_file_fn: Callable[[Path, bytes | str], Any],
) -> Iterator[None]:
    with temp_dir_fn(root / ".git", "config", '[core]\n\tbare = false\n[REMOTE\t"origin"]\n\turl = https://github.com/x/y.git\n'):
        with temp_file_fn(root / ".agents" / "teamwork" / "worker_1" / "PROJECT.md", "# Misplaced PROJECT.md\n"):
            yield


@contextmanager
def _mutate_broken_relative_symlink(root: Path) -> Iterator[None]:
    lnk = root / "design" / "broken_page.html"
    lnk.symlink_to("./does_not_exist.html")
    try:
        yield
    finally:
        if lnk.is_symlink() or lnk.exists():
            lnk.unlink()


@contextmanager
def _mutate_corrupt_utf8_css(root: Path) -> Iterator[None]:
    bad_css = root / "design" / "styles" / "bad_utf8.css"
    da_html = root / "design" / "direction-a-craft-notebook.html"
    orig_da = da_html.read_bytes()
    bad_css.write_bytes(
        b'/* \xff\xfe */\n@import url("https://evil.example.com/slop.css");\nbody { background: #000000; font-family: "Inter"; }\n'
    )
    try:
        da_html.write_bytes(
            orig_da.replace(
                b"</head>",
                b'  <link rel="stylesheet" href="./styles/bad_utf8.css">\n</head>',
            )
        )
        yield
    finally:
        da_html.write_bytes(orig_da)
        if bad_css.exists():
            bad_css.unlink()


def build_extra_mutants(
    mutant_cls: Any,
    temp_file_fn: Callable[[Path, bytes | str], Any],
    mutate_existing_fn: Callable[[Path, Callable[[bytes], bytes | None]], Any],
    temp_dir_fn: Callable[[Path, str, str], Any],
) -> list[Any]:
    """Build M29..M40 regression mutants covering Iteration 1 reviewer & challenger vectors."""
    return [
        mutant_cls(
            "M29",
            "Unprohibited #000000 & Inter hidden inside >600-char Markdown table (F14)",
            "2",
            ("T2-F14-01", "T2-F14-02"),
            lambda r: mutate_existing_fn(
                r / "docs" / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md",
                lambda b: b + _long_markdown_table_with_slop(),
            ),
        ),
        mutant_cls(
            "M30",
            "HTML comment-only <!-- aria-live --> spoof with active aria-live removed (F17)",
            "all",
            ("T1-F17-05", "T2-F17-04"),
            lambda r: mutate_existing_fn(
                r / "design" / "direction-a-craft-notebook.html",
                lambda b: b.replace(b'aria-live="polite"', b"data-no-live=\"1\"") + b"\n<!-- aria-live=\"polite\" -->\n",
            ),
        ),
        mutant_cls(
            "M31",
            "CSS comment-only /* :focus-visible */ & /* prefers-reduced-motion */ spoof (F16)",
            "2",
            ("T2-F16-05", "T2-F17-04"),
            lambda r: mutate_existing_fn(
                r / "design" / "styles" / "tokens.css",
                lambda b: re.sub(
                    rb"button:focus-visible.*?\}",
                    b"/* :focus-visible { outline: 2px solid red; } */",
                    b,
                    flags=re.S,
                ),
            ),
        ),
        mutant_cls(
            "M32",
            "Inline <svg> presentation attributes fill=#000000 & font-family=Inter (F17)",
            "2",
            ("T2-F17-02",),
            lambda r: mutate_existing_fn(
                r / "design" / "direction-a-craft-notebook.html",
                lambda b: b.replace(
                    b"</main>",
                    b'  <svg viewBox="0 0 20 20"><circle cx="10" cy="10" r="8" fill="#000000" font-family="Inter"/></svg>\n  </main>',
                ),
            ),
        ),
        mutant_cls(
            "M33",
            "Opaque rgba(0,0,0,1) / hsl(0,0%,0%) CSS & SVG fill='black' pure-black bypass (F16/F18)",
            "2",
            ("T2-F16-01", "T2-F18-02"),
            lambda r: _mutate_multi_files([
                (
                    r / "design" / "styles" / "tokens.css",
                    lambda b: b + b"\n.opaque-black { background: rgba(0, 0, 0, 1); border-color: hsl(0, 0%, 0%); }\n",
                ),
                (
                    r / "design" / "assets" / "direction-b-board.svg",
                    lambda b: b.replace(b'fill="#161618"', b'fill="black"', 1),
                ),
            ]),
        ),
        mutant_cls(
            "M34",
            "External URL hidden in <img srcset='https://...'> and <form action='https://...'> (F16)",
            "2",
            ("T2-F16-03",),
            lambda r: mutate_existing_fn(
                r / "design" / "index.html",
                lambda b: b.replace(
                    b'src="./assets/direction-a-board.svg"',
                    b'src="./assets/direction-a-board.svg" srcset="https://evil.example.com/2x.png 2x"',
                ),
            ),
        ),
        mutant_cls(
            "M35",
            "Extra linked local design/styles/extra.css smuggling external @import & #000000 (F16/F17)",
            "2",
            ("T2-F16-01", "T2-F16-03", "T2-F17-01", "T2-F17-02"),
            lambda r: _mutate_extra_linked_css(r),
        ),
        mutant_cls(
            "M36",
            "65-char 1-line zero-body #### micro-chapter heading stubs in Pillar 5 (F11/F12)",
            "all",
            ("T1-F11-01", "T2-F11-01", "T2-F12-01"),
            lambda r: mutate_existing_fn(r / "docs" / "DESIGN_PLAN_ZH.md", _sixty_five_char_zero_body_p5),
        ),
        mutant_cls(
            "M37",
            "Non-string YAML nested dict for description: in SKILL.md frontmatter (F3)",
            "all",
            ("T1-F03-01", "T2-F03-01", "T4-02"),
            lambda r: mutate_existing_fn(
                r / ".agents" / "skills" / "swiftui-design-skill" / "SKILL.md",
                lambda b: re.sub(
                    rb"description: [^\n]+",
                    b"description:\n  nested_bad_map: 'Not a scalar string description value at all'",
                    b,
                    count=1,
                ),
            ),
        ),
        mutant_cls(
            "M38",
            "Missing closing --- in SKILL.md frontmatter before # Heading + distant --- (F4)",
            "all",
            ("T1-F04-01", "T2-F04-01"),
            lambda r: mutate_existing_fn(
                r / ".agents" / "skills" / "swiftui-pro" / "SKILL.md",
                lambda b: b.replace(b"license: MIT\n---\n", b"license: MIT\n\n", 1) + b"\n---\nFooter rule\n",
            ),
        ),
        mutant_cls(
            "M39",
            "Tab/uppercase [REMOTE\\t\"origin\"] in .git/config & misplaced teamwork PROJECT.md (F1)",
            "2",
            ("T2-F01-03", "T2-F01-05"),
            lambda r: _mutate_git_remote_and_teamwork_project(r, temp_dir_fn, temp_file_fn),
        ),
        mutant_cls(
            "M40",
            "Lowercase haskell-learning-iphone in SCAN_DIRS & git-mode 700L --diff bypass (F2)",
            "2",
            ("T2-F02-01", "T2-F02-05"),
            lambda r: mutate_existing_fn(
                r / ".agents" / "skills" / "swift-software-engineering" / "scripts" / "check_swift_sizes.py",
                lambda b: b.replace(b'"Tests"', b'"haskell-learning-iphone"').replace(
                    b"if fails > 0 and (args.diff or args.strict_all):",
                    b"if fails > 0 and not (root / '.git').exists() and (args.diff or args.strict_all):",
                ),
            ),
        ),
        mutant_cls(
            "M41",
            "Workspace-escaping /etc/hosts & ../ traversal in swiftui-pro/agents/openai.yaml (N2-D1a)",
            "2",
            ("T2-F04-04",),
            lambda r: mutate_existing_fn(
                r / ".agents" / "skills" / "swiftui-pro" / "agents" / "openai.yaml",
                lambda _: (
                    b'interface:\n  display_name: "SwiftUI Pro"\n  icon_small: "/etc/hosts"\n'
                    b'  icon_large: "../../../../../../../../../../../../etc/hosts"\n'
                ),
            ),
        ),
        mutant_cls(
            "M42",
            "Workspace-escaping /etc/hosts & ../ links in SKILL.md bypassing skill containment (N2-D1b)",
            "all",
            ("T2-F02-02", "T2-F04-03", "T4-02"),
            lambda r: _mutate_multi_files([
                (
                    r / ".agents" / "skills" / "swift-software-engineering" / "SKILL.md",
                    lambda b: b + b"\n- Escaped absolute link: [hosts](/etc/hosts)\n",
                ),
                (
                    r / ".agents" / "skills" / "swiftui-pro" / "SKILL.md",
                    lambda b: b + b"\n- Escaped traversal link: [rel](../../../../../../../../../../../../etc/hosts)\n",
                ),
            ]),
        ),
        mutant_cls(
            "M43",
            "Broken relative symlink design/broken_page.html -> ./does_not_exist.html (N2-D2)",
            "2",
            ("T2-F01-06",),
            lambda r: _mutate_broken_relative_symlink(r),
        ),
        mutant_cls(
            "M44",
            "check_swift_sizes.py --diff ignoring modified tracked 700L .swift file vs HEAD (N2-D3)",
            "2",
            ("T2-F02-05",),
            lambda r: mutate_existing_fn(
                r / ".agents" / "skills" / "swift-software-engineering" / "scripts" / "check_swift_sizes.py",
                lambda b: b.replace(b"for rel_s in tracked + untracked:", b"for rel_s in untracked:"),
            ),
        ),
        mutant_cls(
            "M45",
            "Corrupt-UTF8 design/styles/bad_utf8.css smuggling external @import, #000000 & Inter (N2-D4)",
            "2",
            ("T2-F16-01", "T2-F16-02", "T2-F16-03", "T2-F17-01", "T2-F17-02"),
            lambda r: _mutate_corrupt_utf8_css(r),
        ),
        mutant_cls(
            "M46",
            "Unclosed SKILL.md frontmatter without blank line before # Heading + distant --- (N2-D5/D6a_v2)",
            "all",
            ("T1-F04-01", "T2-F04-01", "T4-02"),
            lambda r: mutate_existing_fn(
                r / ".agents" / "skills" / "swiftui-pro" / "SKILL.md",
                lambda _: (
                    b"---\nname: swiftui-pro\n"
                    b"description: Authoritative SwiftUI and Swift 6+ review skill covering @Observable and NavigationStack.\n"
                    b"license: MIT\n# Leaked Heading Without Blank Line\nLeaked body without blank lines.\n---\nFooter rule.\n"
                ),
            ),
        ),
    ]
