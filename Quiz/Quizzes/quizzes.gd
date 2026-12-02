extends Control

## Class list, then quiz cards.
##
## A student may belong to more than one class (users/{uid}.TeacherID is an
## array). One class is the common case and goes straight to its quizzes; two or
## more show a picker first, because mixing two teachers' quizzes in one list is
## confusing and attempt limits are per quiz.
##
## All layout is in the scenes: quizzes.tscn (this file), class_button.tscn (one
## class), quiz_card.tscn (one quiz) and attempt_history.tscn (the popup). This
## script only loads data and fills them in.

@onready var quiz_container: VBoxContainer = %QuizContainer
@onready var class_container: VBoxContainer = %ClassContainer
@onready var class_title: Label = %ClassTitle
@onready var attempt_history: Control = %AttemptHistory

const QuizCardScene = preload("res://Quiz/Quiz Menu/Quiz Card/quiz_card.tscn")
const ClassButtonScene = preload("res://Quiz/Quizzes/class_button.tscn")

const USERS := "users"

var _class_names: Dictionary = {}

## Bumped on every refresh/navigation. An `await` inside a build loop used to let
## a second refresh() free the node the first one was still holding, which
## surfaced as "Attempt to call function 'setup' in base 'previously freed'".
## Every continuation re-checks this and drops out if it is stale.
var _generation: int = 0


func _ready() -> void:
	# Back button / deep link / reconnect: never list quizzes for a non-student.
	if Global.route_account():
		return
	await refresh()


func refresh() -> void:
	_generation += 1
	var gen := _generation

	_clear(class_container)
	_clear(quiz_container)
	class_title.hide()

	# FirebaseManager.TeacherID is the parsed copy: only Role 0, only real
	# strings, always an Array. Never read UserData directly — the raw field can be
	# null, which cannot be assigned to an Array-typed variable.
	var ids: Array = FirebaseManager.TeacherID
	if ids.is_empty():
		_note("Anda belum menyertai kelas.")
		return

	if ids.size() == 1:
		await load_quiz_card(str(ids[0]), gen)
		return

	# Resolve EVERY name first, then build the buttons in one synchronous pass.
	# Awaiting between add_child() and setup() is what produced the
	# "previously freed" error: another refresh could clear the container while
	# this loop was suspended, and the resumed call landed on a dead node.
	var names := {}
	for tid in ids:
		names[str(tid)] = await teacher_name(str(tid))
		if gen != _generation:
			return                       # superseded by a newer refresh

	class_title.show()
	for tid in ids:
		var button = ClassButtonScene.instantiate()
		class_container.add_child(button)              # _ready() runs here
		button.setup(str(tid), str(names.get(str(tid), "Class")))
		button.chosen.connect(_on_class_chosen)


func _on_class_chosen(teacher_id: String) -> void:
	_generation += 1
	_clear(class_container)
	class_title.hide()
	await load_quiz_card(teacher_id, _generation)


## `gen` is the generation this call belongs to; -1 means "use the current one"
## (RetryScreen calls this through bind(), which cannot supply it).
func load_quiz_card(teacher_id: String, gen: int = -1) -> void:
	if gen < 0:
		gen = _generation

	_clear(quiz_container)
	# One query for every card on this screen; cards read the counts from it.
	await QuizManager.load_my_attempt_counts()
	if gen != _generation:
		return

	# load_quizzes_list drives the loading overlay and returns null on failure.
	var quizzes = await QuizManager.load_quizzes_list(teacher_id)
	if gen != _generation:
		return

	if quizzes == null:
		print("Quiz cards failed to load for '%s'" % teacher_id)
		# Text and a Back target, so the prompt is not a dead end when offline.
		RetryScreen.show_retry(
			load_quiz_card.bind(teacher_id),
			"Tidak dapat memuatkan kuiz kelas ini.",
			_on_back_button_pressed
		)
		return

	var shown := 0
	for q in quizzes:
		if _initialize_quiz_card(q):
			shown += 1

	if shown == 0:
		_note("Kelas ini belum mempunyai kuiz yang diterbitkan.")
	print("Quiz cards: %d shown of %d" % [shown, quizzes.size()])


## Returns false when the card was skipped, so the caller can tell "no quizzes"
## apart from "quizzes exist but all hidden".
func _initialize_quiz_card(quiz_dict: Dictionary) -> bool:
	if quiz_dict.get("visible", true) == false:
		return false
	var card = QuizCardScene.instantiate()
	card.setup(quiz_dict)
	if card.has_signal("history_requested"):
		card.history_requested.connect(_on_history_requested)
	quiz_container.add_child(card)
	return true


func _on_history_requested(quiz_id: String, quiz_name: String) -> void:
	if attempt_history:
		attempt_history.open(quiz_id, quiz_name, Global.QUIZZES)


## A teacher's display name. Allowed by the users rules: a student may read the
## profile of a teacher whose class they joined. `true` is cache-first, so this
## costs at most one read per class per session.
func teacher_name(teacher_id: String) -> String:
	if _class_names.has(teacher_id):
		return _class_names[teacher_id]
	var col: FirestoreCollection = Firebase.Firestore.collection(USERS)
	var doc = await col.get_doc(teacher_id, true)
	var display := "Class %s" % teacher_id.substr(0, 6)
	if doc is FirestoreDocument:
		var n := str(doc.get_value("Username")).strip_edges()
		if n != "":
			display = n
	_class_names[teacher_id] = display
	return display


## Detach before freeing so a rebuilt list never shows the outgoing nodes for a
## frame.
func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func _note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(0.706, 0.729, 0.788))
	l.custom_minimum_size = Vector2(0, 60)
	quiz_container.add_child(l)


func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MAIN, 2.0)
