# ELEMENT WARS v5：確定性系統架構與演算法規範
### 模組化純函式模擬核心 × 宣告式資料驅動 × 18 條可驗證不變量

> 本規範為 [manual.md](manual.md) 的工程實作藍圖；AI Agent 開發入口見 [AGENTS.md](AGENTS.md)。所有實體特性、封印物規則、物件載體與平衡常數皆由 `EWTypes` 註冊表與 `EWConfig` 宣告注入，模擬核心嚴格拆分為零環狀依賴的單向 DAG 模組。

---

## 1. 單向無環模組架構（Acyclic Core DAG）

對外仍保留唯一無副作用純函式門面：

```gdscript
EWSim.simulate(orig_state: EWState, cmd: Dictionary) -> Dictionary
# 回傳: { state, events, flux_earned, chain_name, major_tags, valid, error, error_code }
```

內部模組嚴格按單向依賴分層（絕對禁止反向引用）：
1. `ew_types.gd` (`EWTypes`, Tier 0)：基礎列舉、座標工具、**宣告式註冊表（`HEROES`, `RELICS`, `PROPS`, `SKILLS`, 含 `ai_role`/`intent_mode`/`phases` 的 `ENEMIES`）**
2. `ew_config.gd` (`EWConfig`, Tier 1) 與 `ew_events.gd` (`EWEvents`, Tier 1)：隔離式平衡參數表（含零配置 `mix_hash64()` 與 `apply_dict_checked()`）＋ 43 類註冊語義事件、純領域 `ELEM_*` 元素常數與 `chain_id` 目錄（零 `sfx_key`）
3. `ew_state.gd` (`EWState`, Tier 2)：正規化四層網格、實體狀態、`SpawnTelegraph`、零字串分配 **64-bit FNV-1a `compute_hash()`** 與無損 16 字元 **`compute_hash_hex()`**、安全座標轉移 `move_body_coord()` 與通用規則衍生查詢
4. `ew_sim_ctx.gd` (`EWSimCtx`, Tier 3)：帶目錄斷言的因果事件記錄器、FIFO 演算佇列、單次指令 `Flux` 節流閥、`primed_spark_tiles` 與跨拍重置 `reset_beat_throttle()`
5. `ew_queries.gd` (`EWQueries`, Tier 4) 與 `ew_relics.gd` (`EWRelics`, Tier 4)：純唯讀查詢＋**單一來源意圖幾何解析器**（預覽與 `EWTurn` 共用，杜絕漂移），以及集中式封印物觸發管線（`HOOK_REGISTRY`，禁止在 `EWState`/`EWRelics` 外散落 `has_relic_hook()`）
6. `ew_matter.gd` (`EWMatter`, Tier 5)：2×3 對稱物質相變、單槽沾染 (`WET`/`OILED`)、可組合熱震、統一碎裂載體 (`shatter_prop`)、力 2 炭煙閃爆 (`Flashover`)、電容蓄能與方向震飛型過載、蝕毒腐蝕與資料驅動建構子
7. `ew_kinetics.gd` (`EWKinetics`, Tier 6)：三介質動勢 (`STRIKE`/`GUST`/`MAGNET`)、台階碰撞與高台穿甲墜傷 (`Drop Slam`)、冰油滑行、`apply_water_contact` 涉水接觸、`Overwatch` 延時觸發
8. `ew_turn.gd` (`EWTurn`, Tier 7)：Beat 3 四步快照脈搏、Beat 4 依序敵勢結算（共用 `EWQueries` 幾何解析器）、回合交界延後清理與增援裂隙結算 (`resolve_pending_spawns`)
9. `ew_ai.gd` (`EWAI`, Tier 8)：Beat 1 霜寒/定身移動結算與 100% 宣告式 `ai_role`/`intent_mode`/`phases` Utility AI（零敵型 `match` 硬編碼）
10. `ew_sim.gd` (`EWSim`, Tier 9)：嚴格 Beat FSM 守衛、穩定機器錯誤碼 `error_code`、語義 `chain_id`、分步 `simulate_stepped_enemy_exec()`、FIFO 佇列排空與 `preview_end_turn()`
11. `ew_serializer.gd` (`EWSerializer`, Tier 10)：**100% 零 I/O 純記憶體** Schema v5 JSON 編解碼（單場狀態、`ew_run_save` 遠征存檔、`ew_replay` 確定性指令重播與 `verify_replay_dict()`）、`deserialize_cmd()`、結構化事件序列化、緊湊差異 `compute_state_diff()` 與 ASCII 棋盤輸出
12. `ew_scenarios.gd` (`EWScenarios`, Tier 11)：純記憶體／依賴注入式 Schema v5 關卡載入器與快取（由 `EWStorage` 注入 JSON provider，亦支援 `register_scenario_dict()` 無磁碟執行）
13. `ew_campaign.gd` (`EWCampaign`, Tier 12) & `ew_tutorial.gd` (`EWTutorial`, Tier 12)：零 I/O 4 關三大氣候遠征戰役（含 `to_dict()`/`from_dict()`）與 6 堂互動教學
14. `ew_bot.gd` (`EWBot`, Tier 13)：6 軸策略多樣性基準評測與 `recommend_actions()` 戰術排序推演器
15. **服務層（`godot/scripts/services/`，隔離所有 I/O 與多語系，禁止依賴 UI/表現層）**：
    - `EWStorage`：承接全部 `FileAccess`/`DirAccess`/`ProjectSettings`/`DisplayServer`、內建關卡快取注入、自訂關卡 CRUD、遠征中途自動存檔續關（`user://ew_active_run.json`）、教學進度與指令重播檔讀寫。
    - `EWLocale`：`zh_TW` / `en` 多語系翻譯與語義事件／錯誤碼／連鎖名稱格式化器（設定面板即時切換）。
