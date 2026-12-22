# ELEMENT WARS v5 — Next-Gen 2050 Visual & Game-Feel Rubric

> **Ruthless AAA / Museum-Grade Miniature Sanctuary Evaluation Standard.**
> Every overhaul candidate MUST be judged simultaneously by deterministic Computer Vision + Asset Pipeline Telemetry (`tools/visual_critic.py`) AND multimodal Vision Critique (`--vision`) across **10 orthogonal axes (100 points total)**.
>
> **Strict Release Gate:**
> - **Composite Score:** `>= 90.0 / 100.0`
> - **Floor Invariant:** **ZERO axes `< 8.0 / 10.0`** (a single weak axis vetoes the build)
> - **Engineering Invariant:** `git diff godot/scripts/core/` MUST be **EMPTY**, `./tools/ew_dev.sh check` MUST pass 100%, and zero layout defects may exist at `1600x900` or `1280x720` in either `diorama_3d` or `schematic_2d`.

---

## 1. Why the Pre-Overhaul Baseline Failed (~46–52 / 100)

A pixel-level forensic audit of the pre-overhaul 1600×900 captures (`aqueduct_trial`, `oil_bridge_ambush`, `gale_altar`, `boss_furnace`, `draft_tarot`) and runtime assets in `godot/assets/papercraft/` exposed **seven structural regressions** that made the game read like a 2004 desktop prototype instead of a tactile AAA diorama:

1. **Enterprise Spreadsheet Chrome Choking the World:** Two stacked full-width cream toolbars (`TopChromePanel` + `StatusStripPanel`, `~8.7%` of screen), wall-to-wall `LeftSidebar` (`236×703`, `~12.0%`), mostly empty `RightSidebar` (`252×703`, `~12.6%`, `>70%` blank beige void), and a full-width `BottomDeck` (`~10.0%`) leave only **~56.7% unobstructed viewport** (and the battlefield `board_rect` spans just **35.9%–36.8%** of the window with its southern vertex clipped against the bottom deck).
2. **Low-Res 512px Materials & Missing PBR Maps:** All 7 tileable materials (`mat_stone_*`, `mat_wood_craft`, `mat_metal_brass`, `mat_desk_atelier`, `mat_water_vellum`) are **512×512** with **0/7 roughness maps (`_r.png`)**; `mat.stone_wall`, `mat.oil_lacquer`, and `mat.velvet_cloth` do not exist. Unit figurines have a median max dimension of **781px** (only 2/15 reach `>= 1000px`, props drop to `504px`) with **0/15 depth relief maps (`_d.png`)**.
3. **Glaring N64 Programmer Primitives:** `CONDUIT` renders as a flat cyan 6-sided cone inside two bare torus rings; `OIL` renders as flat dark blue-grey hockey pucks pasted onto stone; wood walls are identical unadorned brown shoeboxes; water is a flat glowing neon-cyan square sticker; smoke clouds are flat brown smudges; and the **exact same 3-pillar stick-arch** is copy-pasted across Temperate, Arid, Frost, and Boss Furnace with only a tint swap.
4. **Flat Overcast Lighting & Washed-Out Contrast:** Battlefield luminance across all 4 biomes lacks deep shadows (`p02 = 0.179–0.202`, dark pixels `<0.25` only `3.5%–6.4%`), and Arid/Boss scenes collapse into a muddy narrow midrange (`std = 0.175`, bright highlights `>0.85` only `2.4%–2.9%`). Zero volumetric fog, zero god-ray shafts, zero practical point lights, zero roughness differentiation.
5. **Floating 2D Cutout Standees:** Figurines sit on chunky uniform plinth discs with weak foot-to-plinth grounding and zero 2.5D parallax depth relief (`_d.png`). Light-colored units (e.g., Storm Hound on limestone) wash out into the tile floor due to weak rim separation and missing dark contact-shadow discs.
6. **MS-Paint 2D Clutter Covering Unit Faces:** Thick straight hot-pink arrows (`pink_2d = 0.65%–0.92%` of the entire battlefield ROI) slash straight through unit chests, while chunky solid-magenta/blue boxes (`#3 ×3`, `裂隙:犬 1輪`, `脈搏相變`) cover character faces and Boss torsos; double-stacked HP bars + white number boxes overlap adjacent figurines.
7. **Sterile Empty Tabletop Void & Locked Camera:** Outside the 8×8 square island lies an endless bare beige wood-grain plane (`periph_std = 0.123`) with zero architectural terraces, waterfalls, glowing lava conduits, glacial spires, trees, banners, or interactive orbit/zoom camera controls.

