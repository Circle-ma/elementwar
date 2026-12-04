# AGENTS.md — Element Wars v5 AI Engineering & Debugging Guide

> **Start here if you are an AI coding agent.** This file is the canonical entry point for repository layout, invariants, headless debugging CLI, Godot MCP tools, and extension recipes.

---

## 1. Repository Map (No Redundancy)

```text
.
├── AGENTS.md                 # THIS FILE — AI agent contract, DAG map, CLI/MCP runbook
├── README.md                 # Human overview, 1-min quickstart, v5 highlights
├── manual.md                 # Game design whitepaper (rules, 2x3 matter, 6 relics, 6 enemies + 2-phase boss)
├── tech_spec.md              # Data model, Schema v5 JSON spec, 18 automated invariants
├── tools/
│   ├── ew_dev.sh             # Single entrypoint: quick | check | play | test | ui-test | bench | cli | audit | smoke | lint | format | mcp-probe | package
│   ├── repo_check.py         # Static core DAG, UID hygiene, MCP facade & doc-sync audit (<0.1s)
│   └── mcp_probe.py          # End-to-end Godot 4.7 Editor MCP bridge verification script
├── archive/                  # Historical v2/v3 postmortems (read-only context, NOT active rules)
└── godot/                    # Godot 4.7 project root (res://)
    ├── levels/               # Custom JSON levels (Schema v5, backwards-compatible with v3/v4)
    ├── scenes/Main.tscn      # Single root Control scene
    ├── scripts/
    │   ├── core/             # Zero-UI, zero-RNG acyclic simulation DAG (see §2)
    │   ├── tools/            # EWAgentTools (shared AI CLI/MCP service) + EWMCPTools (@mcp_tool bridge)
    │   └── ui/               # MainController, BoardView, CampaignDraftUI, EWInspectorFormatter, EWTheme, EWSettings, TutorialUI, SandboxPanel, EWAudio
    └── tests/                # agent_cli.gd, test_runner.gd, ui_smoke_test.gd, playability_bench.gd
```

---

## 2. Acyclic Core DAG & Hard Invariants

**Strict one-way dependency order** (`core/` must NEVER reference `ui/` or `tools/`):

