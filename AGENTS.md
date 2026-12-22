# AGENTS.md — Element Wars v5 AI-Native Engineering & Debugging Guide

> **Start here if you are an AI coding agent.** This repository is architected from first principles as a **Full-Stack Agent-Native** Godot 4.8 game: 100% pure zero-I/O deterministic simulation core with 64-bit FNV-1a hashing, 100% JSON data-driven built-in scenarios, unified CLI / persistent JSONL REPL / 20-tool Editor MCP facade, versioned Run Save & Command Replay verification, unified causal A/V timeline, swappable skin & coordinate projection, `zh_TW`/`en` i18n service, multimodal PNG screenshot & layout telemetry, modular filterable JSON test suites, portable lifecycle hooks, and CI enforcement.

---

## 1. Repository Map (Zero Redundancy)

```text
.
├── AGENTS.md                 # THIS FILE — AI agent contract, DAG map, CLI/REPL/MCP/snap runbook
├── README.md                 # Human overview, 1-min quickstart, v5 highlights
├── manual.md                 # Game design whitepaper (rules, 2x3 matter, 6 relics, 6 enemies + 2-phase boss)
├── tech_spec.md              # Data model, Schema v5 JSON spec, 18 automated invariants
├── art/                      # Art Direction Bible (art_bible.md), generation manifest & QA snaps
├── docs/nextgen_rubric.md    # 100-point Next-Gen visual & optical rubric
├── .github/workflows/
│   ├── ci.yml                # Mechanical CI gate (audit, gdlint, boot, smoke, ui-test, snap audit, test --json, bench)
│   └── release.yml           # Automated macOS/Windows build + SHA256SUMS + GitHub Release publish on v* tags / dispatch
├── .agents/plugins/godot-editor-mcp/
│   ├── mcp_config.json       # Portable POSIX stdio MCP launcher (zero hardcoded home paths)
│   ├── hooks.json            # PreToolUse (res:// guard), PostToolUse (<50ms repo_check), SessionStart (env pulse)
│   ├── rules/AGENTS.md       # Workspace agent rules
│   └── skills/               # elementwars-toolchain, godot-expert, godot-getting-started, godot-playtest-and-debug
├── tools/
│   ├── ew_dev.sh             # Single entrypoint: quick | check | play | test | ui-test | bench | cli | repl | snap | art | audit | smoke | lint | format | doctor | mcp-probe | install-hooks | package | export | release
│   ├── repo_check.py         # 25-check static gate: auto-discovered DAG/services/presentation/UI boundaries, zero-IO/zero-sfx/zero-RNG core purity, relic hygiene, UID (incl. shaders), MCP/CLI/RPC parity, test_integrity, no_raw_emoji, file-budget, portability, art/manifest/shader hygiene & doc_sync (<0.1s)
│   ├── mcp_probe.py          # End-to-end Godot 4.8 Editor MCP bridge verification (verifies all 20 EW tools live)
│   ├── visual_critic.py      # Anti-Goodhart hard-veto + CV optical metrics + dual-image Gemini Vision critic
│   ├── build_fonts.py        # Reproducible SIL OFL 1.1 static-weight font subsetter (Cinzel, Noto Serif TC, Noto Sans TC)
│   ├── build_ui_assets.py    # Original monochrome SVG icon atlas + 4x supersampled vellum/lacquer/seal 9-slice frames
│   ├── art_gen.py / art_process.py / reprocess_units_birefnet.py / gen_stage3_assets.py # Asset-as-Code 2K papercraft generation & chroma matting pipeline
│   ├── build_biome_models.py / build_frost_models.py # Procedural sculpted 3D GLB biome model builders
│   ├── build_audio_foley.py / build_biome_audio.py   # 48kHz stereo physical-modeling foley & biome BGM/ambience builders
│   └── hooks/                # Portable git pre-commit & pre-push hooks (`./tools/ew_dev.sh install-hooks`)
└── godot/                    # Godot 4.8 project root (res://)
    ├── assets/               # Runtime media: audio/ (48kHz OGG foley/BGM/ambience), fonts/ (5 static SIL OFL 1.1 TTFs + LICENSES.md), models/ (sculpted biome GLBs), papercraft/ (pack_manifest.json + textures + UI 9-slices), ui/icons/ (42 original SVG icons)
    ├── shaders/              # 5 custom Godot shaders (paper_cardstock_3d, paper_element_3d, papercraft_unit_3d, diorama_post_2d, foil_tarot_2d)
    ├── levels/
    │   ├── builtin/*.json    # All 10 official Expedition stages & Emergent Puzzles (Schema v5 JSON)
    │   └── bridge_ambush.json # Example custom Schema v5 level
    ├── scenes/Main.tscn      # Single root Control scene
    ├── scripts/
    │   ├── core/             # 100% pure headless, zero-IO, zero-sfx, zero-UI, zero-Color, zero-RNG acyclic simulation DAG (see §2)
    │   ├── services/         # Thin I/O & i18n adapters: EWStorage (all FileAccess/DirAccess/DisplayServer + auto-save/replay) & EWLocale (zh_TW/en)
    │   ├── presentation/     # Strictly read-only swappable art/projection/motion/timeline layer: EWVisualPack, EWPresentationFrame, EWBoardSkin, EWSchematicSkin, EWDioramaSkin, EWDioramaStage, EWDioramaTerrainBuilder, EWDioramaBiomeKits, EWDioramaFrostKit, EWDioramaMeshBatcher, EWDioramaUnitRig, EWDioramaFX3D, EWDioramaOverlay2D, EWMotion (2nd-order damped springs), EWTimeline, EWBoardFX
    │   ├── tools/            # EWAgentTools (shared CLI/REPL/MCP service) + EWMCPTools (20 @mcp_tool entries)
    │   └── ui/               # Modular input/flow/layout shell: MainController, EWBattleInput (pure input FSM), EWAppFlow (screen router + lockstep undo/replay/auto-save), EWMainHUD, EWUICraft (SVG icons, skill medallions, keycaps, entry plaques & UI snapshot introspector), BoardView (delegating projection + render to active EWBoardSkin), EWAudio (48kHz OGG + procedural synth fallback consuming EWTimeline), CampaignDraftUI, EWInspectorFormatter, EWTheme, EWSettings, TutorialUI, SandboxPanel
    └── tests/                # agent_cli.gd (CLI + JSONL REPL), test_runner.gd + suites/*, ui_smoke_test.gd, ui_snapshot.gd, playability_bench.gd
```

