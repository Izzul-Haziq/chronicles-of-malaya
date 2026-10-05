extends Node



#
#signal quiz_ready
#
#var quiz_id := ""
#var questions: Array = []
#var selected := {}   # question_id -> Array of option ids
#
#func start_quiz(p_quiz_id: String) -> void:
	#quiz_id = p_quiz_id
	#selected.clear()
	#questions = (await FirebaseManager.get_questions(p_quiz_id)).duplicate(true)
	#for q in questions:
		#q.options.shuffle()      # shuffle the copy, never the cached original
	#quiz_ready.emit()
#
#func set_selected(question_id: String, ids: Array) -> void:
	#selected[question_id] = ids
#
#func calculate_score() -> int:
	#var score := 0
	#for q in questions:
		#var picked: Array = selected.get(q.id, [])
		#if picked == [q.correct_option_id]:
			#score += int(q.points)
	#return score
#
#func submit_result(student_id: String, teacher_id: String) -> bool:
	#return await FirebaseManager.add_result({
		#"quizId": quiz_id,
		#"studentId": student_id,
		#"teacherId": CreatorID,
		#"score": calculate_score(),
	#})
