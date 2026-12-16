#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#   "pillow>=10.4.0",
#   "numpy>=1.26.0",
#   "scipy>=1.13.0",
# ]
# ///
"""Element Wars v5 - Automated 2K Ultra-HD 3D Papercraft Asset & PBR Map Processor.

Processes raw 2K/1K studio captures from art/raw/ into game-ready textures under
godot/assets/papercraft/:
  - Resolution-aware quadratic studio backdrop modeling + shadow-safe chromaticity matting
  - Filigree-pocket cleanup & translucent vellum edge chroma de-spill (zero green/pink halo)
  - Bottom foot-centroid auto-alignment & 1024px-1280px Ultra-HD normalization
  - Smooth sculptural 2.5D Depth/Height Map (*_d.png, 8-bit grayscale) for parallax relief
  - Multi-scale Tangent-Space Normal Map (*_n.png) from sculptural depth + cotton paper micro-grain
  - Refined Magic Emission / Foil Mask (*_e.png) keeping matte cotton paper dark
  - 1024x1024 Seamless PBR Material Suites: Albedo + Wrapped Normal (*_n.png) + Calibrated Roughness (*_r.png)
  - Automatic <= 2MB runtime PNG budget guard + Godot .png.import mipmap/lossless/normal enforcer
  - Emits godot/assets/papercraft/pack_manifest.json + art/qa/contact_sheet_*.png

Usage:
  uv run --script tools/art_process.py --all
  uv run --script tools/art_process.py --group=phase3_nextgen,materials_hd
  uv run --script tools/art_process.py --id=hero_storm_forger_front
  uv run --script tools/art_process.py --enforce-imports-only
"""
from __future__ import annotations

import argparse
import json
import math
import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = ROOT / "art" / "manifest.json"
RAW_DIR = ROOT / "art" / "raw"
OUT_ROOT = ROOT / "godot" / "assets" / "papercraft"
QA_DIR = ROOT / "art" / "qa"

MAX_RUNTIME_PNG_BYTES = 1_900_000


def hex_to_rgb01(h: str) -> np.ndarray:
    s = h.strip().lstrip("#")
    return np.array([int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)], dtype=np.float32) / 255.0


def save_png_under_budget(img: Image.Image, path: Path, max_bytes: int = MAX_RUNTIME_PNG_BYTES) -> int:
    """Saves PNG with max lossless compression; applies imperceptible LSB smoothing only if > max_bytes."""
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True, compress_level=9)
    sz = path.stat().st_size
    if sz <= max_bytes:
        return sz
    # Imperceptible LSB rounding on high-entropy RGB/RGBA noise to stay strictly < 2MB
    arr = np.asarray(img, dtype=np.uint8).copy()
    for shift in (1, 2, 3):
        mask = np.uint8((0xFF << shift) & 0xFF)
        mod = arr.copy()
        if mod.ndim == 3 and mod.shape[2] == 4:
            mod[:, :, :3] = mod[:, :, :3] & mask
        else:
            mod = mod & mask
        Image.fromarray(mod, mode=img.mode).save(path, optimize=True, compress_level=9)
        sz = path.stat().st_size
        if sz <= max_bytes:
            return sz
    return sz


