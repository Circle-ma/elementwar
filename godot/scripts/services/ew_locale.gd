class_name EWLocale
extends RefCounted

## ELEMENT WARS v5 - Lightweight i18n & Semantic Event/Error/Chain Formatter Service
## Keeps scripts/core/ language-agnostic by translating semantic error_code, chain_id,
## event types, element keys, entities, skills, relics, biomes, and HUD chrome here.
## Supported locales: "zh_TW" (default) and "en".

const SUPPORTED_LOCALES: Array[String] = ["zh_TW", "en"]
const LOCALE_LABELS: Array[Dictionary] = [
	{"id": "zh_TW", "label": "繁體中文 (zh_TW)"},
	{"id": "en", "label": "English (en)"},
]

static var current_locale: String = "zh_TW"

const ERROR_EN: Dictionary = {
	"GAME_OVER": "Battle has already ended",
	"INVALID_BEAT": "Illegal beat FSM transition",
	"UNKNOWN_COMMAND": "Unknown command",
	"BODY_NOT_FOUND": "Unit not found",
	"NOT_HERO": "Only allied heroes can be controlled",
	"ALREADY_MOVED": "Already moved this turn",
	"UNREACHABLE_TILE": "Tile is unreachable",
	"INSUFFICIENT_FLUX": "Insufficient Flux",
	"BODY_INCAPACITATED": "Unit cannot act (stunned/frozen/rooted)",
	"OUT_OF_RANGE": "Target is out of range",
	"TILE_BLOCKED": "Target tile is blocked",
	"MISSING_RELIC": "Required relic not equipped",
	"ALREADY_USED": "Already used this turn",
	"SEQUENCE_LOCKED": "Higher Sequence rank required",
	"INVALID_TARGET": "Invalid target tile",
	"INVALID_CASTER": "No eligible hero within range",
	"UNKNOWN_SKILL": "Unknown skill",
	"SKILL_NOT_OWNED": "Hero does not own this skill",
	"CATALYST_EXHAUSTED": "Catalyst charges exhausted",
	"ALREADY_ACTED": "Already acted this turn",
}

const CHAIN_EN: Dictionary = {
	"SHARD_UNSEAL_SPARK": "Unsealed Shatter Arc!",
	"MAGNET_RAILGUN": "Railgun Resonance!",
	"MAGNET_SNAP": "Magnetic Snap!",
	"FLASHOVER_PIT": "Flashover Abyss!",
	"SPAWN_CRUSH": "Rift Crush!",
	"REVERSE_ARC": "Reverse-Arc Overload!",
	"FLASHOVER": "Smoke Flashover!",
	"DROP_SHATTER": "Ledge Drop Shatter!",
	"CONDENSE_BLIGHT": "Blight Downpour!",
	"CONDENSE_SPARK": "Thunderstorm Rain!",
	"ICE_DOMINO_FF": "Ice Domino Betrayal!",
	"FRIENDLY_FIRE": "Friendly Fire Hijack!",
	"WIND_FIRE_KILL": "Gale Inferno!",
	"OVERWATCH_HIT": "Overwatch Intercept!",
	"SPAWN_BLOCK": "Rift Suppression!",
	"WAX_ROOT": "Wax Root Bind!",
	"OIL_FLARE": "Oil Flare Ignition!",
	"SLIDE_PIT": "Ice Slide Abyss!",
	"THERMAL_SHATTER": "Thermal Shatter!",
	"OVERLOAD": "Grid Overload!",
	"BRITTLE_BURST": "Brittle Burst!",
	"THERMAL_SHOCK": "Thermal Shock!",
	"BLIGHT_OVERDOSE": "Blight Overdose!",
	"DROP_SLAM": "Ledge Drop Slam!",
}

const BIOME_EN: Dictionary = {
	EWTypes.AmbientTemp.TEMPERATE: "Temperate",
	EWTypes.AmbientTemp.FROST: "Permafrost",
	EWTypes.AmbientTemp.ARID: "Arid",
}

const DIR_EN: Dictionary = {
	EWTypes.Dir.NONE: "Calm",
	EWTypes.Dir.N: "North ↑",
	EWTypes.Dir.E: "East →",
	EWTypes.Dir.S: "South ↓",
	EWTypes.Dir.W: "West ←",
}

const VERB_EN: Dictionary = {
	EWTypes.Verb.HEAT: "Heat",
	EWTypes.Verb.FROST: "Frost",
	EWTypes.Verb.SPARK: "Spark",
	EWTypes.Verb.BLIGHT: "Blight",
}

