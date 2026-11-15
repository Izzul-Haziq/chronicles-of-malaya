@tool
class_name DropItem
extends PanelContainer
## A draggable label. Place it where it should start (the "word bank") in the
## editor, set its [member text], and list the zone ids that accept it.
##
## [member accepted_zone_ids] may hold more than one id, so a single label can be
## dropped onto any of several zones.

## Text shown on the chip. Ignored when [member texture] is set.
@export_multiline var text: String = "":
	set(value):
		text = value
		_sync()

## Optional image instead of text.
@export var texture: Texture2D:
	set(value):
		texture = value
		_sync()

## Font size for the text. 0 keeps whatever the scene's Label uses.
@export var font_size := 0:
	set(value):
		font_size = value
		_sync()

## Ids of the [DropZone]s that accept this item.
@export var accepted_zone_ids: Array[String] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sync()


func _sync() -> void:
	var label := get_node_or_null("Label") as Label
	if label != null:
		label.text = text
		label.visible = texture == null
		if font_size > 0:
			label.add_theme_font_size_override("font_size", font_size)
	var tex := get_node_or_null("Texture") as TextureRect
	if tex != null:
		tex.texture = texture
		tex.visible = texture != null


## Brightens the chip briefly as feedback.
func flash(tint: Color, duration := 0.35) -> void:
	modulate = tint
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, duration)