def fit_backdrop_surface(rgb: np.ndarray) -> np.ndarray:
    """Fits a smooth quadratic RGB surface B(x,y) to outer border strips (handles studio vignetting)."""
    h, w, _ = rgb.shape
    m = max(8, int(min(h, w) * 0.045))
    ys, xs = np.mgrid[0:h, 0:w]
    yn = (ys / max(1, h - 1)).astype(np.float32)
    xn = (xs / max(1, w - 1)).astype(np.float32)

    border_mask = (ys < m) | (ys >= h - m) | (xs < m) | (xs >= w - m)
    b_rgb = rgb[border_mask]
    med = np.median(b_rgb, axis=0)
    dist = np.linalg.norm(b_rgb - med, axis=1)
    mad = max(0.015, float(np.median(dist)) * 2.6)
    inliers = dist <= mad

    bx = xn[border_mask][inliers]
    by = yn[border_mask][inliers]
    bcol = b_rgb[inliers]
    step = max(1, len(bx) // 5000)
    bx, by, bcol = bx[::step], by[::step], bcol[::step]

    A = np.stack([np.ones_like(bx), bx, by, bx * bx, bx * by, by * by], axis=1)
    coef, _, _, _ = np.linalg.lstsq(A, bcol, rcond=None)

    full = (
        coef[0][None, None, :]
        + coef[1][None, None, :] * xn[:, :, None]
        + coef[2][None, None, :] * yn[:, :, None]
        + coef[3][None, None, :] * (xn * xn)[:, :, None]
        + coef[4][None, None, :] * (xn * yn)[:, :, None]
        + coef[5][None, None, :] * (yn * yn)[:, :, None]
    )
    return np.clip(full, 0.01, 1.0).astype(np.float32)


def chroma_matte_and_despill(img: Image.Image, chroma_hex: str) -> Image.Image:
    """Resolution-aware shadow-safe studio chroma matting with filigree pocket cleanup & edge de-spill."""
    rgb = np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0
    h, w, _ = rgb.shape
    px_scale = max(1.0, float(min(h, w)) / 1024.0)
    bg = fit_backdrop_surface(rgb)

    bg_norm = np.linalg.norm(bg, axis=2, keepdims=True) + 1e-5
    bg_unit = bg / bg_norm
    proj = np.sum(rgb * bg_unit, axis=2, keepdims=True)
    ratio = proj / bg_norm
    perp = np.linalg.norm(rgb - proj * bg_unit, axis=2)
    # Scale-invariant angular chromaticity deviation (prevents dark brown/iron pixels from matching backdrop!)
    angle_perp = perp / np.maximum(proj[:, :, 0], 0.16)

    ref = hex_to_rgb01(chroma_hex)
    is_green = bool(ref[1] > max(ref[0], ref[2]) + 0.08)
    is_magenta = bool(min(ref[0], ref[2]) > ref[1] + 0.06)

    if is_green:
        dom = rgb[:, :, 1] - np.maximum(rgb[:, :, 0], rgb[:, :, 2])
    elif is_magenta:
        dom = np.minimum(rgb[:, :, 0], rgb[:, :, 2]) - rgb[:, :, 1]
    else:
        dom = np.zeros((h, w), dtype=np.float32)

    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    rel_dom = dom / np.maximum(lum, 0.18)
    yn_grid = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]

    if is_green:
        floor_sh = (yn_grid > 0.74) & (angle_perp < 0.135) & (dom > 0.030) & (ratio[:, :, 0] > 0.22) & (ratio[:, :, 0] < 0.78)
        is_bg_color = (
            ((angle_perp < 0.092) & (dom > 0.055) & (rel_dom > 0.148) & (ratio[:, :, 0] > 0.32) & (ratio[:, :, 0] < 1.24))
            | ((angle_perp < 0.132) & (dom > 0.088) & (rel_dom > 0.182) & (ratio[:, :, 0] > 0.26) & (ratio[:, :, 0] < 1.26))
            | floor_sh
        )
    elif is_magenta:
        # Require positive magenta dominance (both R and B > G) so dark brown boots/wood/iron are NEVER eaten!
        # Floor cast shadow on rose backdrop stays strictly R > B > G (brown boots have B < G!).
        floor_sh = (
            (yn_grid > 0.72)
            & (angle_perp < 0.165)
            & (rgb[:, :, 0] > rgb[:, :, 2] + 0.02)
            & (rgb[:, :, 2] > rgb[:, :, 1] + 0.006)
            & (ratio[:, :, 0] > 0.20)
            & (ratio[:, :, 0] < 0.88)
        )
        is_bg_color = (
            ((angle_perp < 0.095) & (dom > 0.028) & (rel_dom > 0.070) & (ratio[:, :, 0] > 0.28) & (ratio[:, :, 0] < 1.24))
            | ((angle_perp < 0.135) & (dom > 0.056) & (rel_dom > 0.125) & (ratio[:, :, 0] > 0.24) & (ratio[:, :, 0] < 1.26))
            | floor_sh
        )
    else:
        is_bg_color = (angle_perp < 0.090) & (ratio[:, :, 0] > 0.34) & (ratio[:, :, 0] < 1.22)

    seed = np.zeros((h, w), dtype=bool)
    seed[0, :] = is_bg_color[0, :]
    seed[-1, :] = is_bg_color[-1, :]
    seed[:, 0] = is_bg_color[:, 0]
    seed[:, -1] = is_bg_color[:, -1]
    ext_bg = ndimage.binary_propagation(seed, mask=is_bg_color)

    # Enclosed background pockets (inside astrolabe rings, under arches, between legs & staff)
    # Require strong chroma dominance so shadowed white/gold/brown armor & translucent crystals stay 100% intact!
    if is_green:
        tight_bg = (
            (angle_perp < 0.085) & (ratio[:, :, 0] > 0.38) & (ratio[:, :, 0] < 1.18) & (rel_dom > 0.195) & (dom > 0.105)
        )
    elif is_magenta:
        tight_bg = (
            (angle_perp < 0.095) & (ratio[:, :, 0] > 0.34) & (ratio[:, :, 0] < 1.18) & (dom > 0.072) & (rel_dom > 0.155)
        )
    else:
        tight_bg = (angle_perp < 0.070) & (ratio[:, :, 0] > 0.42) & (ratio[:, :, 0] < 1.16)
    bg_mask = ext_bg | tight_bg

    fg_hard = ~bg_mask
    labeled, num_feat = ndimage.label(fg_hard)
    if num_feat > 1:
        sizes = ndimage.sum(fg_hard, labeled, range(1, num_feat + 1))
        min_keep = max(32, int(h * w * 0.00010))
        keep_ids = {i + 1 for i, sz in enumerate(sizes) if sz >= min_keep}
        fg_hard = np.isin(labeled, list(keep_ids))

    band_iters = max(2, int(round(2.0 * px_scale)))
    dil = ndimage.binary_dilation(fg_hard, iterations=band_iters)
    ero = ndimage.binary_erosion(fg_hard, iterations=band_iters)
    band = dil & (~ero)

    alpha = fg_hard.astype(np.float32)
    soft_a = np.clip((angle_perp - 0.055) / 0.085, 0.0, 1.0)
    alpha = np.where(band, np.where(fg_hard, np.maximum(soft_a, 0.25), soft_a * 0.65), alpha)
    alpha = ndimage.gaussian_filter(alpha, sigma=0.55 * px_scale)
    alpha = np.where(bg_mask & (~dil), 0.0, alpha)
    alpha = np.clip((alpha - 0.06) / 0.90, 0.0, 1.0)

    # Resolution-scaled rim & translucent chroma de-spill (eliminates green/pink halos & studio floor bounce!)
    rim_iters = max(4, int(round(5.0 * px_scale)))
    rim = ndimage.binary_dilation(alpha > 0.02, iterations=max(1, int(round(px_scale)))) & (
        ~ndimage.binary_erosion(alpha > 0.96, iterations=rim_iters)
    )
    out_rgb = rgb.copy()
    if is_green:
        avg_rb = 0.5 * (out_rgb[:, :, 0] + out_rgb[:, :, 2])
        max_rb = np.maximum(out_rgb[:, :, 0], out_rgb[:, :, 2])
        spill = np.maximum(0.0, out_rgb[:, :, 1] - max_rb)
        translucent_spill = (spill > 0.025) & (alpha > 0.05)
        apply_mask = rim | translucent_spill
        strength = np.where(rim, 1.0, 0.72)
        target_g = np.minimum(out_rgb[:, :, 1], np.where(rim, avg_rb + 0.03, max_rb + 0.015))
        out_rgb[:, :, 1] = np.where(apply_mask, out_rgb[:, :, 1] * (1.0 - strength) + target_g * strength, out_rgb[:, :, 1])
        out_rgb[:, :, 0] = np.where(rim, np.clip(out_rgb[:, :, 0] + spill * 0.16, 0.0, 1.0), out_rgb[:, :, 0])
        out_rgb[:, :, 2] = np.where(rim, np.clip(out_rgb[:, :, 2] + spill * 0.12, 0.0, 1.0), out_rgb[:, :, 2])
    elif is_magenta:
        g_chan = out_rgb[:, :, 1]
        excess = np.maximum(0.0, np.minimum(out_rgb[:, :, 0], out_rgb[:, :, 2]) - g_chan)
        # Rim + neutral/ivory rosy-floor bounce cleanup (strictly preserves vermilion reds where R - B > 0.35!)
        pink_bleed = (excess > 0.012) & ((out_rgb[:, :, 0] - out_rgb[:, :, 2]) < 0.30) & (alpha > 0.05)
        pull = np.where(rim, excess * 0.90, np.where(pink_bleed, excess * 0.78, 0.0))
        out_rgb[:, :, 0] = np.clip(out_rgb[:, :, 0] - pull * 0.62, 0.0, 1.0)
        out_rgb[:, :, 2] = np.clip(out_rgb[:, :, 2] - pull * 0.78, 0.0, 1.0)
        out_rgb[:, :, 1] = np.clip(out_rgb[:, :, 1] + pull * 0.28, 0.0, 1.0)

    semi = (alpha > 0.02) & (alpha < 0.92)
    for c in range(3):
        clean_c = (out_rgb[:, :, c] - (1.0 - alpha) * bg[:, :, c]) / np.maximum(alpha, 0.22)
        out_rgb[:, :, c] = np.where(semi, np.clip(clean_c, 0.0, 1.0), out_rgb[:, :, c])

    rgba = np.dstack([
        np.round(out_rgb * 255.0).astype(np.uint8),
        np.round(alpha * 255.0).astype(np.uint8),
    ])
    return Image.fromarray(rgba, mode="RGBA")


