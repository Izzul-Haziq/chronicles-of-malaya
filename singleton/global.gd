extends Node

const TEST_SCENE = preload("uid://ct3rpuc63it2x")
const AUTH_MENU = preload("uid://o5oi0a1npxks")
const MAIN_MENU = preload("uid://c60voppny3tta")
var CHAPTER_SELECT = load("uid://7ttx2g8octq1")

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

func close_app(): ## For safety measure incase need to safe data
	get_tree().quit()
