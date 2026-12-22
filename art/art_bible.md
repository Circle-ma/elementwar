# ELEMENT WARS v5 — Art Direction Bible
## 〈高彩日光 × 流暢真·3D 日本立體紙雕 × 浮雕燙金塔羅〉

> Single source of truth governing every procedural 3D shader, lighting rig, UI token, and AI-generated asset (`gemini-nano-banana-3`).

---

## 1. Core Aesthetic Pillars

1. **Medium — Smooth Sculpted 3D Japanese Papercraft (ペーパークラフト)**
   - Crafted from fine embossed dyed Japanese cotton paper (`Tant` / `washi` cardstock), curved/pleated layered garments, crisp laser-cut matte champagne-gold foil inlays, and backlit translucent colored vellum/stained-glass magic.
   - **Strictly Forbidden**: 2D flat cutout standees, white die-cut sticker borders, black ink comic outlines, heavy comic hatching, Western comic anatomy, cheap glossy plastic anime CGI, fanservice/chibi moe proportions, and dark gothic gloom.
2. **Atmosphere — Radiant Sunlit Miniature Diorama**
   - Airy, warm, poetic Japanese fantasy palette inspired by *Frieren: Beyond Journey's End* and *Fantasian* handcrafted miniatures, lifted with crisp jewel-toned elemental vibrancy.
   - Shadows are **transparent cool sky-blue / dusty lavender** — NEVER muddy or pitch black.
3. **Proportions & Character Dignity**
   - Sleek, heroic, dignified **~4.2-head-tall Japanese JRPG figurine** proportions (inspired by Akihiko Yoshida / *Bravely Default* / *Frieren*). Calm, composed, cool silhouettes; expressive folded cloaks, helms, hoods, scarves, and alchemical gear.
4. **Camera & Studio Lighting Lock (Critical for 2.5D/3D Seam-Free Integration)**
   - **Camera**: Elevated `38°` isometric three-quarter angle, low telephoto perspective (zero fisheye distortion).
   - **Key Light**: Soft warm golden-white studio sunlight from **upper-left `45°`**, casting clean gentle bounce light; soft cool sky-blue fill from right.
   - **Plinth Rule**: Production character/enemy sprites are generated **bare-footed / standing cleanly on the seamless chroma backdrop WITHOUT any pedestal** — Godot mounts every unit onto an identical real 3D octagonal brushed-brass plinth with true directional shadow.

---

## 2. Three Active Biome Color Scripts

| Biome / Stage | Sun / Key Light | Sky Fill / Shadow Tint | Cardstock Stone | Wood / Accent | Ambient Particle |
|---|---|---|---|---|---|
| **TEMPERATE** (`蓄水迴廊`) | `#FFF1D6` Warm Afternoon | `#6E7FA3` Clear Sky-Lavender | `#EFE7D5` Warm Limestone + `#6BA368` Moss | `#A8744A` Carved Oak + `#D8B66E` Champagne Brass | Floating Golden Dust Motes |
| **ARID** (`煉油斷橋` / `深淵磁爐`) | `#FFD194` Golden Hour Sunset | `#756E8E` Dusk Periwinkle | `#E8BA88` Sunlit Ochre Sandstone | `#7A4E34` Burnt Walnut + `#44586E` Slate Bronze | Slow Rising Warm Gold Embers |
| **FROST** (`風嘯祭壇`) | `#EFF7FF` Crisp Morning Sun | `#7D93B8` Glacial Iris-Blue | `#EEF4FA` Cotton Snow-White + `#94A9C7` Frost Slate | `#8B6D52` Frosted Cedar + `#D5C79B` Cool Champagne | Gentle Drifting Paper Snowflakes |

---

## 3. Fixed Functional Elemental & Tactical Palette (Constant Across All Biomes)

