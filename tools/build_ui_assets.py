#!/usr/bin/env python3
"""Procedural original UI asset generator for ELEMENT WARS v5.

Generates 100% original, copyright-free:
  1. Crisp monochrome geometric SVG icon atlas (`godot/assets/ui/icons/*.svg`)
     rendered identically on macOS/Windows/Linux and dynamically tinted by EWTheme.
  2. Supersampled 4x->1x high-craft 9-slice panel frames & ornamental brass dividers
     (`godot/assets/papercraft/ui/*.png`).

Usage:
    uv run --with pillow --with numpy python3 tools/build_ui_assets.py
"""
from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ICON_DIR = ROOT / "godot" / "assets" / "ui" / "icons"
UI_TEX_DIR = ROOT / "godot" / "assets" / "papercraft" / "ui"

# Clean crisp 24x24 geometric icons (all white #FFFFFF so Godot tints them per-theme/state)
SVG_ICONS: dict[str, str] = {
    "academy": (
        '<path d="M2.5 6.5C5.2 5.2 8.8 5.2 12 7v11.5C8.8 16.8 5.2 16.8 2.5 18.2V6.5z" fill="none" stroke="#fff" stroke-width="1.8" stroke-linejoin="round"/>'
        '<path d="M21.5 6.5C18.8 5.2 15.2 5.2 12 7v11.5c3.2-1.7 6.8-1.7 9.5-.3V6.5z" fill="none" stroke="#fff" stroke-width="1.8" stroke-linejoin="round"/>'
        '<path d="M12 7V4M10.5 4.2L12 2.4l1.5 1.8" fill="none" stroke="#fff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "blades": (
        '<path d="M5 19L19 5M14.5 5H19v4.5" fill="none" stroke="#fff" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M5 5l14 14M9.5 19H5v-4.5" fill="none" stroke="#fff" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M6.5 14.5l3 3M14.5 17.5l3-3" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/>'
    ),
    "play": (
        '<path d="M7.5 4.8L19.2 12 7.5 19.2V4.8z" fill="#fff" stroke="#fff" stroke-width="1.2" stroke-linejoin="round"/>'
    ),
    "restart": (
        '<path d="M5.5 9.5A7.2 7.2 0 1 1 6.2 16.3" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"/>'
        '<path d="M4.2 5.2l1.2 4.6 4.6-1.1" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "pulse": (
        '<circle cx="12" cy="12" r="2.2" fill="#fff"/>'
        '<circle cx="12" cy="12" r="6" fill="none" stroke="#fff" stroke-width="1.6" stroke-dasharray="3.2 2.2"/>'
        '<path d="M3 12h3.2l1.8-4.2 3.1 8.4 2.1-5.3L14.6 12H21" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "codex": (
        '<path d="M5 4.2A2.2 2.2 0 0 1 7.2 2H19v18H7.2A2.2 2.2 0 0 0 5 22V4.2z" fill="none" stroke="#fff" stroke-width="1.8" stroke-linejoin="round"/>'
        '<path d="M5 19.5A2.2 2.2 0 0 1 7.2 17.5H19" fill="none" stroke="#fff" stroke-width="1.6"/>'
        '<path d="M12 6.8l1.2 2.7 2.8.3-2.1 1.9.6 2.8-2.5-1.5-2.5 1.5.6-2.8-2.1-1.9 2.8-.3L12 6.8z" fill="#fff"/>'
    ),
    "quill": (
        '<path d="M19.8 4.2c-4.5.3-8.6 2.5-11.2 6.2L6 14.5l3.8 1.7 3.8-2.7c3.6-2.6 5.9-6.6 6.2-9.3z" fill="none" stroke="#fff" stroke-width="1.7" stroke-linejoin="round"/>'
        '<path d="M4.2 20L15 9.2" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/>'
    ),
    "cube_3d": (
        '<path d="M12 2.8l8 4.5v9.4l-8 4.5-8-4.5V7.3l8-4.5z" fill="none" stroke="#fff" stroke-width="1.8" stroke-linejoin="round"/>'
        '<path d="M4 7.3l8 4.5 8-4.5M12 11.8v9.4" fill="none" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/>'
    ),
    "blueprint_2d": (
        '<rect x="3.5" y="3.5" width="17" height="17" rx="1.6" fill="none" stroke="#fff" stroke-width="1.8"/>'
        '<path d="M3.5 9.2h17M3.5 14.8h17M9.2 3.5v17M14.8 3.5v17" fill="none" stroke="#fff" stroke-width="1.25" opacity="0.88"/>'
    ),
    "sound_on": (
        '<path d="M4.5 9.5h3.7L13 5.2v13.6L8.2 14.5H4.5z" fill="#fff"/>'
        '<path d="M16.2 8.8a4.6 4.6 0 0 1 0 6.4M18.8 6.2a8.2 8.2 0 0 1 0 11.6" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/>'
    ),
    "sound_off": (
        '<path d="M4.5 9.5h3.7L13 5.2v13.6L8.2 14.5H4.5z" fill="#fff"/>'
        '<path d="M16.2 9.4l5.2 5.2M21.4 9.4l-5.2 5.2" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"/>'
    ),
    "fullscreen": (
        '<path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "gear": (
        '<circle cx="12" cy="12" r="3.2" fill="none" stroke="#fff" stroke-width="1.9"/>'
        '<path d="M12 2.8v2.5M12 18.7v2.5M2.8 12h2.5M18.7 12h2.5M5.5 5.5l1.8 1.8M16.7 16.7l1.8 1.8M18.5 5.5l-1.8 1.8M7.3 16.7l-1.8 1.8" fill="none" stroke="#fff" stroke-width="2.1" stroke-linecap="round"/>'
        '<circle cx="12" cy="12" r="6.6" fill="none" stroke="#fff" stroke-width="1.4" opacity="0.72"/>'
    ),
    "close": (
        '<path d="M6.2 6.2l11.6 11.6M17.8 6.2L6.2 17.8" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round"/>'
        '<circle cx="12" cy="12" r="1.4" fill="#fff"/>'
    ),
    "home": (
        '<path d="M3.5 11.2L12 3.8l8.5 7.4" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M6 10.2V20h12v-9.8M10 20v-5.5h4V20" fill="none" stroke="#fff" stroke-width="1.8" stroke-linejoin="round"/>'
    ),
    "hint": (
        '<path d="M12 2.8c-3.4 0-6 2.5-6 5.8 0 2.3 1.2 4.1 3 5.1v2.1h6v-2.1c1.8-1 3-2.8 3-5.1 0-3.3-2.6-5.8-6-5.8z" fill="none" stroke="#fff" stroke-width="1.8" stroke-linejoin="round"/>'
        '<path d="M9.5 18.6h5M10.3 21h3.4M12 6.8v3.6" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/>'
    ),
    "info": (
        '<circle cx="12" cy="12" r="8.8" fill="none" stroke="#fff" stroke-width="1.8"/>'
        '<path d="M12 11.2v5.4" fill="none" stroke="#fff" stroke-width="2.1" stroke-linecap="round"/>'
        '<circle cx="12" cy="7.8" r="1.2" fill="#fff"/>'
    ),
    "shield": (
        '<path d="M12 2.6l7.8 3v6.2c0 4.8-3.3 8.1-7.8 9.6-4.5-1.5-7.8-4.8-7.8-9.6V5.6l7.8-3z" fill="none" stroke="#fff" stroke-width="1.9" stroke-linejoin="round"/>'
        '<path d="M12 6.2v11.2" fill="none" stroke="#fff" stroke-width="1.4" opacity="0.72"/>'
    ),
    "sword": (
        '<path d="M19.5 4.5l-9.2 9.2M13.6 4.5h5.9v5.9" fill="none" stroke="#fff" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>'
        '<path d="M7.2 10.8l6 6M6.4 17.6L4.5 19.5M8.2 15.8l2-2" fill="none" stroke="#fff" stroke-width="1.9" stroke-linecap="round"/>'
    ),
    "target": (
        '<circle cx="12" cy="12" r="7.5" fill="none" stroke="#fff" stroke-width="1.8"/>'
        '<circle cx="12" cy="12" r="3" fill="none" stroke="#fff" stroke-width="1.7"/>'
        '<path d="M12 2v3.5M12 18.5V22M2 12h3.5M18.5 12H22" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/>'
    ),
    "spark": (
        '<path d="M13.4 2.4L5.5 13h5.7l-1.1 8.6L18.5 10.8h-5.8l.7-8.4z" fill="#fff"/>'
    ),
    "flame": (
        '<path d="M12.6 2.8c.7 3.4 5.4 5.7 5.4 10.6a6 6 0 1 1-12 0c0-2.5 1.3-4.6 3-6.1-.1 1.6.7 2.8 1.9 3.1-.3-2.5.4-5.2 1.7-7.6z" fill="#fff"/>'
    ),
    "frost": (
        '<path d="M12 2.5v19M3.8 7.2l16.4 9.6M20.2 7.2L3.8 16.8" fill="none" stroke="#fff" stroke-width="1.85" stroke-linecap="round"/>'
        '<path d="M9.6 4.8L12 7l2.4-2.2M9.6 19.2L12 17l2.4 2.2" fill="none" stroke="#fff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "blight": (
        '<path d="M12 3.2c2.8 4 6.5 7.4 6.5 11.4a6.5 6.5 0 0 1-13 0c0-4 3.7-7.4 6.5-11.4z" fill="none" stroke="#fff" stroke-width="1.9" stroke-linejoin="round"/>'
        '<circle cx="10.2" cy="14.2" r="1.4" fill="#fff"/><circle cx="14.2" cy="12.6" r="1.0" fill="#fff"/><circle cx="13.2" cy="16.4" r="1.1" fill="#fff"/>'
    ),
    "wind": (
        '<path d="M3.5 9.2h11.8a2.5 2.5 0 1 0-2.4-3.2M3.5 13h14.7a2.3 2.3 0 1 1-2.2 3M3.5 16.8h8.2" fill="none" stroke="#fff" stroke-width="1.9" stroke-linecap="round"/>'
    ),
    "magnet": (
        '<path d="M6.2 4.5v7.5a5.8 5.8 0 0 0 11.6 0V4.5" fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round"/>'
        '<path d="M4.6 4.5h3.2M16.2 4.5h3.2M4.6 8.2h3.2M16.2 8.2h3.2" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/>'
    ),
    "wall": (
        '<rect x="3.5" y="4.5" width="17" height="15" rx="1.4" fill="none" stroke="#fff" stroke-width="1.8"/>'
        '<path d="M3.5 9.5h17M3.5 14.5h17M9.2 4.5v5M14.8 9.5v5M9.2 14.5v5" fill="none" stroke="#fff" stroke-width="1.5"/>'
    ),
    "skull": (
        '<path d="M12 3.2c-4.3 0-7.5 3.1-7.5 7 0 2.5 1.4 4.7 3.5 5.9V19h8v-2.9c2.1-1.2 3.5-3.4 3.5-5.9 0-3.9-3.2-7-7.5-7z" fill="none" stroke="#fff" stroke-width="1.8" stroke-linejoin="round"/>'
        '<circle cx="9.2" cy="10.8" r="1.4" fill="#fff"/><circle cx="14.8" cy="10.8" r="1.4" fill="#fff"/>'
        '<path d="M10.4 16.5v2.3M13.6 16.5v2.3" fill="none" stroke="#fff" stroke-width="1.5" stroke-linecap="round"/>'
    ),
    "rift": (
        '<polygon points="12,2.5 20.5,12 12,21.5 3.5,12" fill="none" stroke="#fff" stroke-width="1.9" stroke-linejoin="round"/>'
        '<polygon points="12,6.8 16.2,12 12,17.2 7.8,12" fill="#fff" opacity="0.88"/>'
    ),
    "rune": (
        '<polygon points="12,2.8 19.8,7.4 19.8,16.6 12,21.2 4.2,16.6 4.2,7.4" fill="none" stroke="#fff" stroke-width="1.75" stroke-linejoin="round"/>'
        '<path d="M12 6.8l3.6 5.2-3.6 5.2L8.4 12 12 6.8z" fill="#fff"/>'
    ),
    "flux": (
        '<polygon points="12,2.2 20.6,12 12,21.8 3.4,12" fill="#fff"/>'
    ),
    "flux_empty": (
        '<polygon points="12,2.8 19.8,12 12,21.2 4.2,12" fill="none" stroke="#fff" stroke-width="1.9" stroke-linejoin="round"/>'
    ),
    "undo": (
        '<path d="M7.5 9.2H14a5.2 5.2 0 1 1 0 10.4h-2.5" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"/>'
        '<path d="M10.2 5.2L6.2 9.2l4 4" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "check": (
        '<path d="M4.8 12.6l4.6 4.6 9.8-10.4" fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "warning": (
        '<path d="M12 3.4l9 16.2H3L12 3.4z" fill="none" stroke="#fff" stroke-width="1.9" stroke-linejoin="round"/>'
        '<path d="M12 9.4v4.6" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"/>'
        '<circle cx="12" cy="16.8" r="1.2" fill="#fff"/>'
    ),
    "chevron_down": (
        '<path d="M6.5 9.2L12 14.8l5.5-5.6" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "chevron_up": (
        '<path d="M6.5 14.8L12 9.2l5.5 5.6" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "boot": (
        '<path d="M7.5 4.2h4.2v8.2l5.4 3.1a2.4 2.4 0 0 1 1.2 2.1v1.4H5.7v-3.2L7.5 12V4.2z" fill="none" stroke="#fff" stroke-width="1.8" stroke-linejoin="round"/>'
        '<path d="M5.7 19h12.6" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/>'
    ),
    "move_step": (
        '<path d="M4.5 12h15M12 4.5v15M8.2 8.2L4.5 12l3.7 3.8M15.8 8.2l3.7 3.8-3.7 3.8M8.2 8.2L12 4.5l3.8 3.7M8.2 15.8L12 19.5l3.8-3.7" fill="none" stroke="#fff" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    "star_crest": (
        '<path d="M12 2.2l2.1 6.8L21 12l-6.9 3-2.1 6.8L9.9 15 3 12l6.9-3L12 2.2z" fill="#fff"/>'
    ),
    "crown": (
        '<path d="M3.5 17.5L5.2 7.2l4.8 4.4L12 5.2l2 6.4 4.8-4.4 1.7 10.3H3.5z" fill="none" stroke="#fff" stroke-width="1.8" stroke-linejoin="round"/>'
        '<path d="M4.5 20.2h15" fill="none" stroke="#fff" stroke-width="1.9" stroke-linecap="round"/>'
    ),
    "law_rewrite": (
        '<circle cx="12" cy="12" r="8.2" fill="none" stroke="#fff" stroke-width="1.6"/>'
        '<polygon points="12,4.5 18.5,15.8 5.5,15.8" fill="none" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/>'
        '<circle cx="12" cy="12.2" r="1.8" fill="#fff"/>'
    ),
    "hourglass": (
        '<path d="M6.5 3.8h11M6.5 20.2h11M7.5 3.8c0 4.4 4.5 6.4 4.5 8.2s-4.5 3.8-4.5 8.2M16.5 3.8c0 4.4-4.5 6.4-4.5 8.2s4.5 3.8 4.5 8.2" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>'
    ),
    # Hero class emblems for Blueprint 2D mode (replaces empty squares!)
    "emblem_kael": (
        '<polygon points="12,2.2 20.2,7 20.2,17 12,21.8 3.8,17 3.8,7" fill="none" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/>'
        '<path d="M13.2 5.2L7.4 13h4.5l-1 5.8 5.7-8.2h-4.6l1.2-5.4z" fill="#fff"/>'
    ),
    "emblem_vela": (
        '<polygon points="12,2.2 20.2,7 20.2,17 12,21.8 3.8,17 3.8,7" fill="none" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/>'
        '<path d="M12 5.4v13.2M6.2 8.8l11.6 6.4M17.8 8.8L6.2 15.2" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/>'
        '<circle cx="12" cy="12" r="2.1" fill="#fff"/>'
    ),
    "emblem_sol": (
        '<polygon points="12,2.2 20.2,7 20.2,17 12,21.8 3.8,17 3.8,7" fill="none" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/>'
        '<path d="M12.3 5.2c.8 2.8 4.3 4.8 4.3 8.4a4.6 4.6 0 1 1-9.2 0c0-2 1-3.6 2.4-4.7-.1 1.2.5 2.1 1.4 2.4-.2-2 .3-4.2 1.1-6.1z" fill="#fff"/>'
    ),
}


