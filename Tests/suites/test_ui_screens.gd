extends GameTestCase

## The two full-screen flows that sit outside the chapter: the "continue or start
## over" prompt and the chapter end screen. Both are easy to break silently
## because nothing in the game notices a wrong panel — only the player does.

const PROMPT := "res://Scene/Chapter Start/chapter_start_prompt.tscn"
const END_SCREEN := "res://Game/end_UI/chapter_end.tscn"


func run() -> void:
	await _test_start_prompt()
	await _test_end_screen()


func _test_start_prompt() -> void:
	print("=== chapter start prompt ===")
	var prompt := (load(PROMPT) as PackedScene).instantiate()
	add_child(prompt)
	await get_tree().process_frame

	check(prompt.get_node_or_null("%TitleLabel") is Label, "has a title label")
	check(prompt.get_node_or_null("%TextLabel") is Label, "has a body label")
	check(prompt.get_node_or_null("%ContinueButton") is Button, "has a Continue button")
	check(prompt.get_node_or_null("%RestartButton") is Button, "has a Start over button")

	# open() sets its labels, then waits for the answer — calling it without
	# awaiting lets us inspect the state.
	prompt.open("Warisan Negara Bangsa", false)
	await get_tree().process_frame
	eq(prompt.get_node("%TitleLabel").text, "Warisan Negara Bangsa", "title shows the chapter")
	check(prompt.get_node("%ContinueButton").visible, "Continue is offered for a live save")
	check(prompt.get_node("%RestartButton").visible, "and Start over too")

	prompt.queue_free()
	await get_tree().process_frame

	var finished := (load(PROMPT) as PackedScene).instantiate()
	add_child(finished)
	await get_tree().process_frame
	finished.open("Warisan Negara Bangsa", true)
	await get_tree().process_frame
	check(not finished.get_node("%ContinueButton").visible,
		"a finished chapter does not offer Continue")
	check(finished.get_node("%RestartButton").visible, "but it does offer Start over")

	finished.queue_free()
	await get_tree().process_frame


func _test_end_screen() -> void:
	print("=== chapter end screen ===")
	MissionManager.reset_progress()

	# Half a chapter, so the recap has something in it.
	MissionManager.report_progress("found_forest")
	MissionManager.report_progress("well")
	MissionManager.report_progress("daud_talk")

	var screen := (load(END_SCREEN) as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame

	check(screen.get_node_or_null("%Heading") is Label, "has a heading")
	check(screen.get_node_or_null("%Summary") is Label, "has a recap label")
	check(screen.get_node_or_null("%Stats") is Label, "has a stats label")
	check(screen.get_node("%ChapterSelectButton") is Button, "has a working Chapter select button")
	check(screen.get_node("%MainMenuButton") is Button, "has a working Main menu button")
	check(screen.get_node("%ProgressButton") is Button, "has the online progress button")
	check(not screen.get_node("%ProgressButton").text.is_empty(),
		"and the progress button is labelled")

	var summary: String = screen.get_node("%Summary").text
	check(summary.contains("Di dalam Hutan"), "recap lists a completed scene")
	check(not summary.contains("Gerbang Istana"), "recap skips scenes not reached yet")

	var stats: String = screen.get_node("%Stats").text
	check(stats.contains("3 / 8"), "stats count the scenes: %s" % stats)

	# The panel must fit on a 640x360 screen — this is what "messed up" looked like.
	var panel: Control = screen.get_node("Panel")
	var screen_size: Vector2 = screen.get_viewport_rect().size
	check(panel.size.y <= screen_size.y, "the panel is not taller than the screen (%.0f)" % panel.size.y)
	check(panel.size.y > 0.0, "the panel has been sized at all")

	screen.queue_free()
	await get_tree().process_frame
	MissionManager.reset_progress()
