class_name SandboxPanel
extends PanelContainer

## ELEMENT WARS v5 - Developer Sandbox Studio Panel
## Brushes (Terrain/Surface/Air/Units/Spawn Portals),
## Sequence Rank & Relic Builder (declarative!), Live EWConfig Tuning, & 6-Axis Diversity Bench.

signal state_modified()
signal toggle_playtest_requested(enter_playtest: bool)
signal level_loaded(new_state: EWState)
signal custom_levels_changed()
signal brush_changed(brush_label: String)
signal request_log(bbcode: String)

var state: EWState = null
var is_editing: bool = true

var active_brush: Dictionary = {"cat": "TERRAIN", "id": "FLOOR_HIGH", "label": "高地石(2)"}
var brush_buttons: Dictionary = {}
var param_spinboxes: Dictionary = {}

var btn_playtest: Button
var lbl_mode_banner: Label
var opt_wind: OptionButton
var spin_flux: SpinBox
var opt_seq: OptionButton
var opt_ambient: OptionButton
var opt_relic_hero: OptionButton
var relic_checks: Dictionary = {}

var edit_title: LineEdit
var edit_filename: LineEdit
var opt_saved_levels: OptionButton
var lbl_bench_out: RichTextLabel
var _syncing_ui: bool = false

const TERRAIN_BRUSHES: Array[Dictionary] = [
	{"cat": "TERRAIN", "id": "FLOOR_LOW",  "label": "低地石(1)"},
	{"cat": "TERRAIN", "id": "FLOOR_HIGH", "label": "高地石(2)"},
	{"cat": "TERRAIN", "id": "WOOD_HIGH",  "label": "木高台(2)"},
	{"cat": "TERRAIN", "id": "METAL_FLOOR","label": "導電鐵地"},
	{"cat": "TERRAIN", "id": "BRIDGE",     "label": "木橋(耐2)"},
	{"cat": "TERRAIN", "id": "WALL",       "label": "石牆"},
	{"cat": "TERRAIN", "id": "WOOD_WALL",  "label": "木柵(耐2)"},
	{"cat": "TERRAIN", "id": "PIT",        "label": "深淵"},
	{"cat": "TERRAIN", "id": "WATER_SRC",  "label": "水源閥"},
]

const MATTER_BRUSHES: Array[Dictionary] = [
	{"cat": "SURFACE", "id": "WATER",      "label": "積水"},
	{"cat": "SURFACE", "id": "WATER_SPK",  "label": "電水⚡"},
	{"cat": "SURFACE", "id": "WATER_BLT",  "label": "毒水☣"},
	{"cat": "SURFACE", "id": "ICE",        "label": "冰面"},
	{"cat": "SURFACE", "id": "ICE_SPK",    "label": "封雷冰"},
	{"cat": "SURFACE", "id": "OIL",        "label": "油面"},
	{"cat": "SURFACE", "id": "WAX",        "label": "凝脂(黏)"},
	{"cat": "SURFACE", "id": "BLAZE",      "label": "烈焰"},
	{"cat": "AIR",     "id": "VAPOR",      "label": "水霧"},
	{"cat": "AIR",     "id": "VAPOR_SPK",  "label": "雷霧"},
	{"cat": "AIR",     "id": "VAPOR_BLT",  "label": "瘴霧"},
	{"cat": "AIR",     "id": "SMOKE",      "label": "炭煙(爆)"},
	{"cat": "MATTER",  "id": "CLEAR_SA",   "label": "清空表/空"},
]

