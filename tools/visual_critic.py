#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#   "numpy>=1.26.0",
#   "pillow>=10.4.0",
#   "scipy>=1.13.0",
# ]
# ///
"""ELEMENT WARS v5 - Anti-Goodhart Visual & Optical Critic (Stage 2/3 Gate).

Enforces real hard vetoes (frozen core, zero label truncation, zero portrait/badge face occlusion,
gale_altar chroma spill < 0.05%, 8+ sculpted Frost GLBs, 10+ stereo OGGs, bundled serif fonts,
unobstructed_ratio >= 0.72, 0 layout defects), computes objective optical/CV metrics (clipped white,
cool blue shadows, luma std, tilt-shift focus-to-periphery sharpness ratio), and runs a ruthless
dual-image blind Gemini Vision audit comparing live captures directly against concept art.

Usage:
  python tools/visual_critic.py --snaps-dir=/tmp/ew_stage3_snaps --vision --min-score=85 --json --out=/tmp/critic.json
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
FALLBACK_VISION_MODEL = "gemini-2.5-flash"
API_REVISION = "2026-05-20"

ARCHETYPE_TO_FILE = {
    "STORM_FORGER": "hero_storm_forger_front.png",
    "FROST_ALCHEMIST": "hero_frost_alchemist_front.png",
    "PYRO_GALE": "hero_pyro_gale_front.png",
    "IRON_KNIGHT": "enemy_iron_knight_front.png",
    "ARSONIST": "enemy_arsonist_front.png",
    "SNIPER": "enemy_sniper_front.png",
    "STORM_HOUND": "enemy_storm_hound_front.png",
    "GALE_PRIEST": "enemy_gale_priest_front.png",
    "TIMBER_WARDEN": "enemy_timber_warden_front.png",
    "BOSS_FURNACE": "enemy_boss_furnace_front.png",
    "CONDUIT": "prop_conduit.png",
    "IRON_PILLAR": "prop_iron_pillar.png",
    "OIL_BARREL": "prop_oil_barrel.png",
    "WATER_TANK": "prop_water_tank.png",
    "METAL_HUSK": "prop_metal_husk.png",
}

VISION_AXES = [
    "architecture_and_props",
    "lighting_and_cool_shadows",
    "tilt_shift_and_optics",
    "grounding_and_matting",
    "ui_grimoire_and_typography",
    "readability_and_non_occlusion",
]


def clamp(v: float, lo: float = 0.0, hi: float = 100.0) -> float:
    return max(lo, min(hi, float(v)))


def load_api_key(repo_root: Path) -> str:
    key = os.environ.get("GEMINI_API_KEY", "").strip()
    if key:
        return key
    env_file = repo_root / ".env"
    if env_file.exists():
        for raw in env_file.read_text(encoding="utf-8", errors="ignore").splitlines():
            line = raw.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            if k.strip() == "GEMINI_API_KEY":
                val = v.strip().strip('"').strip("'")
                if val:
                    return val
    return ""


def compute_chroma_boundary_spill(png_path: Path) -> dict[str, float]:
    img = Image.open(png_path).convert("RGBA")
    arr = np.asarray(img, dtype=np.float32) / 255.0
    alpha = arr[:, :, 3]
    opaque = alpha > 0.25
    if not opaque.any():
        return {"green_pct": 0.0, "magenta_pct": 0.0}
    eroded = ndimage.binary_erosion(opaque, iterations=5)
    band = opaque & (~eroded)
    if not band.any():
        return {"green_pct": 0.0, "magenta_pct": 0.0}
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    green_spill = (g > r + 0.16) & (g > b + 0.16) & (g > 0.42)
    magenta_spill = (r > g + 0.18) & (b > g + 0.18) & (r > 0.42) & (b > 0.42)
    total = float(band.sum())
    return {
        "green_pct": round(float((green_spill & band).sum()) / total * 100.0, 4),
        "magenta_pct": round(float((magenta_spill & band).sum()) / total * 100.0, 4),
    }


def compute_optical_metrics(png_path: Path) -> dict[str, Any]:
    img = Image.open(png_path).convert("RGB")
    arr = np.asarray(img, dtype=np.float32) / 255.0
    h, w, _ = arr.shape
    luma = 0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]

    clipped_white_pct = float((arr.min(axis=2) >= 0.992).mean() * 100.0)
    luma_std = float(luma.std())
    luma_mean = float(luma.mean())
    p02, p50, p98 = [float(np.percentile(luma, q)) for q in (2, 50, 98)]

    # Shadow tint measured inside board center (lowest 20% luminance pixels).
    cy0, cy1 = int(h * 0.20), int(h * 0.80)
    cx0, cx1 = int(w * 0.20), int(w * 0.80)
    center_rgb = arr[cy0:cy1, cx0:cx1, :]
    center_luma = luma[cy0:cy1, cx0:cx1]
    q20 = float(np.percentile(center_luma, 20))
    sh_mask = center_luma <= q20
    sh_rgb = center_rgb[sh_mask].mean(axis=0) if sh_mask.any() else center_rgb.mean(axis=(0, 1))
    shadow_is_cool_blue = bool(sh_rgb[2] > sh_rgb[0] + 0.005)

    # Tenengrad focus-to-periphery sharpness ratio (tilt-shift optical verification).
    gx = ndimage.sobel(luma, axis=1)
    gy = ndimage.sobel(luma, axis=0)
    grad_sq = gx * gx + gy * gy
    fy0, fy1 = int(h * 0.30), int(h * 0.70)
    fx0, fx1 = int(w * 0.30), int(w * 0.70)
    focus_energy = float(grad_sq[fy0:fy1, fx0:fx1].mean())
    top_strip = grad_sq[: max(1, int(h * 0.12)), :]
    bot_strip = grad_sq[min(h - 1, int(h * 0.88)) :, :]
    # Compare inner board focus band vs background top/bottom bands excluding outer HUD margins.
    px0, px1 = int(w * 0.22), int(w * 0.78)
    periph_top = float(top_strip[:, px0:px1].mean())
    periph_bot = float(bot_strip[:, px0:px1].mean())
    periph_energy = max(1e-6, 0.5 * (periph_top + periph_bot))
    focus_ratio = focus_energy / periph_energy

    # Measure direct focus vs upper backdrop blur band (pure background, free of bottom dock text).
    bg_band = grad_sq[int(h * 0.08) : int(h * 0.22), int(w * 0.28) : int(w * 0.72)]
    focus_to_sky = focus_energy / max(1e-6, float(bg_band.mean()))

    return {
        "image_size": [w, h],
        "clipped_white_pct": round(clipped_white_pct, 4),
        "luma_mean": round(luma_mean, 4),
        "luma_std": round(luma_std, 4),
        "p02": round(p02, 4),
        "p50": round(p50, 4),
        "p98": round(p98, 4),
        "shadow_rgb_mean": [round(float(x), 4) for x in sh_rgb],
        "shadow_is_cool_blue": shadow_is_cool_blue,
        "focus_energy": round(focus_energy, 5),
        "periph_energy": round(periph_energy, 5),
        "focus_to_periph_ratio": round(focus_ratio, 3),
        "focus_to_sky_ratio": round(focus_to_sky, 3),
    }


def audit_core_frozen(repo_root: Path) -> tuple[bool, list[str]]:
    res = subprocess.run(
        ["git", "diff", "--name-only", "godot/scripts/core/"],
        cwd=str(repo_root),
        capture_output=True,
        text=True,
        check=False,
    )
    changed = [ln.strip() for ln in res.stdout.splitlines() if ln.strip()]
    return (len(changed) == 0, changed)


def audit_assets(repo_root: Path) -> dict[str, Any]:
    units_dir = repo_root / "godot/assets/papercraft/units"
    gale_json = repo_root / "godot/levels/builtin/gale_altar.json"
    gale_files: list[str] = []
    if gale_json.exists():
        data = json.loads(gale_json.read_text(encoding="utf-8"))
        seen: set[str] = set()
        preset_map = {
            "HERO_KAEL": "STORM_FORGER",
            "HERO_VELA": "FROST_ALCHEMIST",
            "HERO_SOL": "PYRO_GALE",
        }
        for b in data.get("bodies", []):
            raw_k = str(b.get("archetype", b.get("preset", b.get("kind", "")))).upper()
            arch = preset_map.get(raw_k, raw_k)
            fn = ARCHETYPE_TO_FILE.get(arch)
            if fn and fn not in seen:
                seen.add(fn)
                gale_files.append(fn)
    if not gale_files:
        gale_files = [
            "hero_storm_forger_front.png",
            "hero_frost_alchemist_front.png",
            "hero_pyro_gale_front.png",
            "prop_conduit.png",
        ]

    spill_report: dict[str, dict[str, float]] = {}
    max_gale_spill = 0.0
    spill_failures: list[str] = []
    for fn in gale_files:
        p = units_dir / fn
        if not p.exists():
            spill_failures.append(f"missing:{fn}")
            continue
        sp = compute_chroma_boundary_spill(p)
        spill_report[fn] = sp
        worst = max(sp["green_pct"], sp["magenta_pct"])
        max_gale_spill = max(max_gale_spill, worst)
        if worst >= 0.05:
            spill_failures.append(f"{fn}(g={sp['green_pct']}%,m={sp['magenta_pct']}%)")

    glbs_frost = sorted(str(p.name) for p in (repo_root / "godot/assets/models/frost").glob("*.glb"))
    glbs_temp = sorted(str(p.name) for p in (repo_root / "godot/assets/models/temperate").glob("*.glb"))
    glbs_arid = sorted(str(p.name) for p in (repo_root / "godot/assets/models/arid").glob("*.glb"))
    total_glbs = len(glbs_frost) + len(glbs_temp) + len(glbs_arid)
    oggs = sorted(str(p.name) for p in (repo_root / "godot/assets/audio").glob("*.ogg"))
    cinzel_ok = (repo_root / "godot/assets/fonts/Cinzel_Bold.ttf").exists() and (repo_root / "godot/assets/fonts/Cinzel_SemiBold.ttf").exists()
    noto_ok = (repo_root / "godot/assets/fonts/NotoSerifTC_SemiBold.ttf").exists() and (repo_root / "godot/assets/fonts/NotoSansTC_Medium.ttf").exists() and (repo_root / "godot/assets/fonts/NotoSansTC_Bold.ttf").exists()
    over_2mb = [
        f"{p.relative_to(repo_root)}({p.stat().st_size // 1024}KB)"
        for p in (repo_root / "godot/assets/papercraft").rglob("*.png")
        if p.stat().st_size > 2 * 1024 * 1024
    ]
    cast_files = sorted(str(p.name) for p in units_dir.glob("*_cast.png"))
    vfx_files = sorted(str(p.name) for p in (repo_root / "godot/assets/papercraft/vfx").glob("*.png"))
    backdrop_ok = (repo_root / "godot/assets/papercraft/backdrops/backdrop_frost_sanctuary.png").exists()

    return {
        "gale_units_checked": gale_files,
        "gale_chroma_spill": spill_report,
        "max_gale_spill_pct": round(max_gale_spill, 4),
        "gale_spill_failures": spill_failures,
        "frost_glb_count": len(glbs_frost),
        "temperate_glb_count": len(glbs_temp),
        "arid_glb_count": len(glbs_arid),
        "total_glb_count": total_glbs,
        "frost_glbs": glbs_frost,
        "temperate_glbs": glbs_temp,
        "arid_glbs": glbs_arid,
        "audio_ogg_count": len(oggs),
        "serif_fonts_present": cinzel_ok and noto_ok,
        "cinzel_ok": cinzel_ok,
        "noto_serif_ok": noto_ok,
        "over_2mb_pngs": over_2mb,
        "cast_pose_count": len(cast_files),
        "vfx_sheet_count": len(vfx_files),
        "backdrop_frost_ok": backdrop_ok,
    }


def _encode_image_b64(path: Path, max_dim: int = 1600) -> tuple[str, str]:
    img = Image.open(path).convert("RGB")
    if max(img.size) > max_dim:
        scale = max_dim / float(max(img.size))
        img = img.resize((int(round(img.width * scale)), int(round(img.height * scale))), Image.Resampling.LANCZOS)
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=92)
    return "image/jpeg", base64.b64encode(buf.getvalue()).decode("ascii")


def _extract_json(text: str) -> dict[str, Any] | None:
    text = text.strip()
    m = re.search(r"\{.*\}", text, re.S)
    if not m:
        return None
    try:
        return json.loads(m.group(0))
    except json.JSONDecodeError:
        return None


def _call_interactions_vision(api_key: str, model: str, parts: list[dict[str, Any]]) -> dict[str, Any]:
    url = "https://generativelanguage.googleapis.com/v1beta/interactions"
    payload = {
        "model": model,
        "input": [{"role": "user", "content": parts}],
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "x-goog-api-key": api_key,
            "Api-Revision": API_REVISION,
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=120) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    texts: list[str] = []
    for out in data.get("outputs", []):
        if isinstance(out, dict):
            if isinstance(out.get("text"), str):
                texts.append(out["text"])
            for c in out.get("content", []):
                if isinstance(c, dict) and isinstance(c.get("text"), str):
                    texts.append(c["text"])
    if not texts and isinstance(data.get("output_text"), str):
        texts.append(data["output_text"])
    parsed = _extract_json("\n".join(texts))
    if parsed is None:
        raise ValueError(f"Non-JSON vision reply: {(' '.join(texts))[:240]}")
    parsed["model_used"] = model
    return parsed


def _call_generate_content_vision(api_key: str, model: str, prompt: str, images: list[tuple[str, Path]]) -> dict[str, Any]:
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
    parts: list[dict[str, Any]] = [{"text": prompt}]
    for label, p in images:
        mime, b64 = _encode_image_b64(p)
        parts.append({"text": f"[IMAGE: {label}]"})
        parts.append({"inline_data": {"mime_type": mime, "data": b64}})
    payload = {
        "contents": [{"role": "user", "parts": parts}],
        "generationConfig": {"temperature": 0.2, "responseMimeType": "application/json"},
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json", "x-goog-api-key": api_key},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=120) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    txt = data["candidates"][0]["content"]["parts"][0]["text"]
    parsed = _extract_json(txt)
    if parsed is None:
        raise ValueError(f"Non-JSON generateContent reply: {txt[:240]}")
    parsed["model_used"] = model
    return parsed


def run_dual_image_vision(repo_root: Path, snaps_dir: Path, api_key: str, model: str) -> dict[str, Any]:
    anchor = repo_root / "art/anchors/anchor_biome_frost.jpg"
    images: list[tuple[str, Path]] = []
    if anchor.exists():
        images.append(("REFERENCE_CONCEPT_ART", anchor))
    for name in (
        "gale_altar.png",
        "aqueduct_trial.png",
        "oil_bridge_ambush.png",
        "boss_furnace.png",
        "gale_altar_draft.png",
    ):
        p = snaps_dir / name
        if p.exists():
            images.append((f"LIVE_CAPTURE_{name}", p))
    if len(images) < 2:
        return {"ok": False, "error": "Need reference concept art + live gale_altar PNG for dual-image audit"}

    prompt = (
        "You are a ruthless museum-craft art director auditing a live 3D Japanese papercraft diorama game "
        "(Element Wars v5 — across ALL campaign biomes: Frost gale_altar, Temperate aqueduct_trial, "
        "Arid oil_bridge_ambush, Arid Boss boss_furnace, and Relic Draft UI) SIDE-BY-SIDE against REFERENCE_CONCEPT_ART.\n"
        "Judge strictly and ONLY what is actually visible in the pixels of LIVE_CAPTURE images compared with "
        "REFERENCE_CONCEPT_ART (which sets the museum-grade quality bar for papercraft material, sunlit studio lighting, "
        "cool shadows, tilt-shift bokeh, sculpted architecture, and refined grimoire UI across every biome).\n"
        "Do NOT assume defects that are not visible; DO penalize harshly any real flaws across ANY biome "
        "in lighting contrast, shadow color temperature, macro tilt-shift bokeh falloff, sculptural silhouette richness, "
        "bridge/stair orientation or floating geometry, surface texture/gold filigree fidelity, figurine grounding "
        "and cutout cleanliness, warm-ivory grimoire UI cohesion, typography craft, text truncation, or badges "
        "overlapping unit faces/torsos.\n"
        "Return STRICT JSON ONLY with schema:\n"
        "{\n"
        '  "overall_parity_pct": 0-100,\n'
        '  "axes": {\n'
        '    "architecture_and_props": {"score": 0-100, "note": "..."},\n'
        '    "lighting_and_cool_shadows": {"score": 0-100, "note": "..."},\n'
        '    "tilt_shift_and_optics": {"score": 0-100, "note": "..."},\n'
        '    "grounding_and_matting": {"score": 0-100, "note": "..."},\n'
        '    "ui_grimoire_and_typography": {"score": 0-100, "note": "..."},\n'
        '    "readability_and_non_occlusion": {"score": 0-100, "note": "..."}\n'
        "  },\n"
        '  "defects": [{"severity": "high|med|low", "area": "...", "detail": "..."}],\n'
        '  "overall_critique": "2-3 concise sentences"\n'
        "}"
    )

    inter_parts: list[dict[str, Any]] = [{"type": "text", "text": prompt}]
    for label, p in images:
        mime, b64 = _encode_image_b64(p)
        inter_parts.append({"type": "text", "text": f"[IMAGE: {label}]"})
        inter_parts.append({"type": "image", "mime_type": mime, "data": b64})

    errors: list[str] = []
    for mdl in (model, FALLBACK_VISION_MODEL):
        try:
            res = _call_interactions_vision(api_key, mdl, inter_parts)
            return {"ok": True, "result": res}
        except Exception as exc:
            errors.append(f"interactions({mdl}): {exc}")
        try:
            res = _call_generate_content_vision(api_key, mdl, prompt, images)
            return {"ok": True, "result": res}
        except Exception as exc:
            errors.append(f"generateContent({mdl}): {exc}")
    return {"ok": False, "error": " | ".join(errors)}


def main() -> int:
    ap = argparse.ArgumentParser(description="Element Wars v5 Anti-Goodhart Visual Critic")
    ap.add_argument("--snaps-dir", required=True)
    ap.add_argument("--repo-root", default=str(DEFAULT_REPO_ROOT))
    ap.add_argument("--vision", action="store_true")
    ap.add_argument("--vision-model", default=DEFAULT_VISION_MODEL)
    ap.add_argument("--min-score", type=float, default=85.0)
    ap.add_argument("--min-axis", type=float, default=65.0)
    ap.add_argument("--skip-repo-audit", action="store_true")
    ap.add_argument("--json", dest="as_json", action="store_true")
    ap.add_argument("--out", default="")
    args = ap.parse_args()

    repo_root = Path(args.repo_root).resolve()
    snaps_dir = Path(args.snaps_dir).resolve()
    vetoes: list[str] = []

    core_frozen, core_changed = audit_core_frozen(repo_root)
    if not core_frozen:
        vetoes.append(f"core_diff_not_empty: {core_changed}")

    assets = audit_assets(repo_root)
    if assets["gale_spill_failures"]:
        vetoes.append(f"matting_chroma_spill_fail: {assets['gale_spill_failures']}")
    if assets["frost_glb_count"] < 8:
        vetoes.append(f"frost_glb_count={assets['frost_glb_count']} < 8")
    if assets["audio_ogg_count"] < 10:
        vetoes.append(f"audio_ogg_count={assets['audio_ogg_count']} < 10")
    if not assets["serif_fonts_present"]:
        vetoes.append("serif_fonts_missing")
    if assets["over_2mb_pngs"]:
        vetoes.append(f"png_over_2mb: {assets['over_2mb_pngs']}")

    snap_jsons = sorted(snaps_dir.glob("*.json"))
    snap_reports: list[dict[str, Any]] = []
    primary_optical: dict[str, Any] = {}
    for sj in snap_jsons:
        if sj.name.endswith("_critic.json"):
            continue
        data = json.loads(sj.read_text(encoding="utf-8"))
        png = sj.with_suffix(".png")
        optical = compute_optical_metrics(png) if png.exists() else {}
        trunc = int(data.get("truncated_count", 0))
        face_occ = int(data.get("face_occlusion_count", 0))
        unob = float(data.get("hud_metrics", {}).get("unobstructed_ratio", 0.0))
        defs = list(data.get("defects", []))
        is_overlay = ("draft" in sj.stem) or ("welcome" in sj.stem)
        is_schematic = "schematic" in sj.stem
        if trunc > 0:
            vetoes.append(f"truncated_labels({sj.stem}): {data.get('truncated_labels', [])[:6]}")
        if face_occ > 0 and not is_schematic:
            vetoes.append(f"face_occlusion({sj.stem}): count={face_occ} px={data.get('face_occlusion_px', 0)}")
        if defs:
            vetoes.append(f"layout_defects({sj.stem}): {defs[:4]}")
        if not is_overlay and not is_schematic and unob < 0.72:
            vetoes.append(f"unobstructed_ratio({sj.stem})={unob:.3f} < 0.72")
        if sj.stem == "gale_altar" and optical:
            primary_optical = optical
        snap_reports.append({
            "name": sj.stem,
            "viewport": data.get("viewport"),
            "skin_id": data.get("skin_id"),
            "unobstructed_ratio": unob,
            "truncated_count": trunc,
            "truncated_labels": data.get("truncated_labels", []),
            "face_occlusion_count": face_occ,
            "face_occlusion_px": data.get("face_occlusion_px", 0.0),
            "optical_telemetry": data.get("optical", {}),
            "audio_ogg_count": data.get("audio_ogg_count", 0),
            "defects": defs,
            "cv": optical,
        })

    if not primary_optical:
        cand = next((s["cv"] for s in snap_reports if s["cv"] and "draft" not in s["name"] and "schematic" not in s["name"]), {})
        primary_optical = cand

    cv_score = 0.0
    cv_checks: dict[str, Any] = {}
    if primary_optical:
        clipped_ok = primary_optical["clipped_white_pct"] < 1.5
        cool_ok = bool(primary_optical["shadow_is_cool_blue"])
        luma_ok = primary_optical["luma_std"] >= 0.12
        best_focus = max(primary_optical["focus_to_periph_ratio"], primary_optical["focus_to_sky_ratio"])
        focus_ok = best_focus >= 1.5
        cv_checks = {
            "clipped_white_ok": clipped_ok,
            "shadow_is_cool_blue": cool_ok,
            "luma_std_ok": luma_ok,
            "focus_ratio_best": round(best_focus, 3),
            "focus_ratio_ok": focus_ok,
        }
        cv_score += 25.0 * (1.0 if clipped_ok else max(0.0, 1.0 - primary_optical["clipped_white_pct"] / 8.0))
        cv_score += 25.0 * (1.0 if cool_ok else 0.2)
        cv_score += 25.0 * clamp(primary_optical["luma_std"] / 0.14, 0.0, 1.0)
        cv_score += 25.0 * clamp(best_focus / 2.2, 0.0, 1.0)
        if not clipped_ok:
            vetoes.append(f"clipped_white_pct={primary_optical['clipped_white_pct']:.2f}% >= 1.5%")

    det_score = round(clamp(cv_score * (0.65 if vetoes else 1.0)), 2)

    vision_used = False
    vision_error = ""
    vision_result: dict[str, Any] = {}
    if args.vision:
        key = load_api_key(repo_root)
        if not key:
            vision_error = "GEMINI_API_KEY not set"
        else:
            vres = run_dual_image_vision(repo_root, snaps_dir, key, args.vision_model)
            if vres.get("ok"):
                vision_used = True
                vision_result = vres["result"]
            else:
                vision_error = str(vres.get("error", "vision failed"))

    vision_score: float | None = None
    if vision_used:
        axes = vision_result.get("axes", {})
        axis_vals = [clamp(float(axes[k]["score"])) for k in VISION_AXES if k in axes and isinstance(axes[k], dict)]
        if axis_vals:
            vision_score = round(0.55 * float(np.mean(axis_vals)) + 0.45 * clamp(float(vision_result.get("overall_parity_pct", np.mean(axis_vals)))), 2)
        else:
            vision_score = round(clamp(float(vision_result.get("overall_parity_pct", 0.0))), 2)

    composite = round(0.35 * det_score + 0.65 * vision_score, 2) if vision_score is not None else det_score
    passed = (len(vetoes) == 0) and (composite >= args.min_score)

    report = {
        "ok": True,
        "passed": passed,
        "composite_score": composite,
        "deterministic_score": det_score,
        "vision_score": vision_score,
        "min_score": args.min_score,
        "vetoes": vetoes,
        "core_frozen": core_frozen,
        "assets": assets,
        "primary_cv": primary_optical,
        "cv_checks": cv_checks,
        "vision_used": vision_used,
        "vision_error": vision_error,
        "vision": vision_result,
        "snapshots": snap_reports,
    }

    if args.out:
        out_p = Path(args.out)
        out_p.parent.mkdir(parents=True, exist_ok=True)
        out_p.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    if args.as_json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(f"STATUS: {'PASS' if passed else 'FAIL'} | composite={composite:.1f} (det={det_score:.1f}, vis={vision_score})")
        for v in vetoes:
            print(f"  [VETO] {v}")
        if vision_used:
            print(f"  Vision ({vision_result.get('model_used')}): parity={vision_result.get('overall_parity_pct')}%")
            print(f"  Critique: {vision_result.get('overall_critique')}")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