---

## 2. Scoring Scale & Automatic Veto Rules

| Band | Score / Axis | Verdict | Visual & Experience Standard |
|---|---:|---|---|
| **World-Shocking Next-Gen** | `9.0 – 10.0` | **SHIP** | Museum-grade miniature diorama craft (*Fantasian* × *Triangle Strategy* × *Metaphor: ReFantazio*); screenshot-worthy at 100% zoom. |
| **Strong AAA** | `8.0 – 8.9` | **PASS** | Cohesive, razor-sharp, atmospheric, zero distracting artifacts; meets every quantitative bar. |
| **Polished Indie / AA** | `6.5 – 7.9` | **FAIL** | Visually clean but lacks depth, volumetric drama, bespoke biome craft, or full-bleed UX restraint. |
| **Dated / Prototype** | `4.0 – 6.4` | **FAIL** | Reads as 2005–2012 engine defaults: boxy sidebars, flat lighting, low-res tiling, 2D overlay clutter. |
| **Unacceptable / Broken** | `0.0 – 3.9` | **VETO** | Programmer primitives, missing assets, severe aliasing/halos, blank frames, or layout overflow. |

### Hard Veto Triggers (Instant Fail Regardless of Average)
- **V1 — Viewport Suffocation:** Unobstructed 3D world ratio `< 70.0%` at `1600x900` (target `>= 72.0%`).
- **V2 — Primitive Props Remaining:** Any of `prop.conduit`, `prop.ice_block`, `prop.iron_spike` missing from `pack_manifest.json` or rendering as untextured bare cone/cylinder placeholders.
- **V3 — Low-Res Material Ceiling:** Any material in `pack_manifest.json` `< 1024×1024` or missing roughness (`_r.png`) / normal (`_n.png`) maps.
- **V4 — Face-Occluding 2D Clutter:** Heavy hot-pink 2D arrows/boxes stabbing across figurine faces (`pink_2d > 0.0035` in battlefield ROI) or overlapping unit silhouettes.
- **V5 — Chroma Halo / Alpha Artifacts:** Any unit silhouette rim with chroma spill (`green + magenta halo > 0.005`) or staircase `ALPHA_SCISSOR_THRESHOLD` jaggedness.
- **V6 — Layout or Core Regression:** Any `defects` entry in snap JSON (`overflow`, `zero-size`), any `core/` diff, or any `repo_check.py` / `gdlint` / `ui-test` failure.

---

## 3. The 10-Axis / 100-Point Next-Gen Standard

### Axis 1 — Viewport World Dominance & Framing (`0–10`, Pass `>= 8.0`)
- **Mandate:** The 3D miniature sanctuary MUST command the screen as a full-bleed theatrical stage, never squeezed between enterprise sidebars.
- **Quantitative Targets (`1600x900`):**
  - Unobstructed 3D world viewport ratio: **`>= 72.0%`** (`>= 78.0%` for `9.5+`).
  - Battlefield `board_rect` coverage: **`>= 42.0%`** of viewport area (with comfortable margins so zero board corners are clipped behind HUD chrome).
  - Top HUD height: **single unified floating ribbon** (`<= 54px`, `<= 6.0%` viewport height); ZERO dual stacked full-width toolbars.
  - Right inspector panel: **compact shrink-wrapped top-right card** (`<= 38%` viewport height when idle, `<= 6.0%` total screen area), leaving the entire lower-right 3D sanctuary unobstructed.
  - Bottom command deck: **centered floating pill dock** leaving bottom-left and bottom-right corners open.
- **Fail Signals:** Wall-to-wall sidebars spanning `> 65%` of viewport height, empty beige panel expanses, clipped board corners, dual top bars.

