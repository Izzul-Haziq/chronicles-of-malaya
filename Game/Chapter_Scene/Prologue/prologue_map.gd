@tool
extends Node2D

## Night grading for the forest (prologue) map.
##
## Implemented with a CanvasModulate so the whole forest half — map art, NPCs and
## the player — is tinted, not just this map's own sprites. A CanvasModulate
## affects the entire canvas, which is fine here because the Melaka half sits
## 3000+ px away and is never on screen while night is on.
##
## Two things this must NOT do:
##  1. Toggle. The old version flipped visibility, so the result depended on how
##     many times it happened to be called. `opening()` flipped once, then
##     `transport_to_melaka()` flipped again — but resuming straight into Melaka
##     only flipped once and left permanent night over the whole game.
##  2. Stay on across a load. The state is set explicitly by whoever knows where
##     the player is, so loading a save cannot inherit the wrong lighting.

@export var night_tint: Color = Color(0.3998587, 0.42706162, 0.7404881, 1)

## Explicit state. Set this instead of calling the toggle.
@export var is_night: bool = false:
	set(value):
		is_night = value
		_apply()

@export_tool_button("Toggle night") var change_env: Callable = change_enviroment

@onready var canvas_modulate: CanvasModulate = get_node_or_null("CanvasModulate")


func _ready() -> void:
	_apply()


func _apply() -> void:
	if canvas_modulate:
		canvas_modulate.color = night_tint
		canvas_modulate.visible = is_night
	else:
		# No CanvasModulate in the scene: fall back to tinting this map only.
		modulate = night_tint if is_night else Color.WHITE


func is_night_active() -> bool:
	return canvas_modulate.visible if canvas_modulate else is_night


## Idempotent: calling it twice is safe.
func set_night(enabled: bool) -> void:
	is_night = enabled


## Kept for the editor tool button. Prefer set_night().
func change_enviroment() -> void:
	set_night(not is_night)