const ENTITY_EN: Dictionary = {
	"STORM_FORGER": "Kael · Storm Forger",
	"FROST_ALCHEMIST": "Vela · Frost Alchemist",
	"PYRO_GALE": "Sol · Pyro Gale",
	"IRON_KNIGHT": "Iron Knight",
	"ARSONIST": "Oil Arsonist",
	"SNIPER": "Mist Sniper",
	"STORM_HOUND": "Storm Hound",
	"GALE_PRIEST": "Gale Priest",
	"TIMBER_WARDEN": "Timber Warden",
	"BOSS_FURNACE": "Abyssal Magnet Furnace",
	"CONDUIT": "Crystal Conduit",
	"IRON_PILLAR": "Iron Pillar",
	"OIL_BARREL": "Oil Barrel",
	"WATER_TANK": "Water Tank",
	"ICE_BLOCK": "Ice Block",
	"IRON_SPIKE": "Iron Spike",
	"METAL_HUSK": "Metal Husk",
}

const SKILL_EN: Dictionary = {
	"SHOVE": "Shove",
	"ARC_LANCE": "Arc Lance",
	"RAIL_IMPULSE": "Rail Impulse",
	"IRON_SPIKE": "Iron Spike [1◆]",
	"RIME_SNAP": "Rime Snap",
	"VITRIOL_VIAL": "Vitriol Vial",
	"WATER_FLASK": "Water Flask [1◆]",
	"CINDER_SURGE": "Cinder Surge",
	"GALE_SHIFT": "Gale Shift",
	"OIL_CASK": "Oil Cask [1◆]",
}

const RELIC_EN: Dictionary = {
	"LIGHTNING_PLATE": "0-41 Lightning Plate",
	"RESIN_MANTLE": "1-19 Resin Mantle",
	"GLACIER_GREAVES": "2-07 Glacier Greaves",
	"GALVANIC_CHALICE": "1-88 Galvanic Chalice",
	"CONTRA_CHIME": "2-54 Contra Chime",
	"CINDER_WICK": "0-73 Cinder Wick",
}

const UI_STRINGS: Dictionary = {
	"zh_TW": {
		"btn_tutorial": "📖 學院",
		"btn_expedition": "⚔ 遠征",
		"btn_continue_run": "▶ 繼續遠征",
		"btn_pulse_preview": "脈搏預覽",
		"btn_codex": "圖鑑",
		"btn_undo": "悔棋",
		"btn_reset_turn": "重置",
		"btn_end_turn": "結束回合",
		"hover_hint": "懸停棋盤可預演結果與 Beat 3 脈搏；懸停 [結束回合] 可預看全回合結算。",
		"tile_hover_empty": "滑鼠移上棋盤格查看四層物質狀態。",
		"end_turn_preview_hdr": "⏳ 結束回合預演 (Beat 3 脈搏 → Beat 4 敵勢)",
		"invalid_action": "無效操作",
		"cannot_execute": "不可執行",
		"chain_prefix": "✦ 觸發連鎖：",
		"pure_move_note": "預演：無直接傷害，執行純位移/佈局。",
		"flux_overcharge": "◆ 靈能已滿（超頻共鳴）",
		"undo_log": "↺ 已悔棋一步",
		"reset_turn_log": "↺ 已重置本回合狀態",
		"save_resumed": "▶ 已讀取並恢復遠征存檔！",
		"replay_saved": "✓ 已匯出確定性指令重播檔：",
		"victory_campaign": "✦ 四關遠征制霸 ✦",
		"victory_stage": "✦ 戰術完勝 ✦",
		"defeat_title": "✕ 戰線崩潰 ✕",
		"btn_new_expedition": "⚔ 開啟新遠征",
		"btn_freeplay": "自由挑戰關卡",
		"btn_retry_stage": "↺ 重試本關",
		"btn_restart_stage": "再戰本關",
		"btn_next_stage": "下一個關卡 →",
		"btn_restart_expedition": "⚔ 重新開始遠征",
		"settings_lang": "介面語言",
		"btn_title_menu": "⌂ 返回主選單",
		"btn_quit_game": "✕ 退出遊戲",
		"quit_title": "✦ 退出遊戲 ✦",
		"quit_body": "系統設定與進行中的遠征進度將自動儲存。\n確定要結束《ELEMENT WARS v5》嗎？",
		"btn_cancel_quit": "返回遊戲 (Esc)",
		"btn_confirm_quit": "確認退出",
		"tip_quit": "退出遊戲（自動保存設定與遠征進度）",
	},
	"en": {
		"btn_tutorial": "📖 Academy",
		"btn_expedition": "⚔ Expedition",
		"btn_continue_run": "▶ Continue Run",
		"btn_pulse_preview": "Pulse Peek",
		"btn_codex": "Codex",
		"btn_undo": "Undo",
		"btn_reset_turn": "Reset",
		"btn_end_turn": "End Turn",
		"hover_hint": "Hover any tile for deterministic preview + Beat 3 peek; hover [End Turn] for full turn preview.",
		"tile_hover_empty": "Hover a board tile to inspect its 4 matter layers.",
		"end_turn_preview_hdr": "⏳ End Turn Preview (Beat 3 Pulse → Beat 4 Enemies)",
		"invalid_action": "Invalid action",
		"cannot_execute": "Cannot execute",
		"chain_prefix": "✦ Chain Reaction: ",
		"pure_move_note": "Preview: pure positioning / setup (no direct damage).",
		"flux_overcharge": "◆ Flux Full (Overcharge Resonance)",
		"undo_log": "↺ Undid last action",
		"reset_turn_log": "↺ Reset current turn",
		"save_resumed": "▶ Resumed saved Expedition run!",
		"replay_saved": "✓ Exported deterministic command replay: ",
		"victory_campaign": "✦ Expedition Conquered ✦",
		"victory_stage": "✦ Tactical Victory ✦",
		"defeat_title": "✕ Squad Defeated ✕",
		"btn_new_expedition": "⚔ New Expedition",
		"btn_freeplay": "Freeplay Scenarios",
		"btn_retry_stage": "↺ Retry Stage",
		"btn_restart_stage": "Replay Stage",
		"btn_next_stage": "Next Stage →",
		"btn_restart_expedition": "⚔ Restart Expedition",
		"settings_lang": "Language",
		"btn_title_menu": "⌂ Title Menu",
		"btn_quit_game": "✕ Quit Game",
		"quit_title": "✦ Quit Game ✦",
		"quit_body": "Settings and active Expedition progress are saved automatically.\nQuit ELEMENT WARS v5 now?",
		"btn_cancel_quit": "Resume (Esc)",
		"btn_confirm_quit": "Confirm Quit",
		"tip_quit": "Quit Game (auto-saves settings & Expedition)",
	},
}


