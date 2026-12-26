from __future__ import annotations

import json
from pathlib import Path
import shutil

from p1_p2_models import (
    APP_GROUP_ID,
    CANONICAL_ARCHETYPES,
    CANONICAL_TAGS,
    REQUIRED_COLORSETS,
    REQUIRED_DESIGN_26,
    REQUIRED_EVOLUTION_CODES,
    REQUIRED_SKILLS,
    WORLD_SPECS,
)

_VERIFICATION_DIR = Path(__file__).resolve().parent
_REAL_REPO_ROOT = _VERIFICATION_DIR.parent
_PNG_BYTES = b"\x89PNG\r\n\x1a\n" + b"\x00" * 32

_PROJECT_YML = """# Supports iPadOS 17.7 and iOS 26.2
name: AgentStudy
options:
  bundleIdPrefix: com.michaelshu
  deploymentTarget:
    iOS: "17.0"
  developmentLanguage: zh-Hans
packages:
  Lottie:
    url: https://github.com/airbnb/lottie-spm.git
    from: 4.6.1
settings:
  base:
    CURRENT_PROJECT_VERSION: "20"
    IPHONEOS_DEPLOYMENT_TARGET: "17.0"
    TARGETED_DEVICE_FAMILY: "1,2"
    SWIFT_VERSION: "6.0"
    SWIFT_STRICT_CONCURRENCY: complete
targets:
  AgentStudy:
    type: application
    platform: iOS
    deploymentTarget: "17.0"
    sources:
      - path: AgentStudy
        excludes:
          - Info.plist
          - AgentStudy.entitlements
          - Resources
      - path: AgentStudy/Resources/Assets.xcassets
        buildPhase: resources
      - path: AgentStudy/Resources/Curriculum
        type: folder
        buildPhase: resources
    dependencies:
      - target: AgentStudyWidgetExtension
        embed: true
      - package: Lottie
        product: Lottie
  AgentStudyWidgetExtension:
    type: app-extension
    platform: iOS
    deploymentTarget: "17.0"
    sources:
      - path: AgentStudyWidget
      - path: AgentStudy/SharedDesignTokens
      - path: AgentStudy/Models/PillarID.swift
      - path: AgentStudy/Models/FlashcardItem.swift
      - path: AgentStudy/Models/StudySessionAttributes.swift
      - path: AgentStudy/Models/WidgetSnapshotModels.swift
      - path: AgentStudy/Models/WidgetAppIntents.swift
      - path: AgentStudy/Resources/Assets.xcassets
        buildPhase: resources
      - path: AgentStudy/Resources/Curriculum/flashcards.json
        buildPhase: resources
    dependencies:
      - sdk: WidgetKit.framework
      - sdk: ActivityKit.framework
      - sdk: SwiftUI.framework
      - sdk: AppIntents.framework
    settings:
      base:
        APPLICATION_EXTENSION_API_ONLY: YES
  AgentStudyTests:
    type: bundle.unit-test
    platform: iOS
    deploymentTarget: "17.0"
    sources:
      - path: Tests/AgentStudyTests
    dependencies:
      - target: AgentStudy
"""

_ENTITLEMENTS_XML = f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
\t<key>com.apple.security.application-groups</key>
\t<array>
\t\t<string>{APP_GROUP_ID}</string>
\t</array>
</dict>
</plist>
"""

_APP_INFO_PLIST = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
\t<key>CFBundleDisplayName</key>
\t<string>智能体研习社</string>
\t<key>NSSupportsLiveActivities</key>
\t<true/>
</dict>
</plist>
"""

