extends CanvasLayer

## Asks whether to resume a chapter or start it over.
##
## Shown by the chapter card, before the chapter scene loads, so the world never
## appears in a state the player did not choose.

signal chosen(choice: String)          # "continue" | "restart" | "cancel"

@onready var title_label: Label = %TitleLabel
@onready var text_label: Label = %TextLabel
@onready var continue_button: Button = %ContinueButton
@onready var restart_button: Button = %RestartButton
@onready var back_button: Button = %BgButton


func _ready() -> void:
	continue_button.pressed.connect(func() -> void: _choose("continue"))
	restart_button.pressed.connect(func() -> void: _choose("restart"))
	back_button.pressed.connect(func() -> void: _choose("cancel"))


## Opens the prompt and waits for the answer.
## `completed` changes the wording — a finished chapter has nothing to continue.
func open(chapter_title: String, completed: bool) -> String:
	title_label.text = chapter_title

	if completed:
		text_label.text = "You already finished this chapter.\nStart it again from the beginning?"
		continue_button.visible = false
		restart_button.text = "Start over"
	else:
		text_label.text = "You have a save in this chapter.\nContinue where you left off, or start from the beginning?"
		continue_button.visible = true
		restart_button.text = "Start over"

	show()
	return await chosen


func _choose(choice: String) -> void:
	chosen.emit(choice)
	queue_free()