---

## 2. Acyclic Core DAG & Hard Invariants

**Strict one-way dependency order** (`core/` must NEVER reference `ui/` or `tools/`):

1. `ew_types.gd` (`EWTypes`, tier 0) — Enums + single declarative registries (`HEROES`, `ENEMIES` with declarative `ai_role`/`intent_mode`/`phases`, `PROPS`, `RELICS`, `SKILLS`, `BIOME_*`).
2. `ew_config.gd` (`EWConfig`, tier 1) & `ew_events.gd` (`EWEvents`, tier 1) — Per-state balance table (`mix_hash64()`, `apply_dict_checked()`) & canonical 43-type semantic event, domain element (`ELEM_*`), and `chain_id` catalog (zero `sfx_key`).
3. `ew_state.gd` (`EWState`, tier 2) — 4-layer grid (`terrain`, `surface`, `air`, `body_id`), `SpawnTelegraph`, `overwatch_traps`, allocation-free 64-bit FNV-1a `compute_hash()` + lossless 16-char `compute_hash_hex()`, orphan-safe `move_body_coord()`, and derived trait queries.
4. `ew_sim_ctx.gd` (`EWSimCtx`, tier 3) — Catalog-asserted ephemeral event log, bounded FIFO queue (`MAX_QUEUE_OPS=64`), single-action Flux throttle, `primed_spark_tiles`, and `reset_beat_throttle()`.
5. `ew_queries.gd` (`EWQueries`, tier 4) & `ew_relics.gd` (`EWRelics`, tier 4) — Pure read-only queries + single-source intent geometry resolvers (shared by preview & `EWTurn`) and centralized declarative Relic Trigger/Hook Pipeline (`HOOK_REGISTRY`, zero scattered `has_relic_hook()`).
6. `ew_matter.gd` (`EWMatter`, tier 5) — 2×3 Water/Oil phase transitions, composable Thermal Shock, Flashover (Force-2), Capacitance & directional Overload, Blight, canonical `shatter_prop()`, and declarative entity constructors.
7. `ew_kinetics.gd` (`EWKinetics`, tier 6) — FIFO queue drain, 3 impulse media (`STRIKE`/`GUST`/`MAGNET`), elevation ledge & piercing `DROP_SLAM`, ice/oil sliding, `apply_water_contact()`, Overwatch triggers.
8. `ew_turn.gd` (`EWTurn`, tier 7) — Beat 3 4-step snapshot pulse, Beat 4 ordered enemy intents (sharing `EWQueries` geometry helpers), end-of-round cleanup, and telegraphed Spawn Portal resolution (`resolve_pending_spawns`).
9. `ew_ai.gd` (`EWAI`, tier 8) — Beat 1 movement (preserving enemy `chilled_rounds` & `rooted`) and 100% declarative `ai_role`/`intent_mode`/`phases` Utility AI (zero archetype `match`).
10. `ew_sim.gd` (`EWSim`, tier 9) — Pure deterministic facade: `EWSim.simulate(orig_state, cmd)` emitting stable `error_code`, semantic `chain_id`, `simulate_stepped_enemy_exec()`, and `preview_end_turn()`.
11. `ew_serializer.gd` (`EWSerializer`, tier 10) — Pure in-memory (zero-I/O) Schema v5 JSON codec for battle states, `ew_run_save` envelopes, and deterministic `ew_replay` verification (`verify_replay_dict()`), plus `deserialize_cmd()`, `serialize_events()`, `compute_state_diff()`, and ASCII board renderer.
12. `ew_scenarios.gd` (`EWScenarios`, tier 11) — Pure in-memory/dependency-injected Schema v5 scenario registry & cached loader (`set_json_provider()` supplied by `EWStorage`, or diskless `register_scenario_dict()`).
13. `ew_campaign.gd` (`EWCampaign`, tier 12) & `ew_tutorial.gd` (`EWTutorial`, tier 12) — Pure zero-I/O 4-stage Expedition manager (with `to_dict()`/`from_dict()`) & 6 interactive lessons.
14. `ew_bot.gd` (`EWBot`, tier 13) — Naive vs Systemic policies, 6-axis anti-monoculture telemetry, and `recommend_actions()` tactical oracle.