_WIDGET_INFO_PLIST = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
\t<key>NSExtension</key>
\t<dict>
\t\t<key>NSExtensionPointIdentifier</key>
\t\t<string>com.apple.widgetkit-extension</string>
\t</dict>
</dict>
</plist>
"""


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def populate_non_swift_fixtures(root: Path) -> None:
    """Create project.yml, plists, 38 colorsets, 11 JSONs, 26 design/, 3 skills, TEST_INFRA, verification/."""
    _write(root / "project.yml", _PROJECT_YML)
    _write(root / "AgentStudy/AgentStudy.entitlements", _ENTITLEMENTS_XML)
    _write(root / "AgentStudyWidget/AgentStudyWidget.entitlements", _ENTITLEMENTS_XML)
    _write(root / "AgentStudy/Info.plist", _APP_INFO_PLIST)
    _write(root / "AgentStudyWidget/Info.plist", _WIDGET_INFO_PLIST)

    # 38 Display P3 colorsets (copied from real repo for genuine CIE XYZ WCAG 2.1 verification)
    xc = root / "AgentStudy/Resources/Assets.xcassets"
    real_xc = _REAL_REPO_ROOT / "AgentStudy/Resources/Assets.xcassets"
    _write(xc / "Contents.json", '{"info":{"author":"xcode","version":1}}\n')
    for cname in REQUIRED_COLORSETS:
        src_cs = real_xc / f"{cname}.colorset/Contents.json"
        dst_cs = xc / f"{cname}.colorset/Contents.json"
        dst_cs.parent.mkdir(parents=True, exist_ok=True)
        if src_cs.is_file():
            shutil.copy2(src_cs, dst_cs)
        else:
            _write(dst_cs, '{"colors":[],"info":{"author":"xcode","version":1}}\n')

    # 11 Curriculum JSONs
    curr = root / "AgentStudy/Resources/Curriculum"
    arch_list = sorted(CANONICAL_ARCHETYPES)
    tag_list = sorted(CANONICAL_TAGS)
    manifest_worlds = []
    flashcards = []

    for w in WORLD_SPECS:
        m_chapters = []
        w_lessons = []
        for idx in range(1, 8):
            ch_id = f"ch-{w.number:02d}-{idx:02d}"
            code = f"{w.number}.{idx}"
            card_num = (w.number - 1) * 7 + idx
            title = f"{w.title}核心协议拆解 {code}"
            card_title = f"手账卡 #{card_num:02d} · {w.pillar} 实战法则 {code}"
            arch = arch_list[(card_num - 1) % len(arch_list)]
            tag = tag_list[(card_num - 1) % len(tag_list)]
            if code == "9.1":
                kws = ["L0", "L1", "L2", "L3", "Agent工程师"]
            elif code == "2.6":
                kws = [".agents/skills/", "SKILL.md", "ProgressiveDisclosure"]
            else:
                kws = ["JSON-RPC", "MCP"]
            m_chapters.append(
                {
                    "id": ch_id,
                    "pillar": w.pillar,
                    "code": code,
                    "title": title,
                    "estimatedMinutes": 4,
                    "vaultCardNumber": card_num,
                    "vaultCardTitle": card_title,
                    "keywords": kws,
                }
            )
            evo = None
            if code in REQUIRED_EVOLUTION_CODES:
                evo = {
                    "badgeMono": f"EVO · {code}",
                    "title": f"协议演进说明 {code}",
                    "legacyBehavior": "早期实现缺乏显式契约校验与版本字段。",
                    "modernStandard": "现行标准要求强类型 Schema、显式错误码与幂等重放。",
                    "migrationAction": "升级协议版本并在接入层开启严格校验门禁。",
                }
            # Include BRIEFING.md 🔒 in 4.2 to prove zero false positive on permitted domain text
            extra_anchor = " 保持 BRIEFING.md 🔒 只读锚点防止漂移。" if code == "4.2" else ""
            w_lessons.append(
                {
                    "id": ch_id,
                    "pillar": w.pillar,
                    "code": code,
                    "slug": f"{w.pillar}-{w.number}-{idx}-lesson",
                    "title": title,
                    "estimatedMinutes": 4,
                    "tags": [tag],
                    "hookBlock": {
                        "kickerMono": f"{w.pillar.upper()} · LESSON {code}",
                        "sfSymbol": "bolt.fill",
                        "headline": f"别再靠猜调协议：看懂 {code} 的真实边界",
                        "body": f"线上智能体翻车往往不是模型变笨，而是 {code} 这一层的协议边界没锁死。{extra_anchor}",
                    },
                    "conceptBlock": {
                        "sectionTitle": f"拆开 {code} 的双重视角",
                        "plainExplanation": f"把 {w.title} 第 {idx} 节的核心协议拆成用户界面与底层 JSON-RPC 报文双重视角，明确每个角色的职责与失败边界。{extra_anchor}",
                        "humanViewLabel": "人类视角 UI",
                        "humanViewSummary": f"用户在界面上只看到干净的操作卡片与状态反馈（{code}）。",
                        "modelViewLabel": "模型视角 JSON",
                        "modelViewMono": f'{{"jsonrpc":"2.0","method":"study/{w.pillar}","chapter":"{code}"}}',
                        "keyPoints": [
                            f"显式声明 {code} 契约边界，避免隐式上下文污染。",
                            "将错误以结构化字段返回模型而非直接崩溃进程。",
                        ],
                    },
                    "quickCheck": {
                        "prompt": f"在 {code} 场景中，以下哪项最能防止线上静默失败？",
                        "options": ["忽略校验直接重试", "返回结构化错误并保留审计日志", "把报错吞掉继续执行"],
                        "correctIndex": 1,
                        "explanation": "结构化错误加审计日志既让模型有机会自我修正，也方便工程师回溯定位。",
                    },
                    "protocolDrawer": {
                        "drawerTitle": f"掀开引擎盖 · {w.pillar} {code} 抓包",
                        "protocolLabel": f"JSON-RPC 2.0 · {code}",
                        "monoPayload": (
                            "// Omitted by design: Plan Mode, Todo List, Background Bash\n"
                            f'{{"id":"{ch_id}","pillar":"{w.pillar}","status":"verified","code":"{code}"}}'
                            if code == "8.1"
                            else f'{{"id":"{ch_id}","pillar":"{w.pillar}","status":"verified","code":"{code}"}}'
                        ),
                        "annotations": [
                            {"marker": "01", "label": "契约标识", "detail": f"精准标识章节 {code} 对应的协议动作。"}
                        ],
                    },
                    "challenge": {
                        "archetype": arch,
                        "instruction": f"选出 {code} 场景中符合生产安全标准的协议条目。",
                        "items": [
                            {"id": "item-1", "label": "显式声明 Schema 与只读权限边界", "detail": "推荐做法"},
                            {"id": "item-2", "label": "关闭所有校验并允许任意执行", "detail": None},
                        ],
                        "correctItemIDs": ["item-1"],
                        "requiresExactOrder": arch == "packet_assembly",
                        "successCelebration": f"漂亮！你稳稳拿下了 {code} 的核心防线。",
                        "coaching": {
                            "whatHit": "刚才选中的策略绕过了关键协议校验门禁。",
                            "prodBlast": "进入生产环境后会导致权限越界或循环失控。",
                            "mantra": "边界先上锁，错误结构化，再让模型动手。",
                        },
                    },
                    "vaultCard": {
                        "number": card_num,
                        "title": card_title,
                        "oneLineMantra": f"章节 {code} 铁律：显式边界胜过事后救火。",
                        "plainSummary": f"一句话记住 {code}：把协议契约与故障回退写进确定性外骨骼。",
                        "protocolTemplate": f'{{"card":{card_num},"chapter":"{code}","guard":"strict"}}',
                        "productionChecklist": [
                            "上线前核对协议字段与 Schema 版本。",
                            "开启超时与最大步数熔断护栏。",
                        ],
                        "tags": [tag],
                    },
                    "evolutionTip": evo,
                    "fsrsSeed": {
                        "cardId": f"fsrs-{w.number:02d}-{idx:02d}",
                        "frontPrompt": f"{code} 章节最重要的工程护栏是什么？",
                        "backAnswer": "显式 Schema 边界、确定性校验门禁与可回放状态。",
                        "protocolHint": f"{w.pillar} · {code}",
                        "initialIntervalsDays": [1, 3, 7, 21],
                    },
                }
            )
        manifest_worlds.append(
            {
                "id": w.pillar,
                "title": w.title,
                "tagline": f"{w.title} 实战训练场",
                "dataFile": w.filename,
                "chapters": m_chapters,
            }
        )
        _write(
            curr / w.filename,
            json.dumps(
                {
                    "schemaVersion": 1,
                    "pillar": w.pillar,
                    "worldNumber": w.number,
                    "worldTitle": w.title,
                    "worldBadgeTitle": f"{w.title}架构师",
                    "lessons": w_lessons,
                },
                ensure_ascii=False,
                indent=2,
            )
            + "\n",
        )
        fc_code = "4.4" if w.pillar == "agent-harness" else f"{w.number}.1"
        fc_id = "fc-harness-loop" if w.pillar == "agent-harness" else f"fc-{w.pillar}-01"
        flashcards.append(
            {
                "id": fc_id,
                "pillar": w.pillar,
                "chapterCode": fc_code,
                "prompt": f"{w.title}最关键的确定性防线是什么？",
                "takeaway": "把不可靠推理关进确定性校验门禁。",
                "protocolHint": f"{w.pillar} · {fc_code}",
            }
        )
    # Pad flashcards to 12 total
    for extra_i in range(3):
        flashcards.append(
            {
                "id": f"fc-extra-{extra_i + 1}",
                "pillar": WORLD_SPECS[extra_i].pillar,
                "chapterCode": f"{extra_i + 1}.2",
                "prompt": "如何避免协议字段漂移？",
                "takeaway": "使用严格 Schema 校验与回归单测。",
                "protocolHint": f"Extra · {extra_i + 1}.2",
            }
        )

    _write(
        curr / "curriculum-manifest.json",
        json.dumps(
            {"schemaVersion": 1, "totalWorlds": 9, "totalChapters": 63, "worlds": manifest_worlds},
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
    )
    _write(curr / "flashcards.json", json.dumps(flashcards, ensure_ascii=False, indent=2) + "\n")

    # 26 Plan B design/ files
    for rel in REQUIRED_DESIGN_26:
        p = root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        if rel.endswith(".png"):
            p.write_bytes(_PNG_BYTES)
        else:
            p.write_text(f"<!-- Plan B preserved asset: {rel} -->\n", encoding="utf-8")

    # 3 local skills + real check_swift_sizes.py
    for sk in REQUIRED_SKILLS:
        _write(
            root / f".agents/skills/{sk}/SKILL.md",
            f"---\nname: {sk}\ndescription: Preserved project skill {sk}\n---\n# {sk}\n",
        )
    real_script = _REAL_REPO_ROOT / ".agents/skills/swift-software-engineering/scripts/check_swift_sizes.py"
    dst_script = root / ".agents/skills/swift-software-engineering/scripts/check_swift_sizes.py"
    dst_script.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(real_script, dst_script)

    # TEST_INFRA.md & real verification modules mirror
    _write(
        root / "TEST_INFRA.md",
        "# TEST_INFRA.md (Round 3 P1-P2)\nrun_p1_p2_e2e.py covers F01..F16 across Tier 1..Tier 4 with M01..M34..M50 and 复盘台/复盘 global gate.\n",
    )
    v_dst = root / "verification"
    v_dst.mkdir(parents=True, exist_ok=True)
    for src_py in sorted(_VERIFICATION_DIR.glob("*.py")):
        if src_py.name in ("run_p1_p2_e2e.py", "run_e2e_suite.py", "models.py") or src_py.name.startswith("p1_p2_"):
            shutil.copy2(src_py, v_dst / src_py.name)
