extends Node2D

@onready var point: Node2D = %point
@onready var goal: Node2D = %Goal
@onready var visible_noti: VisibleOnScreenNotifier2D = %VisibleNoti
@onready var event_point: AnimatedSprite2D = %event_point

var target

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	visible_noti.screen_entered.connect(update_visiblity)
	visible_noti.screen_exited.connect(update_visiblity)
	set_target()

func set_target(new_target : Node2D = null):
	if !new_target:
		hide()
		return
	
	target = new_target
	goal.global_position = target.global_position
	show()

func update_visiblity():
	if visible_noti.is_on_screen():
		point.visible = false
	else:
		point.visible = true

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var target_rotation := global_position.angle_to_point(goal.global_position)
	point.rotation = lerp_angle(point.rotation, target_rotation, 5.0 * delta)
	
	#if !event_point.is_playing():
		#event_point.play("default")
	if target:
		goal.global_position = target.global_position
	
	
