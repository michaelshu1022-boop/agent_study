from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import plistlib
import re

from models import SuiteCollector, invoke_check_swift_sizes
from p1_p2_models import (
    APP_GROUP_ID,
    WIDGET_ALLOWLIST_PATHS,
    read_cached_text,
)

# ---------------------------------------------------------------------------
# 1. Pure-Stdlib Indentation-Aware project.yml & plistlib Audits
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class ProjectYmlAudit:
    ok: bool
    raw_text: str
    targets: dict[str, str]
    all_paths: tuple[str, ...]
    issues: tuple[str, ...]


def _strip_yaml_comments(text: str) -> str:
    """Strip `#` YAML comments line-by-line while preserving line structure."""
    return "\n".join(line.split("#", 1)[0] for line in text.splitlines())


def parse_project_yml_targets(text: str) -> dict[str, str]:
    """Slice top-level targets.<TargetName> blocks by 2-space YAML indentation."""
    lines = text.splitlines()
    targets: dict[str, str] = {}
    in_targets = False
    cur_name: str | None = None
    buf: list[str] = []

    for line in lines:
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            if cur_name is not None:
                buf.append(line)
            continue
        indent = len(line) - len(line.lstrip(" "))
        if indent == 0:
            if cur_name is not None:
                targets[cur_name] = "\n".join(buf)
                cur_name = None
                buf = []
            in_targets = stripped == "targets:"
            continue
        if in_targets and indent == 2 and stripped.endswith(":"):
            if cur_name is not None:
                targets[cur_name] = "\n".join(buf)
            cur_name = stripped[:-1].strip()
            buf = [line]
        elif in_targets and cur_name is not None:
            buf.append(line)

    if cur_name is not None:
        targets[cur_name] = "\n".join(buf)
    return targets


def audit_project_yml(collector: SuiteCollector) -> ProjectYmlAudit:
    cached = collector.cache.get("_project_yml_audit")
    if cached is not None:
        return cached
    p = collector.root / "project.yml"
    text, err = read_cached_text(collector, p)
    if text is None:
        res = ProjectYmlAudit(False, "", {}, (), (err or "Missing project.yml",))
        collector.cache["_project_yml_audit"] = res
        return res

    non_comment_yml = _strip_yaml_comments(text)
    targets = parse_project_yml_targets(non_comment_yml)
    issues: list[str] = []

    required_global = (
        (r'IPHONEOS_DEPLOYMENT_TARGET:\s*"?17\.0"?', 'IPHONEOS_DEPLOYMENT_TARGET: "17.0"'),
        (r'TARGETED_DEVICE_FAMILY:\s*"?1,2"?', 'TARGETED_DEVICE_FAMILY: "1,2"'),
        (r'SWIFT_VERSION:\s*"?6\.0"?', 'SWIFT_VERSION: "6.0"'),
        (r"SWIFT_STRICT_CONCURRENCY:\s*complete\b", "SWIFT_STRICT_CONCURRENCY: complete"),
        (r"https://github\.com/airbnb/lottie-spm", "Lottie SPM package URL"),
    )
    for pat, label in required_global:
        if not re.search(pat, non_comment_yml):
            issues.append(f"project.yml missing {label}")

    if re.search(
        r'(?:IPHONEOS_DEPLOYMENT_TARGET|deploymentTarget|^\s*iOS)\s*:\s*["\']?(?:1[89]|2[0-9])\b',
        non_comment_yml,
        re.M,
    ):
        issues.append("project.yml drifted deployment target above 17.0")

    for tname in ("AgentStudy", "AgentStudyWidgetExtension", "AgentStudyTests"):
        if tname not in targets:
            issues.append(f"project.yml missing target {tname}")

    app_blk = targets.get("AgentStudy", "")
    if "package: Lottie" not in app_blk:
        issues.append("AgentStudy target missing Lottie package dependency")
    if "AgentStudy/Resources/Curriculum" not in app_blk:
        issues.append("AgentStudy target missing AgentStudy/Resources/Curriculum folder mount")

    wid_blk = targets.get("AgentStudyWidgetExtension", "")
    if "APPLICATION_EXTENSION_API_ONLY: YES" not in wid_blk:
        issues.append("AgentStudyWidgetExtension missing APPLICATION_EXTENSION_API_ONLY: YES")
    if re.search(r"\bLottie\b|\bUIKit\b", wid_blk):
        issues.append("AgentStudyWidgetExtension forbids Lottie/UIKit references")
    for forbidden_dir in ("Features", "DesignSystem", "Services", "InteractiveLabs", "LottieMotionKit", "AgentStudy/App"):
        if forbidden_dir in wid_blk:
            issues.append(f"AgentStudyWidgetExtension includes forbidden path {forbidden_dir}")
    for req_p in WIDGET_ALLOWLIST_PATHS:
        if f"path: {req_p}" not in wid_blk:
            issues.append(f"AgentStudyWidgetExtension missing allowlisted path {req_p}")
    for world_json in ("mcp.json", "skills.json", "a2a.json", "curriculum-manifest.json"):
        if world_json in wid_blk:
            issues.append(f"AgentStudyWidgetExtension must not bundle {world_json}")

    all_paths = tuple(re.findall(r"^\s*-?\s*path:\s*([^\s#]+)", non_comment_yml, re.M))
    for rel_p in all_paths:
        if not (collector.root / rel_p).exists():
            issues.append(f"project.yml references nonexistent path: {rel_p}")

    res = ProjectYmlAudit(len(issues) == 0, text, targets, all_paths, tuple(issues))
    collector.cache["_project_yml_audit"] = res
    return res