def crop_align_normalize(rgba_img: Image.Image, target_height: int) -> tuple[Image.Image, list[float]]:
    """Crops cleanly, normalizes to Ultra-HD height, and centers foot-mass horizontally on bottom baseline."""
    arr = np.asarray(rgba_img, dtype=np.uint8)
    alpha = arr[:, :, 3]
    ys, xs = np.where(alpha > 20)
    if len(xs) == 0:
        return rgba_img, [0.5, 0.96]

    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    cropped = rgba_img.crop((x0, y0, x1, y1))

    cw, ch = cropped.size
    scale = float(target_height) / float(max(1, ch))
    nw = max(16, int(round(cw * scale)))
    nh = max(16, target_height)
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    # Restore tactile Tant paper fiber crispness gently when upscaling legacy 1K raws slightly
    if scale > 1.05:
        r_rgb = resized.convert("RGB").filter(ImageFilter.UnsharpMask(radius=1.0, percent=42, threshold=4))
        r_a = resized.getchannel("A")
        resized = r_rgb.convert("RGBA")
        resized.putalpha(r_a)

    rarr = np.asarray(resized, dtype=np.uint8)
    ralpha = rarr[:, :, 3].astype(np.float32)
    foot_band_y = max(0, int(nh * 0.88))
    band = ralpha[foot_band_y:, :]
    bx = np.arange(nw, dtype=np.float32)[None, :]
    mass = float(band.sum())
    foot_cx = float((band * bx).sum() / mass) if mass > 1.0 else nw * 0.5

    pad_top = max(10, int(round(nh * 0.025)))
    pad_bot = max(8, int(round(nh * 0.018)))
    half_w = int(math.ceil(max(foot_cx, nw - foot_cx))) + max(14, int(round(nh * 0.025)))
    canvas_w = max(half_w * 2, int(round(nh * 0.68)))
    canvas_h = nh + pad_top + pad_bot
    paste_x = int(round(canvas_w * 0.5 - foot_cx))
    paste_y = pad_top

    canvas = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    canvas.paste(resized, (paste_x, paste_y), resized)
    foot_uv = [0.5, round((paste_y + nh) / float(canvas_h), 4)]
    return canvas, foot_uv


def synthesize_depth_map(rgba_img: Image.Image) -> tuple[Image.Image, np.ndarray]:
    """Synthesizes a smooth sculptural 2.5D depth/height map (*_d.png, 8-bit grayscale) for POM relief.

    Combines:
      1. Macro 3D elliptical SDF pillow dome (smooth cylindrical limbs, capes & weapons)
      2. Vertical anatomical envelope with plinth foot-pinning (keeps feet grounded cleanly on plinth!)
      3. Mid-frequency sunlit folded-paper layer elevation (bright raised armor plates forward of recesses)
    """
    arr = np.asarray(rgba_img, dtype=np.float32) / 255.0
    rgb = arr[:, :, :3]
    alpha = arr[:, :, 3]
    h, w = alpha.shape
    min_dim = float(min(h, w))

    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]

    # 1. Macro 3D SDF pillow dome
    fg_bin = alpha > 0.25
    dist = ndimage.distance_transform_edt(fg_bin).astype(np.float32)
    max_d = max(1.0, float(dist.max()))
    dome_raw = np.power(np.clip(dist / (max_d * 0.60), 0.0, 1.0), 0.56)
    dome = ndimage.gaussian_filter(dome_raw, sigma=max(3.5, min_dim * 0.020))

    # 2. Vertical anatomical & plinth foot-pinning envelope
    ys, xs = np.mgrid[0:h, 0:w]
    yn = (ys / max(1, h - 1)).astype(np.float32)
    xn = (xs / max(1, w - 1)).astype(np.float32)
    center_x = np.exp(-np.square((xn - 0.5) / 0.36))
    # Gentle torso-forward bulge, pinning the very bottom feet softly toward plinth plane (y -> 1.0)
    torso_env = np.power(np.maximum(0.0, np.sin(np.pi * np.clip(1.0 - yn, 0.0, 1.0))), 0.45)
    foot_pin = np.clip((0.975 - yn) / 0.11, 0.18, 1.0)
    anat = (0.55 + 0.45 * center_x) * (0.45 + 0.55 * torso_env) * foot_pin

    # 3. Mid-frequency sunlit fold / overlapping armor layer elevation
    mid_lum = ndimage.gaussian_filter(lum, sigma=max(2.2, min_dim * 0.0050))
    broad_lum = ndimage.gaussian_filter(lum, sigma=max(14.0, min_dim * 0.042))
    local_fold = np.clip(0.5 + (mid_lum - broad_lum) * 1.35, 0.0, 1.0)
    fold_height = local_fold * 0.55 + mid_lum * 0.45

    depth = (dome * 0.58 + anat * 0.18 + fold_height * 0.24)
    # Smooth for butter-smooth POM raymarching derivatives (zero noisy sparkle!)
    depth = ndimage.gaussian_filter(depth, sigma=max(1.5, min_dim * 0.0026))

    # Normalize inside foreground cleanly to [0.08, 0.98], smoothly tapering to 0 outside alpha
    fg_vals = depth[fg_bin]
    if fg_vals.size > 16:
        lo = float(np.percentile(fg_vals, 2))
        hi = float(np.percentile(fg_vals, 99))
        depth = np.clip((depth - lo) / max(0.05, hi - lo), 0.0, 1.0)
        depth = 0.08 + depth * 0.90

    soft_mask = np.clip(alpha * 1.15, 0.0, 1.0)
    depth = np.clip(depth * soft_mask, 0.0, 1.0).astype(np.float32)

    out_u8 = np.round(depth * 255.0).astype(np.uint8)
    return Image.fromarray(out_u8, mode="L"), depth


def synthesize_normal_map(
    rgba_img: Image.Image,
    depth_f: np.ndarray | None = None,
    strength: float = 2.6,
) -> Image.Image:
    """Synthesizes a crisp tangent-space normal map combining sculptural depth + cotton paper micro-relief."""
    arr = np.asarray(rgba_img, dtype=np.float32) / 255.0
    rgb = arr[:, :, :3]
    alpha = arr[:, :, 3]
    h, w = alpha.shape
    px_scale = max(1.0, float(min(h, w)) / 768.0)

    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    fine_lum = ndimage.gaussian_filter(lum, sigma=0.75 * px_scale)
    mid_lum = ndimage.gaussian_filter(lum, sigma=2.0 * px_scale)

    if depth_f is None:
        _, depth_f = synthesize_depth_map(rgba_img)

    # Combine smooth 3D sculptural macro curvature + crisp origami crease & paper fiber detail
    macro_h = depth_f
    micro_h = fine_lum * 0.60 + mid_lum * 0.40

    s_macro = strength * 1.15 * px_scale
    s_micro = strength * 0.85
    gx = ndimage.sobel(macro_h, axis=1) * s_macro + ndimage.sobel(micro_h, axis=1) * s_micro
    gy = ndimage.sobel(macro_h, axis=0) * s_macro + ndimage.sobel(micro_h, axis=0) * s_micro

    nx = -gx
    ny = -gy
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx, ny, nz = nx / norm, ny / norm, nz / norm

    mask = alpha > 0.04
    nx = np.where(mask, nx, 0.0)
    ny = np.where(mask, ny, 0.0)
    nz = np.where(mask, nz, 1.0)

    out = np.dstack([
        np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8),
        np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8),
        np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8),
    ])
    return Image.fromarray(out, mode="RGB")