16. `ew_agent_tools.gd` (`EWAgentTools`) & `ew_mcp_tools.gd` (`EWMCPTools`)：統一純 JSON 無頭 CLI、常駐 JSONL REPL 與 **20 項編輯器 MCP 工具**（含 `ew_verify_replay`、`ew_inspect_save`、`ew_audit_contracts`），配合 `tools/repo_check.py` **25 項靜態守門**（自動掃描各層 `class_name` 邊界、無頭／零 I/O／零 `sfx_key`／零 RNG 核心純淨度、封印物鉤子集中度、UID 含 `shaders/`、資源 manifest 全欄位與檔名引用完整性、可攜性、檔案行數預算、測試註冊雙向一致性 `test_integrity`、CLI/REPL/MCP 三端對等 `agent_parity`、禁絕缺字 emoji `no_raw_emoji` 與文件數據同步 `doc_sync`）。
17. **可插拔表現層（`godot/scripts/presentation/`，嚴格唯讀、零邏輯與 I/O 呼叫）**：
    - `EWVisualPack`：將核心純語意鍵映射至選配 `Texture2D`（含法線／發光／深度／粗糙度 PBR 貼圖與 `pack_manifest.json`）與零資源向量退回配色；內建 `create_papercraft()`、`create_schematic()` 與扁平線框 `create_wireframe()`。
    - `EWPresentationFrame`：由 `BoardView` 產生的唯讀單幀快照 DTO，座標查詢委派至 `EWBoardSkin`。
    - `EWBoardSkin` / `EWSchematicSkin` / `EWDioramaSkin`：抽象畫筆與**座標投影介面**（`compute_layout` / `tile_to_rect` / `tile_to_center` / `tile_to_polygon` / `screen_to_tile`），支援 **3D 日本立體紙雕微縮盆景**（`EWDioramaStage`、`EWDioramaTerrainBuilder`、`EWDioramaBiomeKits`、`EWDioramaFrostKit`、`EWDioramaMeshBatcher`、`EWDioramaUnitRig`、`EWDioramaFX3D`、`EWDioramaOverlay2D` + `godot/shaders/` 5 支著色器）與 **2D 示意圖**即時抽換，且 headless CI 走純數學投影退回。
    - `EWMotion`：純數學二階阻尼彈簧與微子步積分動作核心（30/60/120/240Hz 手感一致）。
    - `EWTimeline`：**統一視聽因果編排器**——將語義事件一次性編譯為帶時間戳的視覺與音效 Cue，`EWBoardFX` 與 `EWAudio`（48kHz 立體聲 `.ogg` + 零資源程序合成退回）共用同一份 `timeline`，徹底杜絕音畫延遲漂移。
