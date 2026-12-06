# AGENTS.md — Element Wars v5 AI-Native Engineering & Debugging Guide

> **Start here if you are an AI coding agent.** This repository is architected from first principles as a **Full-Stack Agent-Native** Godot 4.7 game: pure deterministic simulation core, 100% JSON data-driven built-in scenarios, unified CLI / persistent JSONL REPL / 17-tool Editor MCP facade, multimodal PNG screenshot & layout telemetry, modular filterable JSON test suites, portable lifecycle hooks, and CI enforcement.

---

## 1. Repository Map (Zero Redundancy)

```text
.
├── AGENTS.md                 # THIS FILE — AI agent contract, DAG map, CLI/REPL/MCP/snap runbook
├── README.md                 # Human overview, 1-min quickstart, v5 highlights
├── manual.md                 # Game design whitepaper (rules, 2x3 matter, 6 relics, 6 enemies + 2-phase boss)
├── tech_spec.md              # Data model, Schema v5 JSON spec, 18 automated invariants
├── .github/workflows/ci.yml  # Mechanical CI gate (audit, gdlint, boot, smoke, ui-test, snap audit, test --json, bench)
├── .agents/plugins/godot-editor-mcp/
│   ├── mcp_config.json       # Portable POSIX stdio MCP launcher (zero hardcoded home paths)
│   ├── hooks.json            # PreToolUse (res:// guard), PostToolUse (<50ms repo_check), SessionStart (env pulse)
│   ├── rules/AGENTS.md       # Workspace agent rules
│   └── skills/               # elementwars-toolchain, godot-expert, godot-getting-started, godot-playtest-and-debug
├── tools/
│   ├── ew_dev.sh             # Single entrypoint: quick | check | play | test | ui-test | bench | cli | repl | snap | audit | smoke | lint | format | doctor | mcp-probe | install-hooks | package
│   ├── repo_check.py         # 10-check static DAG, headless core purity, presentation isolation, UID, MCP parity, file-budget, portability & JSON audit (<0.1s)
│   ├── mcp_probe.py          # End-to-end Godot 4.7 Editor MCP bridge verification (verifies all 17 EW tools live)
│   └── hooks/                # Portable git pre-commit & pre-push hooks (`./tools/ew_dev.sh install-hooks`)
└── godot/                    # Godot 4.7 project root (res://)
    ├── levels/
    │   ├── builtin/*.json    # All 10 official Expedition stages & Emergent Puzzles (Schema v5 JSON)
    │   └── bridge_ambush.json # Example custom Schema v5 level
    ├── scenes/Main.tscn      # Single root Control scene
    ├── scripts/
    │   ├── core/             # 100% pure headless, zero-UI, zero-Color, zero-RNG acyclic simulation DAG (see §2)
    │   ├── presentation/     # Strictly read-only swappable art/asset layer (EWVisualPack, EWPresentationFrame, EWBoardSkin, EWSchematicSkin, EWBoardFX)
    │   ├── tools/            # EWAgentTools (shared CLI/REPL/MCP service) + EWMCPTools (17 @mcp_tool entries)
    │   └── ui/               # Thin input/layout shell: MainController, EWMainHUD, BoardView (~325 LOC delegating to EWBoardSkin), EWAudio (asset-overridable synth), CampaignDraftUI, EWInspectorFormatter, EWTheme, EWSettings, TutorialUI, SandboxPanel
    └── tests/                # agent_cli.gd (CLI + JSONL REPL), test_runner.gd + suites/*, ui_smoke_test.gd, ui_snapshot.gd, playability_bench.gd
```

---

## 2. Acyclic Core DAG & Hard Invariants

**Strict one-way dependency order** (`core/` must NEVER reference `ui/` or `tools/`):

