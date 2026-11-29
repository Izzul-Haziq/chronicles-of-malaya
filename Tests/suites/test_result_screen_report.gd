extends GameTestCase

## The report UI is authored in result_screen.tscn, so this suite is the only
## thing that proves the scene half is wired: the nodes resolve by unique name,
## the reason menu really carries its four items (OptionButton items serialise as
## popup/item_N, which is easy to get wrong by hand), and the dialog fits the
## 640x360 design viewport instead of running off it.

const SCENE := "res://Quiz/result Screen/result_screen.tscn"
const DESIGN := Vector2(640, 360)


func run() -> void:
	var host := Control.new()
	host.size = DESIGN
	add_child(host)

	var packed = load(SCENE) as PackedScene
	check(packed != null, "result_screen.tscn loads")
	if packed == null:
		host.queue_free()
		return

	var screen = packed.instantiate()
	host.add_child(screen)
	for i in 4:
		await get_tree().process_frame

	var button: Button = screen.get_node_or_null("%ReportButton")
	var overlay: Control = screen.get_node_or_null("%ReportOverlay")
	var reason: OptionButton = screen.get_node_or_null("%Reason")
	var note: LineEdit = screen.get_node_or_null("%Note")
	var send: Button = screen.get_node_or_null("%SendButton")
	var cancel: Button = screen.get_node_or_null("%CancelButton")

	check(button != null, "ReportButton exists in the scene")
	check(overlay != null, "ReportOverlay exists in the scene")
	check(reason != null, "Reason OptionButton exists in the scene")
	check(note != null, "Note LineEdit exists in the scene")
	check(send != null, "SendButton exists in the scene")
	check(cancel != null, "CancelButton exists in the scene")
	if button == null or overlay == null or reason == null or note == null:
		host.queue_free()
		return

	# The menu is data authored in the scene, not filled by the script.
	eq(reason.item_count, 4, "the reason menu carries four options from the scene")
	if reason.item_count == 4:
		check(reason.get_item_text(0).begins_with("This is not a history"),
			"option 0 is the wrong-subject reason, got '%s'" % reason.get_item_text(0))
		check(reason.get_item_text(3).begins_with("Something else"),
			"option 3 is the catch-all reason, got '%s'" % reason.get_item_text(3))
	eq(reason.selected, 0, "a reason is preselected")

	eq(note.max_length, 300, "the note is capped at 300 characters, like the rules")
	check(not overlay.visible, "the dialog starts hidden")
	check(button.visible, "the report button is visible on a saved attempt")
	check(button.size.x > 0.0, "the report button has been laid out")
	eq(overlay.size, DESIGN, "the overlay covers the whole screen")

	# Measure the layout with the dialog open: containers only sort visible
	# children, so a hidden overlay would measure as zero and prove nothing.
	overlay.show()
	for i in 3:
		await get_tree().process_frame

	var panel := overlay.get_node_or_null("Center/Panel") as Control
	check(panel != null, "the dialog panel exists")
	if panel != null:
		print("    dialog measured: %s at %s (viewport %s)" % [panel.size, panel.global_position, DESIGN])
		check(panel.size.x <= DESIGN.x, "the dialog fits the width (%.0f <= 640)" % panel.size.x)
		check(panel.size.y <= DESIGN.y, "the dialog fits the height (%.0f <= 360)" % panel.size.y)
		check(panel.size.x > 0.0, "the dialog actually has a size")
		check(panel.global_position.x >= 0.0 and panel.global_position.y >= 0.0,
			"the dialog starts inside the screen (%s)" % panel.global_position)
		check(panel.global_position.x + panel.size.x <= DESIGN.x + 0.5,
			"the dialog does not run off the right edge")
		check(panel.global_position.y + panel.size.y <= DESIGN.y + 0.5,
			"the dialog does not run off the bottom edge")

	# The scene's own buttons drive the overlay; the script only wires signals.
	button.emit_signal("pressed")
	await get_tree().process_frame
	check(overlay.visible, "pressing Report opens the dialog")

	cancel.emit_signal("pressed")
	await get_tree().process_frame
	check(not overlay.visible, "Cancel closes the dialog without sending")

	host.queue_free()