### Non-Negotiable Engineering Rules
- **Path Boundary**: `res://` maps to `<repo-root>/godot/`. Filesystem tools (`read_file`/`write_file`/`edit_file`) MUST use filesystem paths (`godot/...`), NEVER `res://...` (enforced by PreToolUse hook). Godot MCP tools (`godot_*`) use `res://...`.
- **Zero Hardcoded Home Paths**: Never commit machine-local absolute home paths (enforced by `tools/repo_check.py` portability check).
- **Pure Simulation**: `EWSim.simulate(state, cmd)` must never mutate `state`, use RNG, or call UI/SceneTree APIs; all rejections must supply a stable `error_code`.
- **Headless, Zero-I/O Core & Read-Only Presentation**: `scripts/core/` must contain ZERO UI/render/Color APIs (`core_headless`), ZERO `FileAccess`/`DirAccess`/`DisplayServer`/`ProjectSettings`/`ConfigFile`/`OS`/`ResourceLoader`/`SceneTree` (`core_no_io` — put I/O in `EWStorage`), ZERO `"sfx_key"` literals (`core_no_sfx` — emit `EWEvents.ELEM_*`), and ZERO scattered `has_relic_hook()` calls outside `ew_state.gd`/`ew_relics.gd` (`relic_hygiene`). `scripts/services/` must not import UI/presentation (`services_bound`). `scripts/presentation/` must stay strictly read-only (`pres_isolation`). Swap art incrementally via `EWVisualPack.register_texture()` / `register_texture_manifest()`, toggle flat blueprint mode via `EWVisualPack.create_wireframe()`, or replace `BoardView`'s renderer AND coordinate projection (e.g. isometric 2.5D) via `set_skin(EWBoardSkin)`. Both `EWBoardFX` and `EWAudio` consume one compiled `EWTimeline` for guaranteed A/V sync.
- **Single Source of Truth**: Define static entities in `EWTypes` and built-in stages in `godot/levels/builtin/*.json`.
- **Strict Beat FSM**: `Beat.PLAYER` accepts hero actions / `WORLD_PULSE` / `END_TURN`; `PULSE` accepts `ENEMY_EXEC`; `ENEMY_EXEC` accepts `ADVANCE_ROUND`.
- **Typed GDScript 4.8 & Size Hygiene**: Explicitly annotate variables when RHS is Variant (`var x: String = ...`). Pass `gdlint` (`max-line-length: 160`, `max-file-lines: 1400`) and stay within `tools/repo_check.py`'s agent ceiling (`<= 1350` lines/file). Keep `@mcp_tool` declarations in `ew_mcp_tools.gd` single-line and delegating solely through `EWAgentTools`.
- **Prop & Entity Removal Hygiene**: Any removal path MUST set `body.hp = 0` before `state.remove_body(body.id)`.