1. `ew_types.gd` (`EWTypes`, tier 0) — Enums + single declarative registries (`HEROES`, `ENEMIES`, `PROPS`, `RELICS`, `SKILLS`, `BIOME_*`).
2. `ew_config.gd` (`EWConfig`, tier 1) — Per-state balance table (`EWState.config`), `apply_dict_checked()`, and `get_param_specs_with_defaults()`.
3. `ew_state.gd` (`EWState`, tier 2) — 4-layer grid (`terrain`, `surface`, `air`, `body_id`), `SpawnTelegraph`, `overwatch_traps`, full-fidelity `compute_hash()`, orphan-safe `move_body_coord()`, and derived trait queries (`get_*_traits()`, `get_effective_coating()`, `has_relic_hook()`).
4. `ew_sim_ctx.gd` (`EWSimCtx`, tier 3) — Ephemeral event log, bounded FIFO queue (`MAX_QUEUE_OPS=64`), single-action Flux throttle, `primed_spark_tiles`, and `reset_beat_throttle()`.
5. `ew_queries.gd` (`EWQueries`, tier 4) — Pure read-only queries (BFS movement, high-ground range `+1`, Bresenham LOS, cardinal Sniper rays, conductive/smoke BFS, team-wide 4-tile Law Rewrite targets, honest intent & Boss previews).
6. `ew_matter.gd` (`EWMatter`, tier 5) — 2×3 Water/Oil phase transitions, composable Thermal Shock, Flashover (Force-2), Capacitance & directional Overload, Blight, canonical `shatter_prop()`, and declarative entity constructors.
7. `ew_kinetics.gd` (`EWKinetics`, tier 6) — FIFO queue drain, 3 impulse media (`STRIKE`/`GUST`/`MAGNET`), elevation ledge & piercing `DROP_SLAM`, ice/oil sliding, `apply_water_contact()`, Overwatch triggers.
8. `ew_turn.gd` (`EWTurn`, tier 7) — Beat 3 4-step snapshot pulse, Beat 4 ordered enemy intents, end-of-round cleanup, and telegraphed Spawn Portal resolution (`resolve_pending_spawns`).
9. `ew_ai.gd` (`EWAI`, tier 8) — Beat 1 movement (preserving enemy `chilled_rounds` & `rooted`) and terrain/LOS/pit/Overwatch/magnet-aware Utility AI.
10. `ew_sim.gd` (`EWSim`, tier 9) — Pure deterministic facade: `EWSim.simulate(orig_state, cmd)` emitting stable machine-readable `error_code` + `preview_end_turn()`.
11. `ew_serializer.gd` (`EWSerializer`, tier 10) — Strict Schema v5 JSON codec & validator, JSON-safe `serialize_events()`, compact `compute_state_diff()`, `serialize_cmd()`, and ASCII board renderer (`to_ascii`).
12. `ew_scenarios.gd` (`EWScenarios`, tier 11) — Pure Schema v5 JSON loader for all 10 official stages (`res://levels/builtin/*.json`) + shared declarative factory helpers.
13. `ew_campaign.gd` (`EWCampaign`, tier 12) & `ew_tutorial.gd` (`EWTutorial`, tier 12) — 4-stage Expedition progression (`Seq 9 -> 6`) & 6 interactive lessons.
14. `ew_bot.gd` (`EWBot`, tier 13) — Naive vs Systemic policies, 6-axis anti-monoculture telemetry, and `recommend_actions()` tactical oracle.

### Non-Negotiable Engineering Rules
- **Path Boundary**: `res://` maps to `<repo-root>/godot/`. Filesystem tools (`read_file`/`write_file`/`edit_file`) MUST use filesystem paths (`godot/...`), NEVER `res://...` (enforced by PreToolUse hook). Godot MCP tools (`godot_*`) use `res://...`.
- **Zero Hardcoded Home Paths**: Never commit machine-local absolute home paths (enforced by `tools/repo_check.py` portability check).
- **Pure Simulation**: `EWSim.simulate(state, cmd)` must never mutate `state`, use RNG, or call UI/SceneTree APIs; all rejections must supply a stable `error_code`.
- **Headless Core & Read-Only Presentation**: `scripts/core/` must contain ZERO `Color(`, `Texture`, `Sprite`, `Shader`, `CanvasItem`, `Control`, `Audio*`, `draw_*`, or emoji icon tables (enforced by `repo_check.py` `core_headless`). `scripts/presentation/` must stay strictly read-only with ZERO `EWSim`/`EWAI`/`MainController` calls (enforced by `pres_isolation`). Swap art incrementally via `EWVisualPack.register_texture()` / `register_texture_manifest()`, toggle flat blueprint mode via `EWVisualPack.create_wireframe()`, or replace `BoardView`'s renderer via `set_skin(EWBoardSkin)`. Override audio keys incrementally via `EWAudio.register_stream()` / `register_audio_manifest()`.
- **Single Source of Truth**: Define static entities in `EWTypes` and built-in stages in `godot/levels/builtin/*.json`.
- **Strict Beat FSM**: `Beat.PLAYER` accepts hero actions / `WORLD_PULSE` / `END_TURN`; `PULSE` accepts `ENEMY_EXEC`; `ENEMY_EXEC` accepts `ADVANCE_ROUND`.
- **Typed GDScript 4.7 & Size Hygiene**: Explicitly annotate variables when RHS is Variant (`var x: String = ...`). Pass `gdlint` (`max-line-length: 160`, `max-file-lines: 1600`) and stay within `tools/repo_check.py`'s agent ceiling (`<= 1500` lines/file). Keep `@mcp_tool` declarations in `ew_mcp_tools.gd` single-line and delegating solely through `EWAgentTools`.
- **Prop & Entity Removal Hygiene**: Any removal path MUST set `body.hp = 0` before `state.remove_body(body.id)`.

