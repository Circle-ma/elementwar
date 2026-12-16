#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow", "numpy", "scipy"]
# ///
"""ELEMENT WARS v5 - Ruthless AAA / Next-Gen 2050 Automated Visual & Game-Feel Critic.

Evaluates a directory of captured screenshots + snap JSON telemetry (from `./tools/ew_dev.sh snap`)
alongside `godot/assets/papercraft/` and presentation contracts against the 10-Axis / 100-Point
Next-Gen standard defined in `docs/nextgen_rubric.md`.

Usage:
  uv run --script tools/visual_critic.py --snaps-dir=path/to/snaps
  uv run --script tools/visual_critic.py --snaps-dir=path/to/snaps --vision --min-score=90 --json --out=report.json
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image
from scipy import ndimage

DEFAULT_REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_VISION_MODEL = "gemini-3.1-pro-preview"
FALLBACK_VISION_MODEL = "gemini-3.8-flash"

AXIS_META: list[tuple[str, str]] = [
    ("1_viewport_dominance", "Viewport World Dominance & Framing"),
    ("2_retina_sharpness", "Retina Sharpness & Texel Fidelity"),
    ("3_sculptural_architecture", "Sculptural 3D Architecture & Zero Primitives"),
    ("4_volumetric_lighting_pbr", "Volumetric Lighting, God Rays & True PBR"),
    ("5_figurine_depth_grounding", "Figurine Depth Relief & Contact Shadows"),
    ("6_minimalist_aaa_hud", "Diegetic Minimalist AAA HUD Craft"),
    ("7_diegetic_telegraphs", "3D Diegetic Telegraphs & Non-Occluding Plates"),
    ("8_camera_game_feel", "Cinematic Camera, Orbit/Zoom & Game Feel"),
    ("9_biome_periphery", "Bespoke Biome Storytelling & Living Periphery"),
    ("10_deterministic_engineering", "Zero-Regression Engineering & 60fps Forward+"),
]

REQUIRED_PROPS = ("prop.conduit", "prop.ice_block", "prop.iron_spike")
REQUIRED_HD_MATERIALS = ("mat.stone_wall", "mat.oil_lacquer", "mat.velvet_cloth")


def clamp(v: float, lo: float = 0.0, hi: float = 10.0) -> float:
    return max(lo, min(hi, float(v)))


def ramp(v: float, lo: float, hi: float) -> float:
    if hi <= lo:
        return 1.0 if v >= hi else 0.0
    return clamp((v - lo) / (hi - lo), 0.0, 1.0)


def load_api_key(repo_root: Path) -> str:
    key = os.environ.get("GEMINI_API_KEY", "").strip()
    if key:
        return key
    env_file = repo_root / ".env"
    if env_file.exists():
        for raw_line in env_file.read_text(encoding="utf-8", errors="ignore").splitlines():
            line = raw_line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            if k.strip() == "GEMINI_API_KEY":
                val = v.strip().strip('"').strip("'")
                if val:
                    return val
    return ""


# ---------------------------------------------------------------------------
# 1. Asset Pipeline, Resolution, PBR Maps, Mipmaps & Chroma Halo Audit
# ---------------------------------------------------------------------------
def audit_assets(repo_root: Path) -> dict[str, Any]:
    godot_dir = repo_root / "godot"
    pack_dir = godot_dir / "assets" / "papercraft"
    manifest_path = pack_dir / "pack_manifest.json"
    out: dict[str, Any] = {
        "manifest_found": manifest_path.exists(),
        "materials_total": 0,
        "materials_1024_plus": 0,
        "materials_normal": 0,
        "materials_roughness": 0,
        "required_hd_materials_present": [],
        "required_hd_materials_missing": list(REQUIRED_HD_MATERIALS),
        "units_total": 0,
        "units_900_plus": 0,
        "units_1000_plus": 0,
        "heroes_boss_1000_plus": 0,
        "heroes_boss_total": 0,
        "units_depth": 0,
        "hero_back_depth": 0,
        "hero_total": 0,
        "required_props_present": [],
        "required_props_missing": list(REQUIRED_PROPS),
        "unit_median_max_dim": 0,
        "material_min_dim": 0,
        "import_total": 0,
        "import_mipmaps_ok": 0,
        "import_compress_ok": 0,
        "import_normal_flag_ok": 0,
        "import_normal_total": 0,
        "max_unit_chroma_halo": 0.0,
        "mean_unit_chroma_halo": 0.0,
        "worst_halo_units": [],
    }
    if not manifest_path.exists():
        return out

    doc = json.loads(manifest_path.read_text(encoding="utf-8"))
    entries = doc.get("entries", {})
    if not isinstance(entries, dict):
        return out

    mat_dims: list[int] = []
    unit_dims: list[int] = []
    halos: list[tuple[str, float]] = []

    out["required_props_present"] = [k for k in REQUIRED_PROPS if k in entries]
    out["required_props_missing"] = [k for k in REQUIRED_PROPS if k not in entries]
    out["required_hd_materials_present"] = [k for k in REQUIRED_HD_MATERIALS if k in entries]
    out["required_hd_materials_missing"] = [k for k in REQUIRED_HD_MATERIALS if k not in entries]

    for vk, ent in sorted(entries.items()):
        if not isinstance(ent, dict):
            continue
        kind = str(ent.get("kind", ""))
        rp = str(ent.get("texture", ""))
        if not rp.startswith("res://"):
            continue
        img_path = godot_dir / rp[6:]
        if not img_path.exists():
            continue
        try:
            with Image.open(img_path) as im:
                w, h = im.size
                if kind == "material":
                    out["materials_total"] += 1
                    md = min(w, h)
                    mat_dims.append(md)
                    if md >= 1024:
                        out["materials_1024_plus"] += 1
                    if ent.get("normal"):
                        out["materials_normal"] += 1
                    if ent.get("roughness"):
                        out["materials_roughness"] += 1
                elif kind == "unit":
                    out["units_total"] += 1
                    mx = max(w, h)
                    unit_dims.append(mx)
                    if mx >= 900:
                        out["units_900_plus"] += 1
                    if mx >= 1000:
                        out["units_1000_plus"] += 1
                    if vk.startswith("hero.") or vk.startswith("enemy.boss_"):
                        out["heroes_boss_total"] += 1
                        if mx >= 1000:
                            out["heroes_boss_1000_plus"] += 1
                    if vk.startswith("hero."):
                        out["hero_total"] += 1
                        if ent.get("back_depth"):
                            out["hero_back_depth"] += 1
                    if ent.get("depth"):
                        out["units_depth"] += 1

                    # Measure silhouette rim chroma halo (green/magenta spill within 3px of edge)
                    rgba = np.asarray(im.convert("RGBA"), dtype=np.float32) / 255.0
                    solid = rgba[..., 3] > 0.15
                    eroded = ndimage.binary_erosion(solid, iterations=3)
                    rim = solid & (~eroded)
                    if np.any(rim):
                        r, g, b = rgba[rim, 0], rgba[rim, 1], rgba[rim, 2]
                        g_spill = float(np.mean((g > r + 0.16) & (g > b + 0.12) & (g > 0.35)))
                        m_spill = float(np.mean((r > g + 0.20) & (b > g + 0.16) & (r > 0.45)))
                        halos.append((vk, g_spill + m_spill))
        except Exception:
            continue

    if mat_dims:
        out["material_min_dim"] = int(min(mat_dims))
    if unit_dims:
        out["unit_median_max_dim"] = int(np.median(unit_dims))
    if halos:
        halos.sort(key=lambda x: -x[1])
        out["max_unit_chroma_halo"] = round(halos[0][1], 5)
        out["mean_unit_chroma_halo"] = round(float(np.mean([h for _, h in halos])), 5)
        out["worst_halo_units"] = [{"key": k, "halo": round(v, 5)} for k, v in halos[:5] if v > 0.0]

    # Audit .png.import settings across papercraft tree
    for imp in sorted(pack_dir.rglob("*.png.import")):
        text = imp.read_text(encoding="utf-8", errors="ignore")
        out["import_total"] += 1
        if "mipmaps/generate=true" in text:
            out["import_mipmaps_ok"] += 1
        if "compress/mode=0" in text:
            out["import_compress_ok"] += 1
        if imp.name.endswith("_n.png.import"):
            out["import_normal_total"] += 1
            if "compress/normal_map=1" in text:
                out["import_normal_flag_ok"] += 1

    return out


# ---------------------------------------------------------------------------
# 2. Code, Shader & Engineering Contract Audit
# ---------------------------------------------------------------------------
def _read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="ignore") if path.exists() else ""


def _strip_sl_comments(text: str) -> str:
    return "\n".join(ln.split("//", 1)[0] for ln in text.splitlines())


def audit_repo_contracts(repo_root: Path, run_repo_check: bool = True) -> dict[str, Any]:
    godot_dir = repo_root / "godot"
    pres = godot_dir / "scripts" / "presentation"
    ui = godot_dir / "scripts" / "ui"
    sh = godot_dir / "shaders"

    vpack_s = _read_text(pres / "ew_visual_pack.gd")
    stage_s = _read_text(pres / "ew_diorama_stage.gd")
    terr_s = _read_text(pres / "ew_diorama_terrain_builder.gd")
    rig_s = _read_text(pres / "ew_diorama_unit_rig.gd")
    fx3d_s = _read_text(pres / "ew_diorama_fx_3d.gd")
    skin_s = _read_text(pres / "ew_diorama_skin.gd")
    ov_s = _read_text(pres / "ew_diorama_overlay_2d.gd")
    bv_s = _read_text(ui / "board_view.gd")
    hud_s = _read_text(ui / "ew_main_hud.gd")
    draft_s = _read_text(ui / "campaign_draft_ui.gd")

    sh_unit = _strip_sl_comments(_read_text(sh / "papercraft_unit_3d.gdshader"))
    sh_card = _strip_sl_comments(_read_text(sh / "paper_cardstock_3d.gdshader"))
    sh_elem = _strip_sl_comments(_read_text(sh / "paper_element_3d.gdshader"))

    core_diff_empty = True
    core_diff_files: list[str] = []
    if (repo_root / ".git").exists():
        try:
            proc = subprocess.run(
                ["git", "status", "--porcelain", "--", "godot/scripts/core"],
                cwd=str(repo_root),
                capture_output=True,
                text=True,
                timeout=10,
            )
            lines = [ln.strip() for ln in proc.stdout.splitlines() if ln.strip()]
            core_diff_empty = len(lines) == 0
            core_diff_files = lines
        except Exception:
            pass

    repo_check_ok = True
    repo_check_errors = 0
    if run_repo_check and (repo_root / "tools" / "repo_check.py").exists():
        try:
            proc = subprocess.run(
                [sys.executable, str(repo_root / "tools" / "repo_check.py"), "--json"],
                cwd=str(repo_root),
                capture_output=True,
                text=True,
                timeout=20,
            )
            rc_data = json.loads(proc.stdout)
            repo_check_ok = bool(rc_data.get("ok", False))
            repo_check_errors = int(rc_data.get("error_count", 0))
        except Exception:
            repo_check_ok = False
            repo_check_errors = 1

    contracts = {
        # Asset / Pack API
        "vpack_depth_api": "func get_depth_texture" in vpack_s,
        "vpack_roughness_api": "func get_roughness_texture" in vpack_s,
        # Shaders
        "shader_unit_parallax_depth": ("depth_tex" in sh_unit and "use_depth_map" in sh_unit) or ("depth_tex" in sh_unit and "parallax" in sh_unit.lower()),
        "shader_unit_no_alpha_scissor": "ALPHA_SCISSOR_THRESHOLD" not in sh_unit,
        "shader_cardstock_roughness_map": "roughness_tex" in sh_card,
        "shader_cardstock_tile_variation": any(k in sh_card for k in ("tile_var", "tile_hash", "cell_hash", "floor(v_world_pos")),
        # World / Lighting / Architecture
        "stage_volumetric_fog": "volumetric_fog_enabled" in stage_s,
        "stage_ssao_ssil": ("ssao_enabled" in stage_s and "ssil_enabled" in stage_s),
        "stage_god_rays": any(k in stage_s.lower() for k in ("god_ray", "sunbeam", "light_shaft", "sun_shaft")),
        "stage_practical_lights": "OmniLight3D" in (stage_s + terr_s + fx3d_s),
        "stage_biome_setpieces": (
            any(k in stage_s.lower() for k in ("waterfall", "cascade", "cypress", "blossom"))
            and any(k in stage_s.lower() for k in ("astrolabe", "slag", "forge", "foundry", "lava"))
            and any(k in stage_s.lower() for k in ("glacial", "crystal", "spire", "icicle", "aurora"))
        ),
        "stage_headless_guarded": 'DisplayServer.get_name() != "headless"' in stage_s,
        # Terrain & Matter
        "terrain_recessed_water": any(k in terr_s.lower() for k in ("coping", "recess", "basin", "channel")),
        "terrain_oil_lacquer": "mat.oil_lacquer" in (terr_s + stage_s) or "oil_lacquer" in (terr_s + sh_elem),
        "terrain_3d_clouds": any(k in terr_s.lower() for k in ("sphere", "puff", "lobe", "cluster")) and "CLOUD" in terr_s.upper(),
        # Units & Grounding
        "rig_contact_shadow_disc": any(k in rig_s.lower() for k in ("contact_shadow", "shadow_disc", "foot_shadow")),
        "rig_supports_bespoke_props": not re.search(r'if\s+archetype\s+in\s+\[\s*"CONDUIT"\s*,\s*"ICE_BLOCK"\s*,\s*"IRON_SPIKE"\s*\]\s*or', rig_s),
        # 3D Telegraphs
        "telegraph_3d_arcs": any(k in (stage_s + terr_s + fx3d_s).lower() for k in ("bezier", "parabol", "intent_arc", "arc_mesh", "trajectory")),
        "overlay_no_thick_straight_skewers": not ("_draw_arrow(canvas, _proj_tile(skin, st, eb.pos, 0.40)" in ov_s),
        # Camera & Feel
        "stage_camera_orbit_api": "func set_camera_orbit" in stage_s,
        "stage_focus_tile_api": "func set_focus_tile" in stage_s,
        "skin_camera_orbit_wiring": "set_camera_orbit" in (skin_s + bv_s),
        "skin_zoom_controls": any(k in (skin_s + bv_s).lower() for k in ("zoom_factor", "orbit_yaw", "camera_orbit")),
        "skin_retina_ssaa": "MSAA_4X" in skin_s and "ANISOTROPY_16X" in skin_s,
        # HUD Craft
        "hud_single_top_bar": "StatusStripPanel" not in hud_s,
        "hud_floating_cards": "SIZE_SHRINK_BEGIN" in hud_s or "FloatingCard" in hud_s,
        "draft_elevated_tarot": bool(re.search(r"art\.custom_minimum_size\s*=\s*Vector2\(\s*(?:1[5-9]\d|2\d\d)\s*,\s*(?:2[2-9]\d|3\d\d)\s*\)", draft_s)),
        # Engineering
        "core_diff_empty": core_diff_empty,
        "core_diff_files": core_diff_files,
        "repo_check_ok": repo_check_ok,
        "repo_check_errors": repo_check_errors,
    }
    return contracts


# ---------------------------------------------------------------------------
# 3. Screenshot Computer Vision & Snap JSON Telemetry Analyzer
# ---------------------------------------------------------------------------
def _mark_rect(mask: np.ndarray, x: float, y: float, rw: float, rh: float, pad: float = 0.0) -> int:
    h, w = mask.shape
    x0 = max(0, int(round(x - pad)))
    y0 = max(0, int(round(y - pad)))
    x1 = min(w, int(round(x + rw + pad)))
    y1 = min(h, int(round(y + rh + pad)))
    if x1 <= x0 or y1 <= y0:
        return 0
    before = int(np.sum(mask[y0:y1, x0:x1]))
    mask[y0:y1, x0:x1] = True
    return (x1 - x0) * (y1 - y0) - before


def compute_hud_chrome_metrics(
    w: int, h: int, controls: dict[str, Any], img_rgb: np.ndarray
) -> dict[str, Any]:
    mask = np.zeros((h, w), dtype=bool)
    non_chrome = {
        "BoardView",
        "RootMargin",
        "BoardHolder",
        "ResultOverlay",
        "CampaignDraftOverlay",
    }

    def is_panel_name(name: str) -> bool:
        if name in non_chrome:
            return False
        low = name.lower()
        return any(tok in low for tok in ("panel", "sidebar", "card", "ribbon", "deck", "dock", "strip", "drawer", "pill", "capsule"))

    def count_vertical_rows(rects: list[dict[str, Any]]) -> tuple[int, float]:
        if not rects:
            return 0, 0.0
        ordered = sorted(rects, key=lambda r: float(r["y"]))
        bands: list[list[float]] = []
        for r in ordered:
            y0 = float(r["y"])
            y1 = y0 + float(r["h"])
            if not bands or y0 > bands[-1][1] + 6.0:
                bands.append([y0, y1])
            else:
                bands[-1][0] = min(bands[-1][0], y0)
                bands[-1][1] = max(bands[-1][1], y1)
        return len(bands), max(b[1] for b in bands)

    explicit_panels = {
        k: v for k, v in controls.items()
        if isinstance(v, dict) and v.get("visible") and is_panel_name(k)
    }

    # Right sidebar & Sandbox drawer
    rs = controls.get("RightSidebar")
    right_area_ratio = 0.0
    right_empty_ratio = 0.0
    if isinstance(rs, dict) and rs.get("visible"):
        _mark_rect(mask, rs["x"], rs["y"], rs["w"], rs["h"], pad=2)
        right_area_ratio = (rs["w"] * rs["h"]) / float(w * h)
        # Measure dead uniform whitespace inside RightSidebar
        rx0 = max(0, int(rs["x"] + 8))
        ry0 = max(0, int(rs["y"] + 8))
        rx1 = min(w, int(rs["x"] + rs["w"] - 8))
        ry1 = min(h, int(rs["y"] + rs["h"] - 8))
        if rx1 > rx0 + 10 and ry1 > ry0 + 10:
            patch = img_rgb[ry0:ry1, rx0:rx1]
            med = np.median(patch.reshape(-1, 3), axis=0)
            dist = np.mean(np.abs(patch - med), axis=-1)
            row_uniform = np.mean(dist < 0.035, axis=1) > 0.92
            right_empty_ratio = float(np.mean(row_uniform))

    sb = controls.get("SandboxPanel")
    if isinstance(sb, dict) and sb.get("visible"):
        _mark_rect(mask, sb["x"], sb["y"], sb["w"], sb["h"], pad=2)

    # Top chrome: only genuine top-band ribbons/bars/capsules (exclude narrow side cards like ObjectiveCard!)
    side_card_tokens = ("objective", "squad", "intent", "leftsidebar", "leftcard", "rightsidebar", "inspector", "sandbox")
    top_explicit = {
        k: v for k, v in explicit_panels.items()
        if not any(tok in k.lower() for tok in side_card_tokens)
        and v["y"] + v["h"] <= h * 0.14
        and v["h"] <= h * 0.09
        and (v["y"] <= h * 0.045 or v["w"] >= w * 0.35)
    }
    top_row_count = 0
    top_max_y = 0.0
    top_width_ratio = 0.0
    if top_explicit:
        top_row_count, top_max_y = count_vertical_rows(list(top_explicit.values()))
        top_width_ratio = min(1.0, sum(float(v["w"]) for v in top_explicit.values()) / float(w))
        for v in top_explicit.values():
            _mark_rect(mask, v["x"], v["y"], v["w"], v["h"], pad=2)
    else:
        top_ctrls = [
            v for k, v in controls.items()
            if isinstance(v, dict) and v.get("visible") and k not in non_chrome
            and k not in ("RightSidebar", "SandboxPanel")
            and v["y"] + v["h"] < h * 0.16 and v["h"] < h * 0.10
        ]
        if top_ctrls:
            top_ctrls.sort(key=lambda r: r["y"])
            rows: list[dict[str, float]] = []
            for r in top_ctrls:
                if not rows or r["y"] > rows[-1]["y1"] + 6.0:
                    rows.append({"x0": r["x"], "y0": r["y"], "x1": r["x"] + r["w"], "y1": r["y"] + r["h"]})
                else:
                    rows[-1]["x0"] = min(rows[-1]["x0"], r["x"])
                    rows[-1]["y0"] = min(rows[-1]["y0"], r["y"])
                    rows[-1]["x1"] = max(rows[-1]["x1"], r["x"] + r["w"])
                    rows[-1]["y1"] = max(rows[-1]["y1"], r["y"] + r["h"])
            top_row_count = len(rows)
            top_width_ratio = min(1.0, max((row["x1"] - row["x0"]) for row in rows) / float(w))
            for row in rows:
                _mark_rect(mask, row["x0"], row["y0"], row["x1"] - row["x0"], row["y1"] - row["y0"], pad=8)
                top_max_y = max(top_max_y, row["y1"] + 8.0)

    # Bottom chrome: explicit bottom dock or envelope of bottom controls
    bot_explicit = {
        k: v for k, v in explicit_panels.items()
        if v["y"] >= h * 0.72 and v["h"] <= h * 0.25
    }
    bottom_width_ratio = 0.0
    bottom_min_y = float(h)
    if bot_explicit:
        xs0 = min(v["x"] for v in bot_explicit.values())
        xs1 = max(v["x"] + v["w"] for v in bot_explicit.values())
        bottom_width_ratio = (xs1 - xs0) / float(w)
        for v in bot_explicit.values():
            _mark_rect(mask, v["x"], v["y"], v["w"], v["h"], pad=2)
            bottom_min_y = min(bottom_min_y, v["y"])
    else:
        bot_ctrls = [
            v for k, v in controls.items()
            if isinstance(v, dict) and v.get("visible") and k not in non_chrome
            and k not in ("RightSidebar", "SandboxPanel")
            and v["y"] > h * 0.75 and v["h"] < h * 0.22
        ]
        if bot_ctrls:
            x0 = min(r["x"] for r in bot_ctrls)
            y0 = min(r["y"] for r in bot_ctrls)
            x1 = max(r["x"] + r["w"] for r in bot_ctrls)
            y1 = max(r["y"] + r["h"] for r in bot_ctrls)
            bottom_width_ratio = (x1 - x0) / float(w)
            bottom_min_y = y0 - 8.0
            _mark_rect(mask, x0, y0, x1 - x0, y1 - y0, pad=8)

    # Right-side extra explicit floating panels/pills (e.g. collapsed inspector toggle pill)
    for k, v in explicit_panels.items():
        if (
            k not in top_explicit
            and k not in bot_explicit
            and k not in ("RightSidebar", "SandboxPanel")
            and (v["x"] + v["w"] * 0.5) >= w * 0.70
        ):
            _mark_rect(mask, v["x"], v["y"], v["w"], v["h"], pad=2)

    # Left column: explicit left panels/cards if present, else palette-matched left strip fallback
    left_explicit = {
        k: v for k, v in explicit_panels.items()
        if k not in top_explicit and k not in bot_explicit
        and k not in ("RightSidebar", "SandboxPanel")
        and (v["x"] + v["w"] * 0.5) < w * 0.30
    }
    left_area_ratio = 0.0
    if left_explicit:
        for v in left_explicit.values():
            _mark_rect(mask, v["x"], v["y"], v["w"], v["h"], pad=2)
            left_area_ratio += (v["w"] * v["h"]) / float(w * h)
    else:
        # Infer left HUD column using RightSidebar panel tone as reference
        left_x1 = int(w * 0.16)
        for ref_name in ("ResultOverlay", "CampaignDraftOverlay"):
            ref_c = controls.get(ref_name)
            if isinstance(ref_c, dict) and 80 < ref_c.get("x", 0) < w * 0.28:
                left_x1 = int(ref_c["x"] - 6)
                break
        ly0 = max(0, int(round(top_max_y + 2)))
        ly1 = min(h, int(round(bottom_min_y - 2)))
        if ly1 > ly0 + 40 and isinstance(rs, dict) and rs.get("visible"):
            rx0 = max(0, int(rs["x"] + 6))
            ry0 = max(0, int(rs["y"] + 6))
            rx1 = min(w, int(rs["x"] + rs["w"] - 6))
            ry1 = min(h, int(rs["y"] + rs["h"] - 6))
            if rx1 > rx0 + 8 and ry1 > ry0 + 8:
                ref_med = np.median(img_rgb[ry0:ry1, rx0:rx1].reshape(-1, 3), axis=0)
                strip = img_rgb[ly0:ly1, 10:left_x1]
                dist = np.mean(np.abs(strip - ref_med), axis=-1)
                row_hud_frac = np.mean(dist < 0.14, axis=1)
                hud_rows = ndimage.binary_closing(row_hud_frac > 0.45, structure=np.ones(25))
                mask[ly0:ly1, 10:left_x1] |= hud_rows[:, None]
                left_area_ratio = float(np.sum(hud_rows) * max(0, left_x1 - 10)) / float(w * h)

    hud_ratio = float(np.mean(mask))
    return {
        "hud_mask": mask,
        "hud_chrome_ratio": round(hud_ratio, 4),
        "unobstructed_viewport_ratio": round(1.0 - hud_ratio, 4),
        "top_row_count": top_row_count,
        "top_chrome_height_px": round(top_max_y, 1),
        "top_width_ratio": round(top_width_ratio, 4),
        "bottom_width_ratio": round(bottom_width_ratio, 4),
        "bottom_min_y_px": round(bottom_min_y, 1),
        "right_area_ratio": round(right_area_ratio, 4),
        "right_empty_ratio": round(right_empty_ratio, 4),
        "left_area_ratio": round(left_area_ratio, 4),
    }


def analyze_screenshot(png_path: Path, json_path: Path | None) -> dict[str, Any]:
    with Image.open(png_path) as im:
        rgb = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
    h, w, _ = rgb.shape
    luma = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]

    meta: dict[str, Any] = {}
    if json_path and json_path.exists():
        try:
            meta = json.loads(json_path.read_text(encoding="utf-8"))
        except Exception:
            meta = {}

    controls = meta.get("controls", {}) if isinstance(meta.get("controls"), dict) else {}
    bg = meta.get("board_geometry", {}) if isinstance(meta.get("board_geometry"), dict) else {}
    br = bg.get("board_rect", {}) if isinstance(bg.get("board_rect"), dict) else {}
    skin_id = str(bg.get("skin_id", "unknown"))
    is_draft = bool(controls.get("CampaignDraftOverlay", {}).get("visible", False)) or ("draft" in png_path.stem.lower())
    is_schematic = (skin_id == "schematic_2d") or ("schematic" in png_path.stem.lower())
    is_closeup = ("closeup" in png_path.stem.lower()) or (not controls)

    hud_info = (
        compute_hud_chrome_metrics(w, h, controls, rgb)
        if controls
        else {
            "hud_mask": np.zeros((h, w), dtype=bool),
            "hud_chrome_ratio": 0.0,
            "unobstructed_viewport_ratio": 1.0,
            "top_row_count": 0,
            "top_chrome_height_px": 0.0,
            "bottom_width_ratio": 0.0,
            "bottom_min_y_px": float(h),
            "right_area_ratio": 0.0,
            "right_empty_ratio": 0.0,
            "left_area_ratio": 0.0,
        }
    )
    hud_mask = hud_info.pop("hud_mask")

    # Determine battlefield ROI
    board_clipped = False
    if br and float(br.get("w", 0)) > 50 and float(br.get("h", 0)) > 50:
        bx0 = max(0, int(round(br["x"])))
        by0 = max(0, int(round(br["y"])))
        bx1 = min(w, int(round(br["x"] + br["w"])))
        by1 = min(h, int(round(br["y"] + br["h"])))
        board_rect_ratio = ((bx1 - bx0) * (by1 - by0)) / float(w * h)
        if (br["y"] < hud_info["top_chrome_height_px"] - 6.0) or (br["y"] + br["h"] > hud_info["bottom_min_y_px"] + 12.0):
            board_clipped = True
    else:
        bx0, by0, bx1, by1 = int(w * 0.15), int(h * 0.10), int(w * 0.85), int(h * 0.90)
        board_rect_ratio = 0.0

    roi_luma = luma[by0:by1, bx0:bx1]
    roi_rgb = rgb[by0:by1, bx0:bx1]

    # Sharpness: Tenengrad + Laplacian variance
    gx = ndimage.sobel(roi_luma, axis=1)
    gy = ndimage.sobel(roi_luma, axis=0)
    gmag = np.hypot(gx, gy)
    tenengrad_mean = float(np.mean(gmag ** 2))
    tenengrad_p95 = float(np.percentile(gmag, 95))
    lap = ndimage.laplace(roi_luma)
    lap_var = float(np.var(lap))

    # Edge aliasing / staircase jaggies proxy: ratio of high-freq 2px alternation along strong edges
    strong_edge = gmag > max(0.35, float(np.percentile(gmag, 90)))
    lap_abs = np.abs(lap)
    aliasing_index = float(np.mean(lap_abs[strong_edge]) / max(1e-4, float(np.mean(gmag[strong_edge])))) if np.any(strong_edge) else 0.0

    # Dynamic range & contrast
    p02, p10, p50, p90, p98 = [float(x) for x in np.percentile(roi_luma, [2, 10, 50, 90, 98])]
    luma_std = float(np.std(roi_luma))
    dark_ratio = float(np.mean(roi_luma < 0.25))
    bright_ratio = float(np.mean(roi_luma > 0.85))
    clipped_white = float(np.mean(roi_luma > 0.97))

    # Color harmony, saturation, chroma spill, and 2D hot-pink overlay clutter
    cmax = np.max(roi_rgb, axis=-1)
    cmin = np.min(roi_rgb, axis=-1)
    sat = np.where(cmax > 1e-5, (cmax - cmin) / np.maximum(cmax, 1e-5), 0.0)
    mean_sat = float(np.mean(sat))
    p90_sat = float(np.percentile(sat, 90))
    neon_ratio = float(np.mean((sat > 0.78) & (cmax > 0.75)))

    r_ch, g_ch, b_ch = roi_rgb[..., 0], roi_rgb[..., 1], roi_rgb[..., 2]
    pink_2d = float(np.mean((r_ch > 0.75) & (g_ch < 0.35) & (b_ch > 0.25)))
    green_spill = float(np.mean((g_ch > r_ch + 0.18) & (g_ch > b_ch + 0.14) & (g_ch > 0.45)))
    magenta_spill = float(np.mean((r_ch > g_ch + 0.25) & (b_ch > g_ch + 0.20) & (r_ch > 0.55) & (b_ch > 0.45)))

    # Living periphery richness (unobstructed world pixels OUTSIDE board_rect)
    periph_mask = ~hud_mask
    if not is_closeup and board_rect_ratio > 0.0:
        periph_mask[by0:by1, bx0:bx1] = False
    full_gx = ndimage.sobel(luma, axis=1)
    full_gy = ndimage.sobel(luma, axis=0)
    full_gmag = np.hypot(full_gx, full_gy)
    periph_grad = float(np.mean(full_gmag[periph_mask])) if np.any(periph_mask) else 0.0
    periph_std = float(np.std(luma[periph_mask])) if np.any(periph_mask) else 0.0
    mean_rgb = [round(float(np.mean(roi_rgb[..., i])), 4) for i in range(3)]

    return {
        "file": png_path.name,
        "scenario_id": str(meta.get("scenario_id", png_path.stem)),
        "size": [w, h],
        "skin_id": skin_id,
        "is_draft": is_draft,
        "is_schematic": is_schematic,
        "is_closeup": is_closeup,
        "snap_ok": bool(meta.get("ok", True)),
        "layout_fits": bool(meta.get("layout_fits", True)),
        "non_blank_verified": bool(meta.get("non_blank_verified", True)),
        "snap_defects": list(meta.get("defects", [])),
        "hud": hud_info,
        "board_rect_ratio": round(board_rect_ratio, 4),
        "board_clipped": board_clipped,
        "sharpness": {
            "tenengrad_mean": round(tenengrad_mean, 5),
            "tenengrad_p95": round(tenengrad_p95, 4),
            "laplacian_var": round(lap_var, 5),
            "aliasing_index": round(aliasing_index, 4),
        },
        "contrast": {
            "p02": round(p02, 4),
            "p10": round(p10, 4),
            "p50": round(p50, 4),
            "p90": round(p90, 4),
            "p98": round(p98, 4),
            "dynamic_span": round(p98 - p02, 4),
            "luma_std": round(luma_std, 4),
            "dark_ratio": round(dark_ratio, 4),
            "bright_ratio": round(bright_ratio, 4),
            "clipped_white": round(clipped_white, 4),
        },
        "color": {
            "mean_sat": round(mean_sat, 4),
            "p90_sat": round(p90_sat, 4),
            "neon_ratio": round(neon_ratio, 4),
            "pink_2d_clutter": round(pink_2d, 5),
            "green_spill": round(green_spill, 5),
            "magenta_spill": round(magenta_spill, 5),
            "mean_rgb": mean_rgb,
        },
        "periphery": {
            "periph_grad": round(periph_grad, 4),
            "periph_std": round(periph_std, 4),
        },
    }


# ---------------------------------------------------------------------------
# 4. Deterministic 10-Axis Scoring Engine & Veto Detector
# ---------------------------------------------------------------------------
def compute_deterministic_scores(
    snaps: list[dict[str, Any]],
    assets: dict[str, Any],
    contracts: dict[str, Any],
) -> tuple[dict[str, float], list[dict[str, str]], list[str]]:
    battle_3d = [s for s in snaps if not s["is_draft"] and not s["is_schematic"] and not s["is_closeup"]]
    if not battle_3d:
        battle_3d = [s for s in snaps if not s["is_draft"]] or snaps

    def avg(vals: list[float], default: float = 0.0) -> float:
        return float(np.mean(vals)) if vals else default

    unobstructed = avg([s["hud"]["unobstructed_viewport_ratio"] for s in battle_3d], 0.5)
    board_ratio = avg([s["board_rect_ratio"] for s in battle_3d], 0.35)
    any_clipped = any(s["board_clipped"] for s in battle_3d)
    top_rows = avg([float(s["hud"]["top_row_count"]) for s in battle_3d], 2.0)
    top_width = avg([float(s["hud"].get("top_width_ratio", 0.98)) for s in battle_3d], 0.98)
    right_area = avg([s["hud"]["right_area_ratio"] for s in battle_3d], 0.12)
    right_empty = avg([s["hud"]["right_empty_ratio"] for s in battle_3d], 0.70)
    bot_width = avg([s["hud"]["bottom_width_ratio"] for s in battle_3d], 0.98)

    tenengrad = avg([s["sharpness"]["tenengrad_mean"] for s in battle_3d], 0.18)
    lap_var = avg([s["sharpness"]["laplacian_var"] for s in battle_3d], 0.015)

    p02 = avg([s["contrast"]["p02"] for s in battle_3d], 0.19)
    p98 = avg([s["contrast"]["p98"] for s in battle_3d], 0.90)
    dyn_span = avg([s["contrast"]["dynamic_span"] for s in battle_3d], 0.70)
    luma_std = avg([s["contrast"]["luma_std"] for s in battle_3d], 0.18)
    dark_ratio = avg([s["contrast"]["dark_ratio"] for s in battle_3d], 0.04)
    clipped_white = avg([s["contrast"]["clipped_white"] for s in battle_3d], 0.0)

    mean_sat = avg([s["color"]["mean_sat"] for s in battle_3d], 0.35)
    neon_ratio = avg([s["color"]["neon_ratio"] for s in battle_3d], 0.004)
    pink_2d = avg([s["color"]["pink_2d_clutter"] for s in battle_3d], 0.008)

    periph_grad = avg([s["periphery"]["periph_grad"] for s in battle_3d], 0.15)
    periph_std = avg([s["periphery"]["periph_std"] for s in battle_3d], 0.13)

    # Cross-biome distinctness (pairwise RGB distance across distinct scenarios)
    biome_rgbs = [np.array(s["color"]["mean_rgb"], dtype=np.float32) for s in battle_3d]
    dists: list[float] = []
    for i in range(len(biome_rgbs)):
        for j in range(i + 1, len(biome_rgbs)):
            dists.append(float(np.linalg.norm(biome_rgbs[i] - biome_rgbs[j])))
    biome_distinct = float(np.mean(dists)) if dists else 0.10

    defects: list[dict[str, str]] = []
    vetoes: list[str] = []

    # --- Axis 1: Viewport World Dominance & Framing ---
    # 56.7% -> ~3.6, 72% -> ~8.2, 78%+ -> ~9.5+
    s1_vp = 2.0 + 6.5 * ramp(unobstructed, 0.50, 0.76) + 1.5 * ramp(unobstructed, 0.76, 0.84)
    s1_board = 4.0 + 6.0 * ramp(board_ratio, 0.34, 0.50)
    s1_top = 10.0 if top_rows <= 1.05 else 4.5
    s1_clip_pen = 1.2 if any_clipped else 0.0
    a1 = clamp(0.55 * s1_vp + 0.25 * s1_board + 0.20 * s1_top - s1_clip_pen)
    if unobstructed < 0.70:
        vetoes.append(f"V1: Unobstructed 3D viewport is {unobstructed*100:.1f}% (< 70.0% hard floor; target >= 72.0%)")
        defects.append({
            "axis": "1_viewport_dominance",
            "owner": "@hud-director",
            "issue": f"HUD chrome consumes {(1-unobstructed)*100:.1f}% of viewport (unobstructed={unobstructed*100:.1f}%, target >=72%). Replace dual top bars & wall-to-wall sidebars with floating cards.",
        })
    if any_clipped:
        defects.append({
            "axis": "1_viewport_dominance",
            "owner": "@world-architect",
            "issue": "Battlefield board_rect extends behind top/bottom HUD chrome; adjust camera fit & safe_rect framing.",
        })

    # --- Axis 2: Retina Sharpness & Texel Fidelity ---
    mat_1k_frac = assets["materials_1024_plus"] / max(1, assets["materials_total"])
    hb_1k_frac = assets["heroes_boss_1000_plus"] / max(1, assets["heroes_boss_total"])
    u_900_frac = assets["units_900_plus"] / max(1, assets["units_total"])
    mip_frac = assets["import_mipmaps_ok"] / max(1, assets["import_total"])
    comp_frac = assets["import_compress_ok"] / max(1, assets["import_total"])
    nrm_frac = assets["import_normal_flag_ok"] / max(1, assets["import_normal_total"]) if assets["import_normal_total"] else 1.0
    halo_max = assets["max_unit_chroma_halo"]
    s2_cv = 5.0 + 3.0 * ramp(tenengrad, 0.16, 0.28) + 2.0 * ramp(lap_var, 0.014, 0.028)
    s2_assets = 10.0 * (0.35 * mat_1k_frac + 0.30 * hb_1k_frac + 0.15 * u_900_frac + 0.20 * (0.4 * mip_frac + 0.3 * comp_frac + 0.3 * nrm_frac))
    s2_halo_pen = 3.5 * ramp(halo_max, 0.002, 0.015)
    a2 = clamp(0.65 * s2_assets + 0.35 * s2_cv - s2_halo_pen)
    if assets["material_min_dim"] < 1024:
        vetoes.append(f"V3: Material minimum resolution is {assets['material_min_dim']}px (< 1024px)")
        defects.append({
            "axis": "2_retina_sharpness",
            "owner": "@asset-artisan",
            "issue": f"Materials are {assets['material_min_dim']}px ({assets['materials_1024_plus']}/{assets['materials_total']} >= 1024px); upgrade all 10 PBR materials to 1024x1024.",
        })
    if hb_1k_frac < 1.0:
        defects.append({
            "axis": "2_retina_sharpness",
            "owner": "@asset-artisan",
            "issue": f"Only {assets['heroes_boss_1000_plus']}/{assets['heroes_boss_total']} Hero/Boss figurines reach >=1000px (median unit={assets['unit_median_max_dim']}px); regenerate heroes & boss at 2K -> 1024-1280px.",
        })
    if halo_max > 0.005:
        vetoes.append(f"V5: Unit silhouette chroma halo={halo_max:.4f} (> 0.005)")

    # --- Axis 3: Sculptural 3D Architecture & Zero Programmer Primitives ---
    prop_frac = len(assets["required_props_present"]) / len(REQUIRED_PROPS)
    hdmat_frac = len(assets["required_hd_materials_present"]) / len(REQUIRED_HD_MATERIALS)
    arch_checks = [
        contracts["rig_supports_bespoke_props"],
        contracts["terrain_recessed_water"],
        contracts["terrain_oil_lacquer"],
        contracts["terrain_3d_clouds"],
        contracts["shader_cardstock_tile_variation"],
    ]
    arch_frac = sum(1 for x in arch_checks if x) / len(arch_checks)
    a3 = clamp(1.5 + 3.5 * prop_frac + 2.0 * hdmat_frac + 3.0 * arch_frac)
    if assets["required_props_missing"]:
        vetoes.append(f"V2: Missing bespoke 2K prop figurines: {', '.join(assets['required_props_missing'])}")
        defects.append({
            "axis": "3_sculptural_architecture",
            "owner": "@asset-artisan",
            "issue": f"Missing bespoke props ({', '.join(assets['required_props_missing'])}) and HD materials ({', '.join(assets['required_hd_materials_missing'])}).",
        })
    if arch_frac < 0.8:
        defects.append({
            "axis": "3_sculptural_architecture",
            "owner": "@world-architect",
            "issue": "Upgrade terrain to recessed stone-rimmed waterways, lacquer oil (no hockey pucks), 3D billowing clouds, and per-tile weathering variation.",
        })

    # --- Axis 4: Volumetric Lighting, God Rays & True PBR ---
    rough_frac = assets["materials_roughness"] / max(1, assets["materials_total"])
    pbr_checks = [
        contracts["stage_volumetric_fog"],
        contracts["stage_ssao_ssil"],
        contracts["stage_god_rays"],
        contracts["stage_practical_lights"],
        contracts["shader_cardstock_roughness_map"],
        contracts["vpack_roughness_api"],
    ]
    pbr_frac = sum(1 for x in pbr_checks if x) / len(pbr_checks)
    # Contrast CV: reward deep shadows (p02<=0.14), healthy dark mass (0.07..0.34), strong dynamic span (>=0.76), good std (>=0.20)
    s4_shadow = 1.0 - ramp(p02, 0.11, 0.21)
    s4_dark_mass = ramp(dark_ratio, 0.03, 0.11) * (1.0 - ramp(dark_ratio, 0.36, 0.55))
    s4_span = ramp(dyn_span, 0.62, 0.80)
    s4_std = ramp(luma_std, 0.16, 0.23)
    s4_sat = 1.0 - ramp(neon_ratio, 0.012, 0.04) - 0.5 * ramp(abs(mean_sat - 0.34), 0.18, 0.35)
    s4_clip = 1.0 - ramp(clipped_white, 0.025, 0.08)
    s4_cv = 10.0 * clamp(0.26 * s4_shadow + 0.22 * s4_dark_mass + 0.22 * s4_span + 0.15 * s4_std + 0.10 * s4_sat + 0.05 * s4_clip, 0.0, 1.0)
    s4_tech = 10.0 * (0.35 * rough_frac + 0.65 * pbr_frac)
    a4 = clamp(0.45 * s4_cv + 0.55 * s4_tech)
    if rough_frac < 1.0:
        vetoes.append(f"V3: Material roughness maps present on {assets['materials_roughness']}/{assets['materials_total']} materials (need 100%)")
        defects.append({
            "axis": "4_volumetric_lighting_pbr",
            "owner": "@asset-artisan",
            "issue": f"Generate physically calibrated _r.png roughness maps for all materials (currently {assets['materials_roughness']}/{assets['materials_total']}).",
        })
    if pbr_frac < 0.8 or p02 > 0.15:
        defects.append({
            "axis": "4_volumetric_lighting_pbr",
            "owner": "@world-architect",
            "issue": f"Lighting reads flat/overcast (p02={p02:.3f}, dark={dark_ratio*100:.1f}%, std={luma_std:.3f}). Enable Volumetric Fog, 3D god-ray sunbeams, SSAO+SSIL, practical OmniLight3Ds & deeper sunlit ACES contrast.",
        })

    # --- Axis 5: Figurine Depth Relief & Contact Shadow Integration ---
    depth_frac = assets["units_depth"] / max(1, assets["units_total"])
    back_depth_frac = assets["hero_back_depth"] / max(1, assets["hero_total"])
    fig_checks = [
        contracts["vpack_depth_api"],
        contracts["shader_unit_parallax_depth"],
        contracts["shader_unit_no_alpha_scissor"],
        contracts["rig_contact_shadow_disc"],
    ]
    fig_frac = sum(1 for x in fig_checks if x) / len(fig_checks)
    a5 = clamp(1.5 + 3.5 * depth_frac + 1.0 * back_depth_frac + 4.0 * fig_frac)
    if depth_frac < 0.9:
        defects.append({
            "axis": "5_figurine_depth_grounding",
            "owner": "@asset-artisan",
            "issue": f"Depth relief maps (_d.png) present on only {assets['units_depth']}/{assets['units_total']} units; generate smooth sculptural depth maps & expose EWVisualPack.get_depth_texture().",
        })
    if not contracts["shader_unit_parallax_depth"] or not contracts["rig_contact_shadow_disc"]:
        defects.append({
            "axis": "5_figurine_depth_grounding",
            "owner": "@world-architect",
            "issue": "Add depth-map 2.5D parallax occlusion relief in papercraft_unit_3d.gdshader + grounded dark contact-shadow disc beneath every figurine's feet.",
        })

    # --- Axis 6: Diegetic Minimalist AAA HUD Craft ---
    # Reward single top row AND split floating top capsules (top_width < 0.85 lets sky breathe to top edge!)
    s6_top = (10.0 - 1.2 * ramp(top_width, 0.80, 0.98)) if (top_rows <= 1.05 and contracts["hud_single_top_bar"]) else 3.5
    s6_right = 10.0 * (1.0 - ramp(right_area, 0.045, 0.115)) * (1.0 - 0.55 * ramp(right_empty, 0.35, 0.72))
    s6_bot = 10.0 * (1.0 - 0.7 * ramp(bot_width, 0.55, 0.94))
    s6_draft = 10.0 if contracts["draft_elevated_tarot"] else 5.5
    s6_fit = 10.0 if all(s["layout_fits"] and not s["snap_defects"] for s in snaps) else 3.0
    a6 = clamp(0.28 * s6_top + 0.26 * s6_right + 0.18 * s6_bot + 0.14 * s6_draft + 0.14 * s6_fit)
    if top_rows > 1.05 or right_area > 0.09:
        defects.append({
            "axis": "6_minimalist_aaa_hud",
            "owner": "@hud-director",
            "issue": f"Dual top bars ({top_rows:.0f} rows) + bloated RightSidebar ({right_area*100:.1f}% screen, {right_empty*100:.0f}% empty whitespace) + full-width bottom bar ({bot_width*100:.0f}%). Refactor into translucent floating vellum ribbon, compact top-right card & centered bottom pill dock.",
        })

    # --- Axis 7: 3D Diegetic Telegraphs & Non-Occluding Unit Plates ---
    s7_pink = 10.0 * (1.0 - ramp(pink_2d, 0.0022, 0.0075))
    s7_3d = 10.0 if contracts["telegraph_3d_arcs"] else 2.0
    s7_ov = 10.0 if contracts["overlay_no_thick_straight_skewers"] else 2.5
    a7 = clamp(0.40 * s7_pink + 0.35 * s7_3d + 0.25 * s7_ov)
    if pink_2d > 0.0035:
        vetoes.append(f"V4: Heavy 2D hot-pink overlay clutter={pink_2d:.4f} (> 0.0035 threshold)")
        defects.append({
            "axis": "7_diegetic_telegraphs",
            "owner": "@hud-director",
            "issue": f"2D hot-pink arrows & solid boxes cover {pink_2d*100:.2f}% of battlefield ROI and occlude unit faces. Replace with non-occluding plinth HP pips, compact shoulder diamonds & tapered translucent curves.",
        })
    if not contracts["telegraph_3d_arcs"]:
        defects.append({
            "axis": "7_diegetic_telegraphs",
            "owner": "@world-architect",
            "issue": "Render elevated 3D parabolic/Bezier enemy intent trajectory arcs & crisp ground target runes inside 3D world space.",
        })

    # --- Axis 8: Cinematic Camera, Orbit/Zoom & Tactile Game Feel ---
    cam_checks = [
        contracts["stage_camera_orbit_api"],
        contracts["stage_focus_tile_api"],
        contracts["skin_camera_orbit_wiring"],
        contracts["skin_zoom_controls"],
        contracts["skin_retina_ssaa"],
    ]
    cam_frac = sum(1 for x in cam_checks if x) / len(cam_checks)
    s8_frame = 4.0 + 6.0 * ramp(board_ratio, 0.35, 0.48) - (1.5 if any_clipped else 0.0)
    a8 = clamp(0.70 * (10.0 * cam_frac) + 0.30 * clamp(s8_frame))
    if not contracts["stage_camera_orbit_api"] or not contracts["skin_camera_orbit_wiring"]:
        defects.append({
            "axis": "8_camera_game_feel",
            "owner": "@world-architect",
            "issue": "Implement critically-damped set_camera_orbit(yaw_offset_deg, zoom_factor) & set_focus_tile(coord) in EWDioramaStage and wire orbit/zoom input in EWDioramaSkin/BoardView (@hud-director).",
        })

    # --- Axis 9: Bespoke Biome Storytelling & Living Periphery ---
    s9_periph = 3.0 + 4.0 * ramp(periph_grad, 0.14, 0.24) + 3.0 * ramp(periph_std, 0.12, 0.21)
    s9_biome = 5.0 + 5.0 * ramp(biome_distinct, 0.08, 0.22)
    s9_arch = 10.0 if contracts["stage_biome_setpieces"] else 2.5
    a9 = clamp(0.35 * s9_periph + 0.20 * s9_biome + 0.45 * s9_arch)
    if not contracts["stage_biome_setpieces"]:
        defects.append({
            "axis": "9_biome_periphery",
            "owner": "@world-architect",
            "issue": f"Sterile bare wood tabletop surrounding the island (periph_std={periph_std:.3f}) + copy-pasted 3-pillar arch across all biomes. Build tiered stone sanctuary, Temperate waterfall+trees, Arid/Boss molten slag+astrolabe rings, Frost crystal spires+shrine gates.",
        })

    # --- Axis 10: Zero-Regression Deterministic Engineering & 60fps Forward+ ---
    all_snaps_ok = all(s["snap_ok"] and s["layout_fits"] and s["non_blank_verified"] and not s["snap_defects"] for s in snaps)
    eng_checks = [
        contracts["core_diff_empty"],
        contracts["repo_check_ok"],
        contracts["stage_headless_guarded"],
        all_snaps_ok,
    ]
    a10 = clamp(10.0 * (sum(1 for x in eng_checks if x) / len(eng_checks)))
    if not contracts["core_diff_empty"]:
        vetoes.append(f"V6: Forbidden core/ modification detected: {contracts['core_diff_files']}")
    if not contracts["repo_check_ok"]:
        vetoes.append(f"V6: repo_check.py failed with {contracts['repo_check_errors']} errors")
    if not all_snaps_ok:
        vetoes.append("V6: One or more snapshots reported layout defects or blank frames")

    scores = {
        "1_viewport_dominance": round(a1, 2),
        "2_retina_sharpness": round(a2, 2),
        "3_sculptural_architecture": round(a3, 2),
        "4_volumetric_lighting_pbr": round(a4, 2),
        "5_figurine_depth_grounding": round(a5, 2),
        "6_minimalist_aaa_hud": round(a6, 2),
        "7_diegetic_telegraphs": round(a7, 2),
        "8_camera_game_feel": round(a8, 2),
        "9_biome_periphery": round(a9, 2),
        "10_deterministic_engineering": round(a10, 2),
    }
    return scores, defects, vetoes


# ---------------------------------------------------------------------------
# 5. Optional Live Multimodal Gemini Vision Critic (--vision)
# ---------------------------------------------------------------------------
def _select_vision_images(png_paths: list[Path], max_images: int = 5) -> list[Path]:
    priority_keys = ("aqueduct", "boss", "frost", "gale", "arid", "oil_bridge", "draft", "closeup")
    chosen: list[Path] = []
    used: set[Path] = set()
    for kw in priority_keys:
        for p in png_paths:
            if p not in used and kw in p.stem.lower():
                chosen.append(p)
                used.add(p)
                break
        if len(chosen) >= max_images:
            break
    for p in png_paths:
        if p not in used and len(chosen) < max_images:
            chosen.append(p)
            used.add(p)
    return chosen


def _encode_png_jpeg_b64(png_path: Path, max_w: int = 1440) -> tuple[str, str]:
    with Image.open(png_path) as im:
        im = im.convert("RGB")
        if im.width > max_w:
            nh = int(round(im.height * (max_w / float(im.width))))
            im = im.resize((max_w, nh), Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        im.save(buf, format="JPEG", quality=88)
        return base64.b64encode(buf.getvalue()).decode("ascii"), "image/jpeg"


def run_vision_critic(
    png_paths: list[Path],
    api_key: str,
    model: str,
    det_scores: dict[str, float],
    summary_metrics: dict[str, Any],
) -> dict[str, Any]:
    selected = _select_vision_images(png_paths, max_images=5)
    parts: list[dict[str, Any]] = []
    file_list = [p.name for p in selected]

    prompt = (
        "You are a ruthless AAA Art Director & Graphics Critic judging ELEMENT WARS v5 screenshots "
        "(a Godot 4.7 Forward+ sunlit 3D Japanese papercraft tactical diorama) against a 2050 museum-grade "
        "standard (*Fantasian* x *Triangle Strategy* x *Metaphor: ReFantazio*). DO NOT flatter or inflate scores! "
        "A dated 2005 build with dual sidebars, N64 cone/hockey-puck primitives, flat overcast lighting, bare wood table, "
        "or MS-Paint pink arrows covering unit faces MUST score 3.0-5.8 on affected axes. Only truly breathtaking AAA "
        "craft deserves >= 8.5. For 6_minimalist_aaa_hud, REWARD sleek translucent smoked-obsidian / espresso-indigo "
        "glass-and-gold floating HUD capsules (split top capsules, auto-collapsed idle right inspector pill, compact "
        "1-line threat chips, centered bottom pill dock) over the sunlit 3D miniature world, paired with warm museum-ivory "
        "and gold Tarot cards in draft_tarot.png; PENALIZE edge-to-edge solid beige desktop toolbars or blank sidebars. "
        "For 10_deterministic_engineering, judge ONLY visible rendering/layout glitches "
        "(missing/pink textures, broken shaders, z-fighting, clipped/overlapping UI text, blank viewports); do NOT "
        "re-penalize general art direction from axes 1-9.\n\n"
        f"Screenshots attached in order: {json.dumps(file_list)}\n"
        f"Measured telemetry context: {json.dumps(summary_metrics)}\n"
        f"Deterministic subsystem scores (for context only, judge pixels independently): {json.dumps(det_scores)}\n\n"
        "Return STRICT JSON matching this exact schema:\n"
        "{\n"
        '  "axes": {\n'
        '    "1_viewport_dominance": {"score": 0.0, "verdict": "..."},\n'
        '    "2_retina_sharpness": {"score": 0.0, "verdict": "..."},\n'
        '    "3_sculptural_architecture": {"score": 0.0, "verdict": "..."},\n'
        '    "4_volumetric_lighting_pbr": {"score": 0.0, "verdict": "..."},\n'
        '    "5_figurine_depth_grounding": {"score": 0.0, "verdict": "..."},\n'
        '    "6_minimalist_aaa_hud": {"score": 0.0, "verdict": "..."},\n'
        '    "7_diegetic_telegraphs": {"score": 0.0, "verdict": "..."},\n'
        '    "8_camera_game_feel": {"score": 0.0, "verdict": "..."},\n'
        '    "9_biome_periphery": {"score": 0.0, "verdict": "..."},\n'
        '    "10_deterministic_engineering": {"score": 0.0, "verdict": "..."}\n'
        "  },\n"
        '  "overall_critique": "2-3 ruthless sentences summarizing biggest visual gaps",\n'
        '  "defects": [\n'
        '    {"file": "name.png", "axis": "3_sculptural_architecture", "coords": [800, 450], "severity": "critical|major|minor", "owner": "@world-architect|@hud-director|@asset-artisan", "issue": "exact visual defect"}\n'
        "  ]\n"
        "}"
    )
    parts.append({"text": prompt})
    for p in selected:
        b64, mime = _encode_png_jpeg_b64(p)
        parts.append({"text": f"[IMAGE: {p.name}]"})
        parts.append({"inline_data": {"mime_type": mime, "data": b64}})

    payload = {
        "contents": [{"role": "user", "parts": parts}],
        "generationConfig": {
            "temperature": 0.15,
            "responseMimeType": "application/json",
        },
    }
    body = json.dumps(payload).encode("utf-8")

    models_to_try = [model] + ([FALLBACK_VISION_MODEL] if model != FALLBACK_VISION_MODEL else [])
    last_err = ""
    for m_name in models_to_try:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{m_name}:generateContent?key={api_key}"
        req = urllib.request.Request(url, data=body, headers={"Content-Type": "application/json"}, method="POST")
        try:
            with urllib.request.urlopen(req, timeout=90) as resp:
                raw = json.loads(resp.read().decode("utf-8"))
            cands = raw.get("candidates", [])
            if not cands:
                last_err = f"Empty candidates from {m_name}"
                continue
            text = ""
            for pt in cands[0].get("content", {}).get("parts", []):
                if isinstance(pt, dict) and pt.get("text"):
                    text += str(pt["text"])
            parsed = json.loads(text)
            parsed["model_used"] = m_name
            parsed["images_evaluated"] = file_list
            return {"ok": True, "result": parsed}
        except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
            last_err = f"{m_name}: {type(exc).__name__}: {exc}"
            continue
    return {"ok": False, "error": last_err}


# ---------------------------------------------------------------------------
# 6. CLI Entrypoint & Report Rendering
# ---------------------------------------------------------------------------
def format_human_report(report: dict[str, Any]) -> str:
    lines: list[str] = []
    verdict = "PASS" if report["passed"] else "FAIL"
    lines.append("=" * 78)
    lines.append(
        f"ELEMENT WARS v5 — NEXT-GEN VISUAL CRITIC   [{verdict}]   "
        f"{report['composite_score']:.1f} / 100.0  (gate >= {report['min_score']:.1f}, floor >= {report['min_axis']:.1f})"
    )
    lines.append("=" * 78)
    lines.append(
        f"Snaps evaluated: {report['snap_count']} | Mode: {'CV + Assets + Gemini Vision' if report['vision_used'] else 'Deterministic CV + Assets + Contracts'}"
    )
    sm = report["summary_metrics"]
    lines.append(
        f"Viewport unobstructed: {sm['unobstructed_viewport_pct']:.1f}% | Board framing: {sm['board_rect_pct']:.1f}% | "
        f"Luma p02={sm['luma_p02']:.3f} std={sm['luma_std']:.3f} | 2D pink clutter: {sm['pink_2d_pct']:.2f}% | "
        f"Periphery std: {sm['periph_std']:.3f}"
    )
    a = report["assets"]
    lines.append(
        f"Assets: materials>=1024px {a['materials_1024_plus']}/{a['materials_total']} "
        f"(roughness {a['materials_roughness']}/{a['materials_total']}), "
        f"units>=1000px {a['units_1000_plus']}/{a['units_total']} "
        f"(depth {a['units_depth']}/{a['units_total']}), "
        f"bespoke props {len(a['required_props_present'])}/{len(REQUIRED_PROPS)}, "
        f"mipmaps {a['import_mipmaps_ok']}/{a['import_total']}"
    )
    lines.append("-" * 78)
    lines.append(f"{'Axis':<46} {'Det':>6} {'Vis':>6} {'Final':>7} {'Status':>8}")
    lines.append("-" * 78)
    for key, title in AXIS_META:
        row = report["axes"][key]
        vis_s = f"{row['vision']:.1f}" if row["vision"] is not None else "  --"
        st = "PASS" if row["passed"] else "FAIL"
        lines.append(f"{title:<46} {row['deterministic']:>6.1f} {vis_s:>6} {row['final']:>7.1f} {st:>8}")
    lines.append("-" * 78)

    if report["vetoes"]:
        lines.append("HARD VETOES:")
        for v in report["vetoes"]:
            lines.append(f"  [VETO] {v}")

    if report["vision_overall"]:
        lines.append("VISION CRITIC SUMMARY:")
        lines.append(f"  {report['vision_overall']}")

    if report["defects"]:
        lines.append(f"TOP ACTIONABLE DEFECTS ({len(report['defects'])}):")
        for d in report["defects"][:20]:
            coord_s = f" @{d['coords']}" if d.get("coords") else ""
            file_s = f" [{d['file']}]" if d.get("file") else ""
            lines.append(f"  - ({d.get('owner', '@all')}) [{d.get('axis', '')}]{file_s}{coord_s}: {d.get('issue', '')}")
    lines.append("=" * 78)
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="ELEMENT WARS v5 Next-Gen Visual & Game-Feel Critic")
    parser.add_argument("--snaps-dir", required=True, help="Directory containing .png screenshots and optional matching .json snap telemetry")
    parser.add_argument("--repo-root", default=str(DEFAULT_REPO_ROOT), help="Repository root containing godot/ and tools/")
    parser.add_argument("--min-score", type=float, default=90.0, help="Minimum composite score (0-100) to exit 0")
    parser.add_argument("--min-axis", type=float, default=8.0, help="Minimum individual axis score (0-10) to exit 0")
    parser.add_argument("--vision", action="store_true", help="Enable live Gemini Multimodal Vision Critic (requires GEMINI_API_KEY)")
    parser.add_argument("--vision-model", default=DEFAULT_VISION_MODEL, help="Gemini model for --vision mode")
    parser.add_argument("--skip-repo-audit", action="store_true", help="Skip running tools/repo_check.py")
    parser.add_argument("--json", action="store_true", dest="as_json", help="Print pure JSON report to stdout")
    parser.add_argument("--out", default="", help="Optional path to save full JSON report")
    args = parser.parse_args()

    snaps_dir = Path(args.snaps_dir).resolve()
    repo_root = Path(args.repo_root).resolve()
    if not snaps_dir.exists() or not snaps_dir.is_dir():
        print(json.dumps({"ok": False, "error": f"snaps-dir not found: {snaps_dir}"}), file=sys.stderr)
        return 2

    png_paths = sorted(p for p in snaps_dir.glob("*.png") if not p.name.startswith("."))
    if not png_paths:
        print(json.dumps({"ok": False, "error": f"No .png files found in {snaps_dir}"}), file=sys.stderr)
        return 2

    snaps = [analyze_screenshot(p, p.with_suffix(".json") if p.with_suffix(".json").exists() else None) for p in png_paths]
    assets = audit_assets(repo_root)
    contracts = audit_repo_contracts(repo_root, run_repo_check=not args.skip_repo_audit)
    det_scores, det_defects, vetoes = compute_deterministic_scores(snaps, assets, contracts)

    battle_3d = [s for s in snaps if not s["is_draft"] and not s["is_schematic"] and not s["is_closeup"]] or snaps
    summary_metrics = {
        "unobstructed_viewport_pct": round(float(np.mean([s["hud"]["unobstructed_viewport_ratio"] for s in battle_3d])) * 100.0, 2),
        "board_rect_pct": round(float(np.mean([s["board_rect_ratio"] for s in battle_3d])) * 100.0, 2),
        "luma_p02": round(float(np.mean([s["contrast"]["p02"] for s in battle_3d])), 4),
        "luma_p98": round(float(np.mean([s["contrast"]["p98"] for s in battle_3d])), 4),
        "luma_std": round(float(np.mean([s["contrast"]["luma_std"] for s in battle_3d])), 4),
        "dark_ratio_pct": round(float(np.mean([s["contrast"]["dark_ratio"] for s in battle_3d])) * 100.0, 2),
        "pink_2d_pct": round(float(np.mean([s["color"]["pink_2d_clutter"] for s in battle_3d])) * 100.0, 3),
        "periph_std": round(float(np.mean([s["periphery"]["periph_std"] for s in battle_3d])), 4),
        "tenengrad_mean": round(float(np.mean([s["sharpness"]["tenengrad_mean"] for s in battle_3d])), 5),
    }

    vision_used = False
    vision_error = ""
    vision_overall = ""
    vision_model_used = ""
    vision_axes: dict[str, dict[str, Any]] = {}
    vision_defects: list[dict[str, Any]] = []

    if args.vision:
        api_key = load_api_key(repo_root)
        if not api_key:
            vision_error = "GEMINI_API_KEY not found in environment or .env"
        else:
            vres = run_vision_critic(png_paths, api_key, args.vision_model, det_scores, summary_metrics)
            if vres.get("ok"):
                vision_used = True
                vr = vres["result"]
                vision_model_used = str(vr.get("model_used", args.vision_model))
                vision_overall = str(vr.get("overall_critique", ""))
                vision_axes = vr.get("axes", {}) if isinstance(vr.get("axes"), dict) else {}
                raw_vd = vr.get("defects", [])
                if isinstance(raw_vd, list):
                    vision_defects = [d for d in raw_vd if isinstance(d, dict)]
            else:
                vision_error = str(vres.get("error", "Unknown Gemini Vision error"))

    axes_report: dict[str, dict[str, Any]] = {}
    all_axes_pass = True
    for key, title in AXIS_META:
        ds = det_scores[key]
        vs: float | None = None
        v_note = ""
        if vision_used and key in vision_axes and isinstance(vision_axes[key], dict):
            try:
                vs = round(clamp(float(vision_axes[key].get("score", ds))), 2)
                v_note = str(vision_axes[key].get("verdict", ""))
            except Exception:
                vs = None
        if vs is not None:
            w_det = 0.75 if key == "10_deterministic_engineering" else 0.45
            final_s = round(w_det * ds + (1.0 - w_det) * vs, 2)
        else:
            final_s = ds
        axis_ok = (final_s >= args.min_axis) and (ds >= args.min_axis - 0.5) and (
            vs is None or key == "10_deterministic_engineering" or vs >= args.min_axis
        )
        if not axis_ok:
            all_axes_pass = False
        axes_report[key] = {
            "title": title,
            "deterministic": ds,
            "vision": vs,
            "final": final_s,
            "passed": axis_ok,
            "vision_verdict": v_note,
        }

    composite = round(sum(axes_report[k]["final"] for k, _ in AXIS_META), 2)
    passed = (composite >= args.min_score) and all_axes_pass and (len(vetoes) == 0)

    combined_defects: list[dict[str, Any]] = []
    combined_defects.extend(vision_defects)
    combined_defects.extend(det_defects)

    report: dict[str, Any] = {
        "ok": True,
        "passed": passed,
        "composite_score": composite,
        "min_score": args.min_score,
        "min_axis": args.min_axis,
        "snap_count": len(snaps),
        "vision_used": vision_used,
        "vision_model": vision_model_used,
        "vision_error": vision_error,
        "vision_overall": vision_overall,
        "vetoes": vetoes,
        "summary_metrics": summary_metrics,
        "axes": axes_report,
        "defects": combined_defects,
        "assets": assets,
        "contracts": contracts,
        "snapshots": snaps,
    }

    if args.out:
        out_path = Path(args.out)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    if args.as_json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(format_human_report(report))

    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