---

## 3. Agent-Native Debugging, Playtesting & Telemetry Workflow

### A. Verification Gates & Targeted JSON Testing
```bash
./tools/ew_dev.sh quick                           # Fast loop (~4s): 25-check repo_check + gdlint + headless boot + smoke
./tools/ew_dev.sh check                           # Full 6-stage gate: audit -> gdlint -> boot -> ui-test -> 4-tier fuzz -> 6-axis bench
./tools/ew_dev.sh test --list                     # List all 7 modular suites & 59 test cases
./tools/ew_dev.sh cli --mode=audit-contracts      # Live in-engine architecture & registry contract audit
./tools/ew_dev.sh test --tier=toolchain --json    # Pure JSON targeted suite execution
./tools/ew_dev.sh test --filter=relic --json      # Sub-second single-test JSON feedback
./tools/ew_dev.sh doctor --json                   # Pure JSON workspace & toolchain health check
./tools/ew_dev.sh install-hooks                   # Install portable git pre-commit & pre-push hooks
./tools/ew_dev.sh export [all|mac|win] [--no-release] # Compile standalone macOS/Windows builds (+ ZIPs & SHA256SUMS.txt) in dist/
./tools/ew_dev.sh release [tag]                   # Upload dist/ release ZIPs + checksums to GitHub Releases via gh CLI
```
- **Auto-Commit & Push**: After `./tools/ew_dev.sh check` passes on code/config/level changes, commit with a descriptive message and `git push origin main`.
- **Auto-Export & GitHub Releases**: After every major gameplay, visual, audio, or UI milestone passes `./tools/ew_dev.sh check`, run `./tools/ew_dev.sh export` (builds macOS/Windows + `SHA256SUMS.txt` in gitignored `dist/`) and publish to GitHub Releases via `./tools/ew_dev.sh release <tag>` (when `gh` is logged in) or push an annotated `v*` tag to trigger `.github/workflows/release.yml`.
- **Asset & Font Licensing Hygiene**: Keep fonts static-weight instanced from SIL OFL 1.1 sources via `tools/build_fonts.py` with full upstream notices in `godot/assets/fonts/LICENSES.md`. Author UI icons via `tools/build_ui_assets.py` (original monochrome SVGs, zero OS emojis or unlicensed art).