### Axis 2 — Retina Sharpness & Texel Fidelity (`0–10`, Pass `>= 8.0`)
- **Mandate:** Razor-sharp museum-macro fidelity at 100% Retina zoom with zero mosaic upscaling, muddy textures, mipmap shimmer, or chroma fringe.
- **Quantitative Targets:**
  - All 10 PBR craft materials (`mat.stone_temperate`, `mat.stone_arid`, `mat.stone_frost`, `mat.wood_craft`, `mat.metal_brass`, `mat.desk_atelier`, `mat.water_vellum`, `mat.stone_wall`, `mat.oil_lacquer`, `mat.velvet_cloth`) exported at **`>= 1024×1024`** with paired `_n.png` normal and `_r.png` roughness maps.
  - Hero & Boss unit figurines (`hero.*`, `enemy.boss_furnace*`) exported at **`>= 1024px`** (2K source); all other units/props **`>= 900px`** max dimension.
  - 100% of `godot/assets/papercraft/**/*.png.import` files enforce `mipmaps/generate=true`, `compress/mode=0` (lossless/clean), and `compress/normal_map=1` for all `*_n.png`.
  - Battlefield CV acuity: Tenengrad gradient energy `>= 0.22`, Laplacian variance `>= 0.018` (without ringing/over-sharpen artifacts), alpha-edge chroma halo `< 0.002`.
  - `SubViewport` renders at native HiDPI / `>= 1.5×` SSAA (up to `3200×1800`) with `MSAA_4X`, `FXAA`, and `ANISOTROPY_16X`.

### Axis 3 — Sculptural 3D Architecture & Zero Programmer Primitives (`0–10`, Pass `>= 8.0`)
- **Mandate:** Every tile, wall, liquid, cloud, and tactical prop must look like an heirloom sculpted miniature — ZERO bare Godot primitives.
- **Concrete Requirements:**
  - **Zero Primitive Props:** `prop.conduit`, `prop.ice_block`, and `prop.iron_spike` ship as bespoke 2K handcrafted 3D papercraft figurines in `pack_manifest.json` (and even procedural fallbacks use multi-part sculpted architectural geometry).
  - **Recessed Carved Waterways:** Liquid `WATER` sits recessed inside a carved stone coping rim with shimmering Washi-caustic ripples, never pasted as a flat glowing square sticker on top.
  - **Tactile Matter Diversity:** `OIL` uses glossy obsidian-amber recessed lacquer (`mat.oil_lacquer`), never hockey pucks; `ICE` displays multifaceted refractive crystal bevels; `FIRE` uses layered curling 3D flame tongues + rising embers + local flickering `OmniLight3D`; `SMOKE`/`VAPOR` forms sculpted 3D billowing multi-lobe cloud clusters, never flat smudge discs.
  - **Architectural Walls & Tile Micro-Variation:** Ashlar stone masonry (`mat.stone_wall`), beveled chamfer catchlights, recessed mortar AO, and deterministic per-tile subtle tonal/weathering variation across all 64 tiles so zero cookie-cutter repetition shows.

### Axis 4 — Volumetric Lighting, God Rays & True PBR Material Differentiation (`0–10`, Pass `>= 8.0`)
- **Mandate:** Sunlit theatrical depth combining directional key-to-fill sculpture, volumetric air, warm practical pools, and genuine material response separation.
- **Quantitative & Visual Targets:**
  - **Forward+ Stack Active:** `volumetric_fog_enabled = true`, slanted 3D volumetric sunbeam god-ray shafts, `4096` `SHADOW_PARALLEL_4_SPLITS` shadows, `SSAO` + `SSIL` bounced GI, and ACES Filmic tonemapping (all GPU-only features safely guarded by `DisplayServer.get_name() != "headless"`).
  - **Dynamic Range & Contrast (CV):** Battlefield luminance dynamic span `p98 - p02 >= 0.74`, deep grounded shadow floor `p02 <= 0.14`, healthy shadow mass `dark(<0.25) in [0.07, 0.34]`, luminous highlights `p98 >= 0.86`, contrast `std >= 0.20`, zero blown-out white clipping (`clipped_white <= 0.025`).
  - **Practical Local Lights:** Warm flickering `OmniLight3D` pools from lanterns, fire tiles, forge slag conduits, and crystal refraction.
  - **PBR Separation:** Distinct specular/roughness behavior driven by `_r.png` maps across matte cotton cardstock (`rough ~0.85`), brushed brass (`metallic ~0.85, rough ~0.22`), glossy lacquer oil (`rough ~0.12`), wet stone, and translucent crystal.
  - **Palette Harmony (CV):** Balanced jewel saturation (`mean_sat in [0.22, 0.48]`, `neon_ratio < 0.015`) honoring `art/art_bible.md`'s sunlit Japanese miniature color script (cool transparent sky-lavender shadows, never muddy black gloom).

