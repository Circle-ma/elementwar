# USVE × Combat Loop v2 系統性解剖診斷書
### 為什麼 v2 看起來像一份漂亮的「簡潔設計」，上桌實玩卻會當場解體？

> **總評**：你自己的直覺完全正確。v2 是一份典型的 **「AI 審美驅動、缺乏實戰推演」** 的設計文件——它用漂亮的金句（「六個動詞」「萬物留痕」「橋接狀態」）掩蓋了一個致命事實：**它沒有真正的戰鬥迴圈，它的核心法則自相矛盾，它的數值經濟會殺死所有組合技，而且它在逃離 v1 的連續數學之後，悄悄退化成了一張漏洞百出的 Hardcode 查表。**
>
> 本文對照原檔 [manual_v2.md](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md) 與 [tech_spec_v2.md](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md)，毫不留情地指出 **10 個結構級死穴**，作為 v3 推倒重建的藍圖。

---

## 一、致命核心悖論：整個「萬物留痕」系統在邏輯上根本不成立

### 1. 雷印的「即刻放電 vs 封存留痕」自我矛盾
- **證據**：
  - [manual_v2.md §8.1](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L200) 宣告：`雷＋潮濕或水 → 電弧，依雷力造成傷害或打斷`；[§6](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L143) 規定每次放電至少消耗 1 點強度。
  - [manual_v2.md §12.3](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L307-L308) 舉例：「對鐵甲怪腳下的積水充雷 → 積水獲得雷印 → 再對同一灘水凝霜 → 雷印封進冰裡。」
  - [tech_spec_v2.md §1.6](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L76) 定義：`dormant=true` 僅在附著於**不導電**形態時成立；液態水恆導電。
- **結構性矛盾**：
  - 如果對導電的「積水」充雷會立即觸發電弧並消耗強度，那麼「水」永遠不可能安穩留住雷印等你下一步去結冰或蒸發！
  - 反之，如果連**鐵甲怪（金屬）就站在這灘導電積水裡**都不會觸發電弧（如 §12.3 所述），那到底什麼時候雷才會放電？！
  - 順帶一提，§12.3 第 4 步還寫了一句明顯沒在腦中跑過推演的笑話：你剛剛把**鐵甲怪腳下**的水凍成冰，下一句居然寫「敵人要不要冒險踩上那塊冰，變成牠自己回合裡必須面對的決策」——**牠人已經站在那格上了！**

### 2. 「魯布·戈德堡陷阱」（Rube Goldberg Anti-Pattern）：多段連招是嚴格劣勢策略
這是所有「元素反應 RPG」最容易栽進去的頭號墓碑：
- **數值對照**（見 [tech_spec_v2.md §4](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L146-L181)）：
  - 角色/敵人完整度只有 **3～6 點**。
  - 單發 `施勢 3` 直接造成 **3 點傷害**（且不看有沒有撞牆！）。
  - 單發 `染蝕 3` 造成 **每輪 3 點傷害**（持續毒池甚至永不耗盡！）。
- **招牌連招的實際報酬**（見 [manual_v2.md §14](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L328-L335)）：
  - **《封雷碎晶》**：造水(1 AP) → 充雷(1 AP) → 凝霜(1 AP) → 施勢擊碎(1 AP) = **花 3～4 AP（兩整個回合）**，換來 1～2 點傷害與打斷。
  - **《瘴雨》**：染蝕水(1 AP) → 加熱成霧(1 AP) → 風吹位移(1 AP) → 凝霜降雨(1 AP) = **花 4 AP**，只為了把毒落在敵人頭上。
- **殘酷真相**：當你只花 1 AP 直接把敵人推一下或直接染蝕就能在 1 回合內把 3～6 HP 的敵人打死時，**任何理性玩家都不會去打 4 AP 的「元素雜耍」**。連招淪為「故意放水自娛」的沙盒玩具，而不是唯一能破局的戰術解！

---

## 二、虛假的「非 Hardcode」：隱藏的狀態雙源污染與補丁式規則

