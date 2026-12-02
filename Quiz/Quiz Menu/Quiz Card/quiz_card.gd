@tool
extends Control
class_name quiz_card

## Emitted when the student taps "View previous attempts". The Quizzes scene owns
## the single AttemptHistory popup and opens it — the card does not build one.
signal history_requested(quiz_id: String, quiz_name: String)

@export var quiz_ID : String

@export var Quiz_name : String
@export var is_locked : bool = false
@export var manual_setup : bool = false
@export_tool_button("Update") var update_call : Callable = update
@onready var enter: Button = %Enter
@onready var history: Button = %History

const MUTED := Color(0.706, 0.729, 0.788)
const WARN := Color(0.95, 0.72, 0.31)

var Quiz_Dict : Dictionary
## When the attempt count could not be read, the History button becomes Retry.
var _retry_mode: bool = false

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
	enter.disabled = lock.visible
	history.disabled = lock.visible
	if is_owner:
		enter.text = "Edit"
		enter.pressed.connect(edit_quiz)
		# A teacher has no attempts of their own to review here.
		history.hide()
	else:
		# Stays hidden until refresh_attempt_state() decides: it appears for a quiz
		# with attempts, and becomes Retry when the count could not be read.
		history.hide()
		progress_label.text = ""          # never show the scene placeholder
		history.pressed.connect(_request_history)
		enter.pressed.connect(enter_quiz)
		if !manual_setup:
			await refresh_attempt_state()

func _request_history() -> void:
	# The same button serves two jobs; which one is decided by the last state.
	if _retry_mode:
		_retry_mode = false
		history.hide()
		await refresh_attempt_state()
		return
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
	lock.visible = is_locked or !quiz_ID#if Engine.is_editor_hint() else false
		
	if not Engine.is_editor_hint() and !lock.visible:
		if FirebaseManager.uid == Quiz_Dict.get("teacherId"):
			progress_label.text = "Dikemas kini terakhir: %s" %[FirebaseManager.format_time_short(Quiz_Dict, "updated_at")]


## Reads the attempt count and hands it to _apply_attempt_state().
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

## Applies the attempt state. `used` is -1 when the count could not be read.
##
## Every branch leaves the card readable at a glance:
##   -1  -> "Couldn't load attempts" and the button becomes Retry
##    0  -> "Not attempted yet" — no History button, there is nothing to see
##    n  -> "Attempts: n of m" / "No attempts left"
func _apply_attempt_state(used: int, limit: int) -> void:
	if used < 0:
		# Do not trap them behind a lock, but say plainly that the check failed.
		# Silence here was indistinguishable from "you never played this quiz".
		enter.disabled = false
		_retry_mode = true
		progress_label.text = "Tidak dapat memuatkan percubaan"
		progress_label.add_theme_color_override("font_color", WARN)
		history.text = "Cuba lagi"
		history.add_theme_color_override("font_color", WARN)
		history.show()
		return

	_retry_mode = false
	_attempts_used = used
	_show_history(used > 0)

	# Reset before applying: this runs again after a Retry, and a stale
	# "No attempts left" used to survive into an unlimited quiz, leaving Enter
	# disabled forever.
	is_locked = false
	enter.disabled = false
	enter.text = "Masuk"

	if used == 0:
		_plain_progress("Belum dicuba lagi")
		return

	if limit > 0 and used >= limit:
		is_locked = true
		enter.disabled = true
		enter.text = "Tiada cubaan lagi"
		_plain_progress("Cubaan yang digunakan: %d of %d" % [used, limit])
		return

	_plain_progress("Cubaan: %d of %d" % [used, limit] if limit > 0 else "Cubaan: %d" % used)
	update()

func _plain_progress(text: String) -> void:
	progress_label.text = text
	progress_label.add_theme_color_override("font_color", MUTED)
	history.text = "Lihat percubaan sebelum ini"
	history.remove_theme_color_override("font_color")


func _show_history(has_attempts: bool) -> void:
	history.visible = has_attempts

func edit_quiz():
	QuizManager.enter_edit_quiz(quiz_ID)

var _attempts_used : int = -1

func enter_quiz():
	QuizManager.enter_quiz_game(quiz_ID, _attempts_used)