| Domain | Primary Hex | Highlight / Core | 3D Papercraft Material Language |
|---|---|---|---|
| **HEAT / BLAZE** | `#FF5A1F` Tangerine | `#FFF0A0` Sunlit Gold | Multi-layer curled translucent vellum flames + warm orange local light |
| **FROST / ICE** | `#32E6FF` Glass Aqua | `#ECFDFF` Frost White | Faceted translucent origami crystal planes + delicate gold fold seams |
| **SPARK / OVERLOAD** | `#FFE338` Electric Gold | `#A278FF` Periwinkle Violet | Sharp layered vellum lightning arcs + sparkling ground inlays |
| **BLIGHT / ACID** | `#3CE86B` Vivid Emerald | `#C8FFCF` Acid Glow | Glossy luminous jade resin puddle + rising emerald droplets |
| **GUST / WIND** | `#68F0C4` Mint Teal | `#E8FFF8` Airy Mist | Flowing curled translucent paper wind ribbons |
| **MAGNET / METAL** | `#4492FF` Cobalt Cyan | `#D8ECFF` Arc Silver | Hovering geometric brass-and-cyan concentric halo rings |
| **WATER / VAPOR** | `#22B2DF` Cerulean | `#B4F4FF` Translucent Foam | Contour-stacked layered turquoise paper water / airy white-aqua vellum mist |
| **OIL / WAX / SMOKE** | `#7A4624` Iridescent Oil | `#D6883E` Amber Ember | Glossy dark amber film / matte wax seal / hollow charcoal-rimmed vellum smoke |
| **ENEMY TELEGRAPH / RIFT** | `#F52E66` Coral Magenta | `#FFB8CC` Rose Pulse | Crisp inlaid floor chevrons & vertical rift sigil (distinct from orange fire!) |

---

## 4. Unit Scale Hierarchy & Complementary Chroma Backdrops

To guarantee clean zero-halo matting (never eating teal cloaks or green wind ribbons), every generated unit uses a **complementary matte chroma backdrop**:

| Asset Group | Chroma Backdrop | Target World Height (Tiles) |
|---|---|---|
| Blue / Gold / White / Red-Gold Units (`Kael`, `Iron Knight`, `Arsonist`, `Timber Warden`, `Oil Barrel`, `Metal Husk`, `Iron Spike`) | Matte Pastel Green `#48B870` | Hero `1.04–1.12`, Heavy `1.18`, Props `0.52–0.72` |
| Teal / Mint / Cyan / White-Silver Units (`Vela`, `Sol`, `Sniper`, `Gale Priest`, `Storm Hound`, `Boss Furnace`, `Water Tank`, `Iron Pillar`, `Conduit`, `Ice Block`) | Matte Warm Magenta `#D84898` | Vela/Sol `1.04–1.05`, Hound `0.78`, Conduit `0.94`, Ice `0.68`, Boss `1.88` |

---

## 5. Next-Gen 2K Ultra-HD Texture & Procedural PBR Pipeline

- **Capture Resolution**: All hero/enemy/prop figurines and seamless PBR materials generate at native `image_size: "2K"` (`gemini-nano-banana-3`) locked to master anchor sheets.
- **Unit Figurine Exports (`godot/assets/papercraft/units/`)**: Exported at **1024px–1280px Ultra-HD** (1024–1120px standard heroes/enemies/props; 1280px Boss Furnace phases) with four synchronized maps:
  - Albedo (`*.png`): Shadow-safe polynomial backdrop matting, resolution-scaled edge chroma de-spill, foot-centroid bottom baseline alignment.
  - Depth / Height (`*_d.png`, 8-bit grayscale): Smooth sculptural relief combining SDF pillow dome, vertical depth taper, bilateral-filtered fold elevation & micro-crevice depth for 2.5D parallax occlusion relief (`papercraft_unit_3d.gdshader`).
  - Tangent-Space Normal (`*_n.png`, `compress/normal_map=1`): Multi-scale Sobel relief synthesized directly from sculptural depth + cotton paper micro-grain.
  - Emission / Foil Mask (`*_e.png`): Clean extraction of glowing elemental vellum (aqua crystal, molten flame, electric gold-violet lightning, vitriol emerald, celestial runes) while keeping matte cotton paper dark.