const UNIT_BRUSHES: Array[Dictionary] = [
	{"cat": "BODY", "id": "hero_kael",     "label": "英雄·卡爾"},
	{"cat": "BODY", "id": "hero_vela",     "label": "英雄·維拉"},
	{"cat": "BODY", "id": "hero_sol",      "label": "英雄·索爾"},
	{"cat": "BODY", "id": "IRON_KNIGHT",   "label": "敵·重騎士"},
	{"cat": "BODY", "id": "ARSONIST",      "label": "敵·縱火徒"},
	{"cat": "BODY", "id": "SNIPER",        "label": "敵·狙擊手"},
	{"cat": "BODY", "id": "STORM_HOUND",   "label": "敵·蓄雷犬"},
	{"cat": "BODY", "id": "GALE_PRIEST",   "label": "敵·馭風祭司"},
	{"cat": "BODY", "id": "TIMBER_WARDEN", "label": "敵·築牆者"},
	{"cat": "BODY", "id": "BOSS_FURNACE",  "label": "王·磁爐王"},
	{"cat": "BODY", "id": "CONDUIT",       "label": "物·水晶導管"},
	{"cat": "BODY", "id": "IRON_PILLAR",   "label": "物·鑄鐵柱"},
	{"cat": "BODY", "id": "OIL_BARREL",    "label": "物·火油桶"},
	{"cat": "BODY", "id": "WATER_TANK",    "label": "物·蓄水缸"},
	{"cat": "BODY", "id": "ICE_BLOCK",     "label": "物·冰塊"},
	{"cat": "BODY", "id": "IRON_SPIKE",    "label": "物·鐵楔"},
	{"cat": "BODY", "id": "SPAWN_ARSON",   "label": "裂隙·縱火"},
	{"cat": "BODY", "id": "SPAWN_HOUND",   "label": "裂隙·獵犬"},
	{"cat": "BODY", "id": "ERASE_BODY",    "label": "移除單位/裂隙"},
]


func _ready() -> void:
	custom_minimum_size = Vector2(330, 0)
	clip_contents = true
	_build_ui()
	_select_brush(TERRAIN_BRUSHES[1])


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	root.add_child(hdr)

	lbl_mode_banner = Label.new()
	lbl_mode_banner.text = "✎ 沙盒編輯中"
	lbl_mode_banner.add_theme_font_size_override("font_size", EWTheme.FONT_BODY)
	lbl_mode_banner.add_theme_color_override("font_color", EWTheme.COLOR_ACCENT_CYAN)
	EWTheme.configure_clipped_label(lbl_mode_banner, true)
	hdr.add_child(lbl_mode_banner)

	btn_playtest = Button.new()
	btn_playtest.text = "▶ 進入實戰測試"
	btn_playtest.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	btn_playtest.pressed.connect(func() -> void:
		toggle_playtest_requested.emit(is_editing)
	)
	hdr.add_child(btn_playtest)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)

	tabs.add_child(_build_brush_tab())
	tabs.add_child(_build_tuning_tab())
	tabs.add_child(_build_io_bench_tab())


