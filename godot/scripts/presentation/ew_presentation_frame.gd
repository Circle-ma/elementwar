class_name EWPresentationFrame
extends RefCounted

## ELEMENT WARS - Pure Read-Only Board Presentation Snapshot DTO
## Clean boundary between simulation/input (BoardView) and any swappable renderer (2D/Sprite/3D/ASCII).
## Renderers MUST treat every field in this frame as read-only and never invoke EWSim.

var state: EWState = null
var preview_state: EWState = null
var preview_events: Array = []
var preview_cmd_type: String = ""
var preview_valid: bool = false

var secondary_pulse_state: EWState = null
var secondary_pulse_valid: bool = false

var show_pulse_preview: bool = false
var pulse_preview_state: EWState = null
var pulse_preview_events: Array = []
var pulse_preview_valid: bool = false

var intent_now: Array[Dictionary] = []
var intent_after: Array[Dictionary] = []

var selected_hero_id: String = ""
var active_enemy_id: String = "" # Highlighted during Beat 4 stepped #1 -> #N playback
var hovered_tile: Vector2i = Vector2i(-1, -1)
var active_mode: String = "IDLE"
var active_skill_id: String = ""

var reachable_tiles: Dictionary = {}
var smart_reachable_tiles: Dictionary = {}
var smart_flux_tiles: Array[Vector2i] = []
var valid_targets: Array[Vector2i] = []

var drag_origin: Vector2i = Vector2i(-1, -1)
var drag_aimed_dir: int = EWTypes.Dir.NONE

var sandbox_edit_mode: bool = false
var sandbox_brush_label: String = ""

var tutorial_focus_tiles: Array[Vector2i] = []
var tutorial_focus_label: String = ""
var tutorial_arrow_from: Vector2i = Vector2i(-1, -1)
var tutorial_arrow_to: Vector2i = Vector2i(-1, -1)

var board_origin: Vector2 = Vector2.ZERO
var tile_size: float = 72.0
var view_size: Vector2 = Vector2.ZERO
var anim_time: float = 0.0
var skin: EWBoardSkin = null


func tile_rect(c: Vector2i) -> Rect2:
	if skin != null:
		return skin.tile_to_rect(c, board_origin, tile_size)
	return Rect2(board_origin + Vector2(float(c.x) * tile_size, float(c.y) * tile_size), Vector2(tile_size, tile_size))


func tile_center(c: Vector2i) -> Vector2:
	if skin != null:
		return skin.tile_to_center(c, board_origin, tile_size)
	return board_origin + Vector2((float(c.x) + 0.5) * tile_size, (float(c.y) + 0.5) * tile_size)


func tile_polygon(c: Vector2i) -> PackedVector2Array:
	if skin != null:
		return skin.tile_to_polygon(c, board_origin, tile_size)
	var r := tile_rect(c)
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func neighbor_elev(p: Vector2i, offset: Vector2i) -> int:
	var np := p + offset
	if state == null or not state.in_bounds(np):
		return 1
	return state.cell_at(np).terrain.elevation