def synthesize_emission_mask(rgba_img: Image.Image, kind: str = "unit", visual_key: str = "") -> Image.Image:
    """Extracts glowing magical energy (crystal, lightning, flame, acid, runes, visor) or Tarot gold foil."""
    arr = np.asarray(rgba_img, dtype=np.float32) / 255.0
    rgb = arr[:, :, :3]
    alpha = arr[:, :, 3]
    cmax = np.max(rgb, axis=2)
    cmin = np.min(rgb, axis=2)
    sat = (cmax - cmin) / np.maximum(cmax, 1e-4)
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]

    if kind == "tarot":
        gold = (rgb[:, :, 0] > 0.58) & (rgb[:, :, 1] > 0.44) & (rgb[:, :, 2] < rgb[:, :, 0] * 0.78)
        bright_magic = (sat > 0.45) & (lum > 0.48)
        em = np.where(gold | bright_magic, np.clip(lum * 1.15, 0.0, 1.0), 0.0)
        em = ndimage.gaussian_filter(em, sigma=0.7) * alpha
        em_rgb = rgb * em[:, :, None]
    else:
        is_cyan = (rgb[:, :, 2] > 0.54) & (rgb[:, :, 1] > 0.54) & (rgb[:, :, 0] < 0.56) & (sat > 0.34)
        is_fire = (rgb[:, :, 0] > 0.78) & (rgb[:, :, 1] > 0.34) & (rgb[:, :, 2] < 0.38) & (sat > 0.52)
        is_acid = (rgb[:, :, 1] > 0.58) & (rgb[:, :, 0] < 0.46) & (rgb[:, :, 2] < 0.52) & (sat > 0.44)
        is_spark = (sat > 0.42) & (lum > 0.64) & (rgb[:, :, 0] > 0.65)
        magic = is_cyan | is_fire | is_acid | is_spark

        if visual_key in ("prop.conduit", "prop.ice_block"):
            # Let glowing backlit turquoise-aqua crystal cores shine cleanly while keeping ivory stone matte!
            crystal_glow = (rgb[:, :, 2] > 0.62) & (rgb[:, :, 1] > 0.62) & (rgb[:, :, 0] < 0.58) & (sat > 0.26)
            magic = magic | crystal_glow
        elif visual_key == "prop.iron_spike":
            # Catch glowing cyan-gold etched runes along dark Prussian steel
            rune_glow = (lum > 0.56) & (rgb[:, :, 1] > 0.52) & (rgb[:, :, 2] > 0.46) & (sat > 0.22)
            magic = magic | rune_glow

        strength = np.where(magic, np.clip((lum - 0.30) * 1.55 * (0.48 + 0.52 * sat), 0.0, 1.0), 0.0)
        strength = ndimage.gaussian_filter(strength, sigma=0.9) * alpha
        em_rgb = rgb * strength[:, :, None]

    out = np.clip(em_rgb * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(out, mode="RGB")


def round_rect_alpha(img: Image.Image, radius: int) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=255)
    rgba.putalpha(mask)
    return rgba


def trim_tarot_card(img: Image.Image) -> Image.Image:
    """Trims outer studio table & cast shadow tightly to the crisp warm-ivory Tarot card frame."""
    rgb = np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0
    h, w, _ = rgb.shape
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    border_lum = float(np.median(lum[:10, :]))
    if border_lum < 0.79:
        bright = (lum > 0.84) & (rgb[:, :, 0] > 0.86) & (rgb[:, :, 1] > 0.83)
        rows = np.where(bright.mean(axis=1) > 0.12)[0]
        cols = np.where(bright.mean(axis=0) > 0.12)[0]
        if len(rows) > int(h * 0.50) and len(cols) > int(w * 0.40):
            return img.crop((int(cols[0]), int(rows[0]), int(cols[-1]) + 1, int(rows[-1]) + 1))

    gx = ndimage.sobel(lum, axis=1)
    gy = ndimage.sobel(lum, axis=0)
    grad = np.hypot(gx, gy)
    detail = grad > 0.24
    rows = np.where(detail.mean(axis=1) > 0.08)[0]
    cols = np.where(detail.mean(axis=0) > 0.08)[0]
    if len(rows) > int(h * 0.45) and len(cols) > int(w * 0.35):
        fx0, fx1 = int(cols[0]), int(cols[-1]) + 1
        fy0, fy1 = int(rows[0]), int(rows[-1]) + 1
        pad = max(6, int(round((fx1 - fx0) * 0.036)))
        return img.crop((max(0, fx0 - pad), max(0, fy0 - pad), min(w, fx1 + pad), min(h, fy1 + pad)))
    return img


def extract_circular_coin_icon(img: Image.Image, target_sz: int) -> Image.Image:
    """Detects the circular medallion badge against studio background and cuts a crisp AA coin."""
    rgb = np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0
    h, w, _ = rgb.shape
    bg = fit_backdrop_surface(rgb)
    dist = np.linalg.norm(rgb - bg, axis=2)
    fg = dist > 0.095
    fg = ndimage.binary_fill_holes(fg)
    ys, xs = np.where(fg)
    if len(xs) > 100:
        cx = 0.5 * (xs.min() + xs.max())
        cy = 0.5 * (ys.min() + ys.max())
        rad = 0.485 * min(xs.max() - xs.min(), ys.max() - ys.min())
        if rad > min(w, h) * 0.20:
            x0 = max(0, int(round(cx - rad)))
            y0 = max(0, int(round(cy - rad)))
            x1 = min(w, int(round(cx + rad)))
            y1 = min(h, int(round(cy + rad)))
            img = img.crop((x0, y0, x1, y1))
    sq = img.convert("RGBA").resize((target_sz, target_sz), Image.Resampling.LANCZOS)
    hi = target_sz * 4
    mask_hi = Image.new("L", (hi, hi), 0)
    d = ImageDraw.Draw(mask_hi)
    d.ellipse([2, 2, hi - 3, hi - 3], fill=255)
    mask = mask_hi.resize((target_sz, target_sz), Image.Resampling.LANCZOS)
    sq.putalpha(mask)
    return sq


def _border_weld(arr: np.ndarray, axis: int, border_frac: float) -> np.ndarray:
    """Smoothly welds opposite edges along one axis without ghosting interior geometric patterns."""
    n = arr.shape[axis]
    half = n // 2
    shifted = np.roll(arr, half, axis=axis)
    t = np.abs(np.linspace(-1.0, 1.0, n, dtype=np.float32))
    cut = 1.0 - max(0.03, min(0.45, border_frac))
    w = 0.5 * (1.0 + np.cos(np.pi * np.clip((t - cut) / max(1e-4, 1.0 - cut), 0.0, 1.0)))
    if axis == 0:
        mask = w[:, None, None]
    else:
        mask = w[None, :, None]
    return arr * mask + shifted * (1.0 - mask)


