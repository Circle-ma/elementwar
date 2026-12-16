class_name EWVisualPack
extends RefCounted

## ELEMENT WARS - Swappable Art, Asset & Palette Pack Contract (Zero Game Logic)
## Maps pure semantic core keys (visual_key / style_key / terrain / surface / verb)
## to optional Texture2D sprites and fallback schematic colors/glyphs.
##
## Future art migration workflow:
##   1. Incremental: call register_texture("hero.storm_forger", preload("res://assets/...png"))
##      or register_texture_manifest(json_dict). Missing keys fall back to clean schematic vectors.
##   2. Full theme swap: subclass EWVisualPack or swap EWBoardSkin on BoardView via set_skin().

var pack_id: String = "schematic_default"
var minimal_mode: bool = false # True = flat wireframe/blueprint headless mode (no ambient particles/shadows)
var textures: Dictionary = {} # visual_key: String -> Texture2D
var depth_textures: Dictionary = {} # visual_key: String -> Texture2D (sculptural 2.5D height/depth)
var back_depth_textures: Dictionary = {} # visual_key: String -> Texture2D (rear sculptural depth)
var roughness_textures: Dictionary = {} # visual_key: String -> Texture2D (PBR roughness map)
var pack_entries: Dictionary = {} # visual_key: String -> {texture, normal, emission, depth, roughness, back_*, foot_uv, world_height, kind}
var _tex_cache: Dictionary = {} # res_path: String -> Texture2D

var verb_icons: Dictionary = {
	EWTypes.Verb.HEAT: "熱",
	EWTypes.Verb.FROST: "霜",
	EWTypes.Verb.SPARK: "雷",
	EWTypes.Verb.BLIGHT: "蝕",
}

var style_colors: Dictionary = {
	"STRIKE": Color(0.86, 0.72, 0.45),
	"SPARK": Color(0.98, 0.85, 0.25),
	"MAGNET": Color(0.45, 0.78, 1.0),
	"METAL": Color(0.68, 0.74, 0.82),
	"FROST": Color(0.48, 0.88, 0.98),
	"BLIGHT": Color(0.55, 0.92, 0.35),
	"WATER": Color(0.25, 0.65, 0.96),
	"HEAT": Color(1.0, 0.45, 0.20),
	"GUST": Color(0.65, 0.96, 0.82),
	"OIL": Color(0.62, 0.42, 0.22),
}

var hero_fills: Dictionary = {
	"STORM_FORGER": Color(0.16, 0.40, 0.78),
	"FROST_ALCHEMIST": Color(0.12, 0.54, 0.68),
	"PYRO_GALE": Color(0.76, 0.30, 0.14),
}

var hero_accents: Dictionary = {
	"STORM_FORGER": Color(0.55, 0.88, 1.0, 0.34),
	"FROST_ALCHEMIST": Color(0.68, 0.98, 1.0, 0.36),
	"PYRO_GALE": Color(1.0, 0.80, 0.40, 0.34),
}

var prop_styles: Dictionary = {
	"CONDUIT": {"fill": Color(0.14, 0.78, 0.92), "rim": Color(0.86, 0.99, 1.0)},
	"OIL_BARREL": {"fill": Color(0.56, 0.26, 0.10), "rim": Color(0.98, 0.66, 0.28)},
	"WATER_TANK": {"fill": Color(0.14, 0.48, 0.74), "rim": Color(0.62, 0.92, 1.0)},
	"ICE_BLOCK": {"fill": Color(0.58, 0.92, 1.0), "rim": Color(1.0, 1.0, 1.0)},
	"IRON_SPIKE": {"fill": Color(0.46, 0.52, 0.62), "rim": Color(0.85, 0.92, 1.0)},
	"IRON_PILLAR": {"fill": Color(0.42, 0.48, 0.56), "rim": Color(0.78, 0.85, 0.94)},
	"METAL_HUSK": {"fill": Color(0.36, 0.40, 0.48), "rim": Color(0.72, 0.78, 0.86)},
}

var palette: Dictionary = {
	"board_bg": Color(0.075, 0.09, 0.13),
	"frame_temperate": Color(0.42, 0.46, 0.56, 0.85),
	"frame_frost": Color(0.45, 0.80, 0.96, 0.88),
	"frame_arid": Color(0.86, 0.52, 0.28, 0.88),
	"frame_sandbox": Color(0.35, 0.90, 1.0, 0.95),
	"coord_label": Color(0.50, 0.57, 0.68, 0.78),
	"enemy_fill": Color(0.68, 0.16, 0.22),
	"boss_fill": Color(0.48, 0.10, 0.34),
	"selected_ring": Color(1.0, 0.88, 0.42, 0.96),
	"active_enemy_ring": Color(1.0, 0.38, 0.38, 0.96),
	"hover_cursor": Color(1.0, 0.93, 0.62, 0.95),
	"hover_sandbox": Color(0.45, 0.94, 1.0, 0.96),
	"move_fill": Color(0.24, 0.74, 0.98, 0.26),
	"move_border": Color(0.44, 0.88, 1.0, 0.78),
	"flux_shift_fill": Color(0.98, 0.80, 0.28, 0.28),
	"flux_shift_border": Color(1.0, 0.88, 0.36, 0.88),
	"overwatch": Color(1.0, 0.86, 0.32),
	"rewrite_law": Color(0.86, 0.54, 1.0),
	"intent_fill": Color(0.96, 0.22, 0.28, 0.22),
	"intent_line": Color(1.0, 0.36, 0.40, 0.86),
	"intent_cancel_fill": Color(0.32, 0.92, 0.54, 0.30),
	"intent_cancel_line": Color(0.36, 0.96, 0.58, 0.88),
	"hp_hero": Color(0.30, 0.90, 0.54),
	"hp_objective": Color(0.34, 0.90, 0.98),
	"hp_enemy": Color(0.95, 0.30, 0.34),
}


