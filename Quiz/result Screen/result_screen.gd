extends Control

## Result of the attempt that was just submitted.
##
## Everything below the score comes from `result_dict["answers"]`, which
## quiz_game.get_answers() already built in memory — no extra Firestore read, and
## it works offline. The website keeps the deep history, the chart and printing;
## this screen answers "how did I just do, and what did I get wrong".

const GradeUtil = preload("res://Script/grade.gd")
const MISSED_CARD = preload("res://Quiz/result Screen/missed_question_card.tscn")

## What a student may pick. Mirrors REPORT_REASONS in public/data.js — the rules
## reject anything outside this list.
const REPORT_REASONS := [
	["wrong_subject", "This is not a history (Sejarah) quiz"],
	["wrong_answer", "An answer is marked wrong"],
	["typo", "A typo or an unclear question"],
	["other", "Something else"],
]

const GOOD := Color(0.478, 0.89, 0.663)
const AMBER := Color(0.95, 0.72, 0.31)
const BAD := Color(1.0, 0.616, 0.584)

var result_dict : Dictionary
@onready var percentage_bar: TextureProgressBar = %TextureProgressBar
@onready var total_label: Label = %TotalLabel
@onready var rating_label: Label = %RatingLabel
@onready var player_label: Label = %PlayerLabel
@onready var score_value: Label = %ScoreValue
@onready var correct_value: Label = %CorrectValue
@onready var missed_value: Label = %MissedValue
@onready var dots_row: HFlowContainer = %DotsRow
@onready var missed_section: VBoxContainer = %MissedSection
@onready var missed_list: VBoxContainer = %MissedList
@onready var note_label: Label = %NoteLabel

var score : float
var total : float


func _ready() -> void:
	button_connect()
	result_dict = QuizManager.get_result()

	if result_dict == {}:
		return

	# Built in code: the result scene is a fixed layout, and adding a node beats
	# hand-editing the .tscn, which has silently dropped properties here before.
	_build_report_button()

	# A result that was never stored (submit failed while offline) has no id, so
	# the web review would open an empty page.
	if str(result_dict.get("resultId", "")) == "":
		review_button.disabled = true
		review_button.text = "Not saved — no online review"

	score = float(result_dict.get("score", 0.0))
	total = float(result_dict.get("total", 0.0))

	var percents := GradeUtil.percentile(score, total)

	if percents < 0.0:
		total_label.text = "Score: %s" % GradeUtil.number_text(score)
		rating_label.text = GradeUtil.label_for(-1.0)
		score_value.text = GradeUtil.number_text(score)
		_hide_review_sections()
	else:
		update_bar(percents, 0.8)
		total_label.text = "Score: %s / %s" % [GradeUtil.number_text(score), GradeUtil.number_text(total)]
		rating_label.text = get_quiz_rating(percents)
		rating_label.add_theme_color_override("font_color", _grade_colour(rating_label.text))
		score_value.text = "%d%%" % int(round(percents))

	if result_dict.get("studentUsername"):
		player_label.show()
		player_label.text = "By %s" % [result_dict.get("studentUsername")]

	_build_breakdown()


## Dots for every question, then a card for each one under full credit.
## `answers` is missing on results recorded before the snapshot existed.
func _build_breakdown() -> void:
	var answers: Array = result_dict.get("answers", [])
	if answers.is_empty():
		_hide_review_sections()
		# Results recorded before get_answers() existed have no snapshot, so there
		# is nothing to show. Say so instead of leaving an empty area.
		note_label.text = ("Detailed review is not available for this attempt — it was "
			+ "recorded before the quiz stored a snapshot of its questions.")
		note_label.show()
		return

	var correct := 0
	var to_review := 0

	for entry in answers:
		var credit := _credit_of(entry)
		if credit >= 1.0:
			correct += 1
		else:
			to_review += 1

		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(14, 14)
		# PASS, not the default STOP: a STOP control eats the touch drag and the
		# ScrollContainer never pans. Same reason every node in the scenes is PASS.
		dot.mouse_filter = Control.MOUSE_FILTER_PASS
		dot.color = GOOD if credit >= 1.0 else (AMBER if credit > 0.0 else BAD)
		dots_row.add_child(dot)

		if credit < 1.0:
			var card = MISSED_CARD.instantiate()
			missed_list.add_child(card)              # _ready() runs here
			card.setup(entry)

	correct_value.text = str(correct)
	missed_value.text = str(to_review)
	missed_section.visible = to_review > 0


func _credit_of(entry: Dictionary) -> float:
	if entry.has("credit") and (entry["credit"] is int or entry["credit"] is float):
		return float(entry["credit"])
	return 1.0 if entry.get("is_correct", false) == true else 0.0