def make_seamless_tile(img: Image.Image, target_sz: int, material_class: str = "") -> Image.Image:
    """Exports 1024x1024 100% seamless PBR tile while preserving geometric patterns (masonry, astrolabe, planks)."""
    src = img.convert("RGB")
    if material_class == "stone_wall":
        # Snap top/bottom cleanly to exact horizontal mortar courses so 12 courses wrap with zero ghost bricks!
        arr_raw = np.asarray(src, dtype=np.float32) / 255.0
        lum_raw = 0.299 * arr_raw[:, :, 0] + 0.587 * arr_raw[:, :, 1] + 0.114 * arr_raw[:, :, 2]
        row_m = lum_raw.mean(axis=1)
        mortars = np.where(row_m < np.percentile(row_m, 12))[0]
        groups: list[list[int]] = []
        for y in mortars:
            if not groups or int(y) > groups[-1][-1] + max(4, src.height // 180):
                groups.append([int(y)])
            else:
                groups[-1].append(int(y))
        centers = [int(round(float(np.mean(g)))) for g in groups]
        if len(centers) >= 4:
            y_top = centers[0]
            y_bot = centers[-1]
            if (y_bot - y_top) > src.height * 0.85:
                src = src.crop((0, y_top, src.width, y_bot))

    im = src.resize((target_sz, target_sz), Image.Resampling.LANCZOS)
    arr = np.asarray(im, dtype=np.float32) / 255.0

    # Flatten low-frequency studio lighting falloff so large tiled floors/walls stay completely even
    low_freq = np.stack(
        [ndimage.gaussian_filter(arr[:, :, c], sigma=target_sz * 0.14, mode="reflect") for c in range(3)],
        axis=2,
    )
    mean_col = np.mean(arr, axis=(0, 1), keepdims=True)
    arr = np.clip(arr - (low_freq - mean_col) * 0.72, 0.0, 1.0)

    # Measure native edge continuity vs interior neighbor gradient to preserve crisp native-seamless patterns!
    inner_dy = max(1e-4, float(np.abs(arr[1:, :] - arr[:-1, :]).mean()))
    inner_dx = max(1e-4, float(np.abs(arr[:, 1:] - arr[:, :-1]).mean()))
    edge_dy = float(np.abs(arr[0, :] - arr[-1, :]).mean())
    edge_dx = float(np.abs(arr[:, 0] - arr[:, -1]).mean())
    dy_ratio = edge_dy / inner_dy
    dx_ratio = edge_dx / inner_dx

    if material_class in ("metal_brass", "velvet_cloth"):
        # Already natively periodic! Only apply an ultra-tight micro-seam polish if needed.
        out = arr
        if dy_ratio > 1.15:
            out = _border_weld(out, axis=0, border_frac=0.05)
        if dx_ratio > 1.15:
            out = _border_weld(out, axis=1, border_frac=0.05)
        seamless = out
    elif material_class == "stone_wall":
        # Preserve crisp horizontal masonry courses; weld narrow borders only!
        out = _border_weld(arr, axis=0, border_frac=0.035)
        if dx_ratio > 1.05:
            out = _border_weld(out, axis=1, border_frac=0.05)
        seamless = out
    elif material_class == "wood_satin":
        # Horizontal planks align vertically; apply clean horizontal seamless blend + subtle vertical edge weld
        out = _border_weld(arr, axis=1, border_frac=0.22)
        if dy_ratio > 1.05:
            out = _border_weld(out, axis=0, border_frac=0.04)
        seamless = out
    elif material_class == "oil_lacquer":
        # Smooth organic fluid swirls: tight border weld preserves marbled veins crisply!
        out = _border_weld(arr, axis=0, border_frac=0.14 if dy_ratio > 1.1 else 0.05)
        out = _border_weld(out, axis=1, border_frac=0.12 if dx_ratio > 1.1 else 0.05)
        seamless = out
    else:
        # Organic Tant paper, stone, oak, water vellum: smooth periodic diamond crossfade
        h, w, _ = arr.shape
        shifted = np.roll(np.roll(arr, h // 2, axis=0), w // 2, axis=1)
        y = np.abs(np.linspace(-1.0, 1.0, h, dtype=np.float32))
        x = np.abs(np.linspace(-1.0, 1.0, w, dtype=np.float32))
        wy = 0.5 * (1.0 + np.cos(np.pi * np.clip((y - 0.58) / 0.42, 0.0, 1.0)))
        wx = 0.5 * (1.0 + np.cos(np.pi * np.clip((x - 0.58) / 0.42, 0.0, 1.0)))
        mask = (wy[:, None] * wx[None, :])[:, :, None]
        seamless = arr * mask + shifted * (1.0 - mask)

    return Image.fromarray(np.clip(seamless * 255.0, 0, 255).astype(np.uint8), mode="RGB")


def synthesize_tile_normal_map(rgb_img: Image.Image, material_class: str = "") -> Image.Image:
    """Synthesizes a 100% seamlessly tileable tangent-space normal map (multi-scale wrap Sobel)."""
    arr = np.asarray(rgb_img.convert("RGB"), dtype=np.float32) / 255.0
    lum = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]

    # Per-material physical relief calibration
    strength_map = {
        "stone_wall": 3.8,
        "wood_satin": 3.0,
        "wood_oak": 2.4,
        "metal_brass": 2.8,
        "stone_matte": 2.4,
        "stone_arid": 2.7,
        "stone_frost": 2.5,
        "water_gloss": 2.1,
        "oil_lacquer": 2.0,
        "velvet_cloth": 2.6,
    }
    strength = strength_map.get(material_class, 2.6)

    fine = ndimage.gaussian_filter(lum, sigma=0.85, mode="wrap")
    mid = ndimage.gaussian_filter(lum, sigma=2.4, mode="wrap")
    broad = ndimage.gaussian_filter(lum, sigma=5.5, mode="wrap")

    if material_class == "stone_wall":
        height = fine * 0.35 + mid * 0.40 + broad * 0.25
    elif material_class in ("velvet_cloth", "metal_brass"):
        height = fine * 0.72 + mid * 0.28
    elif material_class in ("oil_lacquer", "water_gloss"):
        height = fine * 0.30 + mid * 0.45 + broad * 0.25
    else:
        height = fine * 0.55 + mid * 0.33 + broad * 0.12

    gx = ndimage.sobel(height, axis=1, mode="wrap") * strength
    gy = ndimage.sobel(height, axis=0, mode="wrap") * strength
    nx = -gx
    ny = -gy
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx, ny, nz = nx / norm, ny / norm, nz / norm
    out = np.dstack([
        np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8),
        np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8),
        np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8),
    ])
    return Image.fromarray(out, mode="RGB")


def synthesize_tile_roughness_map(rgb_img: Image.Image, material_class: str = "") -> Image.Image:
    """Synthesizes a 100% seamlessly tileable physically-calibrated Roughness Map (*_r.png, 8-bit L)."""
    arr = np.asarray(rgb_img.convert("RGB"), dtype=np.float32) / 255.0
    lum = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    cmax = np.max(arr, axis=2)
    cmin = np.min(arr, axis=2)
    sat = (cmax - cmin) / np.maximum(cmax, 1e-4)

    # Wrapped local contrast (pores/crevices/mortar seams are darker & rougher!)
    smooth_lum = ndimage.gaussian_filter(lum, sigma=2.0, mode="wrap")
    broad_lum = ndimage.gaussian_filter(lum, sigma=18.0, mode="wrap")
    rel = np.clip(0.5 + (smooth_lum - broad_lum) * 2.2, 0.0, 1.0)
    # Normalized absolute brightness (percentile-based so highlights/crevices separate cleanly)
    p5, p95 = float(np.percentile(smooth_lum, 5)), float(np.percentile(smooth_lum, 95))
    norm_l = np.clip((smooth_lum - p5) / max(0.05, p95 - p5), 0.0, 1.0)

    if material_class == "stone_wall":
        # Deep mortar crevices ultra-matte (0.96), beveled ashlar faces (0.76..0.88), moss slightly rougher
        crevice = np.clip((0.42 - norm_l) / 0.42, 0.0, 1.0)
        rough = 0.85 - 0.10 * norm_l + 0.13 * crevice - 0.05 * (rel - 0.5)
        rough = np.clip(rough, 0.70, 0.96)
    elif material_class == "stone_frost":
        # Frosted Washi stone with glistening ice crystal veins (0.52..0.84)
        rough = 0.82 - 0.26 * norm_l - 0.08 * sat
        rough = np.clip(rough, 0.52, 0.86)
    elif material_class == "stone_arid":
        rough = 0.94 - 0.14 * norm_l - 0.05 * (rel - 0.5)
        rough = np.clip(rough, 0.78, 0.96)
    elif material_class == "wood_satin":
        # Satin carved cedar/walnut: dark plank grooves matte (0.84), satin wood ridges (0.56)
        groove = np.clip((0.35 - norm_l) / 0.35, 0.0, 1.0)
        rough = 0.74 - 0.16 * norm_l + 0.14 * groove
        rough = np.clip(rough, 0.54, 0.86)
    elif material_class == "wood_oak":
        # Oil-polished cartographer oak table: warm satin polish (0.44..0.72)
        rough = 0.68 - 0.22 * norm_l - 0.06 * (rel - 0.5)
        rough = np.clip(rough, 0.44, 0.74)
    elif material_class == "metal_brass":
        # Bright champagne-gold filigree inlays sleek (0.20..0.30), brushed steel satin (0.36..0.48), recesses (0.58)
        is_gold = np.clip((arr[:, :, 0] - arr[:, :, 2] - 0.04) * 3.2, 0.0, 1.0)
        rough = 0.48 - 0.22 * is_gold - 0.08 * norm_l + 0.10 * (1.0 - rel)
        rough = np.clip(rough, 0.20, 0.58)
    elif material_class == "water_gloss":
        # Glossy translucent cerulean Washi water (0.10..0.34), foam crests slightly rougher
        rough = 0.14 + 0.18 * np.power(norm_l, 1.6)
        rough = np.clip(rough, 0.10, 0.34)
    elif material_class == "oil_lacquer":
        # Glossy wet urushi obsidian-amber lacquer (0.07..0.26)
        rough = 0.22 - 0.13 * norm_l - 0.05 * sat
        rough = np.clip(rough, 0.07, 0.28)
    elif material_class == "velvet_cloth":
        # Deep tactile woven indigo-slate bookcloth/velvet (0.84..0.97)
        rough = 0.95 - 0.10 * norm_l - 0.04 * (rel - 0.5)
        rough = np.clip(rough, 0.84, 0.97)
    else:
        # stone_matte (Tant cotton cardstock limestone): 0.78..0.94
        rough = 0.92 - 0.13 * norm_l - 0.05 * (rel - 0.5)
        rough = np.clip(rough, 0.76, 0.95)

    rough = ndimage.gaussian_filter(rough, sigma=0.7, mode="wrap")
    return Image.fromarray(np.round(np.clip(rough, 0.04, 0.98) * 255.0).astype(np.uint8), mode="L")