def write_svg_icons() -> None:
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    for name, body in SVG_ICONS.items():
        svg = (
            '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">'
            f"{body}"
            "</svg>\n"
        )
        (ICON_DIR / f"{name}.svg").write_text(svg, encoding="utf-8")
    print(f"  wrote {len(SVG_ICONS)} crisp SVG icons to {ICON_DIR.relative_to(ROOT)}")


def _make_cotton_noise(h: int, w: int, seed: int, strength: float) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n1 = rng.normal(0.0, 1.0, (h, w)).astype(np.float32)
    # Soft multi-scale cotton paper fiber texture
    img_n = Image.fromarray(np.clip(n1 * 32 + 128, 0, 255).astype(np.uint8), mode="L")
    img_n2 = img_n.filter(ImageFilter.GaussianBlur(radius=1.8))
    arr_fine = (np.asarray(img_n, dtype=np.float32) - 128.0) / 128.0
    arr_soft = (np.asarray(img_n2, dtype=np.float32) - 128.0) / 128.0
    # Subtle horizontal laid-paper watermark lines
    y = np.arange(h, dtype=np.float32)[:, None]
    laid = np.sin(y * (2.0 * math.pi / 12.0)) * 0.16
    return (arr_fine * 0.42 + arr_soft * 0.58 + laid) * strength


