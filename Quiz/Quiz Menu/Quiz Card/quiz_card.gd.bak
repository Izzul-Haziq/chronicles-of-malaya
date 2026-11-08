@tool
extends Control
class_name quiz_card

@export var quiz_ID : String

@export var Quiz_name : String
@export var is_locked : bool = false
@export_tool_button("Update") var update_call : Callable = update
@onready var enter: Button = %Enter

var Quiz_Dict : Dictionary

func setup(quiz_dict : Dictionary): #THIS dict doesnt contain questions arrays
	quiz_ID = quiz_dict["id"]
	Quiz_name = quiz_dict["name"]
	Quiz_Dict = quiz_dict

func _ready() -> void:
	update()
	#enter.pressed.connect(enter_quiz)
	
	if not Engine.is_editor_hint():
		button_setup()

func button_setup():
	var is_owner : bool = Quiz_Dict.get("teacherId") == FirebaseManager.uid
	if is_owner:
		enter.text = "Edit"
		enter.pressed.connect(edit_quiz)
	else:
		enter.pressed.connect(enter_quiz)
		await refresh_attempt_state()

@onready var title_label: Label = %TitleLabel
@onready var progress_label: Label = %ProgressLabel
@onready var lock: Control = $Lock
func update() -> void:
	title_label.text = Quiz_name
	lock.visible = is_locked
	if not Engine.is_editor_hint():
		if FirebaseManager.uid == Quiz_Dict.get("teacherId"):
			progress_label.text = "Last updated: %s" %[FirebaseManager.format_time_short(Quiz_Dict, "updated_at")]


## Locks the card once the student has used every allowed attempt.
func refresh_attempt_state() -> void:
	# 0 / missing = unlimited. Anything non-numeric is treated as unlimited too,
	# so a half-written field can never lock a student out.
	var limit := 0
	var raw = Quiz_Dict.get("attemptLimit", 0)
	if raw is int or raw is float:
		limit = int(raw)
	if limit <= 0:
		# Unlimited: just show the best attempt so far, if any.
		var any_used := await QuizManager.attempts_used(quiz_ID, 1)
		if any_used > 0:
			progress_label.text = "Played"
		return

	limit = mini(limit, 99)
	var used := await QuizManager.attempts_used(quiz_ID, limit)
	if used < 0:
		return                              # query failed: let them play
	_attempts_used = used

	if used >= limit:
		is_locked = true
		enter.disabled = true
		enter.text = "No attempts left"
		progress_label.text = "Attempts used: %d of %d" % [used, limit]
	else:
		progress_label.text = "Attempts: %d of %d" % [used, limit]
	update()

func edit_quiz():
	QuizManager.enter_edit_quiz(quiz_ID)

var _attempts_used : int = -1

func enter_quiz():
	QuizManager.enter_quiz_game(quiz_ID, _attempts_used)