1. `ew_types.gd` (`EWTypes`) — Enums + single declarative registries (`HEROES`, `ENEMIES`, `PROPS`, `RELICS`, `SKILLS`, `BIOME_*`).
2. `ew_config.gd` (`EWConfig`) — Per-state balance table attached to `EWState.config` (never global singletons).
3. `ew_state.gd` (`EWState`) — 4-layer grid (`terrain`, `surface`, `air`, `body_id`), `SpawnTelegraph`, `overwatch_traps`, full-fidelity `compute_hash()`, orphan-safe `move_body_coord()`, and derived trait queries (`get_*_traits()`, `get_effective_coating()`, `has_relic_hook()`).
4. `ew_sim_ctx.gd` (`EWSimCtx`) — Ephemeral event log, bounded FIFO queue (`MAX_QUEUE_OPS=64`), single-action Flux throttle, `primed_spark_tiles` (prevents 1-click self-overload), and `reset_beat_throttle()` (keeps atomic `END_TURN` / `preview_end_turn()` bit-exact with stepped beats).
5. `ew_queries.gd` (`EWQueries`) — Pure read-only queries (BFS movement, high-ground range `+1`, Bresenham LOS on ranged skills/Overwatch, cardinal Sniper rays, conductive/smoke BFS, team-wide 4-tile Law Rewrite targets, honest intent & Boss `pull_targets`/`oil_tiles` previews).
6. `ew_matter.gd` (`EWMatter`) — 2×3 Water/Oil phase transitions, composable Thermal Shock (incl. Frost-on-Ice & Smoke pass-through), Flashover (Force-2), Capacitance & directional Overload, Blight, canonical `shatter_prop()` / `_release_shatter_payload()` (sets `hp = 0` before `remove_body()`), and declarative entity constructors (`create_hero_from_def`, `create_enemy_from_def`, `create_prop_from_def`).
7. `ew_kinetics.gd` (`EWKinetics`) — FIFO queue drain, 3 impulse media (`STRIKE`/`GUST`/`MAGNET`), elevation ledge & piercing `DROP_SLAM`, ice/oil sliding, `apply_water_contact()`, Overwatch triggers (delegates `shatter_prop()` cleanly to `EWMatter`).
8. `ew_turn.gd` (`EWTurn`) — Beat 3 4-step snapshot pulse (downhill `apply_water_contact`), Beat 4 ordered enemy intents (honest single-pass `CHANNEL_ARC`, staggered `order` tags), end-of-round cleanup (clears hero `chilled_rounds`), and telegraphed Spawn Portal resolution (`resolve_pending_spawns`).
9. `ew_ai.gd` (`EWAI`) — Beat 1 movement (preserving enemy `chilled_rounds` `-2 MP` & `rooted`, initializing Round 1 surface contact via `local_ctx`) and terrain/LOS/pit/Overwatch/magnet-aware Utility AI.
10. `ew_sim.gd` (`EWSim`) — Pure deterministic facade: `EWSim.simulate(orig_state, cmd) -> Dictionary`.
11. `ew_scenarios.gd` (`EWScenarios`), `ew_campaign.gd` (`EWCampaign`), `ew_tutorial.gd` (`EWTutorial`) — 4 campaign stages (`TEMPERATE` / `ARID` / `FROST`), 6 puzzles, 6 interactive lessons.
12. `ew_serializer.gd` (`EWSerializer`) & `ew_bot.gd` (`EWBot`) — Schema v5 JSON codec, ASCII board renderer (`to_ascii`), and 6-axis anti-monoculture telemetry.

### Non-Negotiable Engineering Rules
- **Path Boundary**: `res://` maps to `<repo>/godot/`. Filesystem tools (`read_file`/`write_file`/`edit_file`) MUST use `godot/...`, NEVER `res://...`. Godot MCP tools (`godot_*`) use `res://...`.
- **Pure Simulation**: `EWSim.simulate(state, cmd)` must never mutate `state`, use RNG, or call UI/SceneTree APIs.
- **Single Source of Truth**: Never hardcode relic IDs, enemy stats, or hero presets in `ew_matter.gd` / `ew_state.gd` / `ew_tutorial.gd`; define in `EWTypes` and query via `EWState.get_*()`.
- **Strict Beat FSM**: `Beat.PLAYER` accepts hero actions / `WORLD_PULSE` / `END_TURN`; `PULSE` accepts `ENEMY_EXEC`; `ENEMY_EXEC` accepts `ADVANCE_ROUND`.
- **Typed GDScript 4.7 & Size Hygiene**: Explicitly annotate variables when RHS is Variant (`var x: String = ...`); Godot 4.7 fails headless load on Variant inference warnings. Pass `gdlint` (`godot/.gdlintrc`: `max-file-lines: 1600`, `max-line-length: 160`); keep pure UI text formatting inside `EWInspectorFormatter` rather than bloating `MainController`.
- **Prop & Entity Removal Hygiene**: Any removal path (`handle_death`, `shatter_prop`, `melts_to_water`, `resolve_pit_fall`) MUST set `body.hp = 0` before `state.remove_body(body.id)` so downstream collision loops never re-push removed entities.

---

## 3. AI-First Debugging & Telemetry Workflow

### A. Fast Iteration & Full Verification Gate (Mandatory before finishing any task)
```bash
./tools/ew_dev.sh quick   # Fast loop (<3s): static DAG/UID/doc audit + gdlint + headless boot + schema/level smoke
./tools/ew_dev.sh check   # Full 6-stage gate: audit -> gdlint -> boot -> UI smoke -> 4-tier 18-invariant fuzz -> Tier 5 6-axis bench
```
- **Auto-Commit & Push**: After `./tools/ew_dev.sh check` passes on any code/config/level changes, automatically stage (`git add`), commit with a descriptive message, and `git push origin main` to GitHub before reporting completion.

