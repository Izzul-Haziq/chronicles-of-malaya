@tool
class_name DropZone
extends Control
## A drop target. Place and resize it directly in the editor.
##
## Give it a [member zone_id]; [DropItem] nodes list the ids they accept, so one
## item can be accepted by several zones.


## Id used by [DropItem.accepted_zone_ids] to match items to this zone.
@export var zone_id: String = "":
	set(value):
		zone_id = value
		queue_redraw()

## Optional faint text shown inside the zone (e.g. a hint). Empty hides it.
@export var hint_text: String = "":
	set(value):
		hint_text = value
		_sync_hint()

## Draw the authoring outline while the game runs. Outlines are always drawn in
## the editor so you can see and resize the zone.
@export var show_outline := false:
	set(value):
		show_outline = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sync_hint()
	queue_redraw()


func _sync_hint() -> void:
	var hint := get_node_or_null("Hint") as Label
	if hint == null:
		return
	hint.text = hint_text
	hint.visible = hint_text != ""


func _draw() -> void:
	if not (show_outline or Engine.is_editor_hint()):
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.35, 0.35, 0.85), false, 2.0)
	if zone_id != "":
		draw_string(
			ThemeDB.fallback_font, Vector2(3, -5), zone_id,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.4, 0.4)
		)
