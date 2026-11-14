extends Node2D

## The little arrow that floats over an NPC or object when the player is close
## enough to interact. Spawned by InteractableArea, one per trigger.

@export var bob_height: float = 6.0
@export var bob_speed: float = 3.0
## Pop-in duration. 0 = appear instantly.
@export var pop_in: float = 0.15

var _base_y: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_base_y = position.y
	if pop_in <= 0.0:
		return
	scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, pop_in) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	position.y = _base_y + sin(_time * bob_speed) * bob_height