### Axis 5 — Figurine Depth Relief & Contact Shadow Integration (`0–10`, Pass `>= 8.0`)
- **Mandate:** Every figurine must read as a physical three-dimensional miniature grounded on its pedestal, never a floating paper sticker.
- **Concrete Requirements:**
  - **Depth Map Pipeline:** `>= 90%` of unit entries in `pack_manifest.json` ship paired `_d.png` depth/height maps (plus `back_depth` for heroes), loaded cleanly via `EWVisualPack.get_depth_texture()` and sampled in `papercraft_unit_3d.gdshader` for subtle view-dependent 2.5D parallax occlusion relief.
  - **Grounded Contact Shadows:** Soft dark contact-shadow disc directly beneath every figurine's feet on top of the velvet-cushioned brass plinth + foot-base AO gradient in shader + `SHADOWS_ONLY` 3D proxy casting crisp directional shadows.
  - **Figure-Ground Separation:** Directional warm rim-light + cool sky fill separating pale figurines (e.g., Storm Hound, Gale Priest, Vela) cleanly from bright stone/snow tiles.
  - **Silky Alpha Edges:** Zero `ALPHA_SCISSOR_THRESHOLD`; smooth premultiplied/anti-aliased silhouettes at all zoom levels.

### Axis 6 — Diegetic Minimalist AAA HUD Craft (`0–10`, Pass `>= 8.0`)
- **Mandate:** Luxury Japanese collector's grimoire aesthetics (*Metaphor: ReFantazio* × *Triangle Strategy*) with effortless legibility and featherweight footprint.
- **Concrete Requirements:**
  - **Translucent Smoked-Obsidian Glass & Gold Battle Chrome:** Sleek translucent smoked-obsidian / deep espresso-indigo frosted glass floating capsules (`alpha ~0.72–0.78`), hairline champagne-gold borders, soft atmospheric drop shadows, crisp ivory/gold WCAG AA typography (`>= 4.5:1` contrast) so the sunlit miniature world pops as the undisputed hero instead of fighting bright beige desktop bars.
  - **Zero Chrome Bloat:** Split floating top capsules on one horizontal band (`y < 52px`, letting the 3D world breathe to the top edge); compact shrink-wrapped left floating cards (1-line Objective header, 3 framed hero medallions, 1-line iconic Enemy Threat chips); auto-collapsed top-right inspector pill expanding only on hover/preview/log; centered bottom pill deck with circular embossed skill coins and sculpted Prussian-gold `[Space]` end-turn seal (`DirBar` hidden in `IDLE`).
  - **Heirloom Museum-Ivory Tarot Draft (`CampaignDraftUI`):** Elevated large `2:3` (`>= 160×240`) warm museum-ivory & gold Tarot cards with hover lift/glow and live `foil_tarot_2d.gdshader` shimmer — never cramped inside a plain generic dialog box.
  - **Dual Theme Fidelity:** `[V]` cleanly toggles between `ATELIER_LIGHT` (`diorama_3d`) and `BLUEPRINT_DARK` (`schematic_2d`) with zero layout defects at `1600x900` and `1280x720`.

### Axis 7 — 3D Diegetic Telegraphs & Non-Occluding Unit Plates (`0–10`, Pass `>= 8.0`)
- **Mandate:** Instant tactical clarity without EVER stabbing across character art or hiding unit faces behind neon UI boxes.
- **Concrete Requirements:**
  - **3D World-Space Telegraphs:** Enemy intent trajectories render as elevated 3D parabolic/Bezier glowing arcs + crisp recessed ground target runes inside `EWDioramaStage` / `EWDioramaFX3D` / `EWDioramaTerrainBuilder` (zero flat MS-Paint straight pink skewers).
  - **Zero Face Occlusion:** `EWDioramaOverlay2D` anchors micro beveled brass-rimmed segmented HP & Armor pips cleanly at the plinth foot baseline, offsets compact crimson/gold heraldic intent diamonds (`#1 · 3`) neatly to the upper-right shoulder with subtle drop shadow, and uses delicate tapered translucent curves (intensifying only on hover/preview).
  - **CV Clutter Cap:** Raw hot-pink 2D overlay pixel fraction in battlefield ROI `pink_2d <= 0.0032` (down >60% from baseline `0.0065–0.0092`).
  - **Crisp Pulse & Preview Legibility:** Beat 3 `[P]` pulse markers and hover preview deltas stay compact, non-overlapping, and outlined without covering Boss or hero faces.

