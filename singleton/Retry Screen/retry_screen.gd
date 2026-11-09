extends CanvasLayer

## Modal "the data did not load" prompt.
##
## Usage is unchanged for existing callers:
##     RetryScreen.show_retry(load_things)
## and grows an optional third argument for a real way out:
##     RetryScreen.show_retry(load_things, "Could not load quizzes", back_to_quiz_menu)
##
## Blocking input is deliberate — acting on half-loaded state is worse than
## waiting — but it must not be a dead end: if the device is offline the retry can
## never succeed, so Back has to exist. With no back_call it returns to the main
## menu.
##
## Only ONE retry is ever wired. Showing the prompt again replaces the previous
## callback instead of stacking a second one, which used to fire several retries
## from a single tap after repeated failures.

signal retry_pressed

@onready var info_label: Label = %InfoLabel
@onready var refresh_button: Button = %RefreshButton
@onready var back_button: Button = %BackButton

var _retry_call := Callable()
var _back_call := Callable()


func _ready() -> void:
	refresh_button.pressed.connect(_on_refresh)
	back_button.pressed.connect(_on_back)
	hide()


func show_retry(retry_call : Callable, text : String = "Data load failed, try again", back_call : Callable = Callable()) -> void:
	# Replace, never stack.
	if _retry_call.is_valid() and retry_pressed.is_connected(_retry_call):
		retry_pressed.disconnect(_retry_call)
	_retry_call = retry_call
	retry_pressed.connect(_retry_call)

	_back_call = back_call
	info_label.text = text
	show()


func _on_refresh() -> void:
	var pending := _retry_call
	_retry_call = Callable()
	if pending.is_valid() and retry_pressed.is_connected(pending):
		retry_pressed.disconnect(pending)
	hide()
	if pending.is_valid():
		pending.call()
	# Kept for any outside listener; our own callback was already invoked above.
	retry_pressed.emit()


func _on_back() -> void:
	var pending := _back_call
	_back_call = Callable()
	_release_retry()
	hide()
	if pending.is_valid():
		pending.call()
	else:
		SceneTransition.change_scene_to_packed(Global.MAIN_MENU, 2.0)


func _release_retry() -> void:
	if _retry_call.is_valid() and retry_pressed.is_connected(_retry_call):
		retry_pressed.disconnect(_retry_call)
	_retry_call = Callable()