### 3. 物質枚舉爆炸與「雙源真相」（Dual Source of Truth）
- **證據**：[tech_spec_v2.md §1.3–1.4, §1.8](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L35-L52) 同時存在：
  - `substanceType: WATER | ICE | OIL | LAVA | TOXIC_WATER`
  - `cloudType: STEAM | SMOKE | TOXIC_MIST | STORM_CLOUD`
  - 外加每個實例還掛著 `imprints: Imprint[]`（`THUNDER` / `CORROSION`）。
- **災難後果**：
  - 一團帶蝕印的蒸汽，究竟是 `STEAM + [CORROSION]` 還是 `TOXIC_MIST`？如果兩者同時存在，當 `TOXIC_MIST` 被凍成冰時，你必須寫特例把它轉回 `ICE + [CORROSION]`；當 `STEAM` 被充雷時，又要寫特例把 `cloudType` 改成 `STORM_CLOUD`——**這就是標準的 Hardcode 狀態爆炸！**
  - 更糟的是邏輯打架：[manual_v2.md §8.1](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L209) 寫「雷＋雲霧 → 雷雲」（包含煙 `SMOKE`），但 [tech_spec_v2.md §1.8](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L85-L89) 明確規定**只有水系與金屬導電**！那不導電的 `SMOKE` 憑什麼變 `STORM_CLOUD`？
- **反應表大量空洞**：
  - 對「活體敵人」直接施放 `加熱` 或 `凝霜` 發生什麼事？（不在可燃物/水/冰之內 → **什麼都不會發生！**）
  - 對 `燃燒` 施放 `凝霜` 呢？（表裡只有 `水＋燃燒`，沒有 `霜＋燃燒`！）
  - 對 `油` 施放 `凝霜` 呢？未定義。對 `潮濕` 敵人施放 `凝霜` 呢？未定義。
  - [tech_spec_v2.md §7 末行](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L229)：兩層載體在同一格相遇竟然是**「後寫入者直接覆蓋刪除先前的載體」**——往油池倒水直接把油刪掉、往岩漿倒水直接把岩漿刪掉！這完全背叛了「湧現互動」的承諾。

### 4. `dischargeGroupId`：為了掩蓋架構漏洞發明的「不可見工程補丁」
- **證據**：[tech_spec_v2.md §1.6 & §5.2](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L77) 給每個印記塞了一個隱藏 UUID `dischargeGroupId`，規定「同一次充能分裂出的多個碎片，只要任一碎片在全場任何地方觸發過一次效果，其他所有碎片同時失效」。
- **問題**：
  1. 直接違背設計原則 #5（資訊必須可觀察、可理解）：玩家在棋盤上根本無法理解「為什麼 A 碎片打到怪，5 格外的 B 碎片突然莫名其妙失去閃電了」。
  2. 它試圖修補一個根本還沒被定義的機制——[tech_spec_v2.md §3.2](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L134) 明明寫了液體**不做分流**，而冰塊擊碎會裂成幾片、飛去哪幾格也從未定義！

---

## 三、動詞與物理模型的嚴重不對稱

### 5. 「六個動詞」既不獨立、也不對等，且 `造物` 破壞了整個遊戲前提
- **`造物` 是殺死地形策略的作弊鍵**：既然玩家能憑空造水、造鐵、造火、造障礙物，那關卡設計的地形、水渠、鐵柱有什麼意義？玩家只需要每場戰鬥反覆執行「原地造水→充雷」的固定腳本即可！連 [manual_v2.md §11.1](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L267) 都要靠序列 7 才給「利用場上載體更省 AP」，把本該是遊戲核心前提的「因地制宜」當成中後期解鎖項，完全本末倒置。
- **軸向嚴重傾斜**：`加熱` 與 `凝霜` 只是同一條溫度軸的 `+1 / -1`；但另一邊的 `施勢` 卻把「拳腳撞擊、疾風吹霧、掀波推浪、磁力牽引」四種作用層完全不同的力全塞進同一個 `MomentumEvent`！
  - 更離譜的是 [tech_spec_v2.md §4.1–4.2](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L146-L162) 的判定表**根本沒有讀取 `source` 欄位**！結果就是：一陣強度 3 的「風」會對空曠地上的重裝騎士造成 3 點硬傷害，而一記「鐵錘重擊」會把頭頂的毒霧吹飛！