def _rounded_rect_mask(size: int, margin: int, radius: int) -> Image.Image:
    ss = 4
    big = Image.new("L", (size * ss, size * ss), 0)
    d = ImageDraw.Draw(big)
    d.rounded_rectangle(
        [margin * ss, margin * ss, (size - margin) * ss - 1, (size - margin) * ss - 1],
        radius=radius * ss,
        fill=255,
    )
    return big.resize((size, size), Image.Resampling.LANCZOS)


def _draw_9slice_panel(
    out_path: Path,
    top_rgb: tuple[int, int, int],
    bot_rgb: tuple[int, int, int],
    alpha: float,
    outer_rim: tuple[int, int, int, int],
    inner_rim: tuple[int, int, int, int],
    floret_rgba: tuple[int, int, int, int],
    top_sheen_rgba: tuple[int, int, int, int],
    noise_strength: float,
    radius: int = 12,
    size: int = 128,
    pad: int = 2,
    seed: int = 42,
    double_rim: bool = True,
) -> None:
    ss = 4
    S = size * ss
    P = pad * ss
    R = radius * ss

    # Build vertical gradient + cotton noise body at native size
    yy = np.linspace(0.0, 1.0, size, dtype=np.float32)[:, None, None]
    top_a = np.array(top_rgb, dtype=np.float32)[None, None, :]
    bot_a = np.array(bot_rgb, dtype=np.float32)[None, None, :]
    rgb = top_a * (1.0 - yy) + bot_a * yy
    noise = _make_cotton_noise(size, size, seed, noise_strength)[:, :, None]
    rgb = np.clip(rgb + noise, 0, 255).astype(np.uint8)
    alpha_ch = np.full((size, size, 1), int(round(alpha * 255)), dtype=np.uint8)
    rgba = np.concatenate([rgb, alpha_ch], axis=2)

    body_img = Image.fromarray(rgba, mode="RGBA")
    mask = _rounded_rect_mask(size, pad, radius)
    body_img.putalpha(np.minimum(np.asarray(body_img.getchannel("A")), np.asarray(mask)).tolist() and Image.fromarray(
        np.minimum(np.asarray(body_img.getchannel("A")), np.asarray(mask)), mode="L"
    ))

    # Draw crisp supersampled bevel rims, top sheen & diamond corner florets
    overlay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)

    # Top inner specular sheen line (gives crafted enamel / beveled card elevation)
    sheen_inset = P + int(2.6 * ss)
    d.line(
        [(P + R, sheen_inset), (S - P - R, sheen_inset)],
        fill=top_sheen_rgba,
        width=max(2, int(1.4 * ss)),
    )

    # Subtle lower inner darkening rim
    bot_inset = S - P - int(2.2 * ss)
    d.line(
        [(P + R, bot_inset), (S - P - R, bot_inset)],
        fill=(0, 0, 0, 32),
        width=max(2, int(1.2 * ss)),
    )

    # Outer antique-brass bevel border
    d.rounded_rectangle(
        [P, P, S - P - 1, S - P - 1],
        radius=R,
        outline=outer_rim,
        width=int(1.65 * ss),
    )

    # Recessed inner filigree hairline + corner diamond florets
    if double_rim:
        ins = P + int(4.0 * ss)
        d.rounded_rectangle(
            [ins, ins, S - ins - 1, S - ins - 1],
            radius=max(ss * 2, R - int(4.0 * ss)),
            outline=inner_rim,
            width=max(2, int(0.85 * ss)),
        )
        # Small rotated diamond studs tucked at the 4 inner corners
        off = ins + int(3.8 * ss)
        rad = int(2.5 * ss)
        for cx, cy in ((off, off), (S - off, off), (off, S - off), (S - off, S - off)):
            d.polygon([(cx, cy - rad), (cx + rad, cy), (cx, cy + rad), (cx - rad, cy)], fill=floret_rgba)

    overlay_small = overlay.resize((size, size), Image.Resampling.LANCZOS)
    final = Image.alpha_composite(body_img, overlay_small)
    final.save(out_path)
    print(f"  wrote {out_path.name} ({final.size[0]}x{final.size[1]}, {out_path.stat().st_size/1024:.1f} KB)")