func _hide_review_sections() -> void:
	dots_row.hide()
	missed_section.hide()
	correct_value.text = "-"
	missed_value.text = "-"


func _grade_colour(grade: String) -> Color:
	match grade:
		"Excellent":
			return GOOD
		"Good":
			return GOOD
		"Passed":
			return AMBER
		_:
			return BAD


var tween: Tween

func update_bar(target_value: float, duration: float = 0.5) -> void:
	if tween and tween.is_valid():
		tween.kill()
	tween = create_tween()
	# One statement on purpose: a `\` continuation here is fragile to re-save.
	tween.tween_property(percentage_bar, "value", target_value, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func get_quiz_rating(percentage: float) -> String:
	# Thresholds live in Script/grade.gd so the attempt history popup, this screen
	# and the website's gradeFor() cannot drift apart.
	return GradeUtil.label_for(clamp(percentage, 0.0, 100.0))


@onready var return_button: Button = %ReturnButton
@onready var review_button: Button = %ReviewButton
func button_connect():
	# Return goes back to whatever opened this screen: the quiz menu after a quiz,
	# or the attempt history when a past attempt was reviewed from there.
	var back := QuizManager.get_result_back()
	return_button.pressed.connect(
		SceneTransition.change_scene_to_packed.bind(back if back != null else Global.QUIZ_MAIN)
	)
	review_button.pressed.connect(Review_Result)


func Review_Result():
	Global.open_cct("https://chronicles-of-malaya.web.app/#/result?resultId=%s&from=student" % result_dict.get("resultId", ""))
	#OS.shell_open("https://chronicles-of-malaya.web.app/#/result?resultId=%s&from=student" % result_dict.get("resultId", ""))


# ---------------------------------------------------------------- QUIZ REPORT
# Approving a quiz once cannot catch one that drifts afterwards, so the student
# who played it is the second pair of eyes. One report per attempt: the document
# id is the result id, so the rules refuse a duplicate.

var report_button : Button
var _report_dialog : ConfirmationDialog
var _report_reason : OptionButton
var _report_note : LineEdit
var _report_status : Label


func _build_report_button() -> void:
	if str(result_dict.get("resultId", "")) == "":
		return                      # nothing was stored, so nothing to report

	report_button = Button.new()
	report_button.text = "Report"
	report_button.focus_mode = Control.FOCUS_NONE
	var row := review_button.get_parent()
	if row != null:
		row.add_child(report_button)
	else:
		add_child(report_button)
	report_button.pressed.connect(_open_report_dialog)


func _build_report_dialog() -> void:
	_report_dialog = ConfirmationDialog.new()
	_report_dialog.title = "Report a problem"
	_report_dialog.ok_button_text = "Send"
	_report_dialog.cancel_button_text = "Cancel"

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(340, 0)
	box.add_theme_constant_override("separation", 10)

	var prompt := Label.new()
	prompt.text = "What is wrong with this quiz?"
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(prompt)

	_report_reason = OptionButton.new()
	for entry in REPORT_REASONS:
		_report_reason.add_item(str(entry[1]))
	_report_reason.select(0)        # nothing selected until an item is chosen
	box.add_child(_report_reason)

	_report_note = LineEdit.new()
	_report_note.placeholder_text = "Which question? (optional)"
	_report_note.max_length = 300
	box.add_child(_report_note)

	_report_status = Label.new()
	_report_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report_status.add_theme_color_override("font_color", BAD)
	_report_status.hide()
	box.add_child(_report_status)

	_report_dialog.add_child(box)
	add_child(_report_dialog)
	_report_dialog.confirmed.connect(_send_report)


func _open_report_dialog() -> void:
	if _report_dialog == null:
		_build_report_dialog()
	_report_status.hide()
	_report_dialog.popup_centered()


func _send_report() -> void:
	if report_button == null or report_button.disabled:
		return

	var reason : String = str(REPORT_REASONS[_report_reason.selected][0])
	report_button.disabled = true
	report_button.text = "Sending..."

	var sent : bool = await FirebaseManager.report_quiz(result_dict, reason, _report_note.text)
	if sent:
		report_button.text = "Report sent"
		return

	# The dialog has already closed by the time the write resolves, so re-open it
	# with the reason instead of failing silently.
	report_button.disabled = false
	report_button.text = "Report"
	_report_status.text = ("Could not send this report. It may already have been "
		+ "reported, or you may be offline.")
	_report_status.show()
	await get_tree().process_frame
	_report_dialog.popup_centered()