### Axis 8 — Cinematic Camera, Orbit/Zoom & Tactile Game Feel (`0–10`, Pass `>= 8.0`)
- **Mandate:** The diorama must feel alive, inspectable, and responsive to player intention like a handcrafted physical table piece.
- **Concrete Requirements:**
  - **Interactive Orbit & Zoom:** `EWDioramaStage` implements `set_camera_orbit(yaw_offset_deg, zoom_factor)` and `set_focus_tile(coord)` with smooth critically-damped interpolation.
  - **Intuitive Controls:** `EWDioramaSkin` + `BoardView` support smooth mouse-wheel zoom (`0.78×` macro inspection to `1.18×` overview, preserving mouse-wheel aim cycling when actively aiming a directional skill) plus smooth orbit (`Alt+Drag` / Middle-Drag / `<` `>` / `Home` reset) and hover focus micro-drift.
  - **Heroic Framing:** Default `BASE_PITCH_DEG` (~33°–35°) and adaptive camera fit fill the unobstructed safe viewport generously without edge clipping.
  - **Tactile Feedback:** Springy hop/slide arcs, hit squash-and-stretch, synchronized `EWTimeline` 3D VFX + audio, gentle wind sway on banners/figurines.

### Axis 9 — Bespoke Biome Storytelling & Living Diorama Periphery (`0–10`, Pass `>= 8.0`)
- **Mandate:** Each stage must look like a bespoke hand-built diorama exhibit — ZERO sterile empty wood table surrounding a floating square, ZERO copy-pasted props across biomes.
- **Concrete Requirements:**
  - **Multi-Tiered Sanctuary Island:** Stepped beveled stone foundation terraces, corner bastions, carved fluted colonnades with true interlocking stone arches, hanging flickering brass lanterns, and gently wind-swaying cloth banners cradling the 8×8 arena above a recessed artisan studio plinth and sunlit horizon mist.
  - **Distinct Biome Set-Pieces:**
    - **Temperate (`aqueduct_trial`):** Animated cascading 3D waterfall spilling from an aqueduct sluice into shimmering mist + sculpted origami cypress/blossom trees + stone balustrades.
    - **Arid / Boss Furnace (`oil_bridge_ambush`, `boss_furnace`):** Glowing molten forge slag conduits with warm lava-amber practical light, suspended brass chains, industrial foundry arches, and for `boss_furnace` monumental slow-rotating golden celestial astrolabe rings framing the sanctuary.
    - **Frost (`gale_altar`):** Towering translucent faceted glacial crystal spires, carved Nordic wind-shrine gates, frozen cascading icicle falls, and cool cerulean aurora bounce light.
  - **CV Periphery Richness:** Unobstructed periphery outside `board_rect` exhibits genuine architectural structure (`periph_grad >= 0.20`, `periph_std >= 0.17`) and measurable cross-biome color/luminance diversity (`biome_distinctness >= 0.14`).

### Axis 10 — Zero-Regression Deterministic Engineering & 60fps Forward+ (`0–10`, Pass `>= 8.0`)
- **Mandate:** World-shocking visuals must NEVER compromise simulation purity, determinism, test stability, or CI portability.
- **Concrete Requirements:**
  - `git diff godot/scripts/core/` is **100% empty** (zero simulation, hash, or rule drift).
  - `python3 tools/repo_check.py` passes **25/25 checks** (including `pres_isolation`, `core_headless`, `core_no_io`, `portability`, `art_integrity`, `shader_hygiene`, `test_integrity`, `agent_parity`, `no_raw_emoji`, `doc_sync`, file budgets `<= 1350` lines).
  - `gdlint` reports **0 issues** (`max-line-length: 160`).
  - Full `./tools/ew_dev.sh check` passes 100% (`boot`, `ui-test` at both `1600x900` & `1280x720` in `diorama_3d` and `schematic_2d`, 4-tier + 18-invariant fuzz suite, 6-axis bench).
  - Every snap JSON reports `"ok": true`, `"layout_fits": true`, `"defects": []`, `"non_blank_verified": true`.
  - All GPU-only Forward+ features (`volumetric_fog`, `ssao`, `ssil`, `glow`, shadow casting) are cleanly guarded for `--headless` Linux/macOS CI execution with zero script errors.

---

## 4. Automated Evaluation Harness (`tools/visual_critic.py`)