### B. Pure-JSON Headless AI Agent CLI & Persistent JSONL REPL (`EWAgentTools`)
All JSON flags accept inline strings, `@path/to/file.json`, or `-` (stdin):
```bash
# Introspection & Tactical Oracle
./tools/ew_dev.sh cli --mode=schema
./tools/ew_dev.sh cli --mode=inspect --level=aqueduct_trial --ascii
./tools/ew_dev.sh cli --mode=preview --level=aqueduct_trial
./tools/ew_dev.sh cli --mode=recommend --level=boss_furnace --top_k=5

# Single-Step Execution, Replay (with structured events & state diff), Campaign Sim & Sweeps
./tools/ew_dev.sh cli --mode=step --level=puzzle_flashover --cmd='{"type":"SKILL","body_id":"hero_sol","skill_id":"CINDER_SURGE","target":[5,3]}'
./tools/ew_dev.sh cli --mode=replay --level=puzzle_thunder_ice --commands='[{"type":"SKILL","body_id":"hero_kael","skill_id":"ARC_LANCE","target":[3,3]}]'
./tools/ew_dev.sh cli --mode=campaign --max_rounds=10
./tools/ew_dev.sh cli --mode=sweep --level=all --param=flashover_force --values=1,2,3

# Stateful Play Sessions (with undo/reset) & Level Authoring (with --dry-run)
./tools/ew_dev.sh cli --mode=session --action=start --id=run1 --level=aqueduct_trial
./tools/ew_dev.sh cli --mode=session --action=step --id=run1 --cmd='{"type":"END_TURN"}'
./tools/ew_dev.sh cli --mode=session --action=undo --id=run1
./tools/ew_dev.sh cli --mode=patch --level=res://levels/bridge_ambush.json --patch='{"board":{"flux":3}}' --dry-run

# Persistent JSONL Server (boot Godot once, stream unlimited JSON requests over stdin/stdout)
./tools/ew_dev.sh repl
```

### C. Multimodal Visual Screenshot & UI Layout Audit (`./tools/ew_dev.sh snap`)
```bash
# Headless layout/overlap/tile-geometry JSON manifest (works in CI with no display)
./tools/ew_dev.sh snap --level=boss_furnace --size=1280x720 --headless-audit

# Real rendered PNG screenshot + JSON UI bounding rects & board tile pixel coordinates
./tools/ew_dev.sh snap --level=boss_furnace --size=1600x900 --pulse-preview --hover=5,4 --out=/tmp/boss.png
```

### D. Live Godot Editor MCP Tools (`ew_mcp_tools.gd` — 20 Tools, 100% Parity)
1. Enable toolsets with `godot_enable_toolset(category="project")` and discover project tools with `godot_project_scan_tools()`.
2. Exposed tools (`godot_project_ew_mcp_tools_ew_*`):
   - **Read-only (15)**: `ew_get_schema`, `ew_list_levels`, `ew_inspect_level`, `ew_step_state`, `ew_preview_turn`, `ew_recommend_actions`, `ew_validate_level`, `ew_bench_level`, `ew_simulate_campaign`, `ew_sweep_param`, `ew_replay_commands`, `ew_verify_replay`, `ew_inspect_save`, `ew_audit_contracts`, `ew_run_smoke_check`.
   - **Mutating (4)**: `ew_create_level`, `ew_patch_level`, `ew_export_level`, `ew_session_cmd`.
   - **Destructive (1)**: `ew_delete_level` (strictly scoped to `res://levels/<id>.json`, supports `dry_run=true`).
3. Verify the live MCP bridge + all 20 tools anytime with `./tools/ew_dev.sh mcp-probe`.

---

## 4. Common Extension Checklists

- **Add a Relic**: Add entry to `EWTypes.RELICS` → add to `EWCampaign.RELIC_POOL_ORDER` if draftable → register & implement any brand-new hook solely inside `EWRelics` (`HOOK_REGISTRY`) → add English name to `EWLocale.RELIC_EN` → test blessing & curse in `godot/tests/suites/suite_tier2_mechanics.gd`.
- **Add an Enemy / Intent**: Add entry to `EWTypes.ENEMIES` with declarative `ai_role` & `intent_mode` (or `phases[]`) → if reusing an existing `intent_mode`, **ZERO `EWAI`/`EWTurn` edits needed**! Only if introducing a brand-new `IntentKind`: add single-source geometry helper in `EWQueries`, execution in `EWTurn`, draw style in `EWSchematicSkin`, and string in `EWSerializer` + `EWLocale`.
- **Add / Edit a Built-In Scenario**: Edit or add `godot/levels/builtin/<id>.json` (Schema v5), register in `EWScenarios.SCENARIO_LIST`, validate via `./tools/ew_dev.sh cli --mode=validate --level=res://levels/builtin/<id>.json --bench`.
- **Add a Balance Constant**: Add var + `PARAM_SPECS` (or `EXTRA_SPECS`) + `mix_hash64()` line in `EWConfig` (verified automatically by `audit-contracts`!) → read via `state.config.<key>` inside core modules.