def _draw_crest_divider(out_path: Path, width: int = 512, height: int = 24) -> None:
    ss = 2
    W, H = width * ss, height * ss
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    arr = np.zeros((H, W, 4), dtype=np.float32)

    cx = W * 0.5
    cy = H * 0.5
    gold = np.array([204.0, 162.0, 82.0], dtype=np.float32)
    bright = np.array([242.0, 214.0, 146.0], dtype=np.float32)

    # Tapered fading brass hairline with smooth gap around center knot
    for x in range(W):
        dist = abs(x - cx) / (W * 0.48)
        if dist >= 1.0:
            continue
        inner_fade = max(0.0, min(1.0, (abs(x - cx) - 24 * ss) / (28 * ss)))
        outer_fade = (1.0 - dist) ** 1.35
        a = outer_fade * inner_fade * 0.92
        t = max(0.0, 1.0 - dist)
        col = gold * (1.0 - t * 0.35) + bright * (t * 0.35)
        for dy in (-1, 0, 1):
            y = int(cy) + dy
            w_a = a * (1.0 if dy == 0 else 0.45)
            arr[y, x, :3] = col
            arr[y, x, 3] = max(arr[y, x, 3], w_a * 255.0)

    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA")
    d = ImageDraw.Draw(img)

    # Center sculpted filigree diamond knot + flanking mini studs
    r = 6.5 * ss
    d.polygon([(cx, cy - r), (cx + r * 1.4, cy), (cx, cy + r), (cx - r * 1.4, cy)],
              fill=(212, 172, 92, 240), outline=(252, 232, 176, 255))
    r2 = 2.8 * ss
    d.polygon([(cx, cy - r2), (cx + r2, cy), (cx, cy + r2), (cx - r2, cy)], fill=(255, 245, 214, 255))
    for sgn in (-1, 1):
        ox = cx + sgn * 17 * ss
        orad = 2.4 * ss
        d.polygon([(ox, cy - orad), (ox + orad, cy), (ox, cy + orad), (ox - orad, cy)], fill=(208, 166, 86, 225))
        d.ellipse([cx + sgn * 25 * ss - 2, cy - 2, cx + sgn * 25 * ss + 2, cy + 2], fill=(208, 166, 86, 170))

    final = img.resize((width, height), Image.Resampling.LANCZOS)
    final.save(out_path)
    print(f"  wrote {out_path.name} ({final.size[0]}x{final.size[1]}, {out_path.stat().st_size/1024:.1f} KB)")


