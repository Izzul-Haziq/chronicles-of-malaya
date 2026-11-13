extends Control

## Shown instead of the game when the signed-in account is a teacher.
##
## Teaching lives on the website (quiz editor, class codes, results, reports), so
## the game has nothing to offer a Role 1 account. Blocking here keeps teachers
## out of the student flow without weakening any Firestore rule: the rules still
## let a teacher read their own quizzes for the editor on the site.

const TEACHER_URL := "https://chronicles-of-malaya.web.app/#/teacher"

@onready var open_button: Button = %OpenButton
@onready var logout_button: Button = %LogoutButton


func _ready() -> void:
	open_button.pressed.connect(_open_dashboard)
	logout_button.pressed.connect(FirebaseManager.logout_account)


func _open_dashboard() -> void:
	#OS.shell_open(TEACHER_URL)
	Global.open_cct(TEACHER_URL)