func _build_brush_tab() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = "畫筆佈局"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)

	var tip := Label.new()
	tip.text = "左鍵點/拖曳繪製，右鍵擦除。放既有英雄將移動位置。"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 11)
	tip.add_theme_color_override("font_color", Color(0.68, 0.78, 0.88))
	v.add_child(tip)

	_add_brush_group(v, "地形層 (Terrain)", TERRAIN_BRUSHES, 3)
	_add_brush_group(v, "表面與空域層 (Surface / Air)", MATTER_BRUSHES, 3)
	_add_brush_group(v, "角色與物件 (Body)", UNIT_BRUSHES, 3)

	v.add_child(HSeparator.new())
	var env_lbl := Label.new()
	env_lbl.text = "全局環境與序列設定"
	env_lbl.add_theme_font_size_override("font_size", 12)
	env_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.46))
	v.add_child(env_lbl)

	var env_grid := GridContainer.new()
	env_grid.columns = 2
	env_grid.add_theme_constant_override("h_separation", 8)
	env_grid.add_theme_constant_override("v_separation", 4)
	v.add_child(env_grid)

	env_grid.add_child(_mini_label("戰場風向"))
	opt_wind = OptionButton.new()
	EWTheme.configure_bounded_option(opt_wind, 120.0)
	opt_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for d in [EWTypes.Dir.NONE, EWTypes.Dir.N, EWTypes.Dir.E, EWTypes.Dir.S, EWTypes.Dir.W]:
		opt_wind.add_item(EWTypes.DIR_NAMES[d], d + 10)
	opt_wind.item_selected.connect(func(idx: int) -> void:
		if _syncing_ui or state == null: return
		state.wind = opt_wind.get_item_id(idx) - 10
		state_modified.emit()
	)
	env_grid.add_child(opt_wind)

	env_grid.add_child(_mini_label("初始靈能 (Flux)"))
	spin_flux = SpinBox.new()
	spin_flux.min_value = 0; spin_flux.max_value = 6
	spin_flux.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin_flux.value_changed.connect(func(val: float) -> void:
		if _syncing_ui or state == null: return
		state.flux = clampi(int(val), 0, state.config.max_flux)
		state_modified.emit()
	)
	env_grid.add_child(spin_flux)

	env_grid.add_child(_mini_label("小隊序列等級"))
	opt_seq = OptionButton.new()
	EWTheme.configure_bounded_option(opt_seq, 120.0)
	opt_seq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_seq.add_item("序列 9 (基礎五元)", 9)
	opt_seq.add_item("序列 8 (塑形增幅)", 8)
	opt_seq.add_item("序列 7 (延時符)", 7)
	opt_seq.add_item("序列 6 (物質轉律)", 6)
	opt_seq.item_selected.connect(func(idx: int) -> void:
		if _syncing_ui or state == null: return
		state.sequence_rank = opt_seq.get_item_id(idx)
		state_modified.emit()
	)
	env_grid.add_child(opt_seq)

	env_grid.add_child(_mini_label("氣候環境"))
	opt_ambient = OptionButton.new()
	EWTheme.configure_bounded_option(opt_ambient, 120.0)
	opt_ambient.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_ambient.add_item("%s (冰3脈衝融)" % String(EWTypes.BIOME_NAMES[EWTypes.AmbientTemp.TEMPERATE]), EWTypes.AmbientTemp.TEMPERATE)
	opt_ambient.add_item(String(EWTypes.BIOME_NAMES[EWTypes.AmbientTemp.FROST]), EWTypes.AmbientTemp.FROST)
	opt_ambient.add_item(String(EWTypes.BIOME_NAMES[EWTypes.AmbientTemp.ARID]), EWTypes.AmbientTemp.ARID)
	opt_ambient.item_selected.connect(func(idx: int) -> void:
		if _syncing_ui or state == null: return
		state.ambient_temp = opt_ambient.get_item_id(idx)
		state_modified.emit()
	)
	env_grid.add_child(opt_ambient)

	v.add_child(HSeparator.new())
	var rel_h := HBoxContainer.new()
	v.add_child(rel_h)
	rel_h.add_child(_mini_label("英雄封印物："))
	opt_relic_hero = OptionButton.new()
	EWTheme.configure_bounded_option(opt_relic_hero, 110.0)
	opt_relic_hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_relic_hero.item_selected.connect(func(_i: int) -> void: _sync_relic_checkboxes())
	rel_h.add_child(opt_relic_hero)

	var rel_grid := GridContainer.new()
	rel_grid.columns = 2
	v.add_child(rel_grid)
	for rid in EWTypes.RELICS.keys():
		var cb := CheckBox.new()
		cb.text = EWTypes.RELICS[rid]["short"]
		cb.tooltip_text = EWTypes.RELICS[rid]["desc"]
		cb.add_theme_font_size_override("font_size", 11)
		cb.toggled.connect(func(on: bool) -> void: _on_relic_toggled(rid, on))
		relic_checks[rid] = cb
		rel_grid.add_child(cb)

	var util_h := HBoxContainer.new()
	util_h.add_theme_constant_override("separation", 6)
	v.add_child(util_h)
	var btn_reai := Button.new()
	btn_reai.text = "重算敵方預告"
	btn_reai.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_reai.pressed.connect(func() -> void:
		if state == null: return
		EWAI.generate_telegraphs(state)
		state.beat = EWTypes.Beat.PLAYER
		request_log.emit("[color=#66d9ff]✎ 已依目前佈局重算 AI 預告[/color]")
		state_modified.emit()
	)
	util_h.add_child(btn_reai)

	var btn_clear := Button.new()
	btn_clear.text = "清空棋盤 8×8"
	btn_clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_clear.pressed.connect(func() -> void:
		if state == null: return
		var cfg := state.config.clone()
		state.init_empty(8, 8)
		state.config = cfg
		state.scenario_id = "sandbox_blank"
		state.scenario_title = "空白沙盒 8×8"
		state.objective_text = "殲滅全部敵人"
		state.hint_text = "用右側畫筆自由佈置地形、物質與角色，按『進入實戰測試』即刻驗證！"
		state.require_objective_alive = false
		state.max_rounds = 0
		state.sequence_rank = 6
		state.game_status = "PLAYING"
		state.beat = EWTypes.Beat.PLAYER
		state.add_body(EWSerializer.create_preset_body("hero_kael", Vector2i(1, 4)))
		state.add_body(EWSerializer.create_preset_body("hero_vela", Vector2i(1, 5)))
		state.add_body(EWSerializer.create_preset_body("hero_sol", Vector2i(1, 6)))
		state_modified.emit()
	)
	util_h.add_child(btn_clear)
	return sc