18. **模組化 UI 殼層與自動化發行（`godot/scripts/ui/` + `.github/workflows/release.yml`）**：將 `EWBattleInput`（純戰鬥輸入與瞄準 FSM）、`EWAppFlow`（頂層畫面路由、與悔棋鎖步同步的指令重播錄製器與遠征自動存檔）及 `EWUICraft`（42 枚原創 SVG 圖標、按鍵帽、技能圓幣卡磚、入口銘牌與執行期 UI 截圖／缺陷遙測）自 `MainController` / `EWMainHUD` 抽離；字型由 `tools/build_fonts.py` 自 SIL OFL 1.1 上游烘焙為 5 套靜態權重子集（`Cinzel` + `Noto Serif TC` + `Noto Sans TC`，完整授權見 `godot/assets/fonts/LICENSES.md`），UI 9-Slice 與飾紋由 `tools/build_ui_assets.py` 程序生成，並透過 `./tools/ew_dev.sh export` / `release` 與 `.github/workflows/release.yml` 自動附帶 `SHA256SUMS.txt` 發佈至 GitHub Releases。

---

## 2. 正規化 v5 資料模型

### 2.1 關鍵列舉與狀態欄位
- `Coating`: `NONE (0)` / `WET (1)` / `OILED (2)` —— 單槽互斥體表沾染。
- `Verb`: `HEAT` / `FROST` / `SPARK` / `BLIGHT` —— 用於駐留 2 輪 `overwatch_traps` 延時符預埋。
- `LawKind`: `CONDUCTIVE` / `BRITTLE` / `METALLIC` —— 用於序列 6 轉律（英雄 4 格範圍）。
- `AmbientTemp`: `TEMPERATE`（冰 3 脈衝/燃料 2）、`FROST`（永冰/燃料 -1/Beat 3 靜止積水結冰）、`ARID`（冰 1 脈衝/燃料 +1/Beat 3 非水源積水蒸發為水霧）。
- `IntentKind`: 全 9 類（含 `BUILD_WALL` 與雙態王 `BOSS_VENT_ERUPTION`；`RANGED_SNIPE` 採嚴格四向射線）。
- `SpawnTelegraph`: `pos`, `archetype`, `id`, `hp_override`, `rounds_until` —— 預告增援裂隙，於 `ADVANCE_ROUND` 結算堵門穿甲壓傷／燒橋墜淵／延時伏擊。
- `BodyEntity` 關鍵欄位：
  - `coating`, `coating_rounds`, `chilled_rounds`, `rooted`, `temp_metallic_rounds`
  - `catalyst_used_this_turn`（統一 1-Flux 速投觸媒每英雄每輪限 1 次）
- `EWState` 關鍵欄位：
  - `sequence_rank`（9..6）、`overwatch_used_this_turn`、`overwatch_traps`（含 `ttl` 駐留回合）、`law_rewrite_used`、`pending_spawns`、`wave_schedule`、`ambient_temp`。

### 2.2 宣告式零硬編碼查詢
`EWState` 不再出現任何 `if relic_ids.has("...")` 散落特例，所有性質皆由 `EWTypes.RELICS` 動態推導：
- `get_effective_coating(b)`：若穿戴具 `force_coating` 之封印物（如 `CINDER_WICK`），恆回傳 `OILED`；否則在 `coating_rounds > 0` 時回傳 `coating`。
- `get_body_traits(b)`：合併 `b.base_traits` ＋ 封印物 `add_traits` ＋ `temp_metallic_rounds > 0 -> METALLIC` ＋ `METALLIC -> CONDUCTIVE` ＋ (`effective_coating == WET and not frozen -> CONDUCTIVE`) ＋ (`effective_coating == OILED -> FLAMMABLE`) ＋ (`brittle_rounds > 0 or frozen -> BRITTLE`)。
- `get_effective_weight(b)` / `extra_push_distance(b)` / `has_relic_hook(b, hook)` / `has_relic_immunity(b, imm)`：統一查詢註冊表。

---

## 3. 核心演算法與時序修正規範

### 3.1 過載（`OVERLOAD`）方向震飛演算法
1. 清空 `collect_conductive_network(state, origin, conductive_range)` 內所有載體之 `spark = 0` 並標記 `overloaded_tiles`。
2. 網路內依距離 `origin` 由近到遠處理每個非免疫單位 `tb`：
   - 若具 `ABSORB_OVERLOAD_TO_FLUX` 鉤子：免傷、免控、免震飛，若未滿上限則 `flux += 1`。
   - 取消 `CHANNEL_ARC` / `WIND_SHIFT` 蓄力並施加 `config.overload_damage`（穿甲）。
   - 若仍存活：
     - **爆心（`p == origin`）**：若 `UNSTOPPABLE` 且 `stagger_immune_rounds <= 0` → `staggered = true`；否則非物件單位 → `stunned = true`。
     - **非爆心（`p != origin`）**：入隊 `PUSH_BODY`（方向 `vec_to_dir(p - origin)`、力 `1`、介質若具 `METALLIC` 則 `MAGNET` 否則 `STRIKE`）——將網路內外圍目標向四週震飛！

