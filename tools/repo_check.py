#!/usr/bin/env python3
"""Static architecture, DAG purity, UID hygiene, and doc-sync audit for ELEMENT WARS v5.

Designed as an ultra-fast (<0.1s) first gate for AI coding agents and CI.
Usage: python3 tools/repo_check.py [--json]
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT_DIR = ROOT / "godot"

# Strict Acyclic Core DAG: (filename, class_name, tier)
# Peer modules sharing the same tier (e.g., EWCampaign/EWTutorial at tier 11) must not cross-depend;
# tier 10 (EWScenarios) is strictly upstream of tier 11.
CORE_DAG: list[tuple[str, str, int]] = [
    ("ew_types.gd", "EWTypes", 0),
    ("ew_config.gd", "EWConfig", 1),
    ("ew_state.gd", "EWState", 2),
    ("ew_sim_ctx.gd", "EWSimCtx", 3),
    ("ew_queries.gd", "EWQueries", 4),
    ("ew_matter.gd", "EWMatter", 5),
    ("ew_kinetics.gd", "EWKinetics", 6),
    ("ew_turn.gd", "EWTurn", 7),
    ("ew_ai.gd", "EWAI", 8),
    ("ew_sim.gd", "EWSim", 9),
    ("ew_scenarios.gd", "EWScenarios", 10),
    ("ew_campaign.gd", "EWCampaign", 11),
    ("ew_tutorial.gd", "EWTutorial", 11),
    ("ew_serializer.gd", "EWSerializer", 12),
    ("ew_bot.gd", "EWBot", 13),
]

NON_CORE_CLASSES = [
    "MainController",
    "BoardView",
    "EWTheme",
    "EWSettings",
    "TutorialUI",
    "SandboxPanel",
    "EWAudio",
    "EWInspectorFormatter",
    "CampaignDraftUI",
    "EWAgentTools",
    "EWMCPTools",
]

STALE_TERMS = [
    "免費觸媒",
    "免費準備觸媒",
    "17-INVARIANT",
    "15 條不變量",
    "17 條不變量",
    "17 條可驗證不變量",
    "17 automated invariants",
    "17 invariants",
    "46 UI",
    "69 UI",
    "140,920",
    "(+1 HP)",
    "~23.8%",
]


def strip_gd_comments(text: str) -> str:
    out_lines: list[str] = []
    for line in text.splitlines():
        in_str = False
        esc = False
        cut = len(line)
        for idx, ch in enumerate(line):
            if esc:
                esc = False
                continue
            if ch == "\\" and in_str:
                esc = True
                continue
            if ch == '"':
                in_str = not in_str
            elif ch == "#" and not in_str:
                cut = idx
                break
        out_lines.append(line[:cut])
    return "\n".join(out_lines)


def check_core_dag() -> list[str]:
    errors: list[str] = []
    core_dir = GODOT_DIR / "scripts" / "core"
    known_files = {fname for fname, _, _ in CORE_DAG}
    actual_files = {p.name for p in core_dir.glob("*.gd")}
    for extra in sorted(actual_files - known_files):
        errors.append(f"DAG: Unregistered core module {extra}; add to CORE_DAG in tools/repo_check.py")
    for missing in sorted(known_files - actual_files):
        errors.append(f"DAG: Missing registered core module godot/scripts/core/{missing}")

    for fname, cls, tier in CORE_DAG:
        path = core_dir / fname
        if not path.exists():
            continue
        code = strip_gd_comments(path.read_text(encoding="utf-8"))
        for bad_ui in NON_CORE_CLASSES:
            if re.search(rf"\b{re.escape(bad_ui)}\b", code):
                errors.append(f"DAG: Core module {fname} must not reference non-core {bad_ui}")
        for other_file, other_cls, other_tier in CORE_DAG:
            if other_file == fname:
                continue
            if other_tier >= tier and re.search(rf"\b{re.escape(other_cls)}\b", code):
                errors.append(
                    f"DAG: {fname} (tier {tier}) illegally references {other_cls} (tier {other_tier})"
                )
    return errors


def check_uid_hygiene() -> list[str]:
    errors: list[str] = []
    for sub in ("scripts", "tests", "scenes"):
        base = GODOT_DIR / sub
        if not base.exists():
            continue
        for uid_path in sorted(base.rglob("*.uid")):
            target = uid_path.with_suffix("")
            if not target.exists():
                errors.append(f"UID: Orphan .uid file without target: {uid_path.relative_to(ROOT)}")
    return errors


def check_mcp_facade() -> list[str]:
    errors: list[str] = []
    mcp_path = GODOT_DIR / "scripts" / "tools" / "ew_mcp_tools.gd"
    if not mcp_path.exists():
        return [f"MCP: Missing {mcp_path.relative_to(ROOT)}"]
    code = strip_gd_comments(mcp_path.read_text(encoding="utf-8"))
    for forbidden in ("EWScenarios", "EWSerializer", "EWSim", "EWBot", "EWConfig"):
        if re.search(rf"\b{forbidden}\b", code):
            errors.append(f"MCP: ew_mcp_tools.gd should delegate through EWAgentTools, not call {forbidden}")
    return errors


def check_stale_terms() -> list[str]:
    errors: list[str] = []
    targets: list[Path] = [
        ROOT / "AGENTS.md",
        ROOT / "README.md",
        ROOT / "manual.md",
        ROOT / "tech_spec.md",
        ROOT / ".agents" / "plugins" / "godot-editor-mcp" / "rules" / "AGENTS.md",
        ROOT / ".agents" / "plugins" / "godot-editor-mcp" / "skills" / "elementwars-toolchain" / "SKILL.md",
    ]
    for folder in (GODOT_DIR / "scripts", GODOT_DIR / "tests"):
        targets.extend(sorted(folder.rglob("*.gd")))

    for path in targets:
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8")
        for lineno, line in enumerate(text.splitlines(), 1):
            for term in STALE_TERMS:
                if term in line:
                    errors.append(f"StaleTerm: '{term}' found in {path.relative_to(ROOT)}:{lineno}")
    return errors


def check_custom_levels() -> list[str]:
    errors: list[str] = []
    levels_dir = GODOT_DIR / "levels"
    if not levels_dir.exists():
        return errors
    for jp in sorted(levels_dir.glob("*.json")):
        try:
            data = json.loads(jp.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"LevelJSON: {jp.relative_to(ROOT)} parse error: {exc}")
            continue
        if not isinstance(data, dict):
            errors.append(f"LevelJSON: {jp.relative_to(ROOT)} top-level must be object")
            continue
        sv = int(data.get("schema_version", data.get("version", 0)))
        if sv < 3 or sv > 5 or "meta" not in data or "board" not in data:
            errors.append(f"LevelJSON: {jp.relative_to(ROOT)} missing schema keys (schema_version 3..5/meta/board)")
    return errors


def main() -> int:
    as_json = "--json" in sys.argv[1:]
    checks = {
        "core_dag": check_core_dag(),
        "uid_hygiene": check_uid_hygiene(),
        "mcp_facade": check_mcp_facade(),
        "stale_terms": check_stale_terms(),
        "custom_levels": check_custom_levels(),
    }
    all_errors = [e for errs in checks.values() for e in errs]
    ok = len(all_errors) == 0

    if as_json:
        print(json.dumps({"ok": ok, "error_count": len(all_errors), "checks": checks}, ensure_ascii=False, indent=2))
    else:
        for name, errs in checks.items():
            status = "PASS" if not errs else f"FAIL ({len(errs)})"
            print(f"  [repo_check] {name:<14} {status}")
            for err in errs:
                print(f"    - {err}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
