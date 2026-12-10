#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#   "pillow>=10.4.0",
#   "numpy>=1.26.0",
#   "scipy>=1.13.0",
# ]
# ///
"""Element Wars v5 - Automated 3D Papercraft Asset Processor & QA Contact Sheet Builder.

Processes raw studio chroma captures from art/raw/ into game-ready textures under
godot/assets/papercraft/:
  - Polynomial studio backdrop modeling + shadow-safe chromaticity matting (zero green/pink halo)
  - Edge chroma de-spill & connected-component noise removal
  - Bottom foot-centroid auto-alignment & target-height normalization
  - Tangent-space Normal Map (*_n.png) synthesis (distance-field curvature + Sobel micro-detail)
  - Magic Emission / Foil Mask (*_e.png) extraction (keeps matte cotton paper dark, glows elements)
  - Rounded Tarot card / Portrait / Icon export
  - Emits godot/assets/papercraft/pack_manifest.json + art/qa/contact_sheet_<group>.png

Usage:
  uv run --script tools/art_process.py --all
  uv run --script tools/art_process.py --group=stage1_units
  uv run --script tools/art_process.py --id=hero_storm_forger_front
  uv run --script tools/art_process.py --probe=/path/to/raw.jpg --chroma=#48B870 --out-dir=/tmp/probe
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = ROOT / "art" / "manifest.json"
RAW_DIR = ROOT / "art" / "raw"
OUT_ROOT = ROOT / "godot" / "assets" / "papercraft"
QA_DIR = ROOT / "art" / "qa"


def hex_to_rgb01(h: str) -> np.ndarray:
    s = h.strip().lstrip("#")
    return np.array([int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)], dtype=np.float32) / 255.0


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
    # Subsample border pixels for instant least-squares solve
    step = max(1, len(bx) // 4000)
    bx, by, bcol = bx[::step], by[::step], bcol[::step]

    A = np.stack([np.ones_like(bx), bx, by, bx * bx, bx * by, by * by], axis=1)
    coef, _, _, _ = np.linalg.lstsq(A, bcol, rcond=None)  # (6, 3)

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
    """Shadow-safe studio chroma matting with border floodfill and boundary color de-spill."""
    rgb = np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0
    h, w, _ = rgb.shape
    bg = fit_backdrop_surface(rgb)

    # Decompose pixel relative to local studio backdrop vector (shadow-invariant chromaticity!)
    bg_norm = np.linalg.norm(bg, axis=2, keepdims=True) + 1e-5
    bg_unit = bg / bg_norm
    proj = np.sum(rgb * bg_unit, axis=2, keepdims=True)
    # Shadow ratio: studio floor shadows have ratio ~0.40..1.05 along the same backdrop color vector
    ratio = proj / bg_norm
    perp = np.linalg.norm(rgb - proj * bg_unit, axis=2)

    # Also compute pure hue/chromaticity dominance for green vs magenta backdrops
    ref = hex_to_rgb01(chroma_hex)
    is_green = bool(ref[1] > max(ref[0], ref[2]) + 0.08)
    is_magenta = bool(min(ref[0], ref[2]) > ref[1] + 0.06)

    if is_green:
        dom = rgb[:, :, 1] - np.maximum(rgb[:, :, 0], rgb[:, :, 2])
    elif is_magenta:
        dom = np.minimum(rgb[:, :, 0], rgb[:, :, 2]) - rgb[:, :, 1]
    else:
        dom = np.zeros((h, w), dtype=np.float32)

    # Background candidate: small perpendicular chromatic deviation AND backdrop-like luminance ratio.
    # For green chroma screens, require genuine relative green dominance so white/silver cardstock armor
    # lit by green floor bounce light NEVER gets clipped while cast floor shadows still vanish cleanly.
    # For magenta screens, cast warm shadows attenuate blue, so keep chromaticity-vector matching.
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    rel_dom = dom / np.maximum(lum, 0.20)
    if is_green:
        is_bg_color = (
            ((perp < 0.082) & (rel_dom > 0.125) & (ratio[:, :, 0] > 0.34) & (ratio[:, :, 0] < 1.22))
            | ((perp < 0.118) & (rel_dom > 0.165) & (dom > 0.075) & (ratio[:, :, 0] > 0.28) & (ratio[:, :, 0] < 1.25))
        )
    elif is_magenta:
        is_bg_color = (
            ((perp < 0.085) & (ratio[:, :, 0] > 0.32) & (ratio[:, :, 0] < 1.22))
            | ((perp < 0.120) & (dom > 0.045) & (ratio[:, :, 0] > 0.26) & (ratio[:, :, 0] < 1.25))
        )
    else:
        is_bg_color = (perp < 0.082) & (ratio[:, :, 0] > 0.34) & (ratio[:, :, 0] < 1.22)

    # Border-connected floodfill ensures interior matching details inside closed armor stay intact,
    # while exterior backdrop + cast shadows around the figurine are removed!
    seed = np.zeros((h, w), dtype=bool)
    seed[0, :] = is_bg_color[0, :]
    seed[-1, :] = is_bg_color[-1, :]
    seed[:, 0] = is_bg_color[:, 0]
    seed[:, -1] = is_bg_color[:, -1]
    ext_bg = ndimage.binary_propagation(seed, mask=is_bg_color)

    # Also remove enclosed background pockets (e.g., between legs / inside astrolabe)
    # ONLY when chroma dominance is genuinely strong (prevents eating shadowed white armor!).
    tight_bg = (perp < 0.055) & (ratio[:, :, 0] > 0.42) & (ratio[:, :, 0] < 1.16)
    if is_green:
        tight_bg = tight_bg & (rel_dom > 0.18) & (dom > 0.095)
    elif is_magenta:
        tight_bg = tight_bg & (dom > 0.075)
    bg_mask = ext_bg | tight_bg

    # Smooth soft alpha transition strictly inside a narrow 3px boundary band
    fg_hard = ~bg_mask
    # Remove tiny detached noise specks (< 0.015% of image area) while preserving floating ice shards
    labeled, num_feat = ndimage.label(fg_hard)
    if num_feat > 1:
        sizes = ndimage.sum(fg_hard, labeled, range(1, num_feat + 1))
        min_keep = max(28, int(h * w * 0.00012))
        keep_ids = {i + 1 for i, sz in enumerate(sizes) if sz >= min_keep}
        fg_hard = np.isin(labeled, list(keep_ids))

    # Build soft edge alpha from chromatic perpendicular distance inside a 3px ring around fg boundary
    dil = ndimage.binary_dilation(fg_hard, iterations=2)
    ero = ndimage.binary_erosion(fg_hard, iterations=2)
    band = dil & (~ero)

    alpha = fg_hard.astype(np.float32)
    # Soft ramp inside boundary band based on perpendicular color distance from backdrop
    soft_a = np.clip((perp - 0.048) / 0.075, 0.0, 1.0)
    alpha = np.where(band, np.where(fg_hard, np.maximum(soft_a, 0.25), soft_a * 0.65), alpha)
    alpha = ndimage.gaussian_filter(alpha, sigma=0.55)
    alpha = np.where(bg_mask & (~dil), 0.0, alpha)
    alpha = np.clip((alpha - 0.06) / 0.90, 0.0, 1.0)

    # Chroma de-spill on semi-transparent & outer 4px rim pixels (eliminates green/pink halo!)
    rim = ndimage.binary_dilation(alpha > 0.02, iterations=1) & (~ndimage.binary_erosion(alpha > 0.96, iterations=4))
    out_rgb = rgb.copy()
    if is_green:
        avg_rb = 0.5 * (out_rgb[:, :, 0] + out_rgb[:, :, 2])
        spill = np.maximum(0.0, out_rgb[:, :, 1] - np.maximum(out_rgb[:, :, 0], out_rgb[:, :, 2]))
        out_rgb[:, :, 1] = np.where(rim, np.minimum(out_rgb[:, :, 1], avg_rb + 0.04), out_rgb[:, :, 1])
        # Subtle lift on darkened shadow fringe
        out_rgb[:, :, 0] = np.where(rim, np.clip(out_rgb[:, :, 0] + spill * 0.18, 0, 1), out_rgb[:, :, 0])
        out_rgb[:, :, 2] = np.where(rim, np.clip(out_rgb[:, :, 2] + spill * 0.14, 0, 1), out_rgb[:, :, 2])
    elif is_magenta:
        max_g = out_rgb[:, :, 1]
        # Suppress pink/magenta cast on boundary pixels only
        avg_rb = 0.5 * (out_rgb[:, :, 0] + out_rgb[:, :, 2])
        excess = np.maximum(0.0, np.minimum(out_rgb[:, :, 0], out_rgb[:, :, 2]) - max_g)
        pull = np.where(rim, excess * 0.78, 0.0)
        out_rgb[:, :, 0] = np.clip(out_rgb[:, :, 0] - pull * 0.65, 0.0, 1.0)
        out_rgb[:, :, 2] = np.clip(out_rgb[:, :, 2] - pull * 0.75, 0.0, 1.0)
        out_rgb[:, :, 1] = np.clip(out_rgb[:, :, 1] + pull * 0.22, 0.0, 1.0)
        _ = avg_rb

    # Un-premultiply subtle backdrop tint on semi-transparent pixels
    semi = (alpha > 0.02) & (alpha < 0.92)
    for c in range(3):
        clean_c = (out_rgb[:, :, c] - (1.0 - alpha) * bg[:, :, c]) / np.maximum(alpha, 0.18)
        out_rgb[:, :, c] = np.where(semi, np.clip(clean_c, 0.0, 1.0), out_rgb[:, :, c])

    rgba = np.dstack([
        np.round(out_rgb * 255.0).astype(np.uint8),
        np.round(alpha * 255.0).astype(np.uint8),
    ])
    return Image.fromarray(rgba, mode="RGBA")


def crop_align_normalize(rgba_img: Image.Image, target_height: int) -> tuple[Image.Image, list[float]]:
    """Crops cleanly, normalizes height, and centers the foot-mass horizontally on the bottom baseline."""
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

    # Compute weighted horizontal centroid of the bottom 12% opaque mass (feet / base contact)
    rarr = np.asarray(resized, dtype=np.uint8)
    ralpha = rarr[:, :, 3].astype(np.float32)
    foot_band_y = max(0, int(nh * 0.88))
    band = ralpha[foot_band_y:, :]
    bx = np.arange(nw, dtype=np.float32)[None, :]
    mass = float(band.sum())
    foot_cx = float((band * bx).sum() / mass) if mass > 1.0 else nw * 0.5

    # Pad symmetrically around foot_cx so foot sits dead-center at canvas width/2!
    pad_top = max(8, int(round(nh * 0.03)))
    pad_bot = max(6, int(round(nh * 0.02)))
    half_w = int(math.ceil(max(foot_cx, nw - foot_cx))) + max(12, int(round(nh * 0.03)))
    canvas_w = max(half_w * 2, int(round(nh * 0.72)))
    canvas_h = nh + pad_top + pad_bot
    paste_x = int(round(canvas_w * 0.5 - foot_cx))
    paste_y = pad_top

    canvas = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    canvas.paste(resized, (paste_x, paste_y), resized)
    foot_uv = [0.5, round((paste_y + nh) / float(canvas_h), 4)]
    return canvas, foot_uv


def synthesize_normal_map(rgba_img: Image.Image, strength: float = 2.1) -> Image.Image:
    """Synthesizes a smooth tangent-space normal map combining 3D silhouette curvature + paper micro-relief."""
    arr = np.asarray(rgba_img, dtype=np.float32) / 255.0
    rgb = arr[:, :, :3]
    alpha = arr[:, :, 3]

    # Luminance micro-relief (paper fold detail)
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    lum_smooth = ndimage.gaussian_filter(lum, sigma=1.1)

    # Smooth 3D cylindrical/pillow dome curvature from alpha distance transform
    dist = ndimage.distance_transform_edt(alpha > 0.25).astype(np.float32)
    max_d = max(1.0, float(dist.max()))
    dome = np.sqrt(np.clip(dist / (max_d * 0.55), 0.0, 1.0))
    dome = ndimage.gaussian_filter(dome, sigma=max(2.0, min(rgba_img.size) * 0.015))

    height = dome * 0.72 + lum_smooth * 0.28
    gx = ndimage.sobel(height, axis=1) * strength
    gy = ndimage.sobel(height, axis=0) * strength

    nx = -gx
    ny = -gy  # Godot OpenGL/Vulkan tangent space: +Y up or standard image Y
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx, ny, nz = nx / norm, ny / norm, nz / norm

    # Neutral normal (0.5, 0.5, 1.0) outside alpha mask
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


def synthesize_emission_mask(rgba_img: Image.Image, kind: str = "unit") -> Image.Image:
    """Extracts glowing magical energy (lightning, frost crystal, flame, acid, visor) or gold-foil sheen."""
    arr = np.asarray(rgba_img, dtype=np.float32) / 255.0
    rgb = arr[:, :, :3]
    alpha = arr[:, :, 3]
    cmax = np.max(rgb, axis=2)
    cmin = np.min(rgb, axis=2)
    sat = (cmax - cmin) / np.maximum(cmax, 1e-4)
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]

    if kind == "tarot":
        # Highlight bright gold foil & radiant elemental emblems for foil glint mask
        gold = (rgb[:, :, 0] > 0.58) & (rgb[:, :, 1] > 0.44) & (rgb[:, :, 2] < rgb[:, :, 0] * 0.78)
        bright_magic = (sat > 0.45) & (lum > 0.48)
        em = np.where(gold | bright_magic, np.clip(lum * 1.15, 0.0, 1.0), 0.0)
        em = ndimage.gaussian_filter(em, sigma=0.7) * alpha
        em_rgb = rgb * em[:, :, None]
    else:
        # Vibrant glowing magic: bright cyan/aqua, blazing orange-gold, vivid acid emerald, electric yellow/violet
        is_cyan = (rgb[:, :, 2] > 0.58) & (rgb[:, :, 1] > 0.55) & (rgb[:, :, 0] < 0.55) & (sat > 0.36)
        is_fire = (rgb[:, :, 0] > 0.78) & (rgb[:, :, 1] > 0.34) & (rgb[:, :, 2] < 0.38) & (sat > 0.52)
        is_acid = (rgb[:, :, 1] > 0.60) & (rgb[:, :, 0] < 0.48) & (rgb[:, :, 2] < 0.55) & (sat > 0.42)
        is_spark = (sat > 0.42) & (lum > 0.64) & (rgb[:, :, 0] > 0.65)
        magic = is_cyan | is_fire | is_acid | is_spark
        strength = np.where(magic, np.clip((lum - 0.32) * 1.55 * (0.5 + 0.5 * sat), 0.0, 1.0), 0.0)
        strength = ndimage.gaussian_filter(strength, sigma=0.8) * alpha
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
        # Muted sage/linen table: snap directly to the bright ivory cardstock frame!
        bright = (lum > 0.84) & (rgb[:, :, 0] > 0.86) & (rgb[:, :, 1] > 0.83)
        rows = np.where(bright.mean(axis=1) > 0.12)[0]
        cols = np.where(bright.mean(axis=0) > 0.12)[0]
        if len(rows) > int(h * 0.50) and len(cols) > int(w * 0.40):
            return img.crop((int(cols[0]), int(rows[0]), int(cols[-1]) + 1, int(rows[-1]) + 1))

    # Bright cream table: detect the high-frequency ornate gold filigree frame & expand by ivory rim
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
    # Fill interior of coin and keep central main component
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
    # Anti-aliased circular mask at 4x supersampling
    sq = img.convert("RGBA").resize((target_sz, target_sz), Image.Resampling.LANCZOS)
    hi = target_sz * 4
    mask_hi = Image.new("L", (hi, hi), 0)
    d = ImageDraw.Draw(mask_hi)
    d.ellipse([2, 2, hi - 3, hi - 3], fill=255)
    mask = mask_hi.resize((target_sz, target_sz), Image.Resampling.LANCZOS)
    sq.putalpha(mask)
    return sq


def make_seamless_tile(img: Image.Image, target_sz: int) -> Image.Image:
    """Normalizes lighting flatly and applies periodic half-shift crossfade for 100% seamless PBR tiling."""
    im = img.convert("RGB").resize((target_sz, target_sz), Image.Resampling.LANCZOS)
    arr = np.asarray(im, dtype=np.float32) / 255.0

    # Flatten any low-frequency studio lighting falloff so large tiled surfaces stay completely even
    low_freq = np.stack([ndimage.gaussian_filter(arr[:, :, c], sigma=target_sz * 0.14, mode="reflect") for c in range(3)], axis=2)
    mean_col = np.mean(arr, axis=(0, 1), keepdims=True)
    arr = np.clip(arr - (low_freq - mean_col) * 0.72, 0.0, 1.0)

    # Periodic offset blend: blend original with half-shifted copy using smooth diamond center mask
    h, w, _ = arr.shape
    shifted = np.roll(np.roll(arr, h // 2, axis=0), w // 2, axis=1)
    y = np.abs(np.linspace(-1.0, 1.0, h, dtype=np.float32))
    x = np.abs(np.linspace(-1.0, 1.0, w, dtype=np.float32))
    # Smooth weight = 1 in center, 0 on edges -> eliminates every single seam cleanly
    wy = 0.5 * (1.0 + np.cos(np.pi * np.clip((y - 0.58) / 0.42, 0.0, 1.0)))
    wx = 0.5 * (1.0 + np.cos(np.pi * np.clip((x - 0.58) / 0.42, 0.0, 1.0)))
    mask = (wy[:, None] * wx[None, :])[:, :, None]
    seamless = arr * mask + shifted * (1.0 - mask)
    return Image.fromarray(np.clip(seamless * 255.0, 0, 255).astype(np.uint8), mode="RGB")


def synthesize_tile_normal_map(rgb_img: Image.Image, strength: float = 2.6) -> Image.Image:
    """Synthesizes a 100% seamlessly tileable tangent-space normal map (periodic wrap Sobel)."""
    arr = np.asarray(rgb_img.convert("RGB"), dtype=np.float32) / 255.0
    lum = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    fine = ndimage.gaussian_filter(lum, sigma=0.75, mode="wrap")
    mid = ndimage.gaussian_filter(lum, sigma=2.2, mode="wrap")
    height = fine * 0.62 + mid * 0.38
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


def enforce_godot_mipmap_imports() -> int:
    """Ensures every Godot .png.import under assets/papercraft generates crisp mipmaps (zero mosaic!)."""
    updated = 0
    for imp_p in sorted(OUT_ROOT.rglob("*.png.import")):
        txt = imp_p.read_text(encoding="utf-8", errors="ignore")
        new_txt = txt.replace("mipmaps/generate=false", "mipmaps/generate=true")
        if imp_p.name.endswith("_n.png.import"):
            new_txt = new_txt.replace("compress/normal_map=0", "compress/normal_map=1")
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
    cell_w, cell_h = 340, 380
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (42, 46, 56))
    draw = ImageDraw.Draw(sheet)

    # Checkerboard tile for verifying zero alpha halo!
    ck = 16
    for idx, (label, png_path) in enumerate(items):
        r, c = divmod(idx, cols)
        ox, oy = c * cell_w, r * cell_h
        for y in range(oy + 24, oy + cell_h - 12, ck):
            for x in range(ox + 10, ox + cell_w - 10, ck):
                light = (((x - ox) // ck) + ((y - oy) // ck)) % 2 == 0
                col = (195, 198, 206) if light else (142, 146, 156)
                draw.rectangle([x, y, min(x + ck, ox + cell_w - 10), min(y + ck, oy + cell_h - 12)], fill=col)
        try:
            im = Image.open(png_path).convert("RGBA")
            im.thumbnail((cell_w - 32, cell_h - 56), Image.Resampling.LANCZOS)
            px = ox + (cell_w - im.width) // 2
            py = oy + cell_h - 18 - im.height
            sheet.paste(im, (px, py), im)
            # Red foot baseline + center crosshair
            draw.line([ox + 14, oy + cell_h - 18, ox + cell_w - 14, oy + cell_h - 18], fill=(230, 60, 80), width=1)
            draw.line([ox + cell_w // 2, oy + 24, ox + cell_w // 2, oy + cell_h - 14], fill=(230, 60, 80), width=1)
            draw.text((ox + 12, oy + 6), f"{label} ({im.width}x{im.height})", fill=(245, 240, 225))
        except Exception as exc:
            draw.text((ox + 12, oy + 6), f"{label}: ERR {exc}", fill=(255, 120, 120))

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
    target_h = int(asset.get("target_height_px", 512))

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
    foot_uv = [0.5, 0.98]

    if kind == "unit":
        # Export crisp Retina-ready resolution (1.5x up to 960px from 1024px studio captures!)
        hi_h = min(960, int(round(target_h * 1.5)))
        matted = chroma_matte_and_despill(raw_img, str(asset.get("chroma_hex", "#48B870")))
        final_img, foot_uv = crop_align_normalize(matted, hi_h)
        final_img.save(albedo_path, optimize=True)
        if asset.get("gen_normal", True):
            synthesize_normal_map(final_img).save(normal_path, optimize=True)
        if asset.get("gen_emission", True):
            synthesize_emission_mask(final_img, "unit").save(emission_path, optimize=True)
    elif kind == "material":
        tile = make_seamless_tile(raw_img, target_h)
        tile.save(albedo_path, optimize=True)
        if asset.get("gen_normal", True):
            synthesize_tile_normal_map(tile).save(normal_path, optimize=True)
    elif kind == "tarot":
        # Auto-trim outer table margin cleanly to the ivory card border, then preserve crisp 2:3 card
        trimmed = trim_tarot_card(raw_img)
        w0, h0 = trimmed.size
        nh = target_h
        nw = max(32, int(round(w0 * (nh / float(h0)))))
        resized = trimmed.convert("RGBA").resize((nw, nh), Image.Resampling.LANCZOS)
        rounded = round_rect_alpha(resized, radius=max(10, int(round(nw * 0.04))))
        rounded.save(albedo_path, optimize=True)
        if asset.get("gen_emission", True):
            synthesize_emission_mask(rounded, "tarot").save(emission_path, optimize=True)
    elif kind == "portrait":
        resized = raw_img.convert("RGBA").resize((target_h, target_h), Image.Resampling.LANCZOS)
        rounded = round_rect_alpha(resized, radius=max(16, int(round(target_h * 0.14))))
        rounded.save(albedo_path, optimize=True)
    elif kind == "icon":
        coin = extract_circular_coin_icon(raw_img, target_h)
        coin.save(albedo_path, optimize=True)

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
    # Also scan disk for any previously processed manifest items so pack_manifest is always complete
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
            to_res = lambda p: "res://" + str(p.relative_to(ROOT / "godot")).replace("\\", "/")
            rec = {
                "kind": asset.get("kind", "unit"),
                "texture": to_res(ap),
                "normal": to_res(np_p) if np_p.exists() else "",
                "emission": to_res(ep_p) if ep_p.exists() else "",
                "foot_uv": entries.get(vk, {}).get("foot_uv", [0.5, 0.98]),
                "world_height": float(asset.get("world_height", 1.0)),
            }
        ent = entries.setdefault(vk, {"kind": rec["kind"], "world_height": rec["world_height"], "foot_uv": rec["foot_uv"]})
        if facing == "back":
            ent["back_texture"] = rec["texture"]
            if rec["normal"]:
                ent["back_normal"] = rec["normal"]
            if rec["emission"]:
                ent["back_emission"] = rec["emission"]
        else:
            ent["texture"] = rec["texture"]
            if rec["normal"]:
                ent["normal"] = rec["normal"]
            if rec["emission"]:
                ent["emission"] = rec["emission"]
            ent["foot_uv"] = rec["foot_uv"]
            ent["world_height"] = rec["world_height"]

    # Prune entries whose primary texture no longer exists on disk
    clean_entries = {}
    for vk, ent in sorted(entries.items()):
        tpath = str(ent.get("texture", ""))
        if tpath.startswith("res://") and (ROOT / "godot" / tpath[6:]).exists():
            clean_entries[vk] = ent

    pack_doc = {
        "schema_version": 1,
        "pack_id": "papercraft_diorama_v1",
        "entries": clean_entries,
    }
    pack_path.write_text(json.dumps(pack_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return pack_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Element Wars v5 AI Art Post-Processor")
    parser.add_argument("--all", action="store_true", help="Process all available raw assets")
    parser.add_argument("--group", default="", help="Comma-separated manifest groups")
    parser.add_argument("--id", default="", help="Comma-separated asset IDs")
    parser.add_argument("--probe", default="", help="Single-file matting smoke test path")
    parser.add_argument("--chroma", default="#48B870", help="Chroma hex for --probe")
    parser.add_argument("--out-dir", default="", help="Output directory for --probe")
    parser.add_argument("--json", action="store_true", help="JSON summary output")
    args = parser.parse_args()

    if args.probe:
        p = Path(args.probe)
        out_d = Path(args.out_dir) if args.out_dir else QA_DIR / "probe"
        out_d.mkdir(parents=True, exist_ok=True)
        raw = Image.open(p)
        mat = chroma_matte_and_despill(raw, args.chroma)
        norm_im, foot_uv = crop_align_normalize(mat, 512)
        ap = out_d / f"{p.stem}_albedo.png"
        np_p = out_d / f"{p.stem}_normal.png"
        ep_p = out_d / f"{p.stem}_emission.png"
        norm_im.save(ap, optimize=True)
        synthesize_normal_map(norm_im).save(np_p, optimize=True)
        synthesize_emission_mask(norm_im, "unit").save(ep_p, optimize=True)
        make_contact_sheet([(p.stem, ap)], out_d / f"{p.stem}_qa.png")
        print(json.dumps({
            "ok": True, "albedo": str(ap), "normal": str(np_p), "emission": str(ep_p),
            "qa_sheet": str(out_d / f"{p.stem}_qa.png"), "size": list(norm_im.size), "foot_uv": foot_uv,
        }, indent=2))
        return 0

    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    want_groups = {g.strip() for g in args.group.split(",") if g.strip()}
    want_ids = {i.strip() for i in args.id.split(",") if i.strip()}

    processed_now: dict[str, dict] = {}
    sheets_by_group: dict[str, list[tuple[str, Path]]] = {}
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
            sheets_by_group.setdefault(rec["group"], []).append((rec["id"], rec["albedo_fs"]))
            if not args.json:
                print(f"[PROC] {rec['id']:32s} -> {rec['texture']} foot={rec['foot_uv']}")

    pack_path = rebuild_pack_manifest(manifest, processed_now)
    mip_fixed = enforce_godot_mipmap_imports()
    qa_sheets = []
    for grp, items in sorted(sheets_by_group.items()):
        sp = QA_DIR / f"contact_sheet_{grp}.png"
        make_contact_sheet(items, sp)
        qa_sheets.append(str(sp.relative_to(ROOT)))

    if args.json:
        print(json.dumps({
            "ok": True,
            "processed_count": len(processed_now),
            "pack_manifest": str(pack_path.relative_to(ROOT)),
            "qa_sheets": qa_sheets,
        }, ensure_ascii=False, indent=2))
    else:
        print(f"Updated {pack_path.relative_to(ROOT)} ({len(processed_now)} assets processed, {len(qa_sheets)} QA sheets, {mip_fixed} mipmap imports enabled)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