static func create_schematic() -> EWVisualPack:
	return EWVisualPack.new()


static func create_papercraft(manifest_path: String = "res://assets/papercraft/pack_manifest.json") -> EWVisualPack:
	## Handcrafted sunlit 3D Japanese papercraft diorama visual pack.
	var p := EWVisualPack.new()
	p.pack_id = "papercraft_diorama"
	p.palette["board_bg"] = Color(0.92, 0.88, 0.80)
	p.palette["frame_temperate"] = Color(0.84, 0.71, 0.43, 0.92)
	p.palette["frame_frost"] = Color(0.45, 0.78, 0.94, 0.92)
	p.palette["frame_arid"] = Color(0.86, 0.56, 0.30, 0.92)
	p.palette["selected_ring"] = Color(0.96, 0.78, 0.30, 0.98)
	p.palette["intent_fill"] = Color(0.96, 0.18, 0.40, 0.28)
	p.palette["intent_line"] = Color(0.96, 0.18, 0.40, 0.95)
	p.load_pack_manifest(manifest_path)
	return p


static func create_wireframe() -> EWVisualPack:
	## Ultra-minimal neutral headless blueprint pack (flat high-contrast prototyping skin).
	var p := EWVisualPack.new()
	p.pack_id = "headless_wireframe"
	p.minimal_mode = true
	p.palette["board_bg"] = Color(0.06, 0.07, 0.09)
	p.palette["frame_temperate"] = Color(0.55, 0.60, 0.68, 0.9)
	return p


func register_texture(visual_key: String, tex: Texture2D) -> void:
	if visual_key == "":
		return
	if tex == null:
		textures.erase(visual_key)
	else:
		textures[visual_key] = tex


func register_texture_manifest(path_map: Dictionary) -> int:
	## Loads res:// texture paths into visual_key slots; skips missing assets gracefully.
	var loaded := 0
	for raw_k in path_map.keys():
		var vk: String = String(raw_k)
		var res_path: String = String(path_map[raw_k])
		if res_path != "" and ResourceLoader.exists(res_path):
			var res: Resource = load(res_path)
			if res is Texture2D:
				textures[vk] = res as Texture2D
				loaded += 1
	return loaded


func get_texture(visual_key: String) -> Texture2D:
	if textures.has(visual_key):
		return textures[visual_key] as Texture2D
	return null


func _load_tex_cached(res_path: String) -> Texture2D:
	if res_path == "":
		return null
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	if not ResourceLoader.exists(res_path):
		return null
	var res: Resource = load(res_path)
	if res is Texture2D:
		_tex_cache[res_path] = res
		return res as Texture2D
	return null


func load_pack_manifest(res_path: String = "res://assets/papercraft/pack_manifest.json") -> int:
	if not FileAccess.file_exists(res_path):
		return 0
	var f := FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return 0
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return 0
	var raw_entries: Variant = (parsed as Dictionary).get("entries", {})
	if not (raw_entries is Dictionary):
		return 0
	var loaded := 0
	for raw_vk in (raw_entries as Dictionary).keys():
		var vk: String = String(raw_vk)
		var ent_v: Variant = (raw_entries as Dictionary)[raw_vk]
		if not (ent_v is Dictionary):
			continue
		var ent: Dictionary = ent_v
		pack_entries[vk] = ent
		var main_tex := _load_tex_cached(String(ent.get("texture", "")))
		if main_tex != null:
			textures[vk] = main_tex
			loaded += 1
		var depth_tex := _load_tex_cached(String(ent.get("depth", "")))
		if depth_tex != null:
			depth_textures[vk] = depth_tex
		var back_depth_tex := _load_tex_cached(String(ent.get("back_depth", "")))
		if back_depth_tex != null:
			back_depth_textures[vk] = back_depth_tex
		var rough_tex := _load_tex_cached(String(ent.get("roughness", "")))
		if rough_tex != null:
			roughness_textures[vk] = rough_tex
	return loaded


func get_entry(visual_key: String) -> Dictionary:
	return pack_entries.get(visual_key, {}) as Dictionary