func _build_tuning_tab() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = "即時調參"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)
	sc.add_child(v)

	var hdr_h := HBoxContainer.new()
	v.add_child(hdr_h)
	var tip := _mini_label("即時生效（懸停預演與 AI 評測立即同步）")
	EWTheme.configure_clipped_label(tip, true)
	hdr_h.add_child(tip)
	var btn_def := Button.new()
	btn_def.text = "還原預設"
	btn_def.pressed.connect(func() -> void:
		if state == null: return
		state.config = EWConfig.new()
		state.flux = mini(state.flux, state.config.max_flux)
		sync_from_state(state, is_editing)
		request_log.emit("[color=#f2cf66]✎ 參數已還原預設值[/color]")
		state_modified.emit()
	)
	hdr_h.add_child(btn_def)

	var last_cat := ""
	for spec in EWConfig.PARAM_SPECS:
		var cat: String = spec["cat"]
		if cat != last_cat:
			last_cat = cat
			v.add_child(HSeparator.new())
			var cl := Label.new()
			cl.text = cat
			cl.add_theme_font_size_override("font_size", 12)
			cl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.46))
			v.add_child(cl)
		var row := HBoxContainer.new()
		v.add_child(row)
		var lb := _mini_label(spec["label"])
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lb)
		var sp := SpinBox.new()
		sp.min_value = int(spec["min"])
		sp.max_value = int(spec["max"])
		sp.custom_minimum_size = Vector2(78, 0)
		var key: String = spec["key"]
		sp.value_changed.connect(func(val: float) -> void:
			if _syncing_ui or state == null: return
			state.config.set(key, int(val))
			if key == "max_flux":
				state.flux = mini(state.flux, state.config.max_flux)
			state_modified.emit()
		)
		param_spinboxes[key] = sp
		row.add_child(sp)
	return sc


func _build_io_bench_tab() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = "關卡與評測"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)

	v.add_child(_mini_label("關卡標題："))
	edit_title = LineEdit.new()
	edit_title.placeholder_text = "例如：斷橋引雷試煉"
	edit_title.text_changed.connect(func(t: String) -> void:
		if not _syncing_ui and state != null:
			state.scenario_title = t
	)
	v.add_child(edit_title)

	v.add_child(_mini_label("檔案名稱 (儲存至 res://levels/*.json)："))
	var fn_h := HBoxContainer.new()
	v.add_child(fn_h)
	edit_filename = LineEdit.new()
	edit_filename.text = "custom_level"
	edit_filename.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fn_h.add_child(edit_filename)
	var btn_save := Button.new()
	btn_save.text = "儲存 JSON"
	btn_save.pressed.connect(_on_save_json)
	fn_h.add_child(btn_save)

	var ld_h := HBoxContainer.new()
	v.add_child(ld_h)
	opt_saved_levels = OptionButton.new()
	EWTheme.configure_bounded_option(opt_saved_levels, 120.0)
	opt_saved_levels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ld_h.add_child(opt_saved_levels)
	var btn_load := Button.new()
	btn_load.text = "載入"
	btn_load.pressed.connect(_on_load_selected_json)
	ld_h.add_child(btn_load)

	var cb_h := HBoxContainer.new()
	cb_h.add_theme_constant_override("separation", 6)
	v.add_child(cb_h)
	var btn_copy := Button.new()
	btn_copy.text = "複製 JSON"
	btn_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_copy.pressed.connect(func() -> void:
		if state == null: return
		DisplayServer.clipboard_set(EWSerializer.to_json_string(state, false))
		request_log.emit("[color=#5ce68a]✓ 已複製目前關卡 JSON 至剪貼簿[/color]")
	)
	cb_h.add_child(btn_copy)

	var btn_paste := Button.new()
	btn_paste.text = "剪貼簿匯入 JSON"
	btn_paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_paste.pressed.connect(func() -> void:
		var txt := DisplayServer.clipboard_get()
		var res := EWSerializer.from_json_string(txt, true)
		if res["valid"]:
			request_log.emit("[color=#5ce68a]✓ 成功從剪貼簿匯入關卡！[/color]")
			level_loaded.emit(res["state"])
		else:
			request_log.emit("[color=#ef6060]匯入失敗：%s[/color]" % "; ".join(res["errors"]))
	)
	cb_h.add_child(btn_paste)

	v.add_child(HSeparator.new())
	var btn_bench := Button.new()
	btn_bench.text = "🤖 一鍵 AI 試跑評測 (直打流 vs 系統流)"
	btn_bench.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	btn_bench.pressed.connect(_on_run_ai_bench)
	v.add_child(btn_bench)

	lbl_bench_out = RichTextLabel.new()
	lbl_bench_out.bbcode_enabled = true
	lbl_bench_out.fit_content = true
	lbl_bench_out.custom_minimum_size = Vector2(0, 180)
	lbl_bench_out.add_theme_font_size_override("normal_font_size", 12)
	lbl_bench_out.text = "[color=#7b889c]點擊上方按鈕，直接用目前地圖佈局與調參數值自動對戰並輸出平衡與多樣性遙測。[/color]"
	v.add_child(lbl_bench_out)

	refresh_saved_levels()
	return sc


