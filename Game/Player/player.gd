extends CharacterBody2D
class_name Player

signal arrived

@export var speed: float = 200.0
@export var accel: float = 1500.0

var input_enabled: bool = true
var _target: Vector2
var _walking_to_target: bool = false

@onready var sprite: Sprite2D = $Sprite
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var walking_audio: AudioStreamPlayer = $WalkingAudio

func _ready() -> void:
	Global.player_instantiate.emit(self)
	
	tree_exiting.connect(player_exiting)

func player_exiting():
	Global.player_exiting.emit()

func _physics_process(delta: float) -> void:
	var direction := Vector2.ZERO

	if _walking_to_target:
		var to_target := _target - global_position
		if to_target.length() <= speed * delta:
			# close enough to land on the target this frame
			global_position = _target
			_walking_to_target = false
			arrived.emit()
		else:
			direction = to_target.normalized()
	elif input_enabled:
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if direction.length() > 1.0:
			direction = direction.normalized()

	velocity = velocity.move_toward(direction * speed, accel * delta)
	sprite_animate(direction)
	move_and_slide()

func walk_to(target: Vector2) -> void:
	_target = target
	_walking_to_target = true
	await arrived

func face(dir: Vector2) -> void:
	if dir.x < 0:
		sprite.flip_h = false
	elif dir.x > 0:
		sprite.flip_h = true

func sprite_animate(dir: Vector2) -> void:
	if velocity != Vector2.ZERO:
		anim_player.play("walking")
		play_walking(true)
	else:
		anim_player.play("idle")
		play_walking(false)
	face(dir)

func play_walking(is_walking : bool):
	if !walking_audio.playing and is_walking:
		walking_audio.play()
	elif !is_walking:
		walking_audio.stop()