- **Seamless 1024×1024 PBR Material Suites (`godot/assets/papercraft/materials/`)**: All 10 craft surfaces (`mat.stone_temperate`, `mat.stone_arid`, `mat.stone_frost`, `mat.wood_craft`, `mat.metal_brass`, `mat.desk_atelier`, `mat.water_vellum`, plus Next-Gen `mat.stone_wall`, `mat.oil_lacquer`, `mat.velvet_cloth`) export as 100% periodic seamless `1024×1024` Albedo + wrapped Normal (`*_n.png`) + physically-calibrated Roughness (`*_r.png`, 8-bit grayscale).
- **Godot Import Hygiene**: Every `.png.import` enforces `mipmaps/generate=true`, `compress/mode=0` (lossless), and `compress/normal_map=1` on `*_n.png`, with runtime files strictly `<= 2MB`.

---

## 6. UI Design System — Museum Atelier × Dual Theme Contract

- **Default (`ATELIER_LIGHT` — 暖棉紙羊皮卷 × 深普魯士黑漆燙金)**:
  - Supersampled 4×→1× 9-slice plates generated by `tools/build_ui_assets.py`: warm cotton-vellum (`ui_panel_vellum_9slice.png`, `#FCF8EE→#F0E7D3`), royal Prussian-obsidian lacquer (`ui_panel_lacquer_9slice.png`, `#1A2538→#0F1623`) for top status astrolabe / header strips / tooltips, navy-gold End Turn seal (`ui_endturn_seal_9slice.png`), plus `ui_crest_divider.png` and `ui_corner_ornament.png`.
  - Deep Prussian-slate ink (`#162031`), high-contrast antique gold (`#825105` on light, `#FADF8A` on dark), WCAG AA+ semantic tokens routed via `EWTheme.bb()`.
- **Typography Suite (SIL OFL 1.1 Static Weights via `tools/build_fonts.py`, notices in `godot/assets/fonts/LICENSES.md`)**:
  - Display / Crests / Banners: `Cinzel_Bold.ttf` (700) & `Cinzel_SemiBold.ttf` (600) with wide classical tracking.
  - Serif Titles / Heroes / Relics: `NotoSerifTC_SemiBold.ttf` (600).
  - UI Body / HUD / Numerals / Badges: `NotoSansTC_Medium.ttf` (500) & `NotoSansTC_Bold.ttf` (700), minimum size `11px` (zero accidental `ExtraLight 200` variable-font hairlines).
- **Original Vector Icons (`godot/assets/ui/icons/`)**: 42 monochrome geometric SVGs tinted dynamically across both themes via `_ew_icon_token` (zero raw OS emoji stickers in chrome or 2D diorama badges).
- **Diegetic 3D Overlays (`EWDioramaOverlay2D`)**: High-contrast garnet-crimson/emerald enamel badges (`#1 · 3`, `援·犬 1`, `相變`) with gold bevel rims, font ascent/descent vertical centering, pill-backed HP numerals, and strict `face_occlusion_count == 0`.
- **Sealed Artifact Relics (`relic.*`)**: Tall `2:3` **thin 3D bas-relief papercraft × embossed champagne-gold Tarot cards** — symmetric top (luminous Blessing) vs bottom (deep Prussian-indigo Curse), zero text, paired with hover tilt foil-glint shader (`foil_tarot_2d.gdshader`) and navy-gold `已選定` seal pill.
- **Tactical Blueprint (`BLUEPRINT_DARK`, Toggle `[V]`)**: High-contrast obsidian-lacquer theme & `EWSchematicSkin` with dynamic vector icon tinting and hexagonal hero class emblems (`emblem_kael`, `emblem_vela`, `emblem_sol`) in place of portraits.