func _add_brush_group(parent: VBoxContainer, title: String, brushes: Array[Dictionary], cols: int) -> void:
	var lb := Label.new()
	lb.text = title
	lb.add_theme_font_size_override("font_size", 12)
	lb.add_theme_color_override("font_color", Color(0.95, 0.82, 0.46))
	parent.add_child(lb)
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	parent.add_child(g)
	for br in brushes:
		var btn := Button.new()
		btn.text = br["label"]
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_theme_font_size_override("font_size", EWTheme.FONT_MICRO)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key := "%s:%s" % [br["cat"], br["id"]]
		brush_buttons[key] = btn
		btn.pressed.connect(func() -> void: _select_brush(br))
		g.add_child(btn)


func _select_brush(br: Dictionary) -> void:
	active_brush = br
	var sel_key := "%s:%s" % [br["cat"], br["id"]]
	for k in brush_buttons.keys():
		var b: Button = brush_buttons[k]
		if k == sel_key:
			b.add_theme_color_override("font_color", Color(1.0, 0.90, 0.35))
		else:
			b.remove_theme_color_override("font_color")
	brush_changed.emit(br["label"])


func _mini_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95))
	return l


func sync_from_state(st: EWState, editing: bool) -> void:
	state = st
	is_editing = editing
	_syncing_ui = true

	lbl_mode_banner.text = "✎ 沙盒編輯中" if is_editing else "▶ 實戰試玩中 (可即時調參)"
	lbl_mode_banner.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0) if is_editing else Color(0.45, 0.95, 0.58))
	btn_playtest.text = "▶ 進入實戰測試" if is_editing else "✎ 返回沙盒編輯"

	if state != null:
		for i in range(opt_wind.item_count):
			if opt_wind.get_item_id(i) - 10 == state.wind:
				opt_wind.select(i)
				break
		spin_flux.max_value = state.config.max_flux
		spin_flux.value = state.flux
		for i in range(opt_seq.item_count):
			if opt_seq.get_item_id(i) == state.sequence_rank:
				opt_seq.select(i)
				break
		for i in range(opt_ambient.item_count):
			if opt_ambient.get_item_id(i) == state.ambient_temp:
				opt_ambient.select(i)
				break
		edit_title.text = state.scenario_title

		for k in param_spinboxes.keys():
			param_spinboxes[k].value = int(state.config.get(k))

		var prev_hid := ""
		if opt_relic_hero.selected >= 0 and opt_relic_hero.item_count > 0:
			prev_hid = String(opt_relic_hero.get_item_metadata(opt_relic_hero.selected))
		opt_relic_hero.clear()
		var sel_idx := 0
		var heroes := state.get_heroes()
		for i in range(heroes.size()):
			opt_relic_hero.add_item(heroes[i].display_name)
			opt_relic_hero.set_item_metadata(i, heroes[i].id)
			if heroes[i].id == prev_hid:
				sel_idx = i
		if opt_relic_hero.item_count > 0:
			opt_relic_hero.select(sel_idx)
		_sync_relic_checkboxes()

	_syncing_ui = false


func _sync_relic_checkboxes() -> void:
	var old_sync := _syncing_ui
	_syncing_ui = true
	var h: EWState.BodyEntity = _get_selected_relic_hero()
	for rid in relic_checks.keys():
		var cb: CheckBox = relic_checks[rid]
		cb.disabled = (h == null)
		cb.button_pressed = (h != null and h.relic_ids.has(rid))
	_syncing_ui = old_sync


