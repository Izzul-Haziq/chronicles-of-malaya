@tool
extends Control
class_name quiz_card

## Emitted when the student taps "View previous attempts". The Quizzes scene owns
## the single AttemptHistory popup and opens it — the card does not build one.
signal history_requested(quiz_id: String, quiz_name: String)

@export var quiz_ID : String

@export var Quiz_name : String
@export var is_locked : bool = false
@export_tool_button("Update") var update_call : Callable = update
@onready var enter: Button = %Enter
@onready var history: Button = %History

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
		# A teacher has no attempts of their own to review here.
		history.hide()
	else:
		# Stays hidden until refresh_attempt_state() finds an attempt, so a quiz
		# the student has never played shows no extra control.
		history.hide()
		history.pressed.connect(_request_history)
		enter.pressed.connect(enter_quiz)
		await refresh_attempt_state()

func _request_history() -> void:
	history_requested.emit(quiz_ID, Quiz_name)

@onready var title_label: Label = %TitleLabel
@onready var progress_label: Label = %ProgressLabel
@onready var lock: Control = $Lock
func update() -> void:
	title_label.text = Quiz_name
	# The Lock overlay dimmed the whole card, which hid the attempt history —
	# exactly when a student who is out of attempts wants it. The disabled Enter
	# button ("No attempts left") and the progress label already say the same
	# thing, so the overlay is preview-only now.
	lock.visible = is_locked if Engine.is_editor_hint() else false
	if not Engine.is_editor_hint():
		if FirebaseManager.uid == Quiz_Dict.get("teacherId"):
			progress_label.text = "Last updated: %s" %[FirebaseManager.format_time_short(Quiz_Dict, "updated_at")]


## Applies the attempt state. `used` is -1 when the count could not be read.
func refresh_attempt_state() -> void:
	# 0 / missing = unlimited. Anything non-numeric is treated as unlimited too,
	# so a half-written field can never lock a student out.
	var limit := 0
	var raw = Quiz_Dict.get("attemptLimit", 0)
	if raw is int or raw is float:
		limit = int(raw)
	limit = mini(limit, 99) if limit > 0 else 0

	# The quiz list loads every count in ONE query before building cards, so this
	# is usually instant. Only fall back to a per-card query when that failed.
	if QuizManager.attempt_cache_ready():
		_apply_attempt_state(QuizManager.attempts_used_cached(quiz_ID), limit)
		return

	# Enter stays disabled until the count is known, or a student could open a quiz
	# they have already exhausted and only find out at submit time.
	enter.disabled = true
	var used := await QuizManager.attempts_used(quiz_ID, maxi(limit, 1))
	_apply_attempt_state(used, limit)


func _apply_attempt_state(used: int, limit: int) -> void:
	if used < 0:
		# Query failed: let them play rather than trapping them behind a lock.
		enter.disabled = false
		_show_history(false)
		return

	_attempts_used = used
	_show_history(used > 0)

	if limit <= 0:
		if used > 0:
			progress_label.text = "Played"
		return

	if used >= limit:
		is_locked = true
		enter.disabled = true
		enter.text = "No attempts left"
		progress_label.text = "Attempts used: %d of %d" % [used, limit]
	else:
		enter.disabled = false
		progress_label.text = "Attempts: %d of %d" % [used, limit]
	update()

func _show_history(has_attempts: bool) -> void:
	history.visible = has_attempts

func edit_quiz():
	QuizManager.enter_edit_quiz(quiz_ID)

var _attempts_used : int = -1

func enter_quiz():
	QuizManager.enter_quiz_game(quiz_ID, _attempts_used)
