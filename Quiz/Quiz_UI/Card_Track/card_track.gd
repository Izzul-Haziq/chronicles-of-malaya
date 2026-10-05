class_name Card_Track extends Control

signal index_changed(index: int)

@export var slide_time := 0.4
@export var centered := true
@export var left_button: Button
@export var right_button: Button

@onready var track: HBoxContainer = $Track

var index := 0
var _tween: Tween

func _ready() -> void:
	left_button.pressed.connect(go_to.bind(-1))
	right_button.pressed.connect(go_to.bind(1))
	track.sort_children.connect(_on_layout_changed)   # fires after the container places cards
	resized.connect(_snap)
	_update_buttons()

func add_card(card: Control) -> void:
	track.add_child(card)
	_update_buttons()

func remove_card(card: Control) -> void:
	track.remove_child(card)
	card.queue_free()
	index = clampi(index, 0, maxi(track.get_child_count() - 1, 0))
	_update_buttons()

func go_to(step: int) -> void:
	var new_index := clampi(index + step, 0, track.get_child_count() - 1)
	if new_index == index:
		return
	index = new_index
	_slide()
	_update_buttons()
	index_changed.emit(index)

# read the real, laid-out position of the current card
func _get_target_x() -> float:
	if track.get_child_count() == 0:
		return 0.0
	var card: Control = track.get_child(index)
	var offset := (size.x - card.size.x) / 2.0 if centered else 0.0
	return offset - card.position.x

func _slide() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(track, "position:x", _get_target_x(), slide_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _on_layout_changed() -> void:
	if _tween and _tween.is_running():
		return                      # don't interrupt a slide
	_snap()

func _snap() -> void:
	if _tween:
		_tween.kill()
	track.position.x = _get_target_x()

func _update_buttons() -> void:
	left_button.disabled = index <= 0
	right_button.disabled = index >= track.get_child_count() - 1