### 3.2 炭煙閃爆（`FLASHOVER`）演算法
1. 對 `SMOKE` 施加主動 `HEAT`（先檢查 Air 層，因此在 Surface 新點火生成的 `SMOKE` **絕不於同次施法自爆**！）或對含 `SMOKE` 格施加 `SPARK` 時入隊 `FLASHOVER`。
2. 呼叫 `collect_smoke_network(state, origin, config.flashover_range)`（4 格上限）。
3. 先清空連通網內所有 `cell.air = null` 並標記 `flashover_tiles`。
4. 對網內每格：點燃 `OIL` 地表與 `WOOD` 地形；非免疫單位受 `config.flashover_damage`（穿甲）與燃燒，若 `p != origin` 則入隊從 `origin` 向外施放**力 2 衝擊波（`config.flashover_force = 2`）**。
5. 若 `VAPOR` 與 `SMOKE` 在 `place_air` 相遇，`VAPOR` 潤濕中和 `SMOKE`（安全消除炭煙威脅）。

### 3.3 活體冰雕兩難（`FROZEN`）與可組合熱震
`FROST` 命中 `WET` 或站於 `ICE`（密封冰面）上之非霸體單位皆使其進入 `frozen = true`（跳過 Beat 4 並具 `BRITTLE + SLIPPERY`）；對 `SMOKE` 施霜先將空域炭煙凝結為 `凝脂` 並繼續作用於下層單位。熱震（急冷↔急熱）採可組合設計：賦予 `brittle_rounds` 後不吞沒 `OILED` 油爆／定身或 `WET`/`ICE` 蒸霧／凍結。只要冰雕受到任何非 `BRITTLE_BURST`/`BLIGHT_DOT`/`CHALICE_CURSE` 的有效傷害（`raw > 0`），立刻碎冰解凍（`frozen = false`）並追加觸發一次 `trigger_brittle_burst`（`+brittle_burst_damage` 穿甲）。

### 3.4 3D 高度幾何、物件載體與液體守恆
- **移動成本**：`step_cost = 1 + (1 if STICKY) + (1 if next.elevation > cur.elevation)`。
- **高地射程與視線**：單位位於 `elevation >= 2` 且技能基礎射程 `>= 2` 時，有效射程 `+1`；所有遠程技能與 `OVERWATCH` 皆經 `EWQueries.has_los(..., false)` 檢查實心牆遮擋（目標格本身為牆仍合法）。
- **推撞台階與高台穿甲墜撞**：`push_body` 進入 `next.elevation > cur.elevation` 格時立即停止並呼叫 `resolve_wall_collision`；從 `prev_elev` 進入嚴格更低非深淵格（或木質高台 `durability == 2` 燃盡坍落）時，立即承受 `config.drop_slam_damage`（**`pierce = true` 穿甲重力傷**）並在具有 `BRITTLE` 時引爆碎甲爆發！
- **物件統一載體與防幽靈座標**：`EWMatter.shatter_prop()` 必先置 `prop.hp = 0` 再 `remove_body()`，且 `handle_death()` 於非深淵死亡時統一呼叫 `_release_shatter_payload()`（`HEAT` 命中 `OIL_BARREL` 即時爆燃）；`EWState.move_body_coord()` 檢查 `bodies.has(b.id)` 杜絕已碎裂物件於骨牌碰撞後回寫幽靈 `body_id`。
- **拍水守恆與液固分界**：`STRIKE` 拍擊空 `WATER(0)` 時將水面移至鄰格並**清空原格**（除非原格為 `is_water_source`）；`place_surface()` 僅推移**液態**表面（`phase == 0`），絕不把固態冰面推走；`BLAZE` 落於冰面時直接融冰湮滅為水霧並觸發封雷過載。
- **雙錨定磁吸回退與誠實放電**：`apply_spark()` 的磁極相吸要求移動方非 `ANCHORED` 且雙方不免疫雷印（兩根錨定鐵柱相鄰時回退至一般導電網充能／過載）；`CHANNEL_ARC` 放電前先清空自身 `spark = 0` 並單次結算，尊重 `is_immune_spark` 與 `ABSORB_OVERLOAD_TO_FLUX`。

