@tool
extends Node2D

## Night grading for the forest (prologue) map.
##
## The old version toggled a CanvasModulate's `visible`. Two problems:
##
##  1. A CanvasModulate tints the whole canvas, not its own subtree. Turning on
##     "night" also darkened the Melaka map, every NPC and the player.
##  2. It was a TOGGLE, so the result depended on how many times it happened to be
##     called. `opening()` flipped it once (night, forest), then
##     `transport_to_melaka()` flipped it again (day). Resuming straight into
##     Melaka only flipped it once — and got permanent night over Melaka.
##
## Now the tint is `modulate` on this node, so it covers this map and nothing
## else, and the state is set instead of flipped.

@export var night_tint: Color = Color(0.3998587, 0.42706162, 0.7404881, 1)

## Explicit state. Set this instead of calling the toggle.
@export var is_night: bool = false:
	set(value):
		is_night = value
		_apply()

@export_tool_button("Toggle night") var change_env: Callable = change_enviroment


func _ready() -> void:
	_apply()


func _apply() -> void:
	modulate = night_tint if is_night else Color.WHITE


## Idempotent: calling it twice is safe.
func set_night(enabled: bool) -> void:
	is_night = enabled


## Kept for the editor tool button. Prefer set_night().
func change_enviroment() -> void:
	set_night(not is_night)
