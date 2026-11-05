extends Control
class_name Quiz_Game

@onready var card_track: Card_Track = $Card_Track
@onready var submit_button: Button = %SubmitButton
@onready var menu_button: Button = %MenuButton
@onready var quiz_pause: Control = $Quiz_Pause

var q_id : String
var Quiz : Dictionary
var Questions : Array
# Called when the node enters the scene tree for the first time.

func setup(quiz_id : String):
	q_id = quiz_id

func _ready() -> void:
	menu_button.pressed.connect(quiz_pause.pause)
	submit_button.hide()
	card_track.final_card.connect(submit_button.show)
	
	q_id = await QuizManager.get_quiz_game()
	if !q_id:
		return
	
	await get_quiz_dict()

func get_quiz_dict():
	# Clear any previously loaded cards (handles retry case)
	for card in questions_cards:
		if is_instance_valid(card):
			card.queue_free()
	questions_cards.clear()
	card_track.clear_cards()          # see note below

	LoadingOverlay.is_loading(true)
	Quiz = await QuizManager.load_quiz_with_retry(q_id)
	LoadingOverlay.is_loading(false)
	if Quiz.is_empty():
		RetryScreen.show_retry(get_quiz_dict)
		return

	Questions = Quiz.get("questions", [])      # ← defensive (Bug 3)
	for q in Questions:
		init_card(q)

	# Disconnect any previous connection before reconnecting
	if submit_button.pressed.is_connected(submit_result):
		submit_button.pressed.disconnect(submit_result)
	submit_button.pressed.connect(submit_result.bind(FirebaseManager.uid, Quiz.get("teacherId", "")))
	return

var questions_cards : Array[questions_card]
var questions_card_node = preload("uid://bk2b5dcjwvcd4")
func init_card(question_dict : Dictionary):
	var initialized_card : questions_card = questions_card_node.instantiate()
	initialized_card.setup(question_dict)
	
	card_track.add_card(initialized_card)
	questions_cards.append(initialized_card)

func _credit(question_type: String, picked: Variant, correct: Variant) -> float:
	var correct_ids : Array = (correct if correct is Array else []).map(func(id): return str(id))
	if correct_ids.is_empty():
		return 0.0

	var picked_ids : Array = (picked if picked is Array else []).map(func(id): return str(id))
	var k := 0
	for id in picked_ids:
		if correct_ids.has(id):
			k += 1
	var w := picked_ids.size() - k

	if w == 0 and k == correct_ids.size():
		return 1.0

	if question_type != "multiple":
		return 0.0

	return maxf(0.0, float(k - w) / float(correct_ids.size()))

func calculate_score() -> float:
	var score := 0.0
	for q in questions_cards:
		var _questions_dict_id = Questions.find_custom(func(d): return d.get("id") == q.question_ID)
		if _questions_dict_id == -1:
			push_warning("calculate_score: question %s not found in Questions" % q.question_ID)
			continue
		var entry : Dictionary = Questions[_questions_dict_id]
		score += _credit(q.question_type, q.get_selected_ids(), entry.get("correct_option_id", []))
	return score


func get_wrong_questions() -> Array:
	var wrong_questions : Array = []
	for q in questions_cards:
		var _questions_dict_id = Questions.find_custom(func(d): return d.get("id") == q.question_ID)
		if _questions_dict_id == -1:
			continue
		var entry : Dictionary = Questions[_questions_dict_id]
		var credit := _credit(q.question_type, q.get_selected_ids(), entry.get("correct_option_id", []))
		if credit < 1.0:
			wrong_questions.append(q.question_number)
	return wrong_questions

func get_answers() -> Array:
	var answers : Array = []
	for q in questions_cards:
		var index := Questions.find_custom(func(d): return d.get("id") == q.question_ID)
		if index == -1:
			continue
		var picked : Array = q.get_selected_ids()
		var correct : Array = Questions[index].get("correct_option_id", [])
		var credit := _credit(q.question_type, picked, correct)

		var entry : Dictionary = {
			"id": q.question_ID,
			"order": q.question_number,
			"text": q.question,
			"options": q.options,
			"correct": correct,
			"picked": picked,
			"is_correct": credit >= 1.0,
			"credit": snappedf(credit, 0.01),
		}
		# Explanations are the bulk of the payload and are only shown for misses.
		if credit < 1.0 and q.explanation != "":                      # ← was not is_correct
			entry["explanation"] = q.explanation

		answers.append(entry)
	return answers

var result_dict : Dictionary
func submit_result(student_id: String, teacher_id: String):
	if Questions.is_empty():
		push_error("submit_result: quiz has no questions")
		return
	if teacher_id == "":
		push_error("submit_result: quiz missing teacherId")
		return
	# ... rest unchanged ...
	result_dict = {
		"quizId": q_id,
		"studentId": student_id,
		"teacherId": teacher_id,
		"score": snappedf(calculate_score(), 0.01),
		"total": Questions.size(),
		"attempt": QuizManager.consume_attempt(),
		"wrongAnswer": get_wrong_questions(),   # keep: legacy, cheap
		"answers": get_answers(),               # ← new snapshot
	}
	var saved_id := await QuizManager.submit_quiz_result(result_dict)
	if saved_id != "":
		result_dict["resultId"] = saved_id
	QuizManager.show_result(result_dict)