func _get_selected_relic_hero() -> EWState.BodyEntity:
	if state == null or opt_relic_hero.item_count == 0 or opt_relic_hero.selected < 0:
		return null
	var hid := String(opt_relic_hero.get_item_metadata(opt_relic_hero.selected))
	return state.bodies.get(hid, null)


func _on_relic_toggled(rid: String, on: bool) -> void:
	if _syncing_ui: return
	var h := _get_selected_relic_hero()
	if h == null or not EWTypes.RELICS.has(rid): return
	var abonus: int = int(EWTypes.RELICS[rid].get("armor_bonus", 0))
	if on and not h.relic_ids.has(rid):
		h.relic_ids.append(rid)
		if abonus > 0:
			h.armor = mini(state.config.max_armor, h.armor + abonus)
	elif not on and h.relic_ids.has(rid):
		h.relic_ids.erase(rid)
		if abonus > 0:
			h.armor = maxi(0, h.armor - abonus)
	state_modified.emit()


func apply_brush(coord: Vector2i, mouse_button: int) -> bool:
	if state == null or not state.in_bounds(coord) or not is_editing:
		return false
	var c := state.cell_at(coord)

	if mouse_button == MOUSE_BUTTON_RIGHT:
		var removed_sp := false
		for idx in range(state.pending_spawns.size() - 1, -1, -1):
			if state.pending_spawns[idx].pos == coord:
				state.pending_spawns.remove_at(idx)
				removed_sp = true
		if c.body_id != "":
			state.remove_body(c.body_id)
		elif state.overwatch_traps.has(coord):
			state.overwatch_traps.erase(coord)
		elif removed_sp:
			pass
		elif c.air != null:
			c.air = null
		elif c.surface != null:
			c.surface = null
		else:
			c.terrain = EWState.TerrainLayer.new()
		state_modified.emit()
		return true

	var cat: String = active_brush["cat"]
	var bid: String = active_brush["id"]

	match cat:
		"TERRAIN":
			var t := EWState.TerrainLayer.new()
			match bid:
				"FLOOR_LOW":   t.kind = EWTypes.TerrainKind.FLOOR; t.elevation = 1; t.material = EWTypes.TerrainMaterial.STONE
				"FLOOR_HIGH":  t.kind = EWTypes.TerrainKind.FLOOR; t.elevation = 2; t.material = EWTypes.TerrainMaterial.STONE
				"WOOD_HIGH":   t.kind = EWTypes.TerrainKind.FLOOR; t.elevation = 2; t.material = EWTypes.TerrainMaterial.WOOD; t.durability = 2
				"METAL_FLOOR": t.kind = EWTypes.TerrainKind.FLOOR; t.elevation = 1; t.material = EWTypes.TerrainMaterial.METAL
				"BRIDGE":      t.kind = EWTypes.TerrainKind.BRIDGE; t.elevation = 1; t.material = EWTypes.TerrainMaterial.WOOD; t.durability = 2
				"WALL":
					t.kind = EWTypes.TerrainKind.WALL; t.elevation = 2; t.material = EWTypes.TerrainMaterial.STONE
					if c.body_id != "": state.remove_body(c.body_id)
					c.surface = null; c.air = null; state.overwatch_traps.erase(coord)
				"WOOD_WALL":
					t.kind = EWTypes.TerrainKind.WALL; t.elevation = 2; t.material = EWTypes.TerrainMaterial.WOOD; t.durability = 2
					if c.body_id != "": state.remove_body(c.body_id)
					c.surface = null; c.air = null; state.overwatch_traps.erase(coord)
				"PIT":
					t.kind = EWTypes.TerrainKind.PIT; t.elevation = 0
					if c.body_id != "": state.remove_body(c.body_id)
					c.surface = null; state.overwatch_traps.erase(coord)
				"WATER_SRC":
					t.kind = EWTypes.TerrainKind.FLOOR; t.elevation = 2; t.is_water_source = true
					var ws := EWState.SurfaceLayer.new(); ws.substance = EWTypes.Substance.WATER; ws.phase = 0
					c.surface = ws
			c.terrain = t

		"SURFACE":
			if c.terrain.kind == EWTypes.TerrainKind.WALL or c.terrain.kind == EWTypes.TerrainKind.PIT:
				return false
			var s := EWState.SurfaceLayer.new()
			match bid:
				"WATER":     s.substance = EWTypes.Substance.WATER; s.phase = 0
				"WATER_SPK": s.substance = EWTypes.Substance.WATER; s.phase = 0; s.spark = 1
				"WATER_BLT": s.substance = EWTypes.Substance.WATER; s.phase = 0; s.blight = 1
				"ICE":       s.substance = EWTypes.Substance.WATER; s.phase = -1; s.ice_decay_pulses = state.config.ice_decay_pulses
				"ICE_SPK":   s.substance = EWTypes.Substance.WATER; s.phase = -1; s.spark = 1; s.ice_decay_pulses = state.config.ice_decay_pulses
				"OIL":       s.substance = EWTypes.Substance.OIL; s.phase = 0
				"WAX":       s.substance = EWTypes.Substance.OIL; s.phase = -1
				"BLAZE":     s.substance = EWTypes.Substance.OIL; s.phase = 1; s.fuel = state.config.blaze_fuel
			c.surface = s

		"AIR":
			if c.terrain.kind == EWTypes.TerrainKind.WALL:
				return false
			var a := EWState.AirLayer.new()
			match bid:
				"VAPOR":     a.kind = EWTypes.AirKind.VAPOR; a.lifespan = state.config.vapor_lifespan
				"VAPOR_SPK": a.kind = EWTypes.AirKind.VAPOR; a.spark = 1; a.lifespan = state.config.vapor_lifespan
				"VAPOR_BLT": a.kind = EWTypes.AirKind.VAPOR; a.blight = 1; a.lifespan = state.config.vapor_lifespan
				"SMOKE":     a.kind = EWTypes.AirKind.SMOKE; a.lifespan = state.config.smoke_lifespan
			c.air = a

		"MATTER":
			if bid == "CLEAR_SA":
				c.surface = null; c.air = null

		"BODY":
			if bid == "ERASE_BODY":
				if c.body_id != "": state.remove_body(c.body_id)
				for idx in range(state.pending_spawns.size() - 1, -1, -1):
					if state.pending_spawns[idx].pos == coord:
						state.pending_spawns.remove_at(idx)
			elif bid == "SPAWN_ARSON" or bid == "SPAWN_HOUND":
				_apply_spawn_brush(coord, bid)
			elif c.terrain.kind != EWTypes.TerrainKind.WALL and c.terrain.kind != EWTypes.TerrainKind.PIT:
				if c.body_id != "":
					state.remove_body(c.body_id)
				if bid in ["hero_kael", "hero_vela", "hero_sol"] and state.bodies.has(bid):
					state.move_body_coord(state.bodies[bid], coord)
				else:
					var unique_id := ""
					if not (bid in ["hero_kael", "hero_vela", "hero_sol", "BOSS_FURNACE", "CONDUIT"]):
						unique_id = "%s_%d_%d" % [bid.to_lower(), coord.x, coord.y]
					var nb := EWSerializer.create_preset_body(bid, coord, unique_id)
					if nb != null:
						if state.bodies.has(nb.id):
							state.remove_body(nb.id)
						state.add_body(nb)
						if nb.is_objective:
							state.require_objective_alive = true
			else:
				return false

	state.game_status = "PLAYING"
	state_modified.emit()
	return true


