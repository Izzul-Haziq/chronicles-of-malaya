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

#func get_correct


#func submit():
	#result_dict.set("studentId", FirebaseManager.uid)
	#result_dict.set("teacherId", Quiz["teacherId"])
	#result_dict.set("quizId", q_id)
	#result_dict.set("score", "a")

func calculate_score() -> int:
	var score := 0
	for q in questions_cards:
		var _selected_id = q.get_selected_ids()
		var _questions_dict_id = Questions.find_custom(func(d): return d.get("id") == q.question_ID)
		if _questions_dict_id == -1:
			push_warning("calculate_score: question %s not found in Questions" % q.question_ID)
			continue
		var _correct_id = Questions[_questions_dict_id].get("correct_option_id")
		if _selected_id == _correct_id:
			score += 1
	return score


func get_wrong_questions() -> Array:
	var wrong_questions : Array = []
	for q in questions_cards:
		var _selected_id = q.get_selected_ids()
		var _questions_dict_id = Questions.find_custom(func(d): return d.get("id") == q.question_ID)
		if _questions_dict_id == -1:
			continue
		var _correct_id = Questions[_questions_dict_id].get("correct_option_id")
		if _selected_id != _correct_id:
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
		var is_correct : bool = picked == correct

		var entry : Dictionary = {
			"id": q.question_ID,
			"order": q.question_number,
			"text": q.question,
			"options": q.options,
			"correct": correct,
			"picked": picked,
			"points": q.points,
			"is_correct": is_correct,
		}
		# Explanations are the bulk of the payload and are only shown for misses.
		if not is_correct and q.explanation != "":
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
		"score": calculate_score(),
		"total": Questions.size(),
		"wrongAnswer": get_wrong_questions(),   # keep: legacy, cheap
		"answers": get_answers(),               # ← new snapshot
	}
	var saved_id := await QuizManager.submit_quiz_result(result_dict)
	if saved_id != "":
		result_dict["resultId"] = saved_id 
	QuizManager.show_result(result_dict)
