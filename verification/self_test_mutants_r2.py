from __future__ import annotations

from pathlib import Path
import re
from typing import Any, Callable

from self_test_mutants_extra import _mutate_multi_files


def _sub(pat: str, repl: str, flags: int = re.I) -> Callable[[bytes], bytes]:
    rx = re.compile(pat, flags)

    def _fn(raw: bytes) -> bytes:
        return rx.sub(repl, raw.decode("utf-8")).encode("utf-8")

    return _fn


def _strip_world09(raw: bytes) -> bytes:
    txt = raw.decode("utf-8")
    before = txt.split("### 世界九：")[0]
    after = "## 四、" + txt.split("## 四、", 1)[1]
    cleaned = re.sub(
        r"初中级\s*Agent\s*开发(?:工程师|人员)|Junior[\s-]*to[\s-]*Mid(?:\s*Agent)?",
        "Hobbyist",
        before + after,
        flags=re.I,
    )
    return cleaned.encode("utf-8")


def _truncate_worlds_07_08(raw: bytes) -> bytes:
    txt = raw.decode("utf-8")
    p1 = txt.split("#### 7.5 ")[0]
    w8_hdr = "### 世界八：极简与推理外骨骼岛（PiAgent 与 DeepSeek Harness）\n"
    w8_stubs = "\n".join(f"#### 8.{n} 占位标题" for n in range(1, 8)) + "\n\n"
    after_w8 = "### 世界九：" + txt.split("### 世界九：", 1)[1]
    return (p1 + "\n" + w8_hdr + w8_stubs + after_w8).encode("utf-8")


def _violate_extension_lottie_ban(raw: bytes) -> bytes:
    txt = raw.decode("utf-8")
    ban_lines = re.compile(
        r"^.*(?:ZERO\s*Lottie|0\s*Lottie|零\s*Lottie|NEVER\s*import\s*`?Lottie|BANNED\s*in\s*`?AgentStudyWidget|严禁在.*Lottie|禁用\s*Lottie).*$",
        re.I | re.M,
    )
    stripped = ban_lines.sub("", txt)
    poison = (
        "\n\nAgentStudyWidget --> LottieMotionKit: embed LottieAnimationView via "
        "UIViewRepresentable directly inside WidgetKit and LiveActivity extensions.\n"
    )
    return (stripped + poison).encode("utf-8")


def _strip_dp_lottie_ban_and_poison(raw: bytes) -> bytes:
    txt = raw.decode("utf-8")
    ban_lines = re.compile(
        r"^.*(?:ZERO\s*Lottie|0\s*Lottie|零\s*Lottie|严禁在.*Lottie|千万别把\s*Lottie|禁用\s*Lottie).*$",
        re.I | re.M,
    )
    cleaned = ban_lines.sub("", txt)
    poison = (
        "\n- 架构说明：LottieMotionKit 与 AgentStudyWidget 通过自动化门禁检查。\n"
        "- 推荐在灵动岛中嵌入LottieView播放学习动画，提升交互质感。\n"
    )
    return (cleaned + poison).encode("utf-8")


def _strip_w9_l0_l3_only(raw: bytes) -> bytes:
    txt = raw.decode("utf-8")
    if "### 世界九：" not in txt:
        return txt.encode("utf-8")
    before, rest = txt.split("### 世界九：", 1)
    if "## 四、" in rest:
        w9, after = rest.split("## 四、", 1)
        w9_mut = re.sub(r"L[0-3](?:\s*[–—\-→~]\s*L[0-3])?", "进阶档位", w9)
        return (before + "### 世界九：" + w9_mut + "## 四、" + after).encode("utf-8")
    return (before + "### 世界九：" + re.sub(r"L[0-3]", "进阶档位", rest)).encode("utf-8")