def enforce_godot_mipmap_imports() -> int:
    """Enforces mipmaps/generate=true, compress/mode=0, and normal_map=1 on *_n.png across all .png.import."""
    updated = 0
    for imp_p in sorted(OUT_ROOT.rglob("*.png.import")):
        txt = imp_p.read_text(encoding="utf-8", errors="ignore")
        new_txt = re.sub(r"mipmaps/generate=(?:true|false)", "mipmaps/generate=true", txt)
        new_txt = re.sub(r"compress/mode=\d+", "compress/mode=0", new_txt)
        if imp_p.name.endswith("_n.png.import"):
            new_txt = re.sub(r"compress/normal_map=\d+", "compress/normal_map=1", new_txt)
        else:
            new_txt = re.sub(r"compress/normal_map=\d+", "compress/normal_map=0", new_txt)
        if new_txt != txt:
            imp_p.write_text(new_txt, encoding="utf-8")
            updated += 1
    return updated


def find_raw_for_asset(asset: dict) -> Path | None:
    if asset.get("output_rel"):
        p = ROOT / asset["output_rel"]
        return p if p.exists() else None
    for ext in ("png", "jpg", "jpeg", "webp"):
        p = RAW_DIR / f"{asset['id']}.{ext}"
        if p.exists():
            return p
    return None