Run anytime against any directory of `.png` + `.json` snapshots captured via `./tools/ew_dev.sh snap`:

```bash
# Fast deterministic CV + Asset + Code-Contract audit (works offline & in CI)
uv run --script tools/visual_critic.py --snaps-dir=path/to/snaps --min-score=90

# Full AAA gate including live Gemini Multimodal Vision Critic (reads GEMINI_API_KEY from env or .env)
uv run --script tools/visual_critic.py --snaps-dir=path/to/snaps --vision --min-score=90 --json --out=report.json
```

### How Objective Metrics Map to the 10 Rubric Axes

| Axis | Deterministic CV + Asset + Contract Signals | Multimodal Vision Critic (`--vision`) Focus |
|---|---|---|
| **1. Viewport Dominance** | Unobstructed 3D world ratio from snap JSON control rects (+ fallback panel detector), `board_rect` coverage, board edge-clip check, top-row count, right-panel compactness. | Judges whether the 3D miniature world dominates frame breathing room without spreadsheet sidebars. |
| **2. Retina Sharpness** | Material PNG resolution (`>=1024`), unit PNG resolution (`>=1024` heroes/boss, `>=900` others), `.import` mipmap/normal/compression audit, ROI Tenengrad + Laplacian acuity, silhouette chroma-halo detector. | Inspects 100% zoom crispness, texture grain fidelity, and absence of blur/jaggies/halos. |
| **3. Sculptural Architecture** | Presence of `prop.conduit`, `prop.ice_block`, `prop.iron_spike`, `mat.stone_wall`, `mat.oil_lacquer`, `mat.velvet_cloth`, plus shader/builder contract verification for recessed water, beveled masonry, 3D clouds. | Ruthlessly flags any cone/cylinder/box programmer primitive, hockey-puck oil, sticker water, or copy-pasted arch. |
| **4. Volumetric Lighting & PBR** | Battlefield dynamic range (`p98 - p02`), deep shadow floor (`p02`), shadow mass (`dark_ratio`), highlight rolloff (`p98`, `clipped_white`), luma `std`, saturation harmony, `_r.png` roughness map coverage, Forward+ volumetric/SSAO/SSIL contract check. | Evaluates sunlit key-to-fill sculpture, god-ray shafts, volumetric air, practical light pools, and PBR material separation. |
| **5. Figurine Depth & Grounding** | `_d.png` depth map coverage (`depth` / `back_depth`), `EWVisualPack.get_depth_texture` + parallax shader contract, contact-shadow disc contract, silhouette alpha edge smoothness. | Checks whether units read as physical 3D relief miniatures seated firmly on plinths with zero floating/washout. |
| **6. Minimalist AAA HUD** | Single vs dual top bar count, right-sidebar dead-space ratio, bottom-deck horizontal compactness, `layout_fits` & `defects == []`, Tarot Draft card presentation check. | Judges visual craft, vellum translucency, typography hierarchy, grimoire luxury, and Tarot card elevation. |
| **7. 3D Telegraphs & Plates** | Battlefield `pink_2d` solid hot-pink clutter ratio, 3D intent arc contract in `ew_diorama_stage`/`ew_diorama_fx_3d`, compact non-occluding overlay audit. | Locates exact `[x, y]` defect coordinates of ANY arrow stabbing chests or box covering unit faces. |
| **8. Camera & Game Feel** | `set_camera_orbit` + `set_focus_tile` + zoom/orbit input handler contract check, board framing balance, `SubViewport` SSAA/MSAA/Anisotropy contract. | Judges camera angle generosity, diorama depth perspective, and non-cropped framing. |
| **9. Bespoke Biome Periphery** | Periphery structural gradient (`periph_grad`), tonal richness (`periph_std`), cross-biome visual distinctness (`biome_distinctness`), biome-specific architectural set-piece contract check. | Verifies living sanctuary architecture (waterfall, molten forge + astrolabe rings, glacial spires) replacing bare desk void. |
| **10. Engineering Purity** | Snap JSON `ok`/`layout_fits`/`defects`/`non_blank_verified`, `repo_check.py` pass status, empty `git diff godot/scripts/core/`, headless GPU guards. | Confirms zero broken shaders, missing textures, z-fighting, or visual glitches. |

When `--vision` is active, each axis blends **45% deterministic CV/asset/contract telemetry + 55% ruthless Gemini Vision Critic score**, and **any axis scoring `< 8.0` in EITHER deterministic telemetry OR vision critique triggers an automatic FAIL** so neither inflated prose nor gamed metrics can sneak a mediocre build past the gate.

