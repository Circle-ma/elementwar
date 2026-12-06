class_name EWBoardSkin
extends RefCounted

## ELEMENT WARS - Abstract Swappable 2D Board Skin Interface
## Implement a subclass and call board_view.set_skin(my_skin) to completely replace
## the visual style (pixel art, illustrated sprites, isometric projection, wireframe)
## without modifying core logic, input handling, or HUD controllers.


func get_skin_id() -> String:
	return "abstract"


func render(
	_canvas: CanvasItem,
	_frame: EWPresentationFrame,
	_pack: EWVisualPack,
	_fx: EWBoardFX,
	_font: Font
) -> void:
	pass