static func set_locale(loc: String) -> String:
	current_locale = loc if loc in SUPPORTED_LOCALES else "zh_TW"
	return current_locale


static func is_en() -> bool:
	return current_locale == "en"


static func t(key: String, fallback: String = "") -> String:
	var tbl: Dictionary = UI_STRINGS.get(current_locale, UI_STRINGS["zh_TW"]) as Dictionary
	if tbl.has(key):
		return String(tbl[key])
	var zh: Dictionary = UI_STRINGS["zh_TW"] as Dictionary
	return String(zh.get(key, fallback if fallback != "" else key))


static func error_text(error_code: String, fallback: String = "") -> String:
	if current_locale == "en" and ERROR_EN.has(error_code):
		return String(ERROR_EN[error_code])
	return fallback if fallback != "" else String(ERROR_EN.get(error_code, error_code))


static func chain_name(chain_id: String, fallback: String = "") -> String:
	if chain_id == "":
		return fallback
	if current_locale == "en" and CHAIN_EN.has(chain_id):
		return String(CHAIN_EN[chain_id])
	var lbl := EWEvents.get_chain_label(chain_id)
	return lbl if lbl != "" else fallback


static func chain_summary(res: Dictionary) -> String:
	var cid := String(res.get("chain_id", ""))
	if current_locale != "en":
		return String(res.get("chain_summary", res.get("chain_name", "")))
	var base := chain_name(cid, String(res.get("chain_name", "")))
	if base == "":
		return ""
	var axes: Array = res.get("resonance_axes", [])
	if axes.size() >= 2:
		return "%s · %dx Resonance" % [base.trim_suffix("!"), axes.size()]
	return base


static func biome_name(amb: int) -> String:
	if current_locale == "en":
		return String(BIOME_EN.get(amb, "Temperate"))
	return String(EWTypes.BIOME_NAMES.get(amb, "溫帶"))


static func dir_name(d: int) -> String:
	if current_locale == "en":
		return String(DIR_EN.get(d, "Calm"))
	return String(EWTypes.DIR_NAMES.get(d, "無風"))


static func verb_name(v: int) -> String:
	if current_locale == "en":
		return String(VERB_EN.get(v, "Verb"))
	return String(EWTypes.VERB_NAMES.get(v, "?"))


static func entity_name(archetype: String, fallback: String = "") -> String:
	if current_locale == "en" and ENTITY_EN.has(archetype):
		return String(ENTITY_EN[archetype])
	return fallback if fallback != "" else archetype


