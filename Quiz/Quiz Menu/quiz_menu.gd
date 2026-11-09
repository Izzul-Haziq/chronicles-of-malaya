extends Control

## The chapter quiz list. Its cards are hand-placed in quiz_menu.tscn (unlike the
## Quizzes scene, which builds them from Firestore), so their "View previous
## attempts" signals are wired here once.

@onready var question_container: VBoxContainer = %QuestionContainer
@onready var attempt_history: Control = %AttemptHistory


func _ready() -> void:
	for card in question_container.get_children():
		if card.has_signal("history_requested"):
			card.history_requested.connect(_on_history_requested)


func _on_history_requested(quiz_id: String, quiz_name: String) -> void:
	if attempt_history:
		attempt_history.open(quiz_id, quiz_name, Global.QUIZ_MENU)


func _on_back_button_pressed() -> void:
	SceneTransition.change_scene_to_packed(Global.QUIZ_MAIN, 2.0)
