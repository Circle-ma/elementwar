#!/usr/bin/env python3
"""Static architecture, DAG purity, UID hygiene, MCP parity, portability, file-budget & level audit for ELEMENT WARS v5.

Designed as an ultra-fast (<0.1s) first gate for AI coding agents, hooks, and CI.
Usage: python3 tools/repo_check.py [--json]
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT_DIR = ROOT / "godot"
SOFT_MAX_FILE_LINES = 1350
MIN_EXPECTED_MCP_TOOLS = 20

# Strict Acyclic Core DAG: (filename, class_name, tier)
# Peer modules sharing the same tier must not cross-depend.
CORE_DAG: list[tuple[str, str, int]] = [
    ("ew_types.gd", "EWTypes", 0),
    ("ew_config.gd", "EWConfig", 1),
    ("ew_events.gd", "EWEvents", 1),
    ("ew_state.gd", "EWState", 2),
    ("ew_sim_ctx.gd", "EWSimCtx", 3),
    ("ew_queries.gd", "EWQueries", 4),
    ("ew_relics.gd", "EWRelics", 4),
    ("ew_matter.gd", "EWMatter", 5),
    ("ew_kinetics.gd", "EWKinetics", 6),
    ("ew_turn.gd", "EWTurn", 7),
    ("ew_ai.gd", "EWAI", 8),
    ("ew_sim.gd", "EWSim", 9),
    ("ew_serializer.gd", "EWSerializer", 10),
    ("ew_scenarios.gd", "EWScenarios", 11),
    ("ew_campaign.gd", "EWCampaign", 12),
    ("ew_tutorial.gd", "EWTutorial", 12),
    ("ew_bot.gd", "EWBot", 13),
]

CLASS_NAME_RE = re.compile(r"^class_name\s+([A-Za-z_][A-Za-z0-9_]*)\b", re.MULTILINE)
PRESENTATION_ALLOWED_CORE = {"EWTypes", "EWConfig", "EWEvents", "EWState"}
TOTAL_STATIC_CHECKS = 25


def discover_mcp_tool_names() -> list[str]:
    """Parse all @mcp_tool function names from godot/scripts/tools/ew_mcp_tools.gd (single source for probe & parity)."""
    mcp_path = GODOT_DIR / "scripts" / "tools" / "ew_mcp_tools.gd"
    if not mcp_path.exists():
        return []
    lines = mcp_path.read_text(encoding="utf-8").splitlines()
    names: list[str] = []
    for idx, line in enumerate(lines):
        if line.strip().startswith("## @mcp_tool"):
            ni = idx + 1
            while ni < len(lines) and lines[ni].strip().startswith("@"):
                ni += 1
            if ni < len(lines):
                m = re.match(r"func\s+([a-zA-Z0-9_]+)\s*\(", lines[ni].strip())
                if m:
                    names.append(m.group(1))
    return names


def discover_layer_classes(layer: str) -> list[str]:
    """Auto-discover every GDScript class_name under godot/scripts/<layer>/ so boundary lists never drift."""
    layer_dir = GODOT_DIR / "scripts" / layer
    if not layer_dir.exists():
        return []
    found: list[str] = []
    for gd in sorted(layer_dir.glob("*.gd")):
        m = CLASS_NAME_RE.search(gd.read_text(encoding="utf-8"))
        if m:
            found.append(m.group(1))
    return found


def get_non_core_classes() -> list[str]:
    out: set[str] = set()
    for layer in ("services", "presentation", "ui", "tools"):
        out.update(discover_layer_classes(layer))
    return sorted(out)


def get_services_forbidden_classes() -> list[str]:
    out: set[str] = set()
    for layer in ("presentation", "ui", "tools"):
        out.update(discover_layer_classes(layer))
    return sorted(out)


def get_presentation_forbidden_classes() -> list[str]:
    out: set[str] = {cls for _fn, cls, _tier in CORE_DAG if cls not in PRESENTATION_ALLOWED_CORE}
    for layer in ("services", "ui", "tools"):
        out.update(discover_layer_classes(layer))
    return sorted(out)


def collect_live_metrics() -> dict[str, int]:
    """Compute exact live repository counts from source files (single source of truth for doc_sync & JSON)."""
    n_mcp = len(discover_mcp_tool_names())
    suites_dir = GODOT_DIR / "tests" / "suites"
    suite_files = sorted(suites_dir.glob("suite_*.gd")) if suites_dir.exists() else []
    n_tests = 0
    for sf in suite_files:
        n_tests += len(re.findall(r"^static func test_[A-Za-z0-9_]+\s*\(", sf.read_text(encoding="utf-8"), re.MULTILINE))
    builtin_dir = GODOT_DIR / "levels" / "builtin"
    n_builtin = len(list(builtin_dir.glob("*.json"))) if builtin_dir.exists() else 0
    return {
        "static_checks": TOTAL_STATIC_CHECKS,
        "mcp_tools": n_mcp,
        "test_suites": len(suite_files),
        "test_cases": n_tests,
        "builtin_levels": n_builtin,
    }

CORE_FORBIDDEN_PRESENTATION_RE = re.compile(
    r"\b(?:"
    r"Color\s*\(|"
    r"Texture|Texture2D|ImageTexture|Sprite2D|Sprite3D|Shader|ShaderMaterial|"
    r"CanvasItem|Control|Node2D|Node3D|"
    r"AudioServer|AudioStream|AudioStreamPlayer|RenderingServer|"
    r"StyleBox|StyleBoxFlat|Theme|ThemeDB|Font|SystemFont|VERB_ICONS|"
    r"draw_(?:rect|circle|line|string|arc|polyline|colored_polygon|texture|texture_rect)\s*\("
    r")\b"
)

CORE_FORBIDDEN_IO_RE = re.compile(
    r"\b(?:"
    r"FileAccess|DirAccess|DisplayServer|ProjectSettings|ConfigFile|"
    r"OS|ResourceLoader|HTTPRequest|SceneTree|RandomNumberGenerator|Time|Engine"
    r")\b|(?<!\.)\b(?:load|preload|randf|randi|randomize)\s*\("
)

STALE_TERMS = [
    "免費觸媒",
    "免費準備觸媒",
    "17-INVARIANT",
    "17-invariant",
    "17 Property-Based Invariants",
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
    "~25.8%",
    "零外部音檔",
    "17-tool",
    "17 tools",
]

HARDCODED_HOME_RE = re.compile(r"/(?:Users|home)/[A-Za-z0-9._-]+/")
STORAGE_BOUNDARY_IO_RE = re.compile(r"\b(?:FileAccess|DirAccess|ConfigFile)\b")
UI_FORBIDDEN_SIM_RE = re.compile(r"\b(?:EWAI|EWTurn|EWMatter|EWKinetics|EWSimCtx)\b")
UI_ROUND_MUTATE_RE = re.compile(r"\bstate\.round\s*(?:=(?!=)|\+=|-=)")
CROSS_PRIVATE_RE = re.compile(r"(?:(\b[a-zA-Z_][a-zA-Z0-9_]*)|[\)\]])\.\s*(_[a-zA-Z0-9_]+)\s*\(")
STR_PRIVATE_CALL_RE = re.compile(r"\.call(?:_deferred|v)?\(\s*[\"'](_[a-zA-Z0-9_]+)[\"']")
DEBUG_PRINT_RE = re.compile(r"(?<!\.)\b(?:print|prints|printt|printraw|print_debug|print_rich|print_verbose)\s*\(")
GODOT_VIRTUALS = {
    "_init", "_ready", "_process", "_physics_process", "_input",
    "_unhandled_input", "_gui_input", "_draw", "_enter_tree", "_exit_tree", "_notification",
}


def strip_gd_comments(text: str, mask_strings: bool = False) -> str:
    out_lines: list[str] = []
    for line in text.splitlines():
        quote_ch: str | None = None
        esc = False
        buf: list[str] = []
        for ch in line:
            if esc:
                esc = False
                if not mask_strings:
                    buf.append(ch)
                continue
            if ch == "\\" and quote_ch is not None:
                esc = True
                if not mask_strings:
                    buf.append(ch)
                continue
            if quote_ch is None:
                if ch in ('"', "'"):
                    quote_ch = ch
                    buf.append(ch)
                elif ch == "#":
                    break
                else:
                    buf.append(ch)
            else:
                if ch == quote_ch:
                    quote_ch = None
                    buf.append(ch)
                elif not mask_strings:
                    buf.append(ch)
        out_lines.append("".join(buf))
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

    non_core_classes = get_non_core_classes()
    for fname, _cls, tier in CORE_DAG:
        path = core_dir / fname
        if not path.exists():
            continue
        code = strip_gd_comments(path.read_text(encoding="utf-8"))
        for bad_ui in non_core_classes:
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


def check_core_headless_purity() -> list[str]:
    """Ensure scripts/core/ stays 100% pure headless logic with zero art/UI/audio/Color dependencies."""
    errors: list[str] = []
    core_dir = GODOT_DIR / "scripts" / "core"
    for gd in sorted(core_dir.glob("*.gd")):
        code = strip_gd_comments(gd.read_text(encoding="utf-8"))
        for lineno, line in enumerate(code.splitlines(), 1):
            m = CORE_FORBIDDEN_PRESENTATION_RE.search(line)
            if m:
                errors.append(
                    f"HeadlessCore: {gd.relative_to(ROOT)}:{lineno} must not use presentation token '{m.group(0).strip()}'"
                )
    return errors


def check_core_no_io() -> list[str]:
    """Ensure scripts/core/ performs zero filesystem, DisplayServer, ProjectSettings, or OS I/O."""
    errors: list[str] = []
    core_dir = GODOT_DIR / "scripts" / "core"
    for gd in sorted(core_dir.glob("*.gd")):
        code = strip_gd_comments(gd.read_text(encoding="utf-8"))
        for lineno, line in enumerate(code.splitlines(), 1):
            m = CORE_FORBIDDEN_IO_RE.search(line)
            if m:
                errors.append(
                    f"CoreNoIO: {gd.relative_to(ROOT)}:{lineno} must not reference engine/IO token '{m.group(0)}' (move to EWStorage)"
                )
    return errors


def check_core_no_sfx_leak() -> list[str]:
    """Ensure scripts/core/ emits pure domain semantics (element/substance), never audio sfx_key."""
    errors: list[str] = []
    core_dir = GODOT_DIR / "scripts" / "core"
    for gd in sorted(core_dir.glob("*.gd")):
        if gd.name == "ew_events.gd":
            continue
        code = strip_gd_comments(gd.read_text(encoding="utf-8"))
        for lineno, line in enumerate(code.splitlines(), 1):
            if '"sfx_key"' in line:
                errors.append(
                    f"CoreNoSfx: {gd.relative_to(ROOT)}:{lineno} must emit domain 'element', not presentation 'sfx_key'"
                )
    return errors


def check_relic_hook_hygiene() -> list[str]:
    """Ensure has_relic_hook() is centralized inside EWState / EWRelics, never scattered across gameplay/UI."""
    errors: list[str] = []
    allowed = {"ew_state.gd", "ew_relics.gd"}
    for gd in sorted((GODOT_DIR / "scripts").rglob("*.gd")):
        if gd.name in allowed:
            continue
        code = strip_gd_comments(gd.read_text(encoding="utf-8"))
        for lineno, line in enumerate(code.splitlines(), 1):
            if "has_relic_hook(" in line:
                errors.append(
                    f"RelicHook: {gd.relative_to(ROOT)}:{lineno} must call EWRelics pipeline instead of raw has_relic_hook()"
                )
    return errors


def check_services_boundary() -> list[str]:
    """Ensure scripts/services/ never imports UI, tools, or presentation renderers (auto-discovered)."""
    errors: list[str] = []
    svc_dir = GODOT_DIR / "scripts" / "services"
    if not svc_dir.exists():
        return ["Services: missing godot/scripts/services/ directory"]
    forbidden = get_services_forbidden_classes()
    for gd in sorted(svc_dir.glob("*.gd")):
        code = strip_gd_comments(gd.read_text(encoding="utf-8"))
        for bad in forbidden:
            if re.search(rf"\b{re.escape(bad)}\b", code):
                errors.append(
                    f"Services: {gd.relative_to(ROOT)} must not reference UI/presentation/tools class {bad}"
                )
    return errors


def check_presentation_isolation() -> list[str]:
    """Ensure scripts/presentation/ is strictly read-only (auto-discovered forbidden classes)."""
    errors: list[str] = []
    pres_dir = GODOT_DIR / "scripts" / "presentation"
    if not pres_dir.exists():
        return ["Presentation: missing godot/scripts/presentation/ directory"]
    forbidden = get_presentation_forbidden_classes()
    for gd in sorted(pres_dir.glob("*.gd")):
        code = strip_gd_comments(gd.read_text(encoding="utf-8"))
        for bad in forbidden:
            if re.search(rf"\b{re.escape(bad)}\b", code):
                errors.append(
                    f"Presentation: {gd.relative_to(ROOT)} must stay read-only and not reference {bad}"
                )
    return errors


def check_uid_hygiene() -> list[str]:
    errors: list[str] = []
    for sub in ("scripts", "tests", "scenes", "shaders"):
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
    raw = mcp_path.read_text(encoding="utf-8")
    code = strip_gd_comments(raw)
    for forbidden in ("EWScenarios", "EWSerializer", "EWSim", "EWBot", "EWConfig"):
        if re.search(rf"\b{forbidden}\b", code):
            errors.append(f"MCP: ew_mcp_tools.gd should delegate through EWAgentTools, not call {forbidden}")

    # Verify @mcp_tool annotations have valid safety classes and single-line func signatures
    # (project_tools.gd parses each annotated func on a single line).
    lines = raw.splitlines()
    found_tools: list[str] = []
    valid_safety = {"read_only", "mutating", "destructive"}
    for idx, line in enumerate(lines):
        stripped = line.strip()
        if stripped.startswith("## @mcp_tool"):
            m_safe = re.search(r"safety=([a-z_]+)", stripped)
            if not m_safe or m_safe.group(1) not in valid_safety:
                errors.append(f"MCP: Invalid/missing safety class at ew_mcp_tools.gd:{idx + 1}")
            next_idx = idx + 1
            while next_idx < len(lines) and lines[next_idx].strip().startswith("@"):
                next_idx += 1
            if next_idx >= len(lines) or not lines[next_idx].strip().startswith("func "):
                errors.append(f"MCP: @mcp_tool at line {idx + 1} is not immediately followed by func")
                continue
            sig_line = lines[next_idx].strip()
            if "(" not in sig_line or ")" not in sig_line:
                errors.append(
                    f"MCP: Multi-line @mcp_tool signature at ew_mcp_tools.gd:{next_idx + 1} "
                    "(godot_mcp project_tools.gd requires single-line func declarations)"
                )
            m_name = re.match(r"func\s+([a-zA-Z0-9_]+)\s*\(", sig_line)
            if m_name:
                found_tools.append(m_name.group(1))
    if len(found_tools) < MIN_EXPECTED_MCP_TOOLS:
        errors.append(
            f"MCP: Expected at least {MIN_EXPECTED_MCP_TOOLS} @mcp_tool definitions, found {len(found_tools)}: {found_tools}"
        )
    return errors


def check_file_budgets() -> list[str]:
    errors: list[str] = []
    for folder in (GODOT_DIR / "scripts", GODOT_DIR / "tests"):
        for gd in sorted(folder.rglob("*.gd")):
            n_lines = len(gd.read_text(encoding="utf-8").splitlines())
            if n_lines > SOFT_MAX_FILE_LINES:
                errors.append(
                    f"Budget: {gd.relative_to(ROOT)} has {n_lines} lines (agent headroom ceiling {SOFT_MAX_FILE_LINES}, gdlint hard limit 1400)"
                )
    return errors


def check_portability() -> list[str]:
    errors: list[str] = []
    scan_paths: list[Path] = [
        ROOT / "AGENTS.md",
        ROOT / "README.md",
        ROOT / "manual.md",
        ROOT / "tech_spec.md",
        ROOT / "play_mac.command",
        ROOT / "play_win.bat",
        GODOT_DIR / "project.godot",
    ]
    for folder in (ROOT / ".agents", ROOT / "tools", ROOT / "art", ROOT / "docs", GODOT_DIR / "scripts", GODOT_DIR / "tests"):
        if not folder.exists():
            continue
        for p in sorted(folder.rglob("*")):
            rel_parts = p.relative_to(ROOT).parts
            if len(rel_parts) >= 2 and rel_parts[0] == "art" and rel_parts[1] in {"raw", "qa"}:
                continue
            if p.is_file() and p.suffix in {".md", ".json", ".py", ".sh", ".gd", ".yml", ".yaml"}:
                scan_paths.append(p)
    for path in scan_paths:
        if not path.exists() or path.resolve() == Path(__file__).resolve():
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        for lineno, line in enumerate(text.splitlines(), 1):
            m = HARDCODED_HOME_RE.search(line)
            if m:
                errors.append(
                    f"Portability: Hardcoded home path '{m.group(0)}' in {path.relative_to(ROOT)}:{lineno}"
                )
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


def _validate_level_json_file(jp: Path, label: str) -> list[str]:
    errors: list[str] = []
    try:
        data = json.loads(jp.read_text(encoding="utf-8"))
    except Exception as exc:
        return [f"{label}: {jp.relative_to(ROOT)} parse error: {exc}"]
    if not isinstance(data, dict):
        return [f"{label}: {jp.relative_to(ROOT)} top-level must be object"]
    sv = int(data.get("schema_version", data.get("version", 0)))
    if sv < 3 or sv > 5 or "meta" not in data or "board" not in data:
        errors.append(f"{label}: {jp.relative_to(ROOT)} missing schema keys (schema_version 3..5/meta/board)")
    return errors


def check_builtin_levels() -> list[str]:
    errors: list[str] = []
    sc_path = GODOT_DIR / "scripts" / "core" / "ew_scenarios.gd"
    builtin_dir = GODOT_DIR / "levels" / "builtin"
    if not sc_path.exists():
        return ["BuiltinLevels: missing godot/scripts/core/ew_scenarios.gd"]
    if not builtin_dir.exists():
        return ["BuiltinLevels: missing godot/levels/builtin/ directory"]
    sc_text = sc_path.read_text(encoding="utf-8")
    ids = re.findall(r'\{"id":\s*"([a-zA-Z0-9_]+)"', sc_text)
    if len(ids) < 10:
        errors.append(f"BuiltinLevels: expected >=10 scenarios in SCENARIO_LIST, found {len(ids)}")
    for sid in ids:
        jp = builtin_dir / f"{sid}.json"
        if not jp.exists():
            errors.append(f"BuiltinLevels: missing canonical JSON {jp.relative_to(ROOT)}")
        else:
            errors.extend(_validate_level_json_file(jp, "BuiltinLevels"))
    reg_set = set(ids)
    for jp in sorted(builtin_dir.glob("*.json")):
        if jp.stem not in reg_set:
            errors.append(f"BuiltinLevels: orphan unregistered JSON {jp.relative_to(ROOT)}")
    return errors


def check_custom_levels() -> list[str]:
    errors: list[str] = []
    levels_dir = GODOT_DIR / "levels"
    if not levels_dir.exists():
        return errors
    for jp in sorted(levels_dir.glob("*.json")):
        errors.extend(_validate_level_json_file(jp, "LevelJSON"))
    return errors


def check_art_integrity() -> list[str]:
    errors: list[str] = []
    manifest_p = ROOT / "art" / "manifest.json"
    if manifest_p.exists():
        try:
            mdoc = json.loads(manifest_p.read_text(encoding="utf-8"))
            if not isinstance(mdoc, dict) or not isinstance(mdoc.get("assets"), list):
                errors.append("Art: art/manifest.json must contain top-level 'assets' array")
            else:
                seen_ids: set[str] = set()
                for item in mdoc["assets"]:
                    aid = str(item.get("id", ""))
                    if not aid:
                        errors.append("Art: manifest entry missing 'id'")
                    elif aid in seen_ids:
                        errors.append(f"Art: duplicate asset id '{aid}' in art/manifest.json")
                    seen_ids.add(aid)
        except Exception as exc:
            errors.append(f"Art: art/manifest.json parse error: {exc}")

    pack_p = GODOT_DIR / "assets" / "papercraft" / "pack_manifest.json"
    if pack_p.exists():
        try:
            pdoc = json.loads(pack_p.read_text(encoding="utf-8"))
            entries = pdoc.get("entries", {})
            if not isinstance(entries, dict):
                errors.append("Art: pack_manifest.json 'entries' must be an object")
            else:
                for vk, ent in entries.items():
                    if not isinstance(ent, dict):
                        continue
                    for fk, raw_val in ent.items():
                        if not isinstance(raw_val, str):
                            continue
                        is_known_slot = fk in {
                            "texture", "normal", "emission", "depth", "roughness",
                            "cast_texture", "back_texture", "back_normal", "back_emission", "back_depth",
                        }
                        if not (is_known_slot or raw_val.startswith("res://")):
                            continue
                        if not raw_val:
                            continue
                        if not raw_val.startswith("res://"):
                            errors.append(f"Art: {vk}.{fk} must start with res:// ({raw_val})")
                            continue
                        fs_p = GODOT_DIR / raw_val[6:]
                        if not fs_p.exists():
                            errors.append(f"Art: Missing asset referenced by pack_manifest {vk}.{fk}: {raw_val}")
                        elif fs_p.stat().st_size > 2_000_000:
                            errors.append(
                                f"Art: Oversized runtime texture ({fs_p.stat().st_size} bytes > 2MB): {fs_p.relative_to(ROOT)}"
                            )
        except Exception as exc:
            errors.append(f"Art: pack_manifest.json parse error: {exc}")

    # Verify every res://assets/ literal referenced in GDScript resolves to a real file.
    asset_ref_re = re.compile(r'"(res://assets/[^"%*<>]+\.(?:ogg|glb|ttf|png|jpg|json))"')
    for gd in sorted((GODOT_DIR / "scripts").rglob("*.gd")):
        code = strip_gd_comments(gd.read_text(encoding="utf-8"))
        for lineno, line in enumerate(code.splitlines(), 1):
            for m in asset_ref_re.finditer(line):
                rp = m.group(1)
                if not (GODOT_DIR / rp[6:]).exists():
                    errors.append(f"Art: Missing runtime asset {rp} referenced at {gd.relative_to(ROOT)}:{lineno}")
    return errors


def check_shader_hygiene() -> list[str]:
    errors: list[str] = []
    sh_dir = GODOT_DIR / "shaders"
    if not sh_dir.exists():
        return errors
    valid_types = {"spatial", "canvas_item", "particles", "sky", "fog"}
    for sp in sorted(sh_dir.glob("*.gdshader")):
        text = sp.read_text(encoding="utf-8", errors="replace")
        if not text.strip():
            errors.append(f"Shader: Empty shader file {sp.relative_to(ROOT)}")
            continue
        m = re.search(r"^\s*shader_type\s+([a-z_]+)\s*;", text, re.MULTILINE)
        if not m or m.group(1) not in valid_types:
            errors.append(f"Shader: Missing or invalid shader_type in {sp.relative_to(ROOT)}")
        if HARDCODED_HOME_RE.search(text):
            errors.append(f"Shader: Hardcoded home path in {sp.relative_to(ROOT)}")
    return errors


def check_storage_io_boundary() -> list[str]:
    """Ensure UI & tool scripts route disk persistence exclusively through EWStorage."""
    errors: list[str] = []
    for sub in ("ui", "tools"):
        folder = GODOT_DIR / "scripts" / sub
        if not folder.exists():
            continue
        for gd in sorted(folder.glob("*.gd")):
            code = strip_gd_comments(gd.read_text(encoding="utf-8"), mask_strings=True)
            for lineno, line in enumerate(code.splitlines(), 1):
                m = STORAGE_BOUNDARY_IO_RE.search(line)
                if m:
                    errors.append(
                        f"StorageIO: {gd.relative_to(ROOT)}:{lineno} must route '{m.group(0)}' through EWStorage"
                    )
    return errors


def check_ui_sim_boundary() -> list[str]:
    """Ensure UI scripts never bypass EWSim by calling EWAI/EWTurn/EWMatter/EWKinetics or mutating state.round."""
    errors: list[str] = []
    ui_dir = GODOT_DIR / "scripts" / "ui"
    if not ui_dir.exists():
        return errors
    for gd in sorted(ui_dir.glob("*.gd")):
        code = strip_gd_comments(gd.read_text(encoding="utf-8"), mask_strings=True)
        for lineno, line in enumerate(code.splitlines(), 1):
            m = UI_FORBIDDEN_SIM_RE.search(line)
            if m:
                errors.append(
                    f"UISimBoundary: {gd.relative_to(ROOT)}:{lineno} must call EWSim instead of internal {m.group(0)}"
                )
            if UI_ROUND_MUTATE_RE.search(line):
                errors.append(
                    f"UISimBoundary: {gd.relative_to(ROOT)}:{lineno} must not directly mutate state.round"
                )
    return errors


def check_no_cross_private() -> list[str]:
    """Forbid cross-class private _method() invocations and reflective .call(\"_...\") outside Godot virtuals."""
    errors: list[str] = []
    for gd in sorted((GODOT_DIR / "scripts").rglob("*.gd")):
        raw = gd.read_text(encoding="utf-8")
        masked = strip_gd_comments(raw, mask_strings=True)
        unmasked = strip_gd_comments(raw, mask_strings=False)
        for lineno, line in enumerate(masked.splitlines(), 1):
            for m in CROSS_PRIVATE_RE.finditer(line):
                obj, fn = m.group(1) or "<expr>", m.group(2)
                if obj not in ("self", "super") and fn not in GODOT_VIRTUALS:
                    errors.append(
                        f"CrossPrivate: {gd.relative_to(ROOT)}:{lineno} calls private '{obj}.{fn}()'"
                    )
        for lineno, line in enumerate(unmasked.splitlines(), 1):
            for m in STR_PRIVATE_CALL_RE.finditer(line):
                if m.group(1) not in GODOT_VIRTUALS:
                    errors.append(
                        f"CrossPrivate: {gd.relative_to(ROOT)}:{lineno} reflectively calls private '{m.group(1)}'"
                    )
    for gd in sorted((GODOT_DIR / "tests").rglob("*.gd")):
        unmasked = strip_gd_comments(gd.read_text(encoding="utf-8"), mask_strings=False)
        for lineno, line in enumerate(unmasked.splitlines(), 1):
            for m in STR_PRIVATE_CALL_RE.finditer(line):
                if m.group(1) not in GODOT_VIRTUALS:
                    errors.append(
                        f"CrossPrivate: {gd.relative_to(ROOT)}:{lineno} reflectively calls private '{m.group(1)}'"
                    )
    return errors


def check_no_debug_print() -> list[str]:
    """Forbid stray print()/prints()/printt() calls in library scripts under godot/scripts/."""
    errors: list[str] = []
    for gd in sorted((GODOT_DIR / "scripts").rglob("*.gd")):
        code = strip_gd_comments(gd.read_text(encoding="utf-8"), mask_strings=True)
        for lineno, line in enumerate(code.splitlines(), 1):
            if DEBUG_PRINT_RE.search(line):
                errors.append(f"DebugPrint: {gd.relative_to(ROOT)}:{lineno} must not call raw print() in library code")
    return errors


def check_remove_body_hygiene() -> list[str]:
    """Ensure EWState.remove_body() zeroes hp and no external module erases state.bodies directly."""
    errors: list[str] = []
    state_gd = GODOT_DIR / "scripts" / "core" / "ew_state.gd"
    if state_gd.exists():
        st_code = strip_gd_comments(state_gd.read_text(encoding="utf-8"))
        m = re.search(r"func\s+remove_body\s*\([^\)]*\).*?(?=\nfunc\s|\Z)", st_code, re.DOTALL)
        if not m or ".hp = 0" not in m.group(0):
            errors.append("RemoveBody: ew_state.gd remove_body() must zero body.hp before erasing")
    for gd in sorted((GODOT_DIR / "scripts").rglob("*.gd")):
        if gd.name == "ew_state.gd":
            continue
        code = strip_gd_comments(gd.read_text(encoding="utf-8"), mask_strings=True)
        for lineno, line in enumerate(code.splitlines(), 1):
            if ".bodies.erase(" in line:
                errors.append(
                    f"RemoveBody: {gd.relative_to(ROOT)}:{lineno} must call state.remove_body() instead of bodies.erase()"
                )
    return errors


def check_test_integrity() -> list[str]:
    """Ensure every suite_*.gd is registered in test_runner.gd and every test_* matches get_test_names()."""
    errors: list[str] = []
    runner_p = GODOT_DIR / "tests" / "test_runner.gd"
    suites_dir = GODOT_DIR / "tests" / "suites"
    if not runner_p.exists() or not suites_dir.exists():
        return ["TestIntegrity: missing test_runner.gd or suites/ directory"]
    runner_txt = strip_gd_comments(runner_p.read_text(encoding="utf-8"))
    for sf in sorted(suites_dir.glob("suite_*.gd")):
        txt = sf.read_text(encoding="utf-8")
        mc = CLASS_NAME_RE.search(txt)
        if not mc:
            errors.append(f"TestIntegrity: {sf.relative_to(ROOT)} missing class_name")
            continue
        cls_name = mc.group(1)
        if not re.search(rf"\b{re.escape(cls_name)}\b", runner_txt):
            errors.append(f"TestIntegrity: suite {cls_name} ({sf.name}) is not registered in test_runner.gd")
        funcs = set(re.findall(r"^static func (test_[A-Za-z0-9_]+)\s*\(", txt, re.MULTILINE))
        m_list = re.search(r"func get_test_names\(\).*?return\s*\[(.*?)\]", txt, re.DOTALL)
        if not m_list:
            errors.append(f"TestIntegrity: {sf.name} missing get_test_names() return list")
            continue
        listed = re.findall(r'"(test_[A-Za-z0-9_]+)"', m_list.group(1))
        listed_set = set(listed)
        if len(listed) != len(listed_set):
            errors.append(f"TestIntegrity: {sf.name} has duplicate entries in get_test_names()")
        for missing in sorted(funcs - listed_set):
            errors.append(f"TestIntegrity: {sf.name} defines {missing}() but omits it from get_test_names()")
        for ghost in sorted(listed_set - funcs):
            errors.append(f"TestIntegrity: {sf.name} lists nonexistent {ghost}() in get_test_names()")
    return errors


def check_agent_parity() -> list[str]:
    """Verify unique @mcp_tool names delegating to EWAgentTools plus CLI/RPC/MCP surface parity."""
    errors: list[str] = []
    mcp_p = GODOT_DIR / "scripts" / "tools" / "ew_mcp_tools.gd"
    cli_p = GODOT_DIR / "tests" / "agent_cli.gd"
    tools_p = GODOT_DIR / "scripts" / "tools" / "ew_agent_tools.gd"
    if not (mcp_p.exists() and cli_p.exists() and tools_p.exists()):
        return ["AgentParity: missing ew_mcp_tools.gd, agent_cli.gd, or ew_agent_tools.gd"]

    mcp_raw = mcp_p.read_text(encoding="utf-8")
    names = discover_mcp_tool_names()
    if len(names) != len(set(names)):
        errors.append(f"AgentParity: duplicate @mcp_tool names in ew_mcp_tools.gd: {names}")
    blocks = re.split(r"(?=^func ew_)", mcp_raw, flags=re.MULTILINE)
    for blk in blocks[1:]:
        m = re.match(r"func\s+(ew_[a-zA-Z0-9_]+)\s*\(", blk)
        if m and "EWAgentTools." not in blk:
            errors.append(f"AgentParity: {m.group(1)}() does not delegate to EWAgentTools")

    # Map canonical MCP tool names -> expected RPC ops & CLI modes
    mcp_to_op = {
        "ew_get_schema": "schema", "ew_list_levels": "list", "ew_inspect_level": "inspect",
        "ew_step_state": "step", "ew_preview_turn": "preview", "ew_recommend_actions": "recommend",
        "ew_validate_level": "validate", "ew_bench_level": "bench", "ew_simulate_campaign": "campaign",
        "ew_sweep_param": "sweep", "ew_replay_commands": "replay", "ew_create_level": "create",
        "ew_patch_level": "patch", "ew_export_level": "export", "ew_delete_level": "delete",
        "ew_session_cmd": "session", "ew_run_smoke_check": "smoke", "ew_verify_replay": "verify_replay",
        "ew_inspect_save": "inspect_save", "ew_audit_contracts": "audit_contracts",
    }
    tools_txt = tools_p.read_text(encoding="utf-8")
    m_rpc = re.search(r"static func dispatch_rpc\(.*?(?=\nstatic func |\Z)", tools_txt, re.DOTALL)
    rpc_ops = set(re.findall(r'^\t\t"([a-z_]+)"', m_rpc.group(0), re.MULTILINE)) if m_rpc else set()
    cli_txt = cli_p.read_text(encoding="utf-8")
    cli_modes = {s.replace("-", "_") for s in re.findall(r'^\t\t"([a-z_-]+)"', cli_txt, re.MULTILINE)}

    for name in names:
        op = mcp_to_op.get(name)
        if op is None:
            errors.append(f"AgentParity: new MCP tool '{name}' not mapped in mcp_to_op parity table")
            continue
        if op not in rpc_ops:
            errors.append(f"AgentParity: MCP tool '{name}' missing RPC op '{op}' in EWAgentTools.dispatch_rpc()")
        if op not in cli_modes:
            errors.append(f"AgentParity: MCP tool '{name}' missing CLI mode '{op}' in agent_cli.gd")
    for op in sorted(rpc_ops - {"ping", "quit", "exit"}):
        if op not in mcp_to_op.values():
            errors.append(f"AgentParity: RPC op '{op}' has no corresponding @mcp_tool in ew_mcp_tools.gd")
    return errors


MISSING_GLYPH_RE = re.compile(r"[\U0001F300-\U0001FAFF\u2600-\u26FF\u2700-\u2712\u2714-\u27BF\u21BA\u25B8]")


def check_no_raw_emoji() -> list[str]:
    """Ensure zero raw OS emojis or pictographs missing from bundled Noto Sans/Serif TC static fonts."""
    errors: list[str] = []
    for gd in sorted((GODOT_DIR / "scripts").rglob("*.gd")):
        for lineno, line in enumerate(gd.read_text(encoding="utf-8").splitlines(), 1):
            code = line.split("#", 1)[0]
            hits = sorted(set(MISSING_GLYPH_RE.findall(code)))
            if hits:
                shown = "".join(hits)
                errors.append(f"NoRawEmoji: {gd.relative_to(ROOT)}:{lineno} contains missing-glyph/OS-emoji char(s): {shown}")
    return errors


def check_doc_sync() -> list[str]:
    """Verify live counts & key architecture markers across docs/rules/runner match repository reality."""
    errors: list[str] = []
    m = collect_live_metrics()
    doc_targets = [
        ROOT / "README.md",
        ROOT / "AGENTS.md",
        ROOT / "tech_spec.md",
        ROOT / ".agents" / "plugins" / "godot-editor-mcp" / "rules" / "AGENTS.md",
        ROOT / ".agents" / "plugins" / "godot-editor-mcp" / "skills" / "elementwars-toolchain" / "SKILL.md",
        ROOT / ".agents" / "plugins" / "godot-editor-mcp" / "plugin.json",
        ROOT / "tools" / "ew_dev.sh",
    ]
    rules = [
        (re.compile(r"\b(\d+)(?:-check\b|\s*項靜態(?:稽核|守門)|\s*項\s*repo_check)"), m["static_checks"], "static_checks"),
        (re.compile(r"\b(\d+)\s+test cases\b"), m["test_cases"], "test_cases"),
        (re.compile(r"\b(\d+)\s+modular suites\b"), m["test_suites"], "test_suites"),
        (re.compile(r"\b(\d+)(?:-tool\b|\s*項編輯器 MCP|\s*Element Wars (?:tools|@mcp_tool entries)\b)"), m["mcp_tools"], "mcp_tools"),
    ]
    for path in doc_targets:
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8")
        for lineno, line in enumerate(text.splitlines(), 1):
            for pat, expected, label in rules:
                for hit in pat.finditer(line):
                    got = int(hit.group(1))
                    if got != expected:
                        errors.append(
                            f"DocSync: {path.relative_to(ROOT)}:{lineno} claims {label}={got}, live repo has {expected}"
                        )
    agents_md = ROOT / "AGENTS.md"
    if agents_md.exists():
        atxt = agents_md.read_text(encoding="utf-8")
        for marker in ("EWDioramaSkin", "EWMotion", "shaders/", "audio/", "art_bible.md", "visual_critic.py"):
            if marker not in atxt:
                errors.append(f"DocSync: AGENTS.md is missing active architecture marker '{marker}'")
    return errors


def main() -> int:
    as_json = "--json" in sys.argv[1:]
    checks = {
        "core_dag": check_core_dag(),
        "core_headless": check_core_headless_purity(),
        "core_no_io": check_core_no_io(),
        "core_no_sfx": check_core_no_sfx_leak(),
        "relic_hygiene": check_relic_hook_hygiene(),
        "services_bound": check_services_boundary(),
        "pres_isolation": check_presentation_isolation(),
        "storage_io": check_storage_io_boundary(),
        "ui_sim_bound": check_ui_sim_boundary(),
        "cross_private": check_no_cross_private(),
        "no_debug_print": check_no_debug_print(),
        "remove_body": check_remove_body_hygiene(),
        "uid_hygiene": check_uid_hygiene(),
        "mcp_facade": check_mcp_facade(),
        "file_budgets": check_file_budgets(),
        "portability": check_portability(),
        "stale_terms": check_stale_terms(),
        "builtin_levels": check_builtin_levels(),
        "custom_levels": check_custom_levels(),
        "art_integrity": check_art_integrity(),
        "shader_hygiene": check_shader_hygiene(),
        "test_integrity": check_test_integrity(),
        "agent_parity": check_agent_parity(),
        "no_raw_emoji": check_no_raw_emoji(),
        "doc_sync": check_doc_sync(),
    }
    assert len(checks) == TOTAL_STATIC_CHECKS, f"TOTAL_STATIC_CHECKS mismatch: {TOTAL_STATIC_CHECKS} != {len(checks)}"
    all_errors = [e for errs in checks.values() for e in errs]
    ok = len(all_errors) == 0

    if as_json:
        max_file = max(
            (
                (len(gd.read_text(encoding="utf-8").splitlines()), str(gd.relative_to(ROOT)))
                for folder in (GODOT_DIR / "scripts", GODOT_DIR / "tests")
                for gd in folder.rglob("*.gd")
            ),
            default=(0, ""),
        )
        print(
            json.dumps(
                {
                    "ok": ok,
                    "error_count": len(all_errors),
                    "repo_metrics": collect_live_metrics(),
                    "largest_gd_file": {"path": max_file[1], "lines": max_file[0], "ceiling": SOFT_MAX_FILE_LINES},
                    "checks": checks,
                },
                ensure_ascii=False,
                indent=2,
            )
        )
    else:
        for name, errs in checks.items():
            status = "PASS" if not errs else f"FAIL ({len(errs)})"
            print(f"  [repo_check] {name:<15} {status}")
            for err in errs:
                print(f"    - {err}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