### 3.5 時序不變性修正（Beat 3 → Beat 4 → Round Transition → Next Beat 1）
- **Beat 3.3 / 3.4**：下坡水流透過 `EWKinetics.apply_water_contact()` 滅火並傳導雷蝕；Beat 3.4 結算縮放式 `blight * blight_pulse_damage` 毒傷、`GALVANIC_CHALICE` 潮濕自蝕、**活態氣候脈搏（FROST 積水結冰／ARID 積水蒸霧）**與溫帶／燥熱冰融化；**絕不遞減 `blight`、絕不清除 `temp = -1` / `chilled_rounds` / 敵方 `rooted`！**
- **Beat 4**：敵人完整受到 `blight` 層數的 `-1..-2` 攻擊／推力虛弱與 `rooted` 禁衝鋒；全部敵人結算後統一清除 `stunned`、解凍與**非敵方（英雄）`rooted` 與 `chilled_rounds`**，僅保留敵方 `rooted` 與 `chilled_rounds` 至次輪 Beat 1，並遞減 `blight`、`brittle_rounds`、`coating_rounds`、`burning_rounds`、`temp_metallic_rounds` 與過期 `overwatch_traps`。
- **原子 vs 分步等價**：`END_TURN` 與 `preview_end_turn()` 在 Beat 3 → Beat 4 → `ADVANCE_ROUND` 之間呼叫 `ctx.reset_beat_throttle()`，確保多拍各賺 1 靈能與連鎖節流和 UI 分步執行保持 100% 位元級一致。
- **次輪 Beat 1 (`EWAI.generate_telegraphs`)**：敵人移動預算正確讀取 `rooted`（`0` 移動力）與 `chilled_rounds > 0`（`-2` 移動力），沿途逐步檢查 `Overwatch` 延時符攔截；移動結束後僅清除移動前既有的 `rooted` / `chilled_rounds`（保留本拍剛觸發的新減益）。

---

## 4. 18 條自動化 Property-Based 不變量

`test_runner.gd` 每次隨機 Fuzz 後皆強制驗證以下 18 條不變量：
1. **無雙源真相**：`SurfaceLayer` 絕不出現 `WATER(+1)`。
2. **純淨炭煙**：`SMOKE` 的 `spark` 與 `blight` 恆為 `0`。
3. **封存絕緣**：`Ice` 表面絕不回報 `CONDUCTIVE`。
4. **雙向座標一致**：`body.pos` 與 `grid[y][x].body_id` 嚴格雙向對應。
5. **不可站牆**：任何 `BodyEntity` 絕不位於 `WALL` 格。
6. **有界資源**：`flux`, `armor`, `spark`, `blight`, `hp`, `catalysts_left` 皆在合法上下界內。
7. **平地液體靜止**：全平地執行 `WORLD_PULSE` 後液體不偏移。
8. **嚴格確定性與純函式性**：`simulate()` 不修改輸入 `state`，重複執行 Hash 100% 相同。
9. **無永暈／永凍／永定／永寒鎖**：Beat 4 結束後全場 `frozen == false && stunned == false` 且英雄 `rooted == false && chilled_rounds == 0`；敵方既有 `rooted` 與 `chilled_rounds` 必於次輪 Beat 1 後清除。
10. **可終止性**：任何指令在 `MAX_CASCADE_DEPTH (16)` 與 `MAX_QUEUE_OPS (64)` 內終止。
11. **合法 Beat FSM**：`state.beat` 恆為合法 4 拍之一。
12. **單槽沾染互斥**：`coating` 為單一列舉值且與 `coating_rounds` 合法匹配。
13. **延時符不入牆淵**：`overwatch_traps` 絕不懸掛在 `WALL` 或 `PIT` 之上（橋坍塌或木柵築牆時自動清除）。
14. **序列界限合法**：`sequence_rank` 恆落於 `5..9`。
15. **拍水守恆**：`STRIKE` 推擊非水源水面時，全場液態水格數絕不增加。
16. **延時符駐留有效**：所有 `overwatch_traps` 之 `ttl >= 1`。
17. **增援裂隙合法**：所有 `pending_spawns` 座標皆在界內、`rounds_until >= 1` 且為合法註冊敵型。
18. **空間層互斥性（Spatial Layer Exclusivity）**：`WALL` 格之 `air == null`、`surface == null` 且 `body_id == ""`；`PIT` 格之 `surface == null` 且 `body_id == ""`。
