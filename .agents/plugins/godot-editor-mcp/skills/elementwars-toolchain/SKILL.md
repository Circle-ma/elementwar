---
name: elementwars-toolchain
description: >-
  Project-specific toolchain runbook for ELEMENT WARS v5 (Godot 4.8): running the 5-tier
  verification & 6-axis diversity benchmark, targeted JSON test filtering, visual screenshot &
  layout auditing, headless AI Agent CLI/REPL (EWAgentTools / agent_cli.gd), and Godot MCP tools (EWMCPTools).
---

# Element Wars v5 Developer & AI Toolchain

## 1. Unified Dev Runner (`tools/ew_dev.sh`)
Run from the repository root (`<repo-root>`):
- `./tools/ew_dev.sh quick` — Fast AI iteration gate (`audit` + `lint` + `boot` + `smoke`)
- `./tools/ew_dev.sh check` — Full 6-stage verification gate (`audit` + `lint` + `boot` + `ui-test` + `test` + `bench`)
- `./tools/ew_dev.sh audit [--json]` — Static core DAG, UID, MCP parity, file-budget, portability, builtin/custom JSON & doc-sync audit (`tools/repo_check.py`)
- `./tools/ew_dev.sh smoke` — Pure-JSON serializer roundtrip smoke check across scenarios, tutorials & custom levels
- `./tools/ew_dev.sh ui-test` — End-to-end UI, Tutorial, Sandbox, Relics, Agent UI Snapshot & coroutine smoke test (`godot/tests/ui_smoke_test.gd`)
- `./tools/ew_dev.sh test [--list] [--tier=<id>] [--filter=<substr>] [--fuzz-steps=<N>] [--json]` — Modular 4-tier FSM, mechanics, regressions, scenarios, toolchain & 2,000-step 18-invariant fuzz suite
- `./tools/ew_dev.sh bench` — Tier 5 Naive vs Systemic playability & 6-axis diversity telemetry (`godot/tests/playability_bench.gd`)
- `./tools/ew_dev.sh snap --level=<id> [--size=1600x900] [--out=<png>] [--headless-audit] [--pulse-preview] [--hover=x,y] [--sandbox] [--codex]` — Visual PNG screenshot capture + pure-JSON UI bounding rect & layout defect telemetry
- `./tools/ew_dev.sh repl` — Persistent JSONL headless server (boot Godot once, stream unlimited `ping/schema/list/inspect/step/preview/recommend/replay/verify_replay/inspect_save/audit_contracts/campaign/validate/create/patch/delete/export/bench/sweep/session/smoke` requests over stdin/stdout)
- `./tools/ew_dev.sh lint` / `format` — Run `gdlint` / `gdformat` across `godot/scripts` and `godot/tests`
- `./tools/ew_dev.sh mcp-probe` — Live MCP JSON-RPC + Godot 4.8 Editor WebSocket handshake check (verifies all 20 EW MCP tools)
- `./tools/ew_dev.sh install-hooks` — Install portable git `pre-commit` and `pre-push` verification hooks
- `./tools/ew_dev.sh doctor [--json]` — Verify Godot 4.8, `uvx`, `repo_check`, and `godot-editor-mcp` bridge diagnostics
- `./tools/ew_dev.sh editor` / `play` / `lsp` / `package` / `export [all|mac|win] [--no-release]` / `release [tag]` — Launch Godot Editor, playable window, headless GDScript LSP (`127.0.0.1:6005`), clean ZIP bundle, standalone macOS/Windows release builds + `SHA256SUMS.txt`, or upload builds to GitHub Releases
- `uv run --with fonttools --with brotli python3 tools/build_fonts.py` / `uv run --with pillow --with numpy python3 tools/build_ui_assets.py` — Rebuild SIL OFL 1.1 static font suite (`LICENSES.md`) or original SVG icon atlas & 9-slice UI frames

## 2. Project-Defined Godot MCP Tools (`res://scripts/tools/ew_mcp_tools.gd`)
When Godot Editor is open and `godot-editor-mcp` is connected, call `godot_enable_toolset(category="project")` and `godot_project_scan_tools()` to expose all **20 Element Wars tools** (`godot_project_ew_mcp_tools_ew_*`, 100% parity with CLI/REPL):
- **Read-only (15)**: `ew_get_schema`, `ew_list_levels`, `ew_inspect_level`, `ew_step_state`, `ew_preview_turn`, `ew_recommend_actions`, `ew_validate_level`, `ew_bench_level`, `ew_simulate_campaign`, `ew_sweep_param`, `ew_replay_commands`, `ew_verify_replay`, `ew_inspect_save`, `ew_audit_contracts`, `ew_run_smoke_check`
- **Mutating (4)**: `ew_create_level`, `ew_patch_level`, `ew_export_level`, `ew_session_cmd`
- **Destructive (1)**: `ew_delete_level` (strictly scoped to `res://levels/<id>.json`, supports `dry_run=true`)

## 3. Headless AI Agent CLI (`godot/tests/agent_cli.gd` -> `EWAgentTools`, pure JSON via `--no-header`)
Supports `@path/to/file.json` and `-` (stdin) on JSON flags (`--level`, `--cmd`, `--commands`, `--json`, `--patch`, `--config`, `--draft`):
```bash
./tools/ew_dev.sh cli --mode=schema
./tools/ew_dev.sh cli --mode=inspect --level=aqueduct_trial --ascii
./tools/ew_dev.sh cli --mode=step --level=puzzle_flashover --cmd='{"type":"SKILL","body_id":"hero_sol","skill_id":"CINDER_SURGE","target":[5,3]}'
./tools/ew_dev.sh cli --mode=preview --level=aqueduct_trial
./tools/ew_dev.sh cli --mode=recommend --level=boss_furnace --top_k=5
./tools/ew_dev.sh cli --mode=campaign --max_rounds=10
./tools/ew_dev.sh cli --mode=session --action=start --id=my_run --level=aqueduct_trial
./tools/ew_dev.sh cli --mode=session --action=step --id=my_run --cmd='{"type":"END_TURN"}'
./tools/ew_dev.sh cli --mode=session --action=undo --id=my_run
./tools/ew_dev.sh cli --mode=patch --level=res://levels/bridge_ambush.json --patch='{"board":{"flux":3}}' --dry-run
./tools/ew_dev.sh cli --mode=sweep --level=all --param=flashover_force --values=1,2,3
./tools/ew_dev.sh repl   # persistent JSONL stdin/stdout loop
```