---

## 5. Concrete Engineering Targets by Owner

- **`@asset-artisan` (Axes 2, 3, 4, 5):**
  1. Ship bespoke 2K handcrafted `prop.conduit`, `prop.ice_block`, and `prop.iron_spike` figurines (zero programmer cones/prisms).
  2. Ship 10 seamless `1024×1024` PBR material suites (`albedo + _n.png + _r.png`), including `mat.stone_wall`, `mat.oil_lacquer`, and `mat.velvet_cloth`.
  3. Upgrade all heroes (`hero.*`) + Boss (`enemy.boss_furnace*`) to `1024–1280px` (2K source) and generate smooth sculptural `_d.png` depth/height maps for every unit (`depth` / `back_depth`), exposed via `EWVisualPack.get_depth_texture()` and `get_roughness_texture()`.
  4. Enforce `mipmaps/generate=true`, `compress/mode=0`, and `compress/normal_map=1` (for `_n.png`) on 100% of `.png.import` files with zero chroma halos (`<0.002`).
- **`@world-architect` (Axes 3, 4, 5, 7, 8, 9):**
  1. Replace the sterile wood tabletop + copy-pasted 3-pillar arch with a multi-tiered sculptural sanctuary island and **distinct living set-pieces per biome** (Temperate cascading waterfall + cypress trees + flickering lanterns; Arid/Boss molten slag conduits + chains + rotating golden astrolabe rings; Frost translucent glacial spires + Nordic wind-shrine gates + icicle falls).
  2. Turn on Forward+ volumetric fog, slanted 3D god-ray sunbeam shafts, 4096 4-split shadows, SSAO + SSIL, practical `OmniLight3D` pools, and deep sunlit ACES contrast (`p02 <= 0.14`, `p98 >= 0.86`, `std >= 0.20`).
  3. Build recessed stone-rimmed water channels, glossy `mat.oil_lacquer` oil, sculpted 3D multi-lobe clouds, layered 3D flames, per-tile weathering/bevel catchlights + `_r.png` roughness sampling, 3D elevated parabolic intent trajectory arcs, and `_d.png` 2.5D parallax relief + dark grounded contact-shadow discs under every figurine.
  4. Implement critically-damped `set_camera_orbit(yaw_offset_deg, zoom_factor)` & `set_focus_tile(coord)` and frame the arena generously (`board_rect >= 42%` of viewport, zero clipped corners).
- **`@hud-director` (Axes 1, 6, 7, 8):**
  1. Demolish dual top bars + wall-to-wall sidebars to achieve **`>= 72%` unobstructed 3D viewport**: single translucent floating top ribbon, shrink-wrapped left floating cards (leaving lower-left open), compact top-right contextual inspector (leaving lower-right open), and centered floating bottom pill deck (leaving both lower corners open).
  2. Export explicit visible HUD panel/card rects (e.g., `TopChromePanel`, `LeftObjectiveCard`, `LeftSquadCard`, `LeftIntentCard`, `RightSidebar`, `BottomDeck`) in `EWMainHUD.build_agent_ui_snapshot()` so `visual_critic.py` measures unobstructed viewport ratio with 100% geometric precision.
  3. Strip MS-Paint straight pink arrows & face-blocking solid boxes from `ew_diorama_overlay_2d.gd`; anchor micro beveled brass HP/Armor pips at the plinth baseline and compact heraldic `#1 · 3` diamonds neatly off-shoulder.
  4. Wire smooth mouse-wheel zoom (`0.78×–1.18×`) + `Alt+Drag` / Middle-Drag / `<` `>` / `Home` camera orbit + `set_focus_tile`, elevate `CampaignDraftUI` 2:3 Tarot cards (`>= 160×240`) with foil hover lift, and keep `1600x900` & `1280x720` zero-defect in both `diorama_3d` and `schematic_2d`.
- **`@verifier` (Axis 10 + Final Gate):**
  1. Verify `git diff godot/scripts/core/` is empty and `./tools/ew_dev.sh check` passes 100%.
  2. Capture fresh `1600x900` snaps for all 4 biomes + `--draft` + `1280x720 --skin=schematic`, run `uv run --script tools/visual_critic.py --snaps-dir=... --vision --min-score=90`, and visually inspect every frame before sign-off.