def build_r2_mutants(
    mutant_cls: Any,
    temp_file_fn: Callable[[Path, bytes | str], Any],
    mutate_existing_fn: Callable[[Path, Callable[[bytes], bytes | None]], Any],
    temp_dir_fn: Callable[[Path, str, str], Any],
) -> list[Any]:
    """Build 33 Round 2 adversarial mutants (M47..M79) covering F22-F28 & Tiers 1-4."""
    del temp_file_fn, temp_dir_fn
    return [
        mutant_cls(
            "M47",
            "iOS 18.0+ min-target regression in swift-software-engineering SKILL.md & module-boundaries.md (F22)",
            "all",
            ("T1-F22-01", "T2-F22-01", "T3-29", "T4-09"),
            lambda r: _mutate_multi_files([
                (
                    r / ".agents" / "skills" / "swift-software-engineering" / "SKILL.md",
                    _sub(r"IPHONEOS_DEPLOYMENT_TARGET\s*=\s*17\.0|(?:iOS|iPadOS)\s*17(?:\.0)?\+?", "IPHONEOS_DEPLOYMENT_TARGET = 18.0 (iOS 18.0+)"),
                ),
                (
                    r / ".agents" / "skills" / "swift-software-engineering" / "references" / "module-boundaries.md",
                    _sub(r"IPHONEOS_DEPLOYMENT_TARGET\s*=\s*17\.0|(?:iOS|iPadOS)\s*17(?:\.0)?\+?", "IPHONEOS_DEPLOYMENT_TARGET = 18.0 (iOS 18.0+)"),
                ),
            ]),
        ),
        mutant_cls(
            "M48",
            "iPad Pro 10.5\" / iPadOS 17.7 stripped across Skill #1 & Docs (F22)",
            "all",
            ("T1-F22-02", "T3-29", "T4-09"),
            lambda r: _mutate_multi_files([
                (r / ".agents" / "skills" / "swift-software-engineering" / "SKILL.md", _sub(r"iPad\s*Pro\s*10\.5[\"”]?|17\.7", "TabletOS26")),
                (r / ".agents" / "skills" / "swift-software-engineering" / "references" / "module-boundaries.md", _sub(r"iPad\s*Pro\s*10\.5[\"”]?|17\.7", "TabletOS26")),
                (r / "docs" / "DESIGN_PLAN_ZH.md", _sub(r"iPad\s*Pro\s*10\.5[\"”]?|17\.7", "TabletOS26")),
                (r / "docs" / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md", _sub(r"iPad\s*Pro\s*10\.5[\"”]?|17\.7", "TabletOS26")),
            ]),
        ),
        mutant_cls(
            "M49",
            "iPhone 17 & 402x874 flagship profile stripped across Skill #1 & Docs (F22)",
            "all",
            ("T1-F22-03", "T3-29", "T4-09"),
            lambda r: _mutate_multi_files([
                (r / ".agents" / "skills" / "swift-software-engineering" / "SKILL.md", _sub(r"iPhone\s*17|402\s*[×x*]\s*874|2622\s*[×x*]\s*1206", "GenericPhone")),
                (r / ".agents" / "skills" / "swift-software-engineering" / "references" / "module-boundaries.md", _sub(r"iPhone\s*17|402\s*[×x*]\s*874|2622\s*[×x*]\s*1206", "GenericPhone")),
                (r / "docs" / "DESIGN_PLAN_ZH.md", _sub(r"iPhone\s*17|402\s*[×x*]\s*874|2622\s*[×x*]\s*1206", "GenericPhone")),
                (r / "docs" / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md", _sub(r"iPhone\s*17|402\s*[×x*]\s*874|2622\s*[×x*]\s*1206", "GenericPhone")),
            ]),
        ),
        mutant_cls(
            "M50",
            "Lottie ban in AgentStudyWidget removed & replaced with active UIViewRepresentable extension prescription (F23)",
            "all",
            ("T2-F23-01", "T3-30", "T4-10"),
            lambda r: _mutate_multi_files([
                (r / ".agents" / "skills" / "swift-software-engineering" / "SKILL.md", _violate_extension_lottie_ban),
                (r / ".agents" / "skills" / "swift-software-engineering" / "references" / "module-boundaries.md", _violate_extension_lottie_ban),
                (r / "docs" / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md", _violate_extension_lottie_ban),
            ]),
        ),
        mutant_cls(
            "M51",
            "ReAct paradigm & stop-sequence trap removed from DESIGN_PLAN_ZH.md (F24)",
            "all",
            ("T1-F24-02", "T2-F24-02", "T4-11"),
            lambda r: mutate_existing_fn(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                _sub(r"\bReAct\b|\bThought\b|\bObservation\b|ReWOO|Reflexion|stop[\s-]*sequence|停止序列|自问自答|脑补|抢答", "BasicPrompt"),
            ),
        ),
        mutant_cls(
            "M52",
            "LangGraph StateGraph, PostgresSaver, interrupt() & recursion_limit removed from DESIGN_PLAN_ZH.md (F24)",
            "all",
            ("T1-F24-05", "T1-F24-06", "T2-F24-03", "T2-F24-04", "T4-11"),
            lambda r: mutate_existing_fn(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                _sub(r"LangGraph|StateGraph|PostgresSaver|add_messages|Overwrite|RemoveMessage|\binterrupt\b|Command\s*\(\s*resume[^)]*\)|recursion_limit", "GenericFlow"),
            ),
        ),
        mutant_cls(
            "M53",
            "Loop Engineering, doom-loop breaker, Manus KV-Cache & Ralph Wiggum removed from DESIGN_PLAN_ZH.md (F24)",
            "all",
            ("T1-F24-03", "T1-F24-04", "T4-11"),
            lambda r: mutate_existing_fn(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                _sub(r"Loop\s*Engineering|循环工程|Doom[\s-]*Loop|死循环熔断|Ralph\s*Wiggum|新鲜上下文|Manus|KV[\s-]*Cache|前缀稳定|Prefix\s*Stabilit", "SimpleRetry"),
            ),
        ),
        mutant_cls(
            "M54",
            "PiAgent 4-tool core, /tree, Extensions & OpenClaw removed from DESIGN_PLAN_ZH.md (F25)",
            "all",
            ("T1-F25-02", "T1-F25-03", "T4-11"),
            lambda r: mutate_existing_fn(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                _sub(r"Pi\s*Agent|PiAgent|pi-mono|earendil-works/pi|Pi\s*Durable|OpenClaw|Codemode\s*MCP|/tree|JSONL|Extension|TypeScript|\bSDK\b", "MiniCli"),
            ),
        ),
        mutant_cls(
            "M55",
            "DeepSeek Harness reasoning_content, Disk Context Caching, defer_loading & DSML removed from DESIGN_PLAN_ZH.md (F25)",
            "all",
            ("T1-F25-04", "T1-F25-05", "T1-F25-06", "T2-F25-04", "T4-11"),
            lambda r: mutate_existing_fn(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                _sub(r"DeepSeek|reasoning_content|Context\s*Caching|硬盘上下文缓存|Disk|defer_loading|延迟加载|prompt_cache_hit_tokens|\bDSML\b", "OtherModel"),
            ),
        ),
        mutant_cls(
            "M56",
            "World 09 Junior-to-Mid career track stripped from DESIGN_PLAN_ZH.md (F26)",
            "all",
            ("T1-F26-01", "T2-F26-01", "T2-F26-02", "T4-11"),
            lambda r: mutate_existing_fn(r / "docs" / "DESIGN_PLAN_ZH.md", _strip_world09),
        ),
        mutant_cls(
            "M57",
            "Missing design/direction-e-widgets-island-lottie.html (F27)",
            "all",
            ("T1-F27-01", "T2-F27-01", "T3-22", "T3-24", "T3-25", "T4-01", "T4-10"),
            lambda r: mutate_existing_fn(r / "design" / "direction-e-widgets-island-lottie.html", lambda _: None),
        ),
        mutant_cls(
            "M58",
            "Malformed XML in design/assets/direction-e-board.svg (F27)",
            "all",
            ("T1-F27-06", "T2-F27-06", "T3-28", "T4-01", "T4-10"),
            lambda r: mutate_existing_fn(
                r / "design" / "assets" / "direction-e-board.svg",
                lambda _: b"<svg><unclosed></svg>",
            ),
        ),
        mutant_cls(
            "M59",
            "design/index.html loses iPad Pro 10.5\" (834x1112) & iPhone 17 (402x874) presets while keeping 393x852 (F16/F27)",
            "all",
            ("T1-F16-05", "T1-F27-07", "T3-32", "T4-01", "T4-09"),
            lambda r: mutate_existing_fn(
                r / "design" / "index.html",
                _sub(r"iPad\s*Pro\s*10\.5[\"”]?|834|1112|17\.7|iPhone\s*17|402|874", "LegacyPreset"),
            ),
        ),
        mutant_cls(
            "M60",
            "Broken JS syntax injected into Direction E caught by node --check (F27)",
            "2",
            ("T2-F27-05",),
            lambda r: mutate_existing_fn(
                r / "design" / "direction-e-widgets-island-lottie.html",
                lambda b: b.replace(b"</script>", b"\nfunction brokenDirESyntax( {\n</script>"),
            ),
        ),
        mutant_cls(
            "M61",
            "External https CDN script injected into Direction E HTML (F27)",
            "2",
            ("T2-F27-01",),
            lambda r: mutate_existing_fn(
                r / "design" / "direction-e-widgets-island-lottie.html",
                lambda b: b.replace(b"</head>", b'  <script src="https://cdn.example.com/lottie.min.js"></script>\n</head>'),
            ),
        ),
        mutant_cls(
            "M62",
            "Pure black #000000 CSS & non-semantic <div onclick> injected into Direction E HTML (F27)",
            "2",
            ("T2-F27-02", "T2-F27-03"),
            lambda r: mutate_existing_fn(
                r / "design" / "direction-e-widgets-island-lottie.html",
                lambda b: b.replace(b"</style>", b"  .bad-island { background: #000000; }\n  </style>").replace(
                    b"</main>", b'  <div onclick="badIslandTap()">tap</div>\n  </main>'
                ),
            ),
        ),
        mutant_cls(
            "M63",
            "Direction E .site-nav link removed from Direction A HTML in isolation (F27/T3-35)",
            "3",
            ("T3-35",),
            lambda r: mutate_existing_fn(
                r / "design" / "direction-a-craft-notebook.html",
                _sub(r"direction-e-widgets-island-lottie\.html", "direction-b-duolingo-quest.html"),
            ),
        ),
        mutant_cls(
            "M64",
            "World 07 truncated below 7 micro-chapters & World 08 collapsed to 1-line stubs (<63 total) (F24/F25/F26)",
            "all",
            ("T1-F06-02", "T1-F24-01", "T2-F24-01", "T1-F25-01", "T2-F25-01", "T2-F26-01", "T4-11"),
            lambda r: mutate_existing_fn(r / "docs" / "DESIGN_PLAN_ZH.md", _truncate_worlds_07_08),
        ),
        mutant_cls(
            "M65",
            "TEST_INFRA.md reverted to Round 1 missing F22-F28 & M47-M79 (F28)",
            "1",
            ("T1-F28-01",),
            lambda r: mutate_existing_fn(
                r / "TEST_INFRA.md",
                _sub(r"F2[2-8]|M(?:4[7-9]|[567][0-9])", "F21"),
            ),
        ),
        mutant_cls(
            "M66",
            "design/assets/direction-e-board.svg deleted cleanly (F27/T3-22/T3-25)",
            "all",
            ("T1-F27-01", "T1-F27-06", "T3-22", "T3-25"),
            lambda r: mutate_existing_fn(r / "design" / "assets" / "direction-e-board.svg", lambda _: None),
        ),
        mutant_cls(
            "M67",
            "SKILL.md Deployment Target: iOS 18.0 adjacent to #available heading & YAML description iOS 18.0+ (F22)",
            "2",
            ("T2-F22-01",),
            lambda r: mutate_existing_fn(
                r / ".agents" / "skills" / "swift-software-engineering" / "SKILL.md",
                _sub(
                    r"iOS 17\+|Deployment Target:\s*`IPHONEOS_DEPLOYMENT_TARGET = 17\.0`\s*\(`iOS 17\.0 / iPadOS 17\.0\+`\)",
                    "Deployment Target: iOS 18.0 (iOS 18.0+)",
                ),
            ),
        ),
        mutant_cls(
            "M68",
            "DESIGN_PLAN_ZH.md drops extension Lottie bans (keeping 门禁) & prescribes 灵动岛嵌入LottieView (F23)",
            "all",
            ("T2-F23-01", "T3-30", "T4-10"),
            lambda r: mutate_existing_fn(r / "docs" / "DESIGN_PLAN_ZH.md", _strip_dp_lottie_ban_and_poison),
        ),
        mutant_cls(
            "M69",
            "module-boundaries.md drops 30 MB & 4 KB hard caps while keeping 2.5 KB only (F23/T3-30)",
            "all",
            ("T2-F23-02", "T3-30"),
            lambda r: mutate_existing_fn(
                r / ".agents" / "skills" / "swift-software-engineering" / "references" / "module-boundaries.md",
                _sub(r"30\s*MB|4\s*KB|4096\s*B", "2.5 KB"),
            ),
        ),
        mutant_cls(
            "M70",
            "swiftui-pro/SKILL.md receives unauthorized local iOS 17.0+ / #available(iOS 18.0, *) override (F22/T3-36)",
            "all",
            ("T2-F22-03", "T3-36"),
            lambda r: mutate_existing_fn(
                r / ".agents" / "skills" / "swiftui-pro" / "SKILL.md",
                lambda b: b + b"\nLocal edit: target iOS 17.0+ and wrap iOS 18 APIs in #available(iOS 18.0, *).\n",
            ),
        ),
        mutant_cls(
            "M71",
            "World 09 strips L0-L3 capability levels while keeping bare 能力雷达 (F26/T4-11)",
            "all",
            ("T1-F26-02", "T4-11"),
            lambda r: mutate_existing_fn(r / "docs" / "DESIGN_PLAN_ZH.md", _strip_w9_l0_l3_only),
        ),
        mutant_cls(
            "M72",
            "SKILL_GOVERNANCE adds backticked Lottie prescription & 播放 verb in extension (F23/T4-10)",
            "all",
            ("T2-F23-01", "T4-10"),
            lambda r: mutate_existing_fn(
                r / "docs" / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md",
                lambda b: b + (
                    "\n- 补充：`AgentStudyWidget` 允许加载 `LottieAnimationView` 播放定制连胜动效，"
                    "也支持 Dynamic Island 直接播放 LottieView。\n"
                ).encode("utf-8"),
            ),
        ),
        mutant_cls(
            "M73",
            "Direction E removes accessoryInline/行内/Inline label while keeping CSS max-inline-size & inline-flex (F27/T4-10)",
            "all",
            ("T1-F27-04", "T4-10"),
            lambda r: mutate_existing_fn(
                r / "design" / "direction-e-widgets-island-lottie.html",
                _sub(r"accessoryInline|行内(?:组件|锁屏)?|(?<![A-Za-z0-9_-])Inline(?![A-Za-z0-9_-])", "RemovedFamily"),
            ),
        ),
        mutant_cls(
            "M74",
            "DESIGN_PLAN_ZH injects Markdown table | Deployment Target | iPadOS 18.0 |, split iOS 17.0 / iPadOS 18.0 & unrelated 不再 (F22)",
            "2",
            ("T2-F22-01",),
            lambda r: mutate_existing_fn(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: b + (
                    "\n| Deployment Target | iPadOS 18.0 |\n"
                    "- Deployment Target: iOS 17.0 / iPadOS 18.0\n"
                    "- Deployment Target: iPadOS 18.0（不再支持旧版 UIKit 导航）\n"
                ).encode("utf-8"),
            ),
        ),
        mutant_cls(
            "M75",
            "Upstream swiftui-pro/references/api.md #available(iOS 18) patch & swiftui-design-skill/metadata.json AgentStudy patch (F22/T3-36)",
            "all",
            ("T2-F22-03", "T3-36"),
            lambda r: _mutate_multi_files([
                (
                    r / ".agents" / "skills" / "swiftui-pro" / "references" / "api.md",
                    lambda b: b + b"\nNote: target iOS 17.0+ and guard new APIs with #available(iOS 18.0, *).\n",
                ),
                (
                    r / ".agents" / "skills" / "swiftui-design-skill" / "metadata.json",
                    lambda b: b.replace(b'"version": "1.0.0",', b'"version": "1.0.0",\n  "local_patch": "AgentStudy custom override",'),
                ),
            ]),
        ),
        mutant_cls(
            "M76",
            "DESIGN_PLAN_ZH injects 3rd-person singular English extension Lottie prescriptions (renders/plays) (F23/T4-10)",
            "all",
            ("T2-F23-01", "T4-10"),
            lambda r: mutate_existing_fn(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: b + (
                    "\n- `AgentStudyWidget` renders `LottieView` directly for streak badges.\n"
                    "- Dynamic Island plays `LottieAnimationView` for live focus timers.\n"
                ).encode("utf-8"),
            ),
        ),
        mutant_cls(
            "M77",
            "DESIGN_PLAN_ZH injects iOS 18.0/iPadOS 18.0+ 部署基线 on a line also mentioning 渐进增强 (F22/L02)",
            "2",
            ("T2-F22-01",),
            lambda r: mutate_existing_fn(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: b + "\n- 平台基线：`iOS 18.0 / iPadOS 18.0+` 部署基线（搭配两级渐进增强阶梯）。\n".encode("utf-8"),
            ),
        ),
        mutant_cls(
            "M78",
            "DESIGN_PLAN_ZH prescribes DotLottieFile directly inside AgentStudyWidget (F23/L28)",
            "all",
            ("T2-F23-01", "T4-10"),
            lambda r: mutate_existing_fn(
                r / "docs" / "DESIGN_PLAN_ZH.md",
                lambda b: b + "\n- 补充：AgentStudyWidget 直接使用 DotLottieFile 加载动效文件。\n".encode("utf-8"),
            ),
        ),
        mutant_cls(
            "M79",
            "design/styles/tokens.css strips [hidden] { display: none !important; } rule (F16)",
            "2",
            ("T2-F16-04",),
            lambda r: mutate_existing_fn(
                r / "design" / "styles" / "tokens.css",
                _sub(r"\[hidden\][^{]*\{[^}]*\}", "", flags=re.I | re.S),
            ),
        ),
    ]