### B. Pure-JSON Headless AI Agent CLI (`EWAgentTools`)
Use `./tools/ew_dev.sh cli` (runs with `--no-header` for pipeable JSON/ASCII output; supported modes: `schema`, `list`, `inspect`, `validate`, `create`, `export`, `replay`, `bench`, `sweep`, `smoke`):
```bash
# 1. Dump complete v5 schema or list all scenarios/tutorials/custom levels
./tools/ew_dev.sh cli --mode=schema
./tools/ew_dev.sh cli --mode=list

# 2. Inspect any scenario, tutorial lesson, or custom level in ASCII or JSON (+ accurate legal moves/skills/catalysts/flux_shift/overwatch/law_rewrite; filters stunned/frozen/rooted heroes)
./tools/ew_dev.sh cli --mode=inspect --level=aqueduct_trial --ascii
./tools/ew_dev.sh cli --mode=inspect --level=tut_02_beats --ascii
./tools/ew_dev.sh cli --mode=inspect --level=res://levels/bridge_ambush.json

# 3. Validate or create a custom JSON level, or run serializer roundtrip smoke checks
./tools/ew_dev.sh cli --mode=smoke
./tools/ew_dev.sh cli --mode=validate --level=res://levels/bridge_ambush.json
./tools/ew_dev.sh cli --mode=create --id=my_stage --json='{"schema_version":5,...}'

# 4. Deterministic replay, 6-axis bench, and EWConfig parameter sweeps
./tools/ew_dev.sh cli --mode=replay --level=puzzle_thunder_ice --ascii \
  --commands='[{"type":"SKILL","body_id":"hero_kael","skill_id":"ARC_LANCE","target":[3,3]}]'
./tools/ew_dev.sh cli --mode=bench --level=all
./tools/ew_dev.sh cli --mode=sweep --level=boss_furnace --param=flashover_force --values=1,2,3
```

### C. Live Godot Editor MCP Tools (`ew_mcp_tools.gd`)
When the Godot Editor bridge is active:
1. Enable toolsets with `godot_enable_toolset(category="project")` and discover project tools with `godot_project_scan_tools()`.
2. Available tools (`godot_project_ew_mcp_tools_ew_*`): `ew_get_schema`, `ew_list_levels`, `ew_inspect_level`, `ew_validate_level`, `ew_bench_level`, `ew_sweep_param`, `ew_replay_commands`, `ew_create_level`, `ew_run_smoke_check`.
3. Verify the bridge anytime with `./tools/ew_dev.sh mcp-probe`.

---

## 4. Common Extension Checklists

- **Add a Relic**: Add entry to `EWTypes.RELICS` (using declarative `add_traits`, `armor_bonus`, `move_delta`, `weight_override`, `immunities`, `force_coating`, `hooks`) → add to `EWCampaign.RELIC_POOL_ORDER` if draftable → handle any new hook in `EWMatter`/`EWSim`/`EWTurn` → test blessing & curse in `test_runner.gd`.
- **Add an Enemy / Intent**: Add entry to `EWTypes.ENEMIES` & `IntentKind` → add serialization string in `EWSerializer.INTENT_TO_STR`/`STR_TO_INTENT` → add AI scoring in `EWAI` → add deterministic preview in `EWQueries.compute_intent_preview` → add execution in `EWTurn.exec_enemy_intents` & draw style in `BoardView`.
- **Add a Balance Constant**: Add var + `PARAM_SPECS` entry in `EWConfig` (and `_all_keys()` if not in `PARAM_SPECS`) → read via `state.config.<key>` inside core modules.