def _draw_tarot_corner_flourish(out_path: Path, size: int = 64) -> None:
    ss = 4
    S = size * ss
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    gold = (206, 164, 82, 240)
    hi = (248, 224, 158, 240)
    # Crisp Art-Nouveau geometric L-bracket corner filigree
    d.line([(6 * ss, 6 * ss), (52 * ss, 6 * ss)], fill=gold, width=int(2.2 * ss))
    d.line([(6 * ss, 6 * ss), (6 * ss, 52 * ss)], fill=gold, width=int(2.2 * ss))
    d.line([(12 * ss, 12 * ss), (36 * ss, 12 * ss)], fill=hi, width=int(1.2 * ss))
    d.line([(12 * ss, 12 * ss), (12 * ss, 36 * ss)], fill=hi, width=int(1.2 * ss))
    r = 4.2 * ss
    cx, cy = 12 * ss, 12 * ss
    d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=hi)
    d.polygon([(52 * ss, 6 * ss - 2.5 * ss), (55 * ss, 6 * ss), (52 * ss, 6 * ss + 2.5 * ss), (49 * ss, 6 * ss)], fill=gold)
    d.polygon([(6 * ss - 2.5 * ss, 52 * ss), (6 * ss, 55 * ss), (6 * ss + 2.5 * ss, 52 * ss), (6 * ss, 49 * ss)], fill=gold)
    img.resize((size, size), Image.Resampling.LANCZOS).save(out_path)
    print(f"  wrote {out_path.name} ({size}x{size})")


