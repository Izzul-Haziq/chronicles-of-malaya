extends GameTestCase

## The drag & drop board must keep one fixed design canvas, otherwise a viewport
## with a different aspect stretches the diagram while the zones keep their
## absolute offsets — the boxes stop lining up with the art.

const GAME := "res://Game/Component/games/Sultan_game.tscn"
const DESIGN_SIZE := Vector2(640, 360)


func run() -> void:
	var board = (load(GAME) as PackedScene).instantiate()
	add_child(board)
	for i in 6:
		await get_tree().process_frame

	var content: Control = board.get_node_or_null("Content")
	check(content != null, "the board has a Content node")
	if content == null:
		return

	# The whole fix in one line: Content is an authored canvas, not full-rect.
	eq(content.size, DESIGN_SIZE,
		"Content is a fixed design canvas (full-rect anchors would stretch it)")

	var zones := []
	for child in board.get_node("Content/Zones").get_children():
		if child is DropZone:
			zones.append(child)
	var chips := []
	for child in board.get_node("Content/WordBank").get_children():
		if child is DropItem:
			chips.append(child)

	eq(zones.size(), 5, "5 drop zones")
	eq(chips.size(), 5, "5 chips")

	# Zone ids must be unique and every chip must point at a real one.
	var ids := {}
	for zone in zones:
		check(zone.zone_id != "", "zone '%s' has an id" % zone.name)
		check(not ids.has(zone.zone_id), "zone id '%s' is unique" % zone.zone_id)
		ids[zone.zone_id] = true
	for chip in chips:
		check(not chip.accepted_zone_ids.is_empty(),
			"chip '%s' accepts something" % chip.text.replace("\n", " "))
		for id in chip.accepted_zone_ids:
			check(ids.has(id), "chip '%s' accepts existing zone '%s'" % [chip.text.replace("\n", " "), id])

	# Every zone must land inside the design canvas, with a real size.
	var canvas := Rect2(Vector2.ZERO, DESIGN_SIZE)
	for zone in zones:
		var rect: Rect2 = board._rect_in_content(zone)
		check(rect.size.x > 1.0 and rect.size.y > 1.0,
			"zone '%s' has a usable size" % zone.zone_id)
		check(canvas.encloses(rect) or canvas.intersects(rect),
			"zone '%s' sits on the canvas" % zone.zone_id)

	# Chips are authored positions, so nothing stops them overlapping — this is
	# what made 'Penghulu Bendahari' sit on top of 'Temenggung'.
	for i in chips.size():
		for j in range(i + 1, chips.size()):
			var a: Rect2 = Rect2(chips[i].position, chips[i].size)
			var b: Rect2 = Rect2(chips[j].position, chips[j].size)
			check(not a.intersects(b),
				"chips '%s' and '%s' do not overlap" % [
					chips[i].text.replace("\n", " "), chips[j].text.replace("\n", " ")])

	board.queue_free()
	await get_tree().process_frame
