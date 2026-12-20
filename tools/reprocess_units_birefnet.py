#!/usr/bin/env python3
"""Element Wars v5 — Stage 3B Neural BiRefNet Re-Matting & 512px Portrait Upgrade.

Re-mattes all raw studio unit captures in art/raw/ with birefnet-general-lite,
performs boundary-limited chroma despill + gentle low-sat white-armor reflection cleanup
(fixes Kael's inner shin green bounce without touching armor blues or Vela's emerald vials),
neutralizes prop_conduit.png's underside magenta shadow bounce, and upgrades portraits to 512x512.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

REPO = Path(__file__).resolve().parent.parent
RAW_DIR = REPO / "art" / "raw"
UNITS_DIR = REPO / "godot" / "assets" / "papercraft" / "units"
PORTRAITS_DIR = REPO / "godot" / "assets" / "papercraft" / "portraits"
MANIFEST_PATH = REPO / "art" / "manifest.json"
PACK_PATH = REPO / "godot" / "assets" / "papercraft" / "pack_manifest.json"
MAX_PNG_BYTES = 1_850_000


def save_under_budget(img: Image.Image, path: Path, max_bytes: int = MAX_PNG_BYTES) -> int:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True, compress_level=9)
    sz = path.stat().st_size
    if sz <= max_bytes:
        return sz
    arr = np.asarray(img, dtype=np.uint8).copy()
    for shift in (1, 2):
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


def despill_boundary_and_bounce(rgba: np.ndarray, chroma_hex: str, preserve_inner_green: bool = False) -> np.ndarray:
    out = rgba.astype(np.float32).copy()
    rgb = out[:, :, :3] / 255.0
    a = out[:, :, 3] / 255.0

    # Clean faint outer noise
    a = np.where(a < 0.035, 0.0, a)
    solid = a > 0.90
    eroded = ndimage.binary_erosion(solid, iterations=3)
    rim = (a > 0.02) & (~eroded)

    hx = chroma_hex.strip().lstrip("#")
    cr, cg, cb = (int(hx[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    is_green = cg > max(cr, cb) + 0.08
    is_magenta = min(cr, cb) > cg + 0.06

    if is_green:
        max_rb = np.maximum(rgb[:, :, 0], rgb[:, :, 2])
        spill = np.maximum(0.0, rgb[:, :, 1] - max_rb)
        w = np.where(a < 0.90, 1.0, 0.78)
        rgb[:, :, 1] = np.where(rim & (spill > 0.012), np.clip(rgb[:, :, 1] - spill * w, 0.0, 1.0), rgb[:, :, 1])
        # Remove trapped semi-transparent green fog pockets
        fog = (a > 0.02) & (a < 0.76) & (spill > 0.045)
        a = np.where(fog, np.clip(a * 0.18, 0.0, 1.0), a)
        # Gentle interior neutral-white armor bounce cleanup (fixes Kael inner shin reflection!)
        if not preserve_inner_green:
            lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
            sat = np.max(rgb, axis=2) - np.min(rgb, axis=2)
            # Only touch desaturated mid-bright white/silver surfaces with mild green cast (< 0.14 spill)
            bounce = solid & (lum > 0.30) & (sat < 0.24) & (spill > 0.008) & (spill < 0.14)
            rgb[:, :, 1] = np.where(bounce, np.clip(rgb[:, :, 1] - spill * 0.72, 0.0, 1.0), rgb[:, :, 1])
    elif is_magenta:
        min_rb = np.minimum(rgb[:, :, 0], rgb[:, :, 2])
        spill = np.maximum(0.0, min_rb - rgb[:, :, 1])
        w = np.where(a < 0.90, 0.95, 0.65)
        mag_rim = rim & (rgb[:, :, 2] > rgb[:, :, 1] + 0.025) & (rgb[:, :, 0] > rgb[:, :, 1] + 0.025)
        target_rb = rgb[:, :, 1] + 0.025
        rgb[:, :, 0] = np.where(mag_rim, np.maximum(target_rb, rgb[:, :, 0] - spill * w), rgb[:, :, 0])
        rgb[:, :, 2] = np.where(mag_rim, np.maximum(target_rb, rgb[:, :, 2] - spill * w), rgb[:, :, 2])
        fog = (a > 0.02) & (a < 0.76) & (spill > 0.055)
        a = np.where(fog, np.clip(a * 0.20, 0.0, 1.0), a)
        # Clean faint magenta shadow cast under feet/skirts (low-luma desaturated pinkish tint)
        lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
        sat = np.max(rgb, axis=2) - np.min(rgb, axis=2)
        pink_sh = solid & (lum < 0.52) & (sat < 0.28) & (spill > 0.015) & (rgb[:, :, 2] > rgb[:, :, 1])
        rgb[:, :, 0] = np.where(pink_sh, np.clip(rgb[:, :, 0] - spill * 0.65, 0.0, 1.0), rgb[:, :, 0])
        rgb[:, :, 2] = np.where(pink_sh, np.clip(rgb[:, :, 2] - spill * 0.45, 0.0, 1.0), rgb[:, :, 2])

    out[:, :, :3] = np.clip(rgb * 255.0, 0, 255)
    out[:, :, 3] = np.clip(a * 255.0, 0, 255)
    return out.astype(np.uint8)


def neutralize_conduit_magenta_shadow() -> None:
    """Cleans residual magenta floor-bounce tint on prop_conduit.png (no raw file in art/raw/)."""
    p = UNITS_DIR / "prop_conduit.png"
    if not p.exists():
        return
    arr = np.asarray(Image.open(p).convert("RGBA"), dtype=np.float32) / 255.0
    rgb, a = arr[:, :, :3], arr[:, :, 3]
    h, w, _ = rgb.shape
    ys, _xs = np.mgrid[0:h, 0:w]
    # Focus on lower pedestal & recessed base shadow band where magenta chroma bled onto cream/shadow paper
    min_rb = np.minimum(rgb[:, :, 0], rgb[:, :, 2])
    spill = np.maximum(0.0, min_rb - rgb[:, :, 1])
    lower_mask = (ys > int(h * 0.62)) & (a > 0.05) & (spill > 0.012)
    # Turn pinkish cream/dark shadow into cool serene ivory-lavender
    rgb[:, :, 0] = np.where(lower_mask, np.clip(rgb[:, :, 0] - spill * 0.78, 0.0, 1.0), rgb[:, :, 0])
    rgb[:, :, 2] = np.where(lower_mask, np.clip(rgb[:, :, 2] - spill * 0.55, 0.0, 1.0), rgb[:, :, 2])
    # Drop trapped magenta shadow fringe right at the bottom-most skirt
    bot_fog = (ys > int(h * 0.88)) & (a > 0.02) & (rgb[:, :, 0] > rgb[:, :, 1] + 0.06) & ((0.3 * rgb[:, :, 0] + 0.59 * rgb[:, :, 1] + 0.11 * rgb[:, :, 2]) < 0.36)
    a = np.where(bot_fog, np.clip(a * 0.12, 0.0, 1.0), a)
    out = np.concatenate([rgb, a[:, :, None]], axis=2)
    save_under_budget(Image.fromarray(np.clip(out * 255.0, 0, 255).astype(np.uint8), mode="RGBA"), p)
    print(f"CLEANED {p.name}")


def crop_align_to_canvas(rgba_img: Image.Image, target_w: int, target_h: int) -> Image.Image:
    """Crops cleanly and fits inside the exact existing canvas aspect so _n/_e/_d stay aligned."""
    arr = np.asarray(rgba_img)
    ys, xs = np.where(arr[:, :, 3] > 20)
    if len(ys) == 0:
        return rgba_img
    cropped = rgba_img.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    cw, ch = cropped.size
    # Fill 95% height (or 94% width) cleanly anchored near bottom baseline
    scale = min((target_w * 0.94) / max(1, cw), (target_h * 0.95) / max(1, ch))
    nw, nh = max(16, int(round(cw * scale))), max(16, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    px = (target_w - nw) // 2
    py = target_h - nh - max(4, int(round(target_h * 0.016)))
    canvas.paste(resized, (px, py), resized)
    return canvas


def sync_companion_maps(base_path: Path, new_rgba: Image.Image) -> None:
    """Regenerate clean matching-size _d.png and _n.png (gentle sculptural relief) if base dims changed."""
    arr = np.asarray(new_rgba, dtype=np.float32) / 255.0
    a = arr[:, :, 3]
    d_path = base_path.with_name(base_path.stem + "_d.png")
    n_path = base_path.with_name(base_path.stem + "_n.png")
    # Smooth SDF pillow depth synced exactly to new BiRefNet silhouette
    mask = a > 0.25
    dist = ndimage.distance_transform_edt(mask).astype(np.float32)
    max_d = max(1.0, float(dist.max()))
    depth = np.clip((dist / max_d) ** 0.55, 0.0, 1.0)
    depth = ndimage.gaussian_filter(depth, sigma=max(1.5, min(depth.shape) * 0.008))
    depth = np.where(a > 0.08, depth, 0.0)
    if d_path.exists():
        save_under_budget(Image.fromarray(np.clip(depth * 255.0, 0, 255).astype(np.uint8), mode="L"), d_path, 900_000)
    if n_path.exists():
        gx = ndimage.sobel(depth, axis=1) * 1.4
        gy = ndimage.sobel(depth, axis=0) * 1.4
        nz = np.ones_like(depth)
        norm = np.sqrt(gx * gx + gy * gy + nz * nz) + 1e-6
        nrgb = np.stack([(-gx / norm) * 0.5 + 0.5, (gy / norm) * 0.5 + 0.5, (nz / norm) * 0.5 + 0.5], axis=2)
        save_under_budget(Image.fromarray(np.clip(nrgb * 255.0, 0, 255).astype(np.uint8), mode="RGB"), n_path, 1_200_000)


def measure_boundary_spill(path: Path) -> dict:
    arr = np.asarray(Image.open(path).convert("RGBA"), dtype=np.float32) / 255.0
    rgb, a = arr[:, :, :3], arr[:, :, 3]
    fg = a > 0.15
    solid = a > 0.90
    boundary = fg & (~ndimage.binary_erosion(solid, iterations=4))
    bc = max(1, int(boundary.sum()))
    g_sp = (rgb[:, :, 1] > np.maximum(rgb[:, :, 0], rgb[:, :, 2]) + 0.08) & boundary
    m_sp = (np.minimum(rgb[:, :, 0], rgb[:, :, 2]) > rgb[:, :, 1] + 0.08) & boundary
    return {
        "green_boundary_pct": round(float(g_sp.sum()) / bc * 100.0, 4),
        "magenta_boundary_pct": round(float(m_sp.sum()) / bc * 100.0, 4),
    }


def upgrade_portraits() -> list[str]:
    done = []
    for name in ("storm_forger", "frost_alchemist", "pyro_gale"):
        raw = RAW_DIR / f"portrait_{name}.jpg"
        dst = PORTRAITS_DIR / f"portrait_{name}.png"
        if not raw.exists():
            continue
        im = Image.open(raw).convert("RGBA")
        # Square center-crop to 512x512 crisp bust portrait
        side = min(im.width, im.height)
        x0 = (im.width - side) // 2
        y0 = max(0, (im.height - side) // 2 - int(side * 0.04))
        sq = im.crop((x0, y0, x0 + side, y0 + side)).resize((512, 512), Image.Resampling.LANCZOS)
        save_under_budget(sq, dst, 600_000)
        done.append(f"portrait_{name}.png")
    return done


def main() -> None:
    from rembg import new_session, remove

    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    assets_by_id = {a["id"]: a for a in manifest.get("assets", [])}
    session = new_session("birefnet-general-lite")

    # Priority: all gale_altar units + hero backs + remaining units with raw files in art/raw/
    stats: dict[str, dict] = {}
    for aid, asset in sorted(assets_by_id.items()):
        if asset.get("kind") != "unit":
            continue
        raw_p = RAW_DIR / f"{aid}.jpg"
        dst_p = UNITS_DIR / f"{aid}.png"
        if not raw_p.exists() or not dst_p.exists():
            continue
        # Match existing PNG canvas size so _e.png emission masks remain pixel-registered
        old_im = Image.open(dst_p)
        tw, th = old_im.size
        old_im.close()
        src = Image.open(raw_p).convert("RGBA")
        cut = remove(src, session=session, post_process_mask=True)
        chroma = str(asset.get("chroma_hex", "#48B870"))
        preserve_green = "frost_alchemist" in aid or "timber_warden" in aid
        clean_arr = despill_boundary_and_bounce(np.asarray(cut), chroma, preserve_inner_green=preserve_green)
        final_im = crop_align_to_canvas(Image.fromarray(clean_arr, mode="RGBA"), tw, th)
        sz = save_under_budget(final_im, dst_p)
        sync_companion_maps(dst_p, final_im)
        sp = measure_boundary_spill(dst_p)
        sp["bytes"] = sz
        stats[aid] = sp
        print(f"MATTED {aid}: {tw}x{th} {sz // 1024}KB g={sp['green_boundary_pct']}% m={sp['magenta_boundary_pct']}%", flush=True)

    neutralize_conduit_magenta_shadow()
    stats["prop_conduit"] = measure_boundary_spill(UNITS_DIR / "prop_conduit.png")
    portraits = upgrade_portraits()
    print(json.dumps({"units": stats, "portraits_512": portraits}, indent=2))


if __name__ == "__main__":
    main()
