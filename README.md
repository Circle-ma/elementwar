<div align="center">

<img src="godot/icon.svg" width="96" height="96" alt="ELEMENT WARS v5 Icon" />

# ELEMENT WARS v5：《萬物律動》

**零隨機確定性湧現戰棋 · Godot 4.8+**

*對稱 2×3 水油物質引擎 × 四拍增援裂隙伏擊 × 三大氣候生物群落 × 統一靈能速投觸媒 × 序列晉升 (9→6) 與雙刃封印物*

</div>

---

## 快速開始（1 分鐘試玩）

> 環境需求：**Godot 4.8+**（免安裝官網下載：<https://godotengine.org/download>）

### 方法零：直接下載獨立免安裝版（GitHub Releases）
前往本倉庫的 [GitHub Releases](../../releases/latest) 下載最新打包：
- **macOS (Universal)**：`ELEMENT-WARS-v5-macOS.zip`
- **Windows (x86_64)**：`ELEMENT-WARS-v5-Windows.zip`
- **校驗碼**：`SHA256SUMS.txt`

### 方法一：雙擊一鍵啟動（原始碼）
- **macOS**：雙擊根目錄的 **`play_mac.command`**（首次若提示權限，右鍵「打開」即可）
- **Windows**：雙擊根目錄的 **`play_win.bat`**

### 方法二：終端機啟動
```bash
./tools/ew_dev.sh play
```

> 首次啟動遊戲會開啟 **歡迎導覽頁**，強烈推薦先點 **`新手實戰學院`**：共 6 堂約 1 分鐘的互動微戰役（三段式金色聚光燈指引、絕不迷路、走錯隨時 `[Z]` 免費悔棋），5 分鐘就能精通全系統！

---

## 核心特色

1. **零隨機・100% 確定性預演**：滑鼠懸停任何技能目標格（含友軍誤傷警示與雙態首領磁吸／噴油預警）、或懸停 **`[Space] 結束回合`**，立刻看見 Beat 3 世界脈搏＋Beat 4 敵勢結算與增援裂隙的精準傷亡與連鎖結果。
2. **完全對稱的 2×3 水／油物質連鎖與統一靈能速投觸媒**：
   - **水系**：積水 (`WET` 潮濕導電) ↔ 冰面 (滑行 / 封存雷蝕印 / 碎晶波 / **站冰施霜直凍活體冰雕**) ↔ 水霧 (遮蔽狙擊 / 降雨 / 壓制炭煙)。
   - **油系**：油面 (`OILED` 覆油) ↔ 凝脂 (`ROOTED` 黏滯定身斷衝鋒) ↔ 烈焰＆**炭煙** (遮蔽視線，遇熱或雷引爆 **4 格力 2 震飛炭煙閃爆**，連重甲也移位；遇熱亦即時爆燃火油桶與木質高台！)。
   - **統一靈能速投觸媒 (`[C]`)**：淨水瓶／火油瓶／鐵楔皆為不佔主行動、耗 1 靈能的速投準備技（每英雄每輪限 1 次）；基礎主行動觸發對敵湧現賺取靈能，所有免動特技統一消耗 1 靈能！
3. **嚴格四拍律動 × 增援裂隙 × 三大氣候**：`Beat 1 敵勢鎖定（直線狙擊射線＋蓄電獵犬主動充能）` → `Beat 2 我方介入` → **`Beat 3 世界脈搏（先於敵人結算！）`** → `Beat 4 敵勢結算（交錯節拍清晰演出）` → **`增援裂隙現身`**（可站人／推敵／釘鐵楔堵門延遲並造成穿甲壓傷，甚至燒斷裂隙木橋直接墜淵秒殺！）。四關遠征更結合 **溫帶 / 燥熱 / 凜冬** 三大氣候與 **雙態輪換最終首領**。
4. **序列途徑 × 雙刃封印物 × 戰間抉擇**：四關遠征可從 **序列 9** 晉升至 **序列 6**（`[Shift]` 靈能增幅、`[T]` 空地／裂隙延時符、`[L]` 全隊 4 格物質轉律），戰間更須於「**收容雙刃封印物 (+2 HP)**」與「**休整淨化 (+3 HP & 下關起手 +1 靈能)**」間權衡取捨。
5. **3D 日本立體紙雕微縮盆景 × 雙皮膚切換 × 博物館級介面與擬音 (`[F2]` 沙盒)**：內建「高彩日光 3D 立體紙雕盆景（`EWDioramaSkin` + 5 支自訂著色器 + `EWMotion` 二階阻尼彈簧物理動作）」與「極簡 2D 示意圖（`EWSchematicSkin`）」即時切換；介面採**暖象牙棉紙 × 深普魯士黑漆燙金 9-Slice**、**42 枚原創向量 SVG 圖標**與 **SIL OFL 1.1 靜態權重三字型組**（`Cinzel` + `Noto Serif TC` + `Noto Sans TC`，詳見 [字型授權聲明](godot/assets/fonts/LICENSES.md)）；音效採 **48kHz 立體聲物理建模擬音與三氣候 BGM／環境音（`.ogg`）**，並保留零資源 8 聲道程序合成退回機制（頂部可一鍵靜音），另附完整地形／物質／增援裂隙畫筆與 6 個高濃度「湧現試煉」關卡。

