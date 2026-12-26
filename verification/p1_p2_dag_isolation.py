from __future__ import annotations

import re

from p1_p2_models import WIDGET_ALLOWED_MODEL_SYMBOLS
from p1_p2_project_yml import (
    ProjectYmlAudit,
    SwiftSizeGateResult,
    audit_entitlements_and_plists,
    audit_project_yml,
    parse_project_yml_targets,
    run_swift_size_gates,
)
from p1_p2_swift_lexer import SwiftFileEntry, SwiftLexResult

# ---------------------------------------------------------------------------
# 1. One-Way Module DAG & Dual-Track Isolation (3-Pass Static Analyzer)
# ---------------------------------------------------------------------------

_TOP_TYPE_RE = re.compile(
    r"(?:(?P<vis>\b(?:public|internal|private|fileprivate|package)\b)\s+)?"
    r"(?:final\s+)?(?P<kind>\b(?:struct|class|enum|actor|protocol|typealias)\b)\s+"
    r"(?P<name>[A-Z][A-Za-z0-9_]*)\b"
)
_IMPORT_RE = re.compile(
    r"^\s*(?:@\w+\s+)*import\s+(?:(?:struct|class|enum|func|var|let|typealias)\s+)?([A-Za-z_]\w*)",
    re.M,
)
_IDENT_RE = re.compile(r"(?<!\.)\b([A-Z][A-Za-z0-9_]*)\b")

_FRAMEWORK_ALLOWLIST: dict[str, frozenset[str]] = {
    "SharedDesignTokens": frozenset({"SwiftUI", "Foundation"}),
    "Models": frozenset({"Foundation", "Observation", "ActivityKit", "WidgetKit", "AppIntents", "OSLog", "SwiftData"}),
    "Services": frozenset({"Foundation", "WidgetKit", "ActivityKit", "OSLog", "SwiftData", "Observation"}),
    "LottieMotionKit": frozenset({"SwiftUI", "Foundation", "Lottie"}),
    "Widget": frozenset({"SwiftUI", "WidgetKit", "ActivityKit", "AppIntents", "Foundation", "OSLog"}),
}

_FORBIDDEN_FRAMEWORKS_UI = frozenset({"UIKit", "Lottie"})

# One-way documented public cross-feature sheet allowed from Features:MicroLesson -> Features:PracticeLab
_ALLOWED_CROSS_FEATURE_PUBLIC: dict[tuple[str, str], frozenset[str]] = {
    ("Features:MicroLesson", "Features:PracticeLab"): frozenset({"CoachingFeedbackSheetView"}),
}


def classify_swift_layer(rel_path: str) -> str:
    if rel_path.startswith("AgentStudy/SharedDesignTokens/"):
        return "SharedDesignTokens"
    if rel_path.startswith("AgentStudy/Models/"):
        return "Models"
    if rel_path.startswith("AgentStudy/Services/"):
        return "Services"
    if rel_path.startswith("AgentStudy/DesignSystem/"):
        return "DesignSystem"
    if rel_path.startswith("AgentStudy/LottieMotionKit/"):
        return "LottieMotionKit"
    if rel_path.startswith("AgentStudy/InteractiveLabs/"):
        return "InteractiveLabs"
    if rel_path.startswith("AgentStudy/Features/"):
        parts = rel_path.split("/")
        if len(parts) >= 4:
            return f"Features:{parts[2]}"
        return "Features:Other"
    if rel_path.startswith("AgentStudy/App/"):
        return "App"
    if rel_path.startswith("AgentStudyWidget/"):
        return "Widget"
    if rel_path.startswith("Tests/"):
        return "Tests"
    return "Other"


def _top_level_code_only(code: str) -> str:
    """Keep only brace-depth-0 text so nested types/enums don't pollute symbol ownership."""
    out: list[str] = []
    depth = 0
    for ch in code:
        if ch == "{":
            depth += 1
            out.append(" ")
        elif ch == "}":
            depth = max(0, depth - 1)
            out.append(" ")
        elif depth == 0:
            out.append(ch)
        else:
            out.append("\n" if ch == "\n" else " ")
    return "".join(out)


def extract_top_level_symbols(lex: SwiftLexResult) -> list[tuple[str, str, str]]:
    """Return list of (name, visibility, kind) declared at brace depth 0."""
    top = _top_level_code_only(lex.code)
    found: list[tuple[str, str, str]] = []
    for m in _TOP_TYPE_RE.finditer(top):
        vis = m.group("vis") or "internal"
        found.append((m.group("name"), vis, m.group("kind")))
    return found


def _allowed_target_layers(src_layer: str) -> set[str]:
    if src_layer == "SharedDesignTokens":
        return {"SharedDesignTokens"}
    if src_layer == "Models":
        return {"Models"}
    if src_layer == "Services":
        return {"Services", "Models"}
    if src_layer == "DesignSystem":
        return {"DesignSystem", "SharedDesignTokens", "Models"}
    if src_layer == "LottieMotionKit":
        return {"LottieMotionKit", "SharedDesignTokens"}
    if src_layer == "InteractiveLabs":
        return {"InteractiveLabs", "DesignSystem", "SharedDesignTokens", "Models", "LottieMotionKit"}
    if src_layer.startswith("Features:"):
        return {src_layer, "InteractiveLabs", "DesignSystem", "SharedDesignTokens", "Services", "Models", "LottieMotionKit"}
    if src_layer == "App":
        return {"App", "InteractiveLabs", "DesignSystem", "SharedDesignTokens", "Services", "Models", "LottieMotionKit"}
    if src_layer == "Widget":
        return {"Widget", "SharedDesignTokens", "Models"}
    return set()