func get_unit_texture(visual_key: String, back: bool = false) -> Texture2D:
	var ent := get_entry(visual_key)
	if back and ent.has("back_texture"):
		var bt := _load_tex_cached(String(ent.get("back_texture", "")))
		if bt != null:
			return bt
	return get_texture(visual_key)


func get_normal_texture(visual_key: String, back: bool = false) -> Texture2D:
	var ent := get_entry(visual_key)
	if back and ent.has("back_normal"):
		var bn := _load_tex_cached(String(ent.get("back_normal", "")))
		if bn != null:
			return bn
	return _load_tex_cached(String(ent.get("normal", "")))


func get_emission_texture(visual_key: String, back: bool = false) -> Texture2D:
	var ent := get_entry(visual_key)
	if back and ent.has("back_emission"):
		var be := _load_tex_cached(String(ent.get("back_emission", "")))
		if be != null:
			return be
	return _load_tex_cached(String(ent.get("emission", "")))


func get_depth_texture(visual_key: String, use_back: bool = false) -> Texture2D:
	if use_back:
		if back_depth_textures.has(visual_key):
			return back_depth_textures[visual_key] as Texture2D
		var ent_b := get_entry(visual_key)
		if ent_b.has("back_depth"):
			var bd := _load_tex_cached(String(ent_b.get("back_depth", "")))
			if bd != null:
				back_depth_textures[visual_key] = bd
				return bd
	if depth_textures.has(visual_key):
		return depth_textures[visual_key] as Texture2D
	var ent := get_entry(visual_key)
	var d := _load_tex_cached(String(ent.get("depth", "")))
	if d != null:
		depth_textures[visual_key] = d
	return d


func get_roughness_texture(visual_key: String) -> Texture2D:
	if roughness_textures.has(visual_key):
		return roughness_textures[visual_key] as Texture2D
	var ent := get_entry(visual_key)
	var r := _load_tex_cached(String(ent.get("roughness", "")))
	if r != null:
		roughness_textures[visual_key] = r
	return r


func get_world_height(visual_key: String, fallback_h: float = 1.0) -> float:
	var ent := get_entry(visual_key)
	return float(ent.get("world_height", fallback_h))


func get_loaded_count() -> int:
	return textures.size()


func color(key: String, fallback: Color = Color.WHITE) -> Color:
	return palette.get(key, fallback) as Color


func get_skill_color(skill_id: String) -> Color:
	if not EWTypes.SKILLS.has(skill_id):
		return Color(0.95, 0.76, 0.32)
	var skey: String = String(EWTypes.SKILLS[skill_id].get("style_key", ""))
	return style_colors.get(skey, Color(0.95, 0.76, 0.32)) as Color


func get_verb_icon(verb: int) -> String:
	return String(verb_icons.get(verb, EWTypes.VERB_NAMES.get(verb, "*")))


func get_hero_fill(archetype: String) -> Color:
	return hero_fills.get(archetype, Color(0.20, 0.45, 0.78)) as Color


func get_hero_accent(archetype: String) -> Color:
	return hero_accents.get(archetype, Color(0.65, 0.85, 1.0, 0.30)) as Color


func get_prop_style(archetype: String, is_objective: bool) -> Dictionary:
	if is_objective:
		return prop_styles["CONDUIT"]
	return prop_styles.get(archetype, {"fill": Color(0.42, 0.48, 0.56), "rim": Color(0.78, 0.85, 0.94)}) as Dictionary


static func get_body_visual_key(b: EWState.BodyEntity) -> String:
	if b.faction == EWTypes.Faction.HERO and EWTypes.HEROES.has(b.archetype):
		return String(EWTypes.HEROES[b.archetype].get("visual_key", "hero." + b.archetype.to_lower()))
	if b.faction == EWTypes.Faction.ENEMY and EWTypes.ENEMIES.has(b.archetype):
		return String(EWTypes.ENEMIES[b.archetype].get("visual_key", "enemy." + b.archetype.to_lower()))
	if EWTypes.PROPS.has(b.archetype):
		return String(EWTypes.PROPS[b.archetype].get("visual_key", "prop." + b.archetype.to_lower()))
	return "body." + b.archetype.to_lower()


static func get_terrain_visual_key(t: EWState.TerrainLayer) -> String:
	const K_NAMES := ["pit", "floor", "bridge", "wall"]
	const M_NAMES := ["stone", "wood", "metal"]
	var kn: String = K_NAMES[clampi(t.kind, 0, K_NAMES.size() - 1)]
	if t.kind == EWTypes.TerrainKind.PIT:
		return "terrain.pit"
	var mn: String = M_NAMES[clampi(t.material, 0, M_NAMES.size() - 1)]
	return "terrain.%s.%s.%d" % [kn, mn, t.elevation]


static func get_surface_visual_key(s: EWState.SurfaceLayer) -> String:
	var sn := "water" if s.substance == EWTypes.Substance.WATER else "oil"
	return "surface.%s.%d" % [sn, s.phase]


static func get_air_visual_key(a: EWState.AirLayer) -> String:
	return "air.smoke" if a.kind == EWTypes.AirKind.SMOKE else "air.vapor"