def make_contact_sheet(items: list[tuple[str, Path]], out_path: Path) -> None:
    if not items:
        return
    cols = min(4, len(items))
    rows = math.ceil(len(items) / cols)
    cell_w, cell_h = 360, 400
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (38, 42, 52))
    draw = ImageDraw.Draw(sheet)

    ck = 16
    for idx, (label, png_path) in enumerate(items):
        r, c = divmod(idx, cols)
        ox, oy = c * cell_w, r * cell_h
        for y in range(oy + 24, oy + cell_h - 12, ck):
            for x in range(ox + 10, ox + cell_w - 10, ck):
                light = (((x - ox) // ck) + ((y - oy) // ck)) % 2 == 0
                col = (198, 202, 210) if light else (142, 146, 156)
                draw.rectangle([x, y, min(x + ck, ox + cell_w - 10), min(y + ck, oy + cell_h - 12)], fill=col)
        try:
            im = Image.open(png_path).convert("RGBA")
            orig_w, orig_h = im.size
            kb = png_path.stat().st_size // 1024
            im.thumbnail((cell_w - 28, cell_h - 56), Image.Resampling.LANCZOS)
            px = ox + (cell_w - im.width) // 2
            py = oy + cell_h - 18 - im.height
            sheet.paste(im, (px, py), im)
            draw.line([ox + 14, oy + cell_h - 18, ox + cell_w - 14, oy + cell_h - 18], fill=(230, 60, 80), width=1)
            draw.line([ox + cell_w // 2, oy + 24, ox + cell_w // 2, oy + cell_h - 14], fill=(230, 60, 80), width=1)
            draw.text((ox + 10, oy + 6), f"{label} ({orig_w}x{orig_h}, {kb}KB)", fill=(245, 240, 225))
        except Exception as exc:
            draw.text((ox + 10, oy + 6), f"{label}: ERR {exc}", fill=(255, 120, 120))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, optimize=True)


def make_material_contact_sheet(records: list[dict], out_path: Path) -> None:
    """Shows 2x2 tiled Albedo repeat + Normal + Roughness per material to verify seamless tiling & PBR maps."""
    if not records:
        return
    tile_px = 260
    pad = 16
    row_h = tile_px + 34
    sheet_w = pad + 3 * (tile_px + pad)
    sheet_h = pad + len(records) * row_h
    sheet = Image.new("RGB", (sheet_w, sheet_h), (34, 38, 46))
    draw = ImageDraw.Draw(sheet)

    for idx, rec in enumerate(records):
        oy = pad + idx * row_h
        ap = Path(rec["albedo_fs"])
        np_p = ap.with_name(f"{ap.stem}_n.png")
        rp_p = ap.with_name(f"{ap.stem}_r.png")
        orig_im = Image.open(ap).convert("RGB")
        ow, oh = orig_im.size
        kb = ap.stat().st_size // 1024
        # 2x2 tiled preview to expose any subtle edge seam!
        half = tile_px // 2
        q = orig_im.resize((half, half), Image.Resampling.LANCZOS)
        tiled = Image.new("RGB", (tile_px, tile_px))
        tiled.paste(q, (0, 0))
        tiled.paste(q, (half, 0))
        tiled.paste(q, (0, half))
        tiled.paste(q, (half, half))

        sheet.paste(tiled, (pad, oy + 22))
        draw.text((pad, oy + 4), f"{rec['id']} 2x2 ({ow}x{oh}, {kb}KB)", fill=(245, 240, 225))

        if np_p.exists():
            nim = Image.open(np_p).convert("RGB").resize((tile_px, tile_px), Image.Resampling.LANCZOS)
            sheet.paste(nim, (pad * 2 + tile_px, oy + 22))
            draw.text((pad * 2 + tile_px, oy + 4), f"Normal ({np_p.stat().st_size // 1024}KB)", fill=(180, 210, 255))

        if rp_p.exists():
            rim = Image.open(rp_p).convert("RGB").resize((tile_px, tile_px), Image.Resampling.LANCZOS)
            sheet.paste(rim, (pad * 3 + tile_px * 2, oy + 22))
            draw.text((pad * 3 + tile_px * 2, oy + 4), f"Roughness ({rp_p.stat().st_size // 1024}KB)", fill=(235, 220, 180))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, optimize=True)


def make_pbr_showcase_sheet(records: list[dict], out_path: Path) -> None:
    """Shows Albedo | Depth (_d) | Normal (_n) | Emission (_e) side-by-side for key 2K units & props."""
    if not records:
        return
    cell = 260
    pad = 14
    row_h = cell + 30
    sheet_w = pad + 4 * (cell + pad)
    sheet_h = pad + len(records) * row_h
    sheet = Image.new("RGB", (sheet_w, sheet_h), (32, 36, 44))
    draw = ImageDraw.Draw(sheet)

    for idx, rec in enumerate(records):
        oy = pad + idx * row_h
        ap = Path(rec["albedo_fs"])
        maps = [
            ("Albedo", ap, (245, 240, 225)),
            ("Depth (_d)", ap.with_name(f"{ap.stem}_d.png"), (210, 235, 255)),
            ("Normal (_n)", ap.with_name(f"{ap.stem}_n.png"), (185, 200, 255)),
            ("Emission (_e)", ap.with_name(f"{ap.stem}_e.png"), (255, 220, 145)),
        ]
        for col_i, (title, mp, tcol) in enumerate(maps):
            ox = pad + col_i * (cell + pad)
            bg_col = (158, 162, 172) if col_i == 0 else (24, 26, 32)
            draw.rectangle([ox, oy + 20, ox + cell, oy + 20 + cell], fill=bg_col)
            if mp.exists():
                im = Image.open(mp).convert("RGBA")
                ow, oh = im.size
                im.thumbnail((cell - 12, cell - 12), Image.Resampling.LANCZOS)
                px = ox + (cell - im.width) // 2
                py = oy + 20 + (cell - im.height) // 2
                sheet.paste(im, (px, py), im)
                lbl = f"{rec['id']} {ow}x{oh}" if col_i == 0 else f"{title} ({mp.stat().st_size // 1024}KB)"
                draw.text((ox + 2, oy + 4), lbl, fill=tcol)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, optimize=True)


def process_asset(asset: dict) -> dict | None:
    if asset.get("kind") == "anchor":
        return None
    raw_p = find_raw_for_asset(asset)
    if raw_p is None:
        return None

    kind = asset.get("kind", "unit")
    vk = str(asset["visual_key"])
    facing = str(asset.get("facing", "front"))
    aid = str(asset["id"])
    target_h = int(asset.get("target_height_px", 1024 if kind in ("unit", "material") else 512))

    raw_img = Image.open(raw_p)
    sub_dir = {
        "unit": "units",
        "tarot": "relics",
        "portrait": "portraits",
        "icon": "icons",
        "material": "materials",
    }.get(kind, "misc")
    out_dir = OUT_ROOT / sub_dir
    out_dir.mkdir(parents=True, exist_ok=True)

    albedo_path = out_dir / f"{aid}.png"
    normal_path = out_dir / f"{aid}_n.png"
    emission_path = out_dir / f"{aid}_e.png"
    depth_path = out_dir / f"{aid}_d.png"
    roughness_path = out_dir / f"{aid}_r.png"
    foot_uv = [0.5, 0.98]

    if kind == "unit":
        # Export EVERY unit figurine at 1024px-1280px Ultra-HD!
        hi_h = max(1024, min(1280, target_h))
        matted = chroma_matte_and_despill(raw_img, str(asset.get("chroma_hex", "#48B870")))
        final_img, foot_uv = crop_align_normalize(matted, hi_h)
        save_png_under_budget(final_img, albedo_path)
        depth_f: np.ndarray | None = None
        if asset.get("gen_depth", True):
            depth_img, depth_f = synthesize_depth_map(final_img)
            save_png_under_budget(depth_img, depth_path)
        if asset.get("gen_normal", True):
            save_png_under_budget(synthesize_normal_map(final_img, depth_f=depth_f), normal_path)
        if asset.get("gen_emission", True):
            save_png_under_budget(synthesize_emission_mask(final_img, "unit", visual_key=vk), emission_path)
    elif kind == "material":
        mat_sz = max(1024, target_h)
        mat_cls = str(asset.get("material_class", ""))
        tile = make_seamless_tile(raw_img, mat_sz, material_class=mat_cls)
        save_png_under_budget(tile, albedo_path)
        if asset.get("gen_normal", True):
            save_png_under_budget(synthesize_tile_normal_map(tile, material_class=mat_cls), normal_path)
        if asset.get("gen_roughness", True):
            save_png_under_budget(synthesize_tile_roughness_map(tile, material_class=mat_cls), roughness_path)
    elif kind == "tarot":
        trimmed = trim_tarot_card(raw_img)
        w0, h0 = trimmed.size
        nh = target_h
        nw = max(32, int(round(w0 * (nh / float(h0)))))
        resized = trimmed.convert("RGBA").resize((nw, nh), Image.Resampling.LANCZOS)
        rounded = round_rect_alpha(resized, radius=max(10, int(round(nw * 0.04))))
        save_png_under_budget(rounded, albedo_path)
        if asset.get("gen_emission", True):
            save_png_under_budget(synthesize_emission_mask(rounded, "tarot"), emission_path)
    elif kind == "portrait":
        resized = raw_img.convert("RGBA").resize((target_h, target_h), Image.Resampling.LANCZOS)
        rounded = round_rect_alpha(resized, radius=max(16, int(round(target_h * 0.14))))
        save_png_under_budget(rounded, albedo_path)
    elif kind == "icon":
        coin = extract_circular_coin_icon(raw_img, target_h)
        save_png_under_budget(coin, albedo_path)

    def to_res(p: Path) -> str:
        return "res://" + str(p.relative_to(ROOT / "godot")).replace("\\", "/")

    return {
        "id": aid,
        "group": asset.get("group", ""),
        "kind": kind,
        "visual_key": vk,
        "facing": facing,
        "texture": to_res(albedo_path),
        "normal": to_res(normal_path) if normal_path.exists() else "",
        "emission": to_res(emission_path) if emission_path.exists() else "",
        "depth": to_res(depth_path) if depth_path.exists() else "",
        "roughness": to_res(roughness_path) if roughness_path.exists() else "",
        "foot_uv": foot_uv,
        "world_height": float(asset.get("world_height", 1.0)),
        "albedo_fs": albedo_path,
    }


def rebuild_pack_manifest(manifest: dict, processed_now: dict[str, dict]) -> Path:
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    pack_path = OUT_ROOT / "pack_manifest.json"
    existing_entries: dict = {}
    if pack_path.exists():
        try:
            existing_entries = json.loads(pack_path.read_text(encoding="utf-8")).get("entries", {})
        except Exception:
            existing_entries = {}

    entries: dict[str, dict] = dict(existing_entries)

    def to_res(p: Path) -> str:
        return "res://" + str(p.relative_to(ROOT / "godot")).replace("\\", "/")

    for asset in manifest.get("assets", []):
        if asset.get("kind") == "anchor":
            continue
        aid = asset["id"]
        vk = str(asset["visual_key"])
        facing = str(asset.get("facing", "front"))
        rec = processed_now.get(aid)
        if rec is None:
            sub_dir = {
                "unit": "units", "tarot": "relics", "portrait": "portraits",
                "icon": "icons", "material": "materials",
            }.get(asset.get("kind", "unit"), "misc")
            ap = OUT_ROOT / sub_dir / f"{aid}.png"
            if not ap.exists():
                continue
            np_p = OUT_ROOT / sub_dir / f"{aid}_n.png"
            ep_p = OUT_ROOT / sub_dir / f"{aid}_e.png"
            dp_p = OUT_ROOT / sub_dir / f"{aid}_d.png"
            rp_p = OUT_ROOT / sub_dir / f"{aid}_r.png"
            rec = {
                "kind": asset.get("kind", "unit"),
                "texture": to_res(ap),
                "normal": to_res(np_p) if np_p.exists() else "",
                "emission": to_res(ep_p) if ep_p.exists() else "",
                "depth": to_res(dp_p) if dp_p.exists() else "",
                "roughness": to_res(rp_p) if rp_p.exists() else "",
                "foot_uv": entries.get(vk, {}).get("foot_uv", [0.5, 0.98]),
                "world_height": float(asset.get("world_height", 1.0)),
            }
        ent = entries.setdefault(
            vk,
            {"kind": rec["kind"], "world_height": rec["world_height"], "foot_uv": rec["foot_uv"]},
        )
        if facing == "back":
            ent["back_texture"] = rec["texture"]
            if rec.get("normal"):
                ent["back_normal"] = rec["normal"]
            if rec.get("emission"):
                ent["back_emission"] = rec["emission"]
            if rec.get("depth"):
                ent["back_depth"] = rec["depth"]
        else:
            ent["texture"] = rec["texture"]
            if rec.get("normal"):
                ent["normal"] = rec["normal"]
            if rec.get("emission"):
                ent["emission"] = rec["emission"]
            if rec.get("depth"):
                ent["depth"] = rec["depth"]
            if rec.get("roughness"):
                ent["roughness"] = rec["roughness"]
            ent["foot_uv"] = rec["foot_uv"]
            ent["world_height"] = rec["world_height"]

    clean_entries = {}
    for vk, ent in sorted(entries.items()):
        tpath = str(ent.get("texture", ""))
        if tpath.startswith("res://") and (ROOT / "godot" / tpath[6:]).exists():
            clean_entries[vk] = ent

    pack_doc = {
        "schema_version": 2,
        "pack_id": "papercraft_diorama_v1",
        "entries": clean_entries,
    }
    pack_path.write_text(json.dumps(pack_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return pack_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Element Wars v5 2K Ultra-HD AI Art & PBR Post-Processor")
    parser.add_argument("--all", action="store_true", help="Process all available raw assets")
    parser.add_argument("--group", default="", help="Comma-separated manifest groups")
    parser.add_argument("--id", default="", help="Comma-separated asset IDs")
    parser.add_argument("--enforce-imports-only", action="store_true", help="Only enforce .png.import mipmap/lossless/normal flags")
    parser.add_argument("--probe", default="", help="Single-file matting smoke test path")
    parser.add_argument("--chroma", default="#48B870", help="Chroma hex for --probe")
    parser.add_argument("--out-dir", default="", help="Output directory for --probe")
    parser.add_argument("--json", action="store_true", help="JSON summary output")
    args = parser.parse_args()

    if args.enforce_imports_only:
        mip_fixed = enforce_godot_mipmap_imports()
        print(f"Enforced mipmap/lossless/normal flags across .png.import files ({mip_fixed} updated)")
        return 0

    if args.probe:
        p = Path(args.probe)
        out_d = Path(args.out_dir) if args.out_dir else QA_DIR / "probe"
        out_d.mkdir(parents=True, exist_ok=True)
        raw = Image.open(p)
        mat = chroma_matte_and_despill(raw, args.chroma)
        norm_im, foot_uv = crop_align_normalize(mat, 1024)
        ap = out_d / f"{p.stem}_albedo.png"
        dp = out_d / f"{p.stem}_depth.png"
        np_p = out_d / f"{p.stem}_normal.png"
        ep_p = out_d / f"{p.stem}_emission.png"
        save_png_under_budget(norm_im, ap)
        depth_im, depth_f = synthesize_depth_map(norm_im)
        save_png_under_budget(depth_im, dp)
        save_png_under_budget(synthesize_normal_map(norm_im, depth_f=depth_f), np_p)
        save_png_under_budget(synthesize_emission_mask(norm_im, "unit"), ep_p)
        make_contact_sheet([(p.stem, ap)], out_d / f"{p.stem}_qa.png")
        print(json.dumps({
            "ok": True, "albedo": str(ap), "depth": str(dp), "normal": str(np_p), "emission": str(ep_p),
            "qa_sheet": str(out_d / f"{p.stem}_qa.png"), "size": list(norm_im.size), "foot_uv": foot_uv,
        }, indent=2))
        return 0

    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    want_groups = {g.strip() for g in args.group.split(",") if g.strip()}
    want_ids = {i.strip() for i in args.id.split(",") if i.strip()}

    processed_now: dict[str, dict] = {}
    sheets_by_group: dict[str, list[tuple[str, Path]]] = {}
    mat_recs_by_group: dict[str, list[dict]] = {}
    showcase_recs: list[dict] = []
    showcase_ids = {
        "hero_storm_forger_front", "hero_frost_alchemist_front", "hero_pyro_gale_front",
        "enemy_boss_furnace_front", "enemy_boss_furnace_vent_front",
        "prop_conduit", "prop_ice_block", "prop_iron_spike",
    }

    for asset in manifest.get("assets", []):
        if asset.get("kind") == "anchor":
            continue
        if want_ids and asset["id"] not in want_ids:
            continue
        if want_groups and asset.get("group", "") not in want_groups:
            continue
        rec = process_asset(asset)
        if rec is not None:
            processed_now[asset["id"]] = rec
            if rec["kind"] == "material":
                mat_recs_by_group.setdefault(rec["group"], []).append(rec)
            else:
                sheets_by_group.setdefault(rec["group"], []).append((rec["id"], rec["albedo_fs"]))
            if rec["id"] in showcase_ids:
                showcase_recs.append(rec)
            if not args.json:
                extras = []
                if rec.get("depth"):
                    extras.append("D")
                if rec.get("normal"):
                    extras.append("N")
                if rec.get("roughness"):
                    extras.append("R")
                if rec.get("emission"):
                    extras.append("E")
                print(f"[PROC] {rec['id']:32s} -> {rec['texture']} maps=[{''.join(extras)}] foot={rec['foot_uv']}")

    pack_path = rebuild_pack_manifest(manifest, processed_now)
    mip_fixed = enforce_godot_mipmap_imports()
    qa_sheets = []
    for grp, items in sorted(sheets_by_group.items()):
        sp = QA_DIR / f"contact_sheet_{grp}.png"
        make_contact_sheet(items, sp)
        qa_sheets.append(str(sp.relative_to(ROOT)))
    for grp, recs in sorted(mat_recs_by_group.items()):
        sp = QA_DIR / f"contact_sheet_{grp}.png"
        make_material_contact_sheet(recs, sp)
        qa_sheets.append(str(sp.relative_to(ROOT)))
    if showcase_recs:
        sp = QA_DIR / "contact_sheet_pbr_showcase.png"
        make_pbr_showcase_sheet(showcase_recs, sp)
        qa_sheets.append(str(sp.relative_to(ROOT)))

    if args.json:
        print(json.dumps({
            "ok": True,
            "processed_count": len(processed_now),
            "pack_manifest": str(pack_path.relative_to(ROOT)),
            "qa_sheets": qa_sheets,
        }, ensure_ascii=False, indent=2))
    else:
        print(
            f"Updated {pack_path.relative_to(ROOT)} ({len(processed_now)} assets processed, "
            f"{len(qa_sheets)} QA sheets, {mip_fixed} mipmap imports enabled)"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
