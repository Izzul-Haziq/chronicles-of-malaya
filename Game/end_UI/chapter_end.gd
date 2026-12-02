extends Control

## End-of-chapter screen. Reached from the last line of the final dialogue via
## Chapter1Scene.chapter_end().
##
## It reports what the player actually did rather than a fixed message, so the
## same scene works for every chapter.

@onready var heading: Label = %Heading
@onready var summary: Label = %Summary
@onready var stats: Label = %Stats
@onready var panel: PanelContainer = $Panel
@onready var scroll: ScrollContainer = $Panel/Margin/VBox/Scroll
@onready var chapter_select_button: Button = %ChapterSelectButton
@onready var main_menu_button: Button = %MainMenuButton
@onready var progress_button: Button = %ProgressButton

## The recap can be 3 lines or 12, so the panel is sized to its content instead
## of a fixed height — a fixed panel is either half empty or overflows.
const MAX_RECAP_HEIGHT := 150.0


func _ready() -> void:
	chapter_select_button.pressed.connect(_on_chapter_select)
	main_menu_button.pressed.connect(_on_main_menu)
	progress_button.pressed.connect(_on_progress)
	refresh()


func refresh() -> void:
	var chapter = MissionManager.get_current_chapter()
	if chapter == null:
		# Nothing left to finish: report the last chapter as the one completed.
		chapter = MissionManager.chapter_by_id("chapter_1")
	if chapter == null:
		return

	var met := []
	for beat in chapter.beats:
		if beat != null and beat.is_complete():
			met.append(beat.title)

	var total: int = chapter.beats.size()
	var done: int = chapter.done_count()
	summary.text = "\n".join(met)
	stats.text = "%d / %d Objectif · %d%%" % [done, total, chapter.percent()]

	# Two frames: the buttons only report their styled minimum size after layout.
	await get_tree().process_frame
	await get_tree().process_frame
	_fit_panel()


func _fit_panel() -> void:
	var needed: float = summary.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = clampf(needed, 0.0, MAX_RECAP_HEIGHT)
	panel.size = panel.get_combined_minimum_size()
	var screen: Vector2 = get_viewport_rect().size
	panel.position = ((screen - panel.size) * 0.5).round()


func _on_chapter_select() -> void:
	SceneTransition.change_scene_to_packed(Global.CHAPTER_SELECT)


func _on_main_menu() -> void:
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU)


func _on_progress() -> void:
	var chapter = MissionManager.get_current_chapter()
	if chapter == null:
		chapter = MissionManager.chapter_by_id("chapter_1")
	Global.open_progress_page(chapter.id if chapter != null else "")
