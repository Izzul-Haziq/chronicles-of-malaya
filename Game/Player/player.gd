extends CharacterBody2D


@export var speed: float = 200.0

func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	sprite_animate(direction)
	move_and_slide()

@onready var sprite: Sprite2D = $Sprite
@onready var anim_player: AnimationPlayer = $AnimationPlayer
func sprite_animate(dir) -> void:
	if velocity != Vector2.ZERO:
		anim_player.play("walking")
	else:
		anim_player.play("idle")
	
	if dir.x < 0:
		sprite.flip_h = false
	elif dir.x > 0:
		sprite.flip_h = true