def audit_entitlements_and_plists(root: Path) -> list[str]:
    issues: list[str] = []
    ent_paths = (
        root / "AgentStudy" / "AgentStudy.entitlements",
        root / "AgentStudyWidget" / "AgentStudyWidget.entitlements",
    )
    for ep in ent_paths:
        if not ep.is_file():
            issues.append(f"Missing entitlement file: {ep.relative_to(root)}")
            continue
        try:
            data = plistlib.loads(ep.read_bytes())
        except Exception as exc:
            issues.append(f"Invalid plist XML in {ep.relative_to(root)}: {exc}")
            continue
        groups = data.get("com.apple.security.application-groups", [])
        if not isinstance(groups, list) or APP_GROUP_ID not in groups:
            issues.append(f"{ep.relative_to(root)} missing App Group {APP_GROUP_ID}")

    app_plist = root / "AgentStudy" / "Info.plist"
    if not app_plist.is_file():
        issues.append("Missing AgentStudy/Info.plist")
    else:
        try:
            pdata = plistlib.loads(app_plist.read_bytes())
            if not pdata.get("NSSupportsLiveActivities"):
                issues.append("AgentStudy/Info.plist missing NSSupportsLiveActivities=true")
        except Exception as exc:
            issues.append(f"Invalid AgentStudy/Info.plist: {exc}")

    wid_plist = root / "AgentStudyWidget" / "Info.plist"
    if not wid_plist.is_file():
        issues.append("Missing AgentStudyWidget/Info.plist")
    else:
        try:
            wdata = plistlib.loads(wid_plist.read_bytes())
            ext_id = (wdata.get("NSExtension") or {}).get("NSExtensionPointIdentifier")
            if ext_id != "com.apple.widgetkit-extension":
                issues.append(f"AgentStudyWidget/Info.plist unexpected NSExtensionPointIdentifier: {ext_id}")
        except Exception as exc:
            issues.append(f"Invalid AgentStudyWidget/Info.plist: {exc}")
    return issues


# ---------------------------------------------------------------------------
# 2. Cached check_swift_sizes.py Gate Runner
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class SwiftSizeGateResult:
    script_exists: bool
    strict_rc: int
    strict_out: str
    strict_500_rc: int
    strict_500_out: str
    diff_rc: int
    diff_out: str


def run_swift_size_gates(collector: SuiteCollector) -> SwiftSizeGateResult:
    cached = collector.cache.get("_swift_size_gates")
    if cached is not None:
        return cached
    script_path = (
        collector.root
        / ".agents"
        / "skills"
        / "swift-software-engineering"
        / "scripts"
        / "check_swift_sizes.py"
    )
    if not script_path.is_file():
        res = SwiftSizeGateResult(False, 1, "Missing check_swift_sizes.py", 1, "", 1, "")
        collector.cache["_swift_size_gates"] = res
        return res

    p_strict = invoke_check_swift_sizes(collector, script_path, collector.root, extra_args=("--strict-all",))
    p_500 = invoke_check_swift_sizes(
        collector,
        script_path,
        collector.root,
        extra_args=("--soft-limit", "500", "--hard-limit", "500", "--freeze-threshold", "650", "--strict-all"),
    )
    p_diff = invoke_check_swift_sizes(collector, script_path, collector.root, extra_args=("--diff", "--strict-all"))
    res = SwiftSizeGateResult(
        True,
        p_strict.returncode,
        (p_strict.stdout or "") + (p_strict.stderr or ""),
        p_500.returncode,
        (p_500.stdout or "") + (p_500.stderr or ""),
        p_diff.returncode,
        (p_diff.stdout or "") + (p_diff.stderr or ""),
    )
    collector.cache["_swift_size_gates"] = res
    return res