---

## 操作與快捷鍵速查

| 按鍵 / 操作 | 功能 |
|---|---|
| `滑鼠懸停` | 棋盤即時顯示閃爍扣血預演、Beat 3 脈搏窺視與右欄格點詳情 |
| `直接點藍格 / 金框` | 預設即可直接點擊淡藍格移動；移後點擊相鄰金框自動觸發靈步 (`-1 ◆`) |
| `按住左鍵拖曳` / `滾輪` / `[Tab]` | 方向技指定／旋轉方向（右鍵**永遠取消**返回待命） |
| `[1]` / `[2]` / `[3]` | 切換卡爾（雷鑄士）／維拉（霜蝕師）／索爾（焚風者） |
| `[M]` / `[F]` | 移動 ／ 靈步（耗 1 靈能額外微調 1 格） |
| `[Q]` / `[W]` / `[E]` / `[C]` | 雙主技 ／ 通用近身推擊 ／ **速投觸媒（免主行動、耗 1 靈能）**；雙擊技能鍵可切換增幅 |
| `[Shift]` / `[T]` / `[L]` | 序列 8 靈能增幅 ／ 序列 7 延時符（1靈·免動·駐留2輪） ／ 序列 6 物質轉律（1靈·4格免動） |
| `[P]` | 開關 Beat 3 世界脈搏視覺預覽 |
| `[Z]` / `[R]` | 免費悔棋一步 ／ 重置本回合 |
| `[Space]` | 結束回合 → 世界脈搏 → 敵勢結算（**懸停按鈕可預演全程**） |
| `[H]` / `[F11]` / `[F2]` | 隨身規則圖鑑 ／ 全螢幕切換 (16:9) ／ 開發者沙盒 |

---

## 開發者與 Agent-Native 工具鏈

```bash
./tools/ew_dev.sh quick                           # 快速 AI 迭代閘門：24 項靜態稽核 + gdlint + 場景啟動 + 序列化煙霧
./tools/ew_dev.sh check                           # 完整六階閘門：24 項 repo_check + gdlint + 場景啟動 + UI 煙霧 + 模組化 4 階測試 (含 2,000 步 Fuzz 與 18 不變量) + Tier 5 六軸平衡基準
./tools/ew_dev.sh cli --mode=audit-contracts      # 實機契約自檢（註冊表、封印物鉤子、64-bit 雜湊、語義事件、雙語覆蓋、視聽時間軸）
./tools/ew_dev.sh test --filter=relic --json      # 毫秒級精準單測＋純 JSON 報告
./tools/ew_dev.sh snap --level=boss_furnace --out=/tmp/boss.png  # 實機 PNG 截圖＋UI 座標與版面缺陷 JSON 清單
./tools/ew_dev.sh repl                            # 常駐 JSONL 無頭伺服器（支援 step / preview / recommend / campaign / session / sweep）
./tools/ew_dev.sh install-hooks                   # 安裝可攜式 git pre-commit / pre-push 驗證鉤子
./tools/ew_dev.sh package                         # 產出乾淨可分享試玩包 dist/ELEMENT-WARS-v5-playtest.zip
./tools/ew_dev.sh export [all|mac|win] [--no-release] # 編譯獨立 macOS .app 與 Windows .exe（含 ZIP + SHA256SUMS.txt，登入 gh 時自動發佈至 GitHub Releases）
./tools/ew_dev.sh release [tag]                   # 將 dist/ 成品上傳至 GitHub Releases（亦支援推送 v* tag 由 CI 自動建置發佈）
```

詳細規範請參閱：[AI Agent 開發指南 (AGENTS.md)](AGENTS.md) ｜ [遊戲設計白皮書 (manual.md)](manual.md) ｜ [工程架構規格書 (tech_spec.md)](tech_spec.md) ｜ [字型授權聲明 (LICENSES.md)](godot/assets/fonts/LICENSES.md)