---

## 3. Agent-Native Debugging, Playtesting & Telemetry Workflow

### A. Verification Gates & Targeted JSON Testing
```bash
./tools/ew_dev.sh quick                           # Fast loop (<3s): 8-check repo_check + gdlint + headless boot + smoke
./tools/ew_dev.sh check                           # Full 6-stage gate: audit -> gdlint -> boot -> ui-test -> 4-tier fuzz -> 6-axis bench
./tools/ew_dev.sh test --list                     # List all 6 modular suites & 44 test cases
./tools/ew_dev.sh test --tier=toolchain --json    # Pure JSON targeted suite execution
./tools/ew_dev.sh test --filter=relic --json      # Sub-second single-test JSON feedback
./tools/ew_dev.sh doctor --json                   # Pure JSON workspace & toolchain health check
./tools/ew_dev.sh install-hooks                   # Install portable git pre-commit & pre-push hooks
```
- **Auto-Commit & Push**: After `./tools/ew_dev.sh check` passes on code/config/level changes, commit with a descriptive message and `git push origin main`.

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

### D. Live Godot Editor MCP Tools (`ew_mcp_tools.gd` — 17 Tools, 100% Parity)
1. Enable toolsets with `godot_enable_toolset(category="project")` and discover project tools with `godot_project_scan_tools()`.
2. Exposed tools (`godot_project_ew_mcp_tools_ew_*`):
   - **Read-only (12)**: `ew_get_schema`, `ew_list_levels`, `ew_inspect_level`, `ew_step_state`, `ew_preview_turn`, `ew_recommend_actions`, `ew_validate_level`, `ew_bench_level`, `ew_simulate_campaign`, `ew_sweep_param`, `ew_replay_commands`, `ew_run_smoke_check`.
   - **Mutating (4)**: `ew_create_level`, `ew_patch_level`, `ew_export_level`, `ew_session_cmd`.
   - **Destructive (1)**: `ew_delete_level` (strictly scoped to `res://levels/<id>.json`, supports `dry_run=true`).
3. Verify the live MCP bridge + all 17 tools anytime with `./tools/ew_dev.sh mcp-probe`.

---

## 4. Common Extension Checklists

- **Add a Relic**: Add entry to `EWTypes.RELICS` → add to `EWCampaign.RELIC_POOL_ORDER` if draftable → handle any new hook in `EWMatter`/`EWSim`/`EWTurn` → test blessing & curse in `godot/tests/suites/suite_tier2_mechanics.gd`.
- **Add an Enemy / Intent**: Add entry to `EWTypes.ENEMIES` & `IntentKind` → add serialization string in `EWSerializer` → add AI scoring in `EWAI` → add preview in `EWQueries.compute_intent_preview` → add execution in `EWTurn.exec_enemy_intents` & draw style in `BoardView`.
- **Add / Edit a Built-In Scenario**: Edit or add `godot/levels/builtin/<id>.json` (Schema v5), register in `EWScenarios.SCENARIO_LIST`, validate via `./tools/ew_dev.sh cli --mode=validate --level=res://levels/builtin/<id>.json --bench`.
- **Add a Balance Constant**: Add var + `PARAM_SPECS` (or `EXTRA_SPECS`) entry in `EWConfig` → read via `state.config.<key>` inside core modules.
