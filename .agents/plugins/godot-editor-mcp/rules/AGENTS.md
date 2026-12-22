# Godot 4.8 & Element Wars v5 Engineering Rules

> See repository root `AGENTS.md` for full DAG map, CLI/REPL/MCP runbook, and extension checklists.

## 1. Godot & MCP Path Conventions
- `res://` maps to `<repo-root>/godot/`. File tools (`read_file`, `write_file`, `edit_file`) must use filesystem paths (`godot/scripts/...`), NEVER `res://...`.
- Godot MCP tools (`godot_*`) use `res://` paths and scene node paths (`.` for scene root).
- When Godot Editor MCP tools are active in a session:
  - Load `godot-getting-started` first to enable required toolsets (`godot_enable_toolset`).
  - Prefer `godot_scripts_write` / `godot_scripts_patch` or run `godot_scene_edit_rescan_filesystem` + `godot_scripts_get_parse_errors` after editing `.gd` files on disk so the live editor stays synchronized.
  - Never hand-edit an open `.tscn` while the Godot Editor has it open; mutate via MCP scene tools and call `godot_scene_edit_save_scene`.

## 2. Element Wars v5 Architecture Invariants
- **Pure Functional Core (`EWSim`)**: `EWSim.simulate(state, cmd)` must remain 100% deterministic, zero-RNG, emit stable `error_code` on rejections, and never mutate its input `EWState`.
- **Single Source of Truth (`EWTypes`, `EWState`, `godot/levels/builtin/*.json`)**: Register static defs in `EWTypes` (`HEROES`, `ENEMIES`, `PROPS`, `RELICS`, `SKILLS`); author built-in scenarios in Schema v5 JSON under `godot/levels/builtin/`; query dynamic traits via `EWState.get_*_traits()`.
- **Strict Beat FSM**: Only `PLAYER` accepts hero actions / `WORLD_PULSE` / `END_TURN`; `PULSE` accepts `ENEMY_EXEC`; `ENEMY_EXEC` accepts `ADVANCE_ROUND`. Never mutate `round` or `EWAI` directly from UI controllers. Atomic `END_TURN` & `preview_end_turn()` call `ctx.reset_beat_throttle()` between beats to guarantee bit-exact parity with stepped execution.
- **Data-Driven Config (`EWConfig`)**: Never hardcode balance constants inside `EWSim`; read from `state.config` and validate overrides with `apply_dict_checked()`.
- **Typed GDScript 4.8 & Agent Hygiene**: Type variables cleanly when inferring from Variant expressions (`var x: String = ...`). Respect `godot/.gdlintrc` (`max-line-length: 160`, `max-file-lines: 1400`, soft agent budget `<= 1350` enforced by `tools/repo_check.py`). Keep single-line `@mcp_tool` declarations in `ew_mcp_tools.gd` delegating cleanly to `EWAgentTools`, and always set `body.hp = 0` before `state.remove_body(body.id)`.

- **Asset & Font Licensing Hygiene**: Keep fonts static-weight instanced from SIL OFL 1.1 sources via `tools/build_fonts.py` (notices in `godot/assets/fonts/LICENSES.md`). Author UI icons via `tools/build_ui_assets.py` (original monochrome SVGs, zero OS emojis) and shared UI widgets/introspector helpers in `EWUICraft`.

## 3. Mandatory Verification Gate, Auto-Push & GitHub Releases
Before reporting any gameplay, UI, or level-tooling change as done, run:
```bash
./tools/ew_dev.sh quick   # fast loop: 25-check static audit + gdlint + headless boot + schema/level smoke
./tools/ew_dev.sh check   # full 6-stage gate: audit + gdlint + boot + ui-test + 4-tier 18-invariant fuzz + bench
```
- After `./tools/ew_dev.sh check` passes, automatically commit all changes and `git push origin main` to GitHub.
- After every major change (gameplay, visual, audio, or UI milestone), run `./tools/ew_dev.sh export` to rebuild standalone **macOS** (`dist/mac/ELEMENT WARS v5.app` + `dist/ELEMENT-WARS-v5-macOS.zip`) and **Windows** (`dist/windows/ELEMENT-WARS-v5.exe` + `dist/ELEMENT-WARS-v5-Windows.zip`) release builds + `dist/SHA256SUMS.txt` (`dist/` is gitignored), and publish them to **GitHub Releases** via `./tools/ew_dev.sh release <tag>` (when `gh` is logged in) or by pushing an annotated `v*` tag to trigger `.github/workflows/release.yml`.
