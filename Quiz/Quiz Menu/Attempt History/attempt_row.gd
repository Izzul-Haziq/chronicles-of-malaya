extends PanelContainer
## One attempt row. Layout lives in attempt_row.tscn so it can be edited in the
## editor; this script only fills in the values.

## The whole row is emitted: the history screen needs score/total/attempt as well
## as the id to rebuild the result screen from the stored snapshot.
signal review_requested(row: Dictionary)

const GradeUtil = preload("res://Script/grade.gd")

const GOLD := Color(0.905, 0.694, 0.322)
const GOOD_GREEN := Color(0.6, 0.85, 0.52)
const EXCELLENT_GREEN := Color(0.478, 0.89, 0.663)
const FAILED_RED := Color(1.0, 0.616, 0.584)

var _row: Dictionary = {}

@onready var attempt_label: Label = %AttemptLabel
@onready var grade_label: Label = %GradeLabel
@onready var details_label: Label = %DetailsLabel
@onready var review_button: Button = %ReviewButton


func _ready() -> void:
	review_button.pressed.connect(_on_review_pressed)


## Call after adding this row to the tree.
func setup(result: Dictionary, fallback_number: int) -> void:
	_row = result

	var percent := GradeUtil.percentile(result.get("score"), result.get("total"))

	# Results recorded before `attempt` existed get their position instead.
	var attempt_no := int(result.get("attempt", 0))
	if attempt_no <= 0:
		attempt_no = fallback_number
	attempt_label.text = "Cubaan %d" % attempt_no

	if GradeUtil.has_percent(percent):
		var grade := GradeUtil.label_for(percent)
		grade_label.text = grade
		grade_label.add_theme_color_override("font_color", _grade_colour(grade))
		grade_label.show()
	else:
		grade_label.hide()

	var parts := PackedStringArray()
	parts.append("%s / %s" % [
		GradeUtil.number_text(result.get("score", 0)),
		GradeUtil.number_text(result.get("total", 0))
	])
	if GradeUtil.has_percent(percent):
		parts.append("%d%%" % int(round(percent)))
	# wrongAnswer holds every question scoring under full credit: misses AND
	# partials, so this reads "to review", not "wrong".
	var to_review: Array = result.get("wrongAnswer", [])
	if to_review.size() > 0:
		parts.append("%d untuk diulas" % to_review.size())
	parts.append(FirebaseManager.format_time_short(result, "submitted_at"))
	details_label.text = " · ".join(parts)

	review_button.disabled = str(_row.get("id", "")) == ""


func _on_review_pressed() -> void:
	if str(_row.get("id", "")) == "":
		return
	review_requested.emit(_row)


func _grade_colour(grade: String) -> Color:
	match grade:
		"Cemerlang":
			return EXCELLENT_GREEN
		"Baik":
			return GOOD_GREEN
		"Lulus":
			return GOLD
		_:
			return FAILED_RED
