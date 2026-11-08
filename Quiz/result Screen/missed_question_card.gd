extends PanelContainer
## One missed question on the result screen. Layout is in
## missed_question_card.tscn; this fills it from an entry of
## `result_dict["answers"]`, which the quiz already built in memory at submit
## time — no extra read.

const GradeUtil = preload("res://Script/grade.gd")

const CORRECT := Color(0.478, 0.89, 0.663)
const WRONG := Color(1.0, 0.616, 0.584)
const AMBER := Color(0.95, 0.72, 0.31)
const PLAIN := Color(0.78, 0.8, 0.85)

@onready var number_label: Label = %NumberLabel
@onready var badge_label: Label = %BadgeLabel
@onready var question_label: Label = %QuestionLabel
@onready var options_box: VBoxContainer = %Options
@onready var explanation_label: Label = %ExplanationLabel


func setup(entry: Dictionary) -> void:
	var order := int(entry.get("order", 0))
	number_label.text = "Question %d" % order if order > 0 else "Question"

	var text := str(entry.get("text", "")).strip_edges()
	question_label.text = text if text != "" else "(question text unavailable)"

	# `credit` is written by quiz_game.get_answers(); older snapshots only have
	# is_correct, so fall back to that rather than calling everything a zero.
	var credit := 0.0
	if entry.has("credit") and (entry["credit"] is int or entry["credit"] is float):
		credit = float(entry["credit"])
	elif entry.get("is_correct", false) == true:
		credit = 1.0

	if credit <= 0.0:
		badge_label.text = "Missed"
		badge_label.add_theme_color_override("font_color", WRONG)
	elif credit < 1.0:
		badge_label.text = "Partially correct — %s of 1" % GradeUtil.number_text(snappedf(credit, 0.01))
		badge_label.add_theme_color_override("font_color", AMBER)
	else:
		badge_label.text = "Correct"
		badge_label.add_theme_color_override("font_color", CORRECT)

	var correct: Array = entry.get("correct", [])
	var picked: Array = entry.get("picked", [])
	for option in entry.get("options", []):
		options_box.add_child(_option_label(option, correct, picked))

	var explanation := str(entry.get("explanation", "")).strip_edges()
	if explanation == "":
		explanation_label.hide()
	else:
		explanation_label.text = explanation
		explanation_label.show()


## Options are stored as {id, text} by the editor; a plain string is tolerated so
## a legacy snapshot still renders.
func _option_label(option, correct: Array, picked: Array) -> Label:
	var id := ""
	var body := ""
	if option is Dictionary:
		id = str(option.get("id", ""))
		body = str(option.get("text", ""))
	else:
		body = str(option)

	var label := Label.new()
	# PASS so a drag over the text still scrolls the result screen.
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 13)

	var is_correct := id != "" and correct.has(id)
	var is_picked := id != "" and picked.has(id)

	if is_correct and is_picked:
		label.text = "✓  %s" % body
		label.add_theme_color_override("font_color", CORRECT)
	elif is_correct:
		label.text = "✓  %s   (correct answer)" % body
		label.add_theme_color_override("font_color", CORRECT)
	elif is_picked:
		label.text = "✗  %s   (your answer)" % body
		label.add_theme_color_override("font_color", WRONG)
	else:
		label.text = "·  %s" % body
		label.add_theme_color_override("font_color", PLAIN)

	return label