func _apply_spawn_brush(coord: Vector2i, bid: String) -> bool:
	var c := state.cell_at(coord)
	if c.terrain.kind == EWTypes.TerrainKind.WALL or c.terrain.kind == EWTypes.TerrainKind.PIT:
		return false
	for idx in range(state.pending_spawns.size() - 1, -1, -1):
		if state.pending_spawns[idx].pos == coord:
			state.pending_spawns.remove_at(idx)
	var sp := EWState.SpawnTelegraph.new()
	sp.pos = coord
	sp.archetype = "ARSONIST" if bid == "SPAWN_ARSON" else "STORM_HOUND"
	sp.id = "sb_%s_%d_%d" % [sp.archetype.to_lower(), coord.x, coord.y]
	sp.rounds_until = 1
	state.pending_spawns.append(sp)
	return true


func refresh_saved_levels() -> void:
	opt_saved_levels.clear()
	var list := EWSerializer.list_custom_levels()
	for i in range(list.size()):
		opt_saved_levels.add_item("%s (%s)" % [list[i]["title"], list[i]["filename"]])
		opt_saved_levels.set_item_metadata(i, list[i]["path"])
	if opt_saved_levels.item_count == 0:
		opt_saved_levels.add_item("(尚無自訂關卡)")


func _on_save_json() -> void:
	if state == null: return
	var raw := edit_filename.text.strip_edges().replace(" ", "_")
	if raw == "": raw = "custom_level"
	if not raw.ends_with(".json"): raw += ".json"
	state.scenario_id = raw.get_basename()
	if edit_title.text.strip_edges() != "":
		state.scenario_title = edit_title.text.strip_edges()
	var path := EWSerializer.LEVELS_DIR.path_join(raw)
	var res := EWSerializer.save_json(state, path, false)
	if res["ok"]:
		refresh_saved_levels()
		custom_levels_changed.emit()
		request_log.emit("[color=#5ce68a]✓ 已儲存至 %s[/color]" % path)
	else:
		request_log.emit("[color=#ef6060]儲存失敗：%s[/color]" % res["error"])