- **憑空蒸發的「磁力」**：[manual_v2.md §5.1](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L106) 赫然寫著 `磁 ＝ 施勢的特例（見 8.3）`——**但整份文件根本沒有 8.3 節！** 這是典型的 AI 生成殘留斷鏈。整份設計從頭到尾沒說清楚「給鐵像充雷成為帶電錨點」究竟賦予了什麼普通 `施勢` 做不到的能力。

### 6. 位移、滑行、撞牆與易碎的致命漏失與數值崩壞
- **沒有撞牆傷害，卻有「空氣傷害」**：[tech_spec_v2.md §4.2](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L154-L160) 規定任何動勢直接扣 `1/2/3` 點完整度，不管有沒有撞到牆或敵人！這徹底扼殺了戰棋遊戲最迷人的空間幾何樂趣（把敵人撞牆、互撞、推落深淵）。
- **幽靈規則「冰面滑動」**：[manual_v2.md §8.1](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L194) 稱冰是「滑面」，[§11.2](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L277) 還設計了免疫滑動的「玻璃靴」——但**兩份文件總計 644 行裡，沒有任何一行寫過滑動規則！**
- **易碎一擊必殺 Boss 漏洞**：[manual_v2.md §9](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L227) 與 [tech_spec_v2.md §4.2](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L162) 規定「易碎目標無視完整度剩餘，被任何強度 ≥1 的動勢命中**立即破碎**」，而 `染蝕` 或 `急冷急熱` 都可以賦予目標易碎。這意味著任何高血量精英或 Boss 只要吃一發熱震或腐蝕，再挨 1 點小推，直接當場蒸發！

---

## 四、空心的「戰鬥迴圈」與不合理的空間/時間演化

### 7. 沒有勝負、沒有敵人壓迫、回合制時序自相矛盾
- 整份文件號稱 `USVE × Combat Loop`，卻**完全沒有定義**：
  - 玩家操控幾個人？（1 個還是小隊？完全沒寫！）
  - 勝利／失敗條件是什麼？（只在 §12.2 輕描淡寫提了一句「救援、防守、撤離」）
  - 敵人回合怎麼運作、回合順序是「我方全動→敵方全動」還是「先攻軸交替」？（[§7.4](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L163) 說「雙方所有單位都行動過一次」像是大輪制，但 [§8.1](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L215-L216) 的雷力卻又寫「打斷正在進行的蓄力」與「下一次行動延後」——如果沒有**敵方意圖預告（Telegraphing）**與明確的行動排程，這些控制詞條根本無從落地！）
- **世界脈搏（World Pulse）的時序不對稱災難**：
  - 把世界脈搏放在「雙方全部行動完畢」之後，意味著：**玩家辛辛苦苦放的火、毒霧、流動水，敵人在結算前就能直接走 1 格躲開！** 玩家布置的環境永遠在空地上空轉；反過來敵人剛鋪的陷阱卻會立刻在回合末燙傷玩家。這在手感上會極度挫敗！

