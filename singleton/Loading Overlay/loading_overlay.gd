extends CanvasLayer
@onready var animated_sprite_2d: AnimatedSprite2D = $"Control/Throbber Node/AnimatedSprite2D"

signal Authenticationing(on_going)
signal FetchingSending_data(on_going)

func _ready():
	animated_sprite_2d.play("default")
	hide()
	Authenticationing.connect(is_loading)
	FetchingSending_data.connect(is_loading)
	pass

func is_loading(state : bool):
	visible = state