func _on_load_selected_json() -> void:
	if opt_saved_levels.selected < 0: return
	var meta = opt_saved_levels.get_item_metadata(opt_saved_levels.selected)
	if meta == null or String(meta) == "": return
	var res := EWSerializer.load_json(String(meta), true)
	if res["valid"]:
		edit_filename.text = String(meta).get_file().get_basename()
		request_log.emit("[color=#5ce68a]✓ 已載入關卡 %s[/color]" % String(meta))
		level_loaded.emit(res["state"])
	else:
		request_log.emit("[color=#ef6060]載入失敗：%s[/color]" % "; ".join(res["errors"]))


func _on_run_ai_bench() -> void:
	if state == null: return
	if state.get_heroes().is_empty() or state.get_enemies().is_empty():
		lbl_bench_out.text = "[color=#ef6060]需要至少 1 名英雄與 1 名敵人才能進行 AI 試跑評測。[/color]"
		return
	var test_st := state.clone()
	test_st.game_status = "PLAYING"
	test_st.round = 1
	test_st.beat = EWTypes.Beat.PLAYER
	if test_st.intents.is_empty():
		EWAI.generate_telegraphs(test_st)

	var cmp := EWBot.compare_policies(test_st, 8)
	var n: Dictionary = cmp["naive"]
	var s: Dictionary = cmp["systemic"]
	var pass_str := "[color=#5ce68a]PASS ✓ (系統流勝出)[/color]" if cmp["anti_rube_goldberg_pass"] else "[color=#ffae42]WARN (直打流過強或系統難度過高)[/color]"
	var lines: PackedStringArray = [
		"[b]=== 即時平衡與多樣性遙測 ===[/b]",
		"反魯布·戈德堡：%s" % pass_str,
		"環境槓桿傷害：[color=#ffe45c]%.1f%%[/color] | 多樣性：%d 軸 (主軸 %s %.1f%%)" % [
			float(cmp["env_damage_pct"]), int(cmp["distinct_families"]),
			String(cmp["dominant_family"]), float(cmp["dominant_pct"])
		],
		"",
		"[color=#ff8888][無腦直打流][/color] %s (%d輪, 英雄餘HP %d, 餘敵 %d)" % [n["status"], n["rounds"], n["hero_hp_left"], n["enemies_left"]],
		"[color=#66e0ff][系統戰術流][/color] %s (%d輪, 英雄餘HP %d, 餘敵 %d)" % [s["status"], s["rounds"], s["hero_hp_left"], s["enemies_left"]],
		"  反應數: %d | 化解預告: %d | 地形殺: %d | 獲得靈能: %d" % [s["reactions"], s["intents_cancelled"], s["pit_kills"], s["flux_earned"]],
	]
	if not s["chains"].is_empty():
		lines.append("  湧現招式: [color=#ffe45c]%s[/color]" % ", ".join(s["chains"].slice(0, 6)))
	lbl_bench_out.text = "\n".join(lines)
	var log_msg := "[color=#ffe45c]🤖 AI 評測：系統流 %s (%d輪)，主軸 %s %.1f%%[/color]" % [
		s["status"], s["rounds"], String(cmp["dominant_family"]), float(cmp["dominant_pct"])
	]
	request_log.emit(log_msg)
