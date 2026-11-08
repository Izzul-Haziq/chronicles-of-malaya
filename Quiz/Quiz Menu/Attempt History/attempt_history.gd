extends Control
## Bottom-sheet list of the signed-in student's past attempts for ONE quiz.
##
## Layout lives in attempt_history.tscn (sheet, header, scroll area) and
## attempt_row.tscn (one attempt). This script only loads data and fills them.
##
## Rows come from `results` only — one small query. The per-question snapshot is a
## SEPARATE document, resultDetails/{resultId}, fetched only when a row's Review
## button is tapped and then shown on the in-game result screen. The website keeps
## the progress chart, the deltas and printing.
const ROW_SCENE = preload("res://Quiz/Quiz Menu/Attempt History/attempt_row.tscn")

var _busy: bool = false
var _back_scene: PackedScene = null

@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var rows: VBoxContainer = %Rows
@onready var empty_label: Label = %EmptyLabel
@onready var scroll: ScrollContainer = %Scroll
@onready var close_button: Button = %CloseButton
@onready var dim: ColorRect = %Dim


func _ready() -> void:
	hide()
	close_button.pressed.connect(close_panel)
	# Tapping the dimmed area outside the sheet closes it, like a phone menu.
	dim.gui_input.connect(_on_dim_input)


## Loads and shows every attempt this student has recorded for `quiz_id`.
func open(quiz_id: String, quiz_name: String, back_scene: PackedScene = null) -> void:
	if _busy:
		return
	_busy = true
	_back_scene = back_scene

	var clean_name := _display_title(quiz_name)
	title_label.text = clean_name if clean_name != "" else "Attempts"
	subtitle_label.text = "Newest first"
	_clear_rows()
	empty_label.hide()
	scroll.show()
	panel_show_up()

	var results = await FirebaseManager.list_results_student(quiz_id, FirebaseManager.uid)

	if results == null:
		_show_empty("Could not load your attempts.\nCheck your connection and try again.")
		_busy = false
		return
	if results.is_empty():
		_show_empty("You have not attempted this quiz yet.")
		_busy = false
		return

	# The query returns newest first and the list shows that order, so the row
	# numbers count down: the last item is attempt 1.
	var total: int = results.size()
	for i in total:
		var row = ROW_SCENE.instantiate()
		rows.add_child(row)                       # _ready() runs here, so %refs exist
		row.setup(results[i], total - i)
		row.review_requested.connect(_open_review)

	_busy = false


func close_panel() -> void:
	animation_player.play_backwards("show_up")
	await animation_player.animation_finished
	hide()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close_panel()
	elif event is InputEventScreenTouch and event.pressed:
		close_panel()


## Quiz card names use "[p]" as a paragraph break for the card's Label. Strip it
## so the sheet title reads as one line.
func _display_title(raw: String) -> String:
	var text := raw.replace("[p]", " ").replace("\n", " ").strip_edges()
	while text.contains("  "):
		text = text.replace("  ", " ")
	return text


## Opens the in-game result screen for a past attempt.
##
## The row already carries score/total/attempt; only the per-question snapshot has
## to be fetched, from resultDetails/{resultId}. Fetched on tap, never for the
## whole list — ten attempts nobody reviews must cost nothing.
func _open_review(row: Dictionary) -> void:
	var result_id := str(row.get("id", ""))
	if result_id == "":
		return

	LoadingOverlay.is_loading(true)
	var detail := await FirebaseManager.get_result_detail(result_id)
	LoadingOverlay.is_loading(false)

	var rebuilt := {
		"resultId": result_id,
		"score": row.get("score", 0),
		"total": row.get("total", 0),
		"attempt": row.get("attempt", 0),
		# Empty for attempts recorded before snapshots existed; the result screen
		# then explains it instead of showing a blank list.
		"answers": detail.get("answers", []),
	}
	QuizManager.show_result(rebuilt, _back_scene)


func _show_empty(text: String) -> void:
	_clear_rows()
	scroll.hide()
	empty_label.text = text
	empty_label.show()
	show()


func _clear_rows() -> void:
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()

@onready var animation_player: AnimationPlayer = $AnimationPlayer
func panel_show_up():
	show()
	animation_player.play("show_up")