static func skill_name(skill_id: String) -> String:
	if current_locale == "en" and SKILL_EN.has(skill_id):
		return String(SKILL_EN[skill_id])
	if EWTypes.SKILLS.has(skill_id):
		return String(EWTypes.SKILLS[skill_id].get("name", skill_id))
	return skill_id


static func relic_name(relic_id: String) -> String:
	if current_locale == "en" and RELIC_EN.has(relic_id):
		return String(RELIC_EN[relic_id])
	if EWTypes.RELICS.has(relic_id):
		return String(EWTypes.RELICS[relic_id].get("short", relic_id))
	return relic_id


static func format_event(ev: Dictionary) -> String:
	## Formats any semantic core event into the active locale without touching core/.
	var raw_txt := String(ev.get("text", ""))
	if current_locale != "en":
		return raw_txt
	var et := String(ev.get("type", ""))
	var elem := String(ev.get("element", ""))
	var sub := String(ev.get("substance", ""))
	match et:
		"DAMAGE":
			var amt := int(ev.get("amount", 0))
			var pierce := " pierce" if bool(ev.get("pierce", false)) else ""
			var src := String(ev.get("source", ""))
			return "-%d%s HP (%s)" % [amt, pierce, src] if src != "" else "-%d%s HP" % [amt, pierce]
		"OVERLOAD":
			return "Grid Overload!"
		"FLASHOVER":
			return "Smoke Flashover!"
		"MAGNET_SNAP":
			return "Magnetic Snap!"
		"SPARK_CHARGE":
			return "Conductive Grid Charged"
		"BRITTLE_BURST":
			return "Brittle Burst!"
		"DROP_SLAM":
			return "Ledge Drop Slam!"
		"COLLISION":
			return "Kinetic Collision!"
		"PIT_KILL":
			return "Abyssal Pit Kill!"
		"PIT_FALL":
			return "Fell into Abyss!"
		"SHATTER":
			return "Prop Shattered!"
		"SHARD_WAVE":
			return "Ice Shard Wave!"
		"PHASE_SHIFT":
			if sub != "" and elem != "":
				return "Phase Shift: %s (%s)" % [sub.capitalize(), elem.capitalize()]
			return "Phase Shift (%s)" % elem.capitalize() if elem != "" else "Phase Shift"
		"SURFACE":
			return "Surface: %s" % sub.capitalize() if sub != "" else "Surface Updated"
		"WIND_CHANGE":
			return "Wind → %s" % dir_name(int(ev.get("wind", EWTypes.Dir.NONE)))
		"FLUX_GAIN":
			return "+%d Flux (%s)" % [int(ev.get("amount", 1)), String(ev.get("family", ""))]
		"FLUX_OVERCHARGE":
			return "Flux Overcharged"
		"RESONANCE_CHAIN":
			var gain := int(ev.get("amount", 0))
			return "✦ Multi-Axis Resonance (+%d Flux)!" % gain if gain > 0 else "✦ Multi-Axis Resonance!"
		"OVERWATCH_SET":
			return "Overwatch Rune Placed [%s]" % verb_name(int(ev.get("verb", 0)))
		"OVERWATCH_TRIGGER":
			return "Overwatch Triggered!"
		"LAW_REWRITE":
			return "Law Rewritten!"
		"SPAWN":
			return "Spawned %s" % String(ev.get("body_id", "unit"))
		"SPAWN_BLOCK":
			return "Spawn Rift Blocked!"
		"SPAWN_TELEGRAPH":
			return "Incoming Rift (%s)" % entity_name(String(ev.get("archetype", "")))
		"INTENT_CANCEL":
			return "Channeling Interrupted!"
		"INTENT_SKIPPED":
			return "Intent Staggered / Skipped"
		"TERRAIN_BUILD":
			return "Timber Wall Built"
		"TERRAIN_BREAK":
			return "Terrain Destroyed!"
		"TERRAIN_DMG":
			return "Terrain Corroded"
		"DEATH":
			return "%s Defeated!" % entity_name(String(ev.get("archetype", "")), String(ev.get("body_id", "Unit")))
		"STATUS":
			var code := String(ev.get("code", ""))
			if code == "RELIC_ABSORB_SPARK":
				return "Lightning Plate Absorbed (+1 Flux)!"
			if code == "RELIC_INSULATE_SPARK":
				return "Lightning Plate Insulated"
			if code == "RELIC_GALVANIC_SHOVE":
				return "Galvanic Chalice: Armor Strip + Spark!"
			return "Status (%s)" % elem.capitalize() if elem != "" else raw_txt
		"MOVE":
			return "Flux Shift" if raw_txt == "靈步" else ""
		_:
			return raw_txt
