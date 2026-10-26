extends Node

var TEST_SCENE = load("uid://ct3rpuc63it2x")
var AUTH_MENU = load("uid://o5oi0a1npxks")
var MAIN_MENU = load("uid://c60voppny3tta")
var CHAPTER_SELECT = load("uid://7ttx2g8octq1")
var QUIZ_MENU = load("uid://csrkilu7mcpx2")
var QUIZ_MAIN = load("uid://c05ovo6m5hglr")
var QUIZ_TEST = load("uid://dlqisbfgjajuv")
var QUIZ_GAME = load("uid://bi357ay4m8ue")
var QUIZ_MANAGE = load("uid://bbjear3n8q8x")
var QUIZZES = load("uid://bqc6saalhctj1")

var mc_name : String = "Aiman"

func disable_UI(UI, isdisable : bool):
	if UI is Control:
		if UI is LineEdit:
			UI.editable = !isdisable
		elif UI is Button:
			UI.disabled = isdisable
	elif UI is Array:
		for node in UI:
			if node is LineEdit:
				node.editable = !isdisable
			elif node is Button:
				node.disabled = isdisable

func close_app(): ##TODO For safety measure incase need to safe data
	await SceneTransition.fade_out()
	get_tree().quit()