def _detect_feature_cycles(edges: dict[str, set[str]]) -> list[str]:
    cycles: list[str] = []
    visiting: set[str] = set()
    visited: set[str] = set()

    def dfs(node: str, trail: list[str]) -> None:
        visiting.add(node)
        for nxt in sorted(edges.get(node, ())):
            if nxt in visiting:
                idx = trail.index(nxt)
                cycles.append(" -> ".join(trail[idx:] + [nxt]))
            elif nxt not in visited:
                dfs(nxt, trail + [nxt])
        visiting.remove(node)
        visited.add(node)

    for n in sorted(edges):
        if n not in visited:
            dfs(n, [n])
    return cycles


def audit_module_dag_and_isolation(
    entries: dict[str, SwiftFileEntry],
) -> tuple[list[str], list[str], list[str]]:
    """Return (dag_violations, widget_violations, framework_violations)."""
    # Pass 1: collect non-private top-level symbols by layer
    symbol_owners: dict[str, list[tuple[str, str, str]]] = {}
    file_own_symbols: dict[str, set[str]] = {}
    for rel, entry in sorted(entries.items()):
        if entry.lex is None or rel.startswith("Tests/"):
            continue
        layer = classify_swift_layer(rel)
        own: set[str] = set()
        for name, vis, _ in extract_top_level_symbols(entry.lex):
            own.add(name)
            if vis not in ("private", "fileprivate"):
                symbol_owners.setdefault(name, []).append((layer, vis, rel))
        file_own_symbols[rel] = own

    # Keep only uniquely-layered symbols to avoid false positives on generic/stdlib names
    unique_owner: dict[str, tuple[str, str, str]] = {}
    for sym, owners in symbol_owners.items():
        layers = {o[0] for o in owners}
        if len(layers) == 1:
            unique_owner[sym] = owners[0]

    dag_violations: list[str] = []
    widget_violations: list[str] = []
    fw_violations: list[str] = []
    feature_edges: dict[str, set[str]] = {}

    # Pass 2: verify framework imports & symbol references
    for rel, entry in sorted(entries.items()):
        if entry.lex is None or rel.startswith("Tests/"):
            continue
        layer = classify_swift_layer(rel)
        code = entry.lex.code

        for im in _IMPORT_RE.finditer(code):
            fw = im.group(1)
            if layer in _FRAMEWORK_ALLOWLIST:
                if fw not in _FRAMEWORK_ALLOWLIST[layer]:
                    msg = f"{rel} ({layer}) forbids import {fw}"
                    if layer == "Widget":
                        widget_violations.append(msg)
                    fw_violations.append(msg)
            elif fw in _FORBIDDEN_FRAMEWORKS_UI:
                fw_violations.append(f"{rel} ({layer}) forbids import {fw}")

        allowed = _allowed_target_layers(layer)
        own_syms = file_own_symbols.get(rel, set())
        seen_pairs: set[tuple[str, str]] = set()
        for m in _IDENT_RE.finditer(code):
            sym = m.group(1)
            if sym in own_syms or sym not in unique_owner:
                continue
            target_layer, target_vis, target_rel = unique_owner[sym]
            if (rel, sym) in seen_pairs:
                continue
            seen_pairs.add((rel, sym))

            if layer == "App":
                if target_layer == "Widget":
                    dag_violations.append(f"{rel} (App) must not reference Widget symbol {sym}")
                continue

            if layer == "Widget":
                if target_layer == "Models" and sym not in WIDGET_ALLOWED_MODEL_SYMBOLS:
                    widget_violations.append(f"{rel} (Widget) references non-allowlisted Model {sym} ({target_rel})")
                elif target_layer not in allowed:
                    widget_violations.append(f"{rel} (Widget) references forbidden {target_layer}.{sym}")
                continue

            if layer.startswith("Features:") and target_layer.startswith("Features:") and target_layer != layer:
                feature_edges.setdefault(layer, set()).add(target_layer)
                allowed_pub = _ALLOWED_CROSS_FEATURE_PUBLIC.get((layer, target_layer), frozenset())
                if sym in allowed_pub:
                    continue
                dag_violations.append(
                    f"{rel} ({layer}) forbidden cross-feature reference to {target_layer}.{sym} (vis={target_vis})"
                )
                continue

            if target_layer not in allowed:
                dag_violations.append(f"{rel} ({layer}) -> forbidden layer {target_layer}.{sym}")

    for cyc in _detect_feature_cycles(feature_edges):
        dag_violations.append(f"Cross-feature cycle detected: {cyc}")

    return dag_violations, widget_violations, fw_violations


__all__ = [
    "classify_swift_layer",
    "extract_top_level_symbols",
    "audit_module_dag_and_isolation",
    "ProjectYmlAudit",
    "parse_project_yml_targets",
    "audit_project_yml",
    "audit_entitlements_and_plists",
    "SwiftSizeGateResult",
    "run_swift_size_gates",
]
