# ELEMENT WARS v4：確定性系統架構與演算法規範
### 模組化純函式模擬核心 × 宣告式資料驅動 × 15 條可驗證不變量

> 本規範為 [manual.md](file:///Users/markma/projects/elementwars/manual.md) 的工程實作藍圖。所有實體特性、封印物規則、物件載體與平衡常數皆由 `EWTypes` 註冊表與 `EWConfig` 宣告注入，模擬核心嚴格拆分為零環狀依賴的單向 DAG 模組。

---

## 1. 單向無環模組架構（Acyclic Core DAG）

對外仍保留唯一無副作用純函式門面：

```gdscript
EWSim.simulate(orig_state: EWState, cmd: Dictionary) -> Dictionary
# 回傳: { state, events, flux_earned, chain_name, major_tags, valid, error }
```

內部模組嚴格按單向依賴分層（絕對禁止反向引用）：
1. `ew_types.gd` (`EWTypes`)：基礎列舉、座標工具、**宣告式註冊表（`RELICS`, `PROPS`, `SKILLS`, `ENEMIES`）**
2. `ew_config.gd` (`EWConfig`)：隔離式平衡參數表（掛載於 `EWState`，禁止全局單例）
3. `ew_state.gd` (`EWState`)：正規化四層網格、實體狀態與**通用規則衍生查詢（零硬編碼）**
4. `ew_sim_ctx.gd` (`EWSimCtx`)：因果事件記錄器、FIFO 演算佇列、單次指令 `Flux` 節流閥
5. `ew_queries.gd` (`EWQueries`)：純唯讀查詢（攀爬尋路、高地射程 `+1`、Bresenham 視線、導電/炭煙 BFS、磁力軸掃描、8 類意圖幾何預演）
6. `ew_matter.gd` (`EWMatter`)：2×3 對稱物質相變、單槽沾染 (`WET`/`OILED`)、炭煙閃爆 (`Flashover`)、電容蓄能與方向震飛型過載、蝕毒腐蝕
7. `ew_kinetics.gd` (`EWKinetics`)：三介質動勢 (`STRIKE`/`GUST`/`MAGNET`)、台階碰撞與高台墜傷 (`Drop Slam`)、冰油滑行、資料驅動碎裂、`Overwatch` 延時觸發
8. `ew_turn.gd` (`EWTurn`)：Beat 3 四步快照脈搏、Beat 4 依序敵勢結算、回合交界延後清理
9. `ew_ai.gd` (`EWAI`)：Beat 1 霜寒/定身移動結算與共享規則 Utility AI
10. `ew_sim.gd` (`EWSim`)：嚴格 Beat FSM 守衛、FIFO 佇列排空、序列 8/7/6 指令派遣、湧現招式命名
11. `ew_scenarios.gd` (`EWScenarios`) & `ew_campaign.gd` (`EWCampaign`)：4 關遠征戰役、6 個湧現試煉與戰間封印物構築
12. `ew_serializer.gd` (`EWSerializer`) & `ew_bot.gd` (`EWBot`)：v4 無損 JSON 編解碼（相容 v3）與策略多樣性基準評測

---

## 2. 正規化 v4 資料模型

### 2.1 新增關鍵列舉與狀態欄位
- `Coating`: `NONE (0)` / `WET (1)` / `OILED (2)` —— 單槽互斥體表沾染。
- `Verb`: `HEAT` / `FROST` / `SPARK` / `BLIGHT` —— 用於 `overwatch_traps` 延時符預埋。
- `LawKind`: `CONDUCTIVE` / `BRITTLE` / `METALLIC` —— 用於序列 6 轉律。
- `TerrainMaterial`: `STONE` / `WOOD` / `METAL`（刪除冗餘 `CRYSTAL`）。
- `IntentKind`: 新增 `BUILD_WALL`（木偶築牆者）。
- `BodyEntity` 新增與修正欄位：
  - `coating: int`, `coating_rounds: int`（取代舊 `wet_rounds`）
  - `chilled_rounds: int`（確保霜寒 `-2` 移動力**真正保留至次輪 Beat 1 敵人移動完畢**！）
  - `rooted: bool`（凝脂纏足定身，取消移動與 `CHARGE`）
  - `temp_metallic_rounds: int`（序列 6 轉律金屬化）
  - 資料驅動載體欄位：`shatter_payload: String`, `shatter_radius: int`, `death_payload: String`, `solidifies_to_ice: bool`, `melts_to_water: bool`
- `EWState` 新增欄位：
  - `sequence_rank: int`（9..6，控制序列 8 增幅、序列 7 延時符、序列 6 轉律權限）
  - `overwatch_traps: Dictionary`（`Vector2i -> { "caster_id": String, "verb": int }`）
  - `law_rewrite_used: bool`（每輪限 1 次轉律）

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
4. 對網內每格：點燃 `OIL` 地表與 `WOOD` 地形；非免疫單位受 `config.flashover_damage`（穿甲）與燃燒，若 `p != origin` 則入隊從 `origin` 向外推 `1` 格。
5. 若 `VAPOR` 與 `SMOKE` 在 `place_air` 相遇，`VAPOR` 潤濕中和 `SMOKE`（安全消除炭煙威脅）。

### 3.3 活體冰雕兩難（`FROZEN`）
`FROST` 命中 `WET` 非霸體單位使其進入 `frozen = true`（跳過 Beat 4 並具 `BRITTLE + SLIPPERY`）。只要冰雕受到任何非 `BRITTLE_BURST` 的有效傷害（`raw > 0`），立刻碎冰解凍（`frozen = false`）並追加觸發一次 `trigger_brittle_burst`（`+brittle_burst_damage` 穿甲）。

### 3.4 3D 高度幾何與液體守恆
- **移動成本**：`step_cost = 1 + (1 if STICKY) + (1 if next.elevation > cur.elevation)`。
- **高地射程**：單位位於 `elevation >= 2` 且技能基礎射程 `>= 2` 時，有效射程 `+1`。
- **推撞台階**：`push_body` 進入 `next.elevation > cur.elevation` 格時立即停止並呼叫 `resolve_wall_collision`。
- **高台墜撞**：`push_body` 從 `prev_elev` 進入嚴格更低非深淵格（`next.elevation < prev_elev`）時，立即承受 `config.drop_slam_damage`（計護甲）並在具有 `BRITTLE` 時引爆碎甲爆發，隨後繼續剩餘滑行/步數！
- **拍水守恆**：`STRIKE` 拍擊空 `WATER(0)` 時將水面移至鄰格並**清空原格**（除非原格為 `is_water_source`），杜絕無限複製。

### 3.5 時序不變性修正（Beat 3 → Beat 4 → Round Transition）
- **Beat 3.4**：**只**結算 `blight` 毒傷、`GALVANIC_CHALICE` 潮濕自蝕與溫帶冰融化；**絕不遞減 `blight`、絕不清除 `temp = -1` / `chilled_rounds`！**
- **Beat 4**：敵人完整受到 `blight > 0` 的 `-1` 攻擊／推力虛弱與 `rooted` 禁衝鋒；全部敵人結算後統一清除 `stunned`、`rooted`、解凍，並遞減 `blight`、`brittle_rounds`、`coating_rounds`、`burning_rounds`、`temp_metallic_rounds` 與過期 `overwatch_traps`。
- **次輪 Beat 1 (`EWAI.generate_telegraphs`)**：敵人移動預算正確讀取 `chilled_rounds > 0`（`-2` 移動力），移動結束後才將 `chilled_rounds` 歸零。

---

## 4. 15 條自動化 Property-Based 不變量

`test_runner.gd` 每次隨機 Fuzz 後皆強制驗證以下 15 條不變量：
1. **無雙源真相**：`SurfaceLayer` 絕不出現 `WATER(+1)`。
2. **純淨炭煙**：`SMOKE` 的 `spark` 與 `blight` 恆為 `0`。
3. **封存絕緣**：`Ice` 表面絕不回報 `CONDUCTIVE`。
4. **雙向座標一致**：`body.pos` 與 `grid[y][x].body_id` 嚴格雙向對應。
5. **不可站牆**：任何 `BodyEntity` 絕不位於 `WALL` 格。
6. **有界資源**：`flux`, `armor`, `spark`, `blight`, `hp`, `catalysts_left` 皆在合法上下界內。
7. **平地液體靜止**：全平地執行 `WORLD_PULSE` 後液體不偏移。
8. **嚴格確定性與純函式性**：`simulate()` 不修改輸入 `state`，重複執行 Hash 100% 相同。
9. **無永暈／永凍鎖**：Beat 4 結束後全場 `frozen == false && stunned == false && rooted == false`。
10. **可終止性**：任何指令在 `MAX_CASCADE_DEPTH (16)` 與 `MAX_QUEUE_OPS (64)` 內終止。
11. **合法 Beat FSM**：`state.beat` 恆為合法 4 拍之一。
12. **單槽沾染互斥**：`coating` 為單一列舉值且與 `coating_rounds` 合法匹配。
13. **延時符不入牆淵**：`overwatch_traps` 絕不懸掛在 `WALL` 或 `PIT` 之上。
14. **序列界限合法**：`sequence_rank` 恆落於 `5..9`。
15. **拍水守恆**：`STRIKE` 推擊非水源水面時，全場液態水格數絕不增加。
