extends CharacterBody2D
class_name NPC

## Emitted when walk_to() finishes (or gives up because the NPC got stuck).
signal arrived

## FREE     = open world: idles, optionally wanders, can be talked to.
## SCRIPTED = a cutscene is in control: no wandering, no interaction.
## TALKING  = in a normal conversation: stands still, faces the player.
enum Mode { FREE, SCRIPTED, TALKING }

@export var npc_name: String = "NPC"
@export var speed: float = 60.0
@export var NPC_sprite : CompressedTexture2D

@export_group("Dialogue")
@export var dialogue_resource: DialogueResource
@export var dialogue_start: String = "start"

@export_group("Wander")
@export var wander_enabled: bool = false
@export var wander_radius: float = 64.0
## Random pause (min, max) in seconds between wander steps.
@export var wander_pause: Vector2 = Vector2(1.5, 4.0)

var mode: Mode = Mode.FREE

var _target: Vector2
var _walking: bool = false
var _home: Vector2
var _wander_timer: float = 0.0
var _stuck_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var anim_player: AnimationPlayer = $AnimationPlayer

func sprite_show(sprite_visible : bool):
	sprite.visible = sprite_visible

func _ready() -> void:
	sprite.texture = NPC_sprite
	_home = global_position
	_wander_timer = randf_range(wander_pause.x, wander_pause.y)
	add_to_group("interactable")


func _physics_process(delta: float) -> void:
	# Open-world wandering (never while a cutscene or conversation has control)
	if mode == Mode.FREE and wander_enabled and not _walking:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_start_wander()

	var direction := Vector2.ZERO

	if _walking:
		var to_target := _target - global_position
		if to_target.length() <= speed * delta:
			global_position = _target
			_finish_walk()
		else:
			direction = to_target.normalized()

	velocity = direction * speed
	_animate(direction)
	move_and_slide()

	# If something blocks the path, give up instead of hanging the cutscene.
	if _walking:
		if get_real_velocity().length() < speed * 0.2:
			_stuck_time += delta
			if _stuck_time > 0.6:
				push_warning("%s got stuck walking to %s" % [npc_name, _target])
				_finish_walk()
		else:
			_stuck_time = 0.0


# ---------------------------------------------------------------------------
# Cutscene API
# ---------------------------------------------------------------------------

## Call at the start of a cutscene so wandering/interaction stop.
func take_control() -> void:
	mode = Mode.SCRIPTED
	_walking = false

## Call at the end of a cutscene to return the NPC to open-world behavior.
func release_control() -> void:
	mode = Mode.FREE
	_home = global_position # wander around wherever the cutscene left them

func walk_to(target: Vector2) -> void:
	_target = target
	_walking = true
	_stuck_time = 0.0
	await arrived

func face(dir: Vector2) -> void:
	# Same convention as the player script (sprite art faces left by default).
	if dir.x < 0:
		sprite.flip_h = false
	elif dir.x > 0:
		sprite.flip_h = true

func face_toward(node: Node2D) -> void:
	face(node.global_position - global_position)

## Show a dialogue and wait for it to end. Does NOT lock the player, so it is
## safe to call from inside a cutscene (the cutscene already controls input).
func say(resource: DialogueResource, title: String) -> void:
	DialogueManager.show_dialogue_balloon(resource, title, [self])
	await DialogueManager.dialogue_ended


# ---------------------------------------------------------------------------
# Open-world interaction
# ---------------------------------------------------------------------------

## Called by the player when they press the interact button next to this NPC.
func interact(player: Node2D) -> void:
	if mode != Mode.FREE or dialogue_resource == null:
		return

	mode = Mode.TALKING
	_walking = false
	face_toward(player)

	if "input_enabled" in player:
		player.input_enabled = false

	await say(dialogue_resource, dialogue_start)

	if "input_enabled" in player:
		player.input_enabled = true
	mode = Mode.FREE


# ---------------------------------------------------------------------------
# Internals
# ---------------------------------------------------------------------------

func _start_wander() -> void:
	var offset := Vector2(
		randf_range(-wander_radius, wander_radius),
		randf_range(-wander_radius, wander_radius)
	)
	_target = _home + offset
	_walking = true
	_stuck_time = 0.0

func _finish_walk() -> void:
	_walking = false
	_stuck_time = 0.0
	_wander_timer = randf_range(wander_pause.x, wander_pause.y)
	arrived.emit()

func _animate(dir: Vector2) -> void:
	if velocity != Vector2.ZERO:
		anim_player.play("walking")
	else:
		anim_player.play("idle")
	face(dir)