def main() -> int:
    print("=== ELEMENT WARS v5 — Generating Original Vector Icons & 9-Slice Frames ===")
    write_svg_icons()
    UI_TEX_DIR.mkdir(parents=True, exist_ok=True)
    # 1. Warm Museum Ivory Vellum 9-slice (crisp antique brass bevel + cotton paper grain)
    _draw_9slice_panel(
        UI_TEX_DIR / "ui_panel_vellum_9slice.png",
        top_rgb=(252, 248, 238),
        bot_rgb=(240, 231, 211),
        alpha=0.96,
        outer_rim=(176, 134, 62, 245),
        inner_rim=(216, 186, 126, 175),
        floret_rgba=(198, 154, 72, 225),
        top_sheen_rgba=(255, 253, 246, 210),
        noise_strength=3.6,
        radius=11,
        size=128,
        pad=1,
        seed=101,
    )
    # 2. Royal Prussian-Obsidian Lacquer 9-slice (sleek dark enamel header / chips / blueprint skin)
    _draw_9slice_panel(
        UI_TEX_DIR / "ui_panel_lacquer_9slice.png",
        top_rgb=(26, 37, 56),
        bot_rgb=(15, 22, 35),
        alpha=0.95,
        outer_rim=(206, 166, 88, 242),
        inner_rim=(116, 142, 178, 120),
        floret_rgba=(232, 194, 114, 225),
        top_sheen_rgba=(250, 224, 162, 95),
        noise_strength=2.2,
        radius=10,
        size=128,
        pad=1,
        seed=202,
    )
    # 3. Signature End Turn Royal Seal 9-slice (deep navy enamel + heavy double antique gold)
    _draw_9slice_panel(
        UI_TEX_DIR / "ui_endturn_seal_9slice.png",
        top_rgb=(28, 48, 82),
        bot_rgb=(14, 26, 48),
        alpha=0.99,
        outer_rim=(228, 188, 102, 255),
        inner_rim=(246, 218, 146, 155),
        floret_rgba=(255, 236, 178, 245),
        top_sheen_rgba=(255, 240, 196, 125),
        noise_strength=1.8,
        radius=10,
        size=128,
        pad=1,
        seed=303,
    )
    _draw_crest_divider(UI_TEX_DIR / "ui_crest_divider.png")
    _draw_tarot_corner_flourish(UI_TEX_DIR / "ui_corner_ornament.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