### 8. 平地液體集體「向北進軍」與雲霧的詭異物理
- **證據**：[tech_spec_v2.md §3.2](file:///Users/markma/projects/elementwars/archive/v2/tech_spec_v2.md#L134) 規定「液體找四鄰中 `heightTier` 最低者，平手則依 北→東→南→西 擇一流動」。
- **荒謬結果**：在平坦房間（全部為 `MID` 高度）裡，因為沒有判斷「必須**嚴格低於**自身高度」，**全地圖所有水窪每回合都會整齊劃一地往北邊飄移一格**，直到撞在北牆上！而且沒有定義流過去之後原格是清空還是擴散。
- **雲霧的邏輯斷裂**：`windDirection` 被存成每團雲的私有欄位，而非戰場環境狀態——你第 1 回合吹了 A 雲一下，之後無風狀態下 A 雲仍會永遠往東飛，旁邊新生成的 B 雲卻往高處（甚至往實心石牆裡！）飄。

### 9. 10×10 棋盤與資源比例失調
- 10×10（100 格）在無小隊編制定義、單位僅 3～6 HP 的數值下過於空曠，元素佈局極易稀釋成孤島；同時「地形層」缺乏基本的「地板 / 牆壁 / 深淵 / 橋樑」通行語意（[manual_v2.md §5.2](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L120) 甚至寫出「固態地形阻擋佔位層進入」，照字面意思連石頭地板都無法站人）。

### 10. 成長系統（序列）與核心樂趣反向對抗
- **序列 9 只會 1 個動詞**（[manual_v2.md §11.1](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L265)）：一個以「組合元素」為賣點的遊戲，新手期只能按 1 個動詞，根本玩不到任何連招！
- **序列 6（轉印：直接搬移印記）** 直接繞過了自己好不容易設計的「結冰搬運、風吹雲霧」物理規則——成長獎勵竟然是「讓你可以跳過遊戲核心玩法」！
- **唯一真正的閃光點**：[§11.2 封印物](file:///Users/markma/projects/elementwars/archive/v2/manual_v2.md#L271-L280) 的「材質改寫＋對稱代價」（如鐵甲防高但導電可被磁吸、樹脂斗篷抗雷但可燃）是整份 v2 最有頂級設計潛力的靈魂——可惜在缺乏完整戰鬥系統的情況下，它只停留在 4 條設定文字。

---

## 總結：v3 推倒重建的六大核心手術

| v2 病灶 | v3 系統性重構方案 |
|---|---|
| 雷印「放電 vs 留痕」悖論 + `dischargeGroupId` 補丁 | **《電容法則》**：1 層 `雷印` 為可留存的「帶電態」（兼磁化與小打斷），第 2 層 / 破封 / 落地觸發全迴路 **過載引爆**；不無限分裂，徹底消滅隱藏 UUID |
| 枚舉爆炸 (`TOXIC_MIST`/`STORM_CLOUD`) + 反應表空洞 + 覆蓋刪除 | **《正交物質本體》**：4 種動態基底 × 3 階溫態 (`冷/常/熱`) × 2 種印記 (`雷/蝕`) × 6 個通用材質標籤；零雙源真相，液體互遇改為「推擠」而非刪除 |
| 6 個不對稱動詞 + `造物` 破壞地形 + `施勢` 混雜作用層 | **《五大原初動詞》**（熱 / 霜 / 雷 / 蝕 / 勢）＋ **三介質分流**（衝擊 / 疾風 / 磁引）；刪除泛用 `造物`，改為高密度場景互動＋限量「觸媒投擲」 |
| 魯布·戈德堡陷阱（直傷太強、連招太虧）+ 易碎秒殺 Boss | **反直傷通膨**：`勢` 空推 0 傷害，強制獎勵**撞牆 / 互撞 / 冰滑墜淵 / 碎甲爆發 (+2)**；觸發大反應回饋 **共鳴靈能 (`Flux`)** |
| 沒有戰鬥迴圈、脈搏時序對玩家不公、沒有敵人設計 | **《四拍戰術律動》**：`敵勢宣告 → 我方三人小隊介入 → 世界脈搏（先於敵人執行！） → 敵勢結算`，引入 **戰場風向** 與 **可劫持的敵方預告意圖** |
| 序列 9 玩不到連招、序列 6 破壞物理規則 | 開局三人小隊即覆蓋全五動詞；**序列 9→5** 改為解鎖「塑形 / 延時觸發 / 臨時改寫材質 / 雙元連鑄」等**不破壞物理的戰術句法**，全面放大**封印物**的雙刃構築深度 |
