# Drag & Drop Mini Game — Component Reference

> Hand-off document for AI agents / developers working in **chronicles-of-malaya**.
> Everything here is already integrated into this project. Read this before touching
> `Game/Component/drag_drop/` or the scenes in `Game/Component/games/`.

---

## 1. What this is

A self-contained, editor-authored drag & drop quiz ("match the label to the slot")
minigame for Godot 4. A game is a **scene**, not a script: you place drop zones and
label chips visually in the editor, and the board handles dragging, validation,
feedback and the result screen.

No autoload, no plugin, no project setting is required. The only integration surface
is: instantiate a game scene, `await` it, read a `Dictionary`.

**Godot version:** written against stable Godot 4.x APIs; runs on the project's 4.7.
It was verified headlessly on 4.2.2 (pure 4.x APIs only).

---

## 2. File map

| Path | Role |
|---|---|
| `res://Game/Component/drag_drop/drag_drop_board.gd` | Board logic (`class_name DragDropBoard`, extends `Control`) |
| `res://Game/Component/drag_drop/drag_drop_board.tscn` | **Board template** — the UI you copy/inherit per game |
| `res://Game/Component/drag_drop/drop_zone.gd` | `class_name DropZone`, extends `Control` — one drop target |
| `res://Game/Component/drag_drop/drop_zone.tscn` | Zone scene (Control + optional hint `Label`) |
| `res://Game/Component/drag_drop/drop_item.gd` | `class_name DropItem`, extends `PanelContainer` — one draggable chip |
| `res://Game/Component/drag_drop/drop_item.tscn` | Chip scene (PanelContainer + `Label` + optional `TextureRect`) |

Existing games in this project:

| Scene | State |
|---|---|
| `res://Game/Component/games/Sultan_game.tscn` | Working reference: 5 zones, 5 chips, one chip accepts 3 zones |
| `res://Game/Component/games/sultan_drag_game.tscn` | Scaffold: 1 zone + 1 chip, `zone_id`/`accepted_zone_ids` not filled in yet |

The three `class_name` identifiers are global: `DragDropBoard`, `DropZone`, `DropItem`.
Do not rename them — the board finds its children with `child is DropZone` /
`child is DropItem`.

---

## 3. Public API

```gdscript
class_name DragDropBoard
extends Control

signal completed(result: Dictionary)
```

| Member | Type | Description |
|---|---|---|
| `DragDropBoard.play(scene, parent = null)` | **static**, awaitable → `Dictionary` | Loads a game scene (`String` path or `PackedScene`), puts it on a `CanvasLayer` (layer 128) over `parent` (default `current_scene`), and returns the result. Frees the layer afterwards. |
| `start()` | awaitable → `Dictionary` | For a board already placed in a scene as a child. Resets, shows, and returns the result. |
| `restart()` | `void` | Sends every chip home, clears placements/attempts/tints, hides the result panel. Does not await. |
| `result()` | `Dictionary` | Current progress at any time. |
| `is_complete()` | `bool` | `true` once every chip is placed correctly. |
| `completed` | signal | Emitted when the game finishes (after the player presses **Continue** if the result screen is on). |

### Result dictionary

```gdscript
{ "correct": int, "total": int, "attempts": int }
```

| Key | Meaning |
|---|---|
| `correct` | chips correctly placed (equals `total` on completion) |
| `total` | number of `DropItem` children collected |
| `attempts` | wrong drops in `BOUNCE` mode, or failed Checks in `CHECK` mode |

`play()` / `start()` return `{}` (empty) if they could not run — a bad scene path, no
parent available, or a scene root that is not a `DragDropBoard`. **Always guard for
this:** `if result.is_empty():`.

### Usage

```gdscript
# A) Overlay, one line (most common)
var result: Dictionary = await DragDropBoard.play("res://Game/Component/games/Sultan_game.tscn")

# B) Board placed in the scene as a child (hide it until needed)
@onready var board: DragDropBoard = $DragDropGame
var result: Dictionary = await board.start()

# C) Signal style
board.completed.connect(_on_drag_drop_finished)

if result.is_empty():
    push_error("drag & drop game did not run")
elif result.correct == result.total:
    print("solved with %d wrong attempt(s)" % result.attempts)
```

---

## 4. Scene structure (do not rename these nodes)

```
DragDropBoard        (Control, script = drag_drop_board.gd)
├── Backdrop         (ColorRect, dim layer, mouse_filter = STOP)
├── Content          (Control)          ← the board, in "image pixels"
│   ├── Background   (TextureRect)      ← draws at the texture's NATURAL size
│   ├── Zones        (Control)          ← children must be DropZone instances
│   └── WordBank     (Control)          ← children must be DropItem instances
├── CheckButton      (Button, hidden unless wrong_behavior == CHECK)
└── ResultPanel      (Control, hidden)
    ├── Dim          (ColorRect)
    └── Panel        (PanelContainer)
        └── Layout   (VBoxContainer)
            ├── ResultLabel     (Label)
            └── ContinueButton  (Button)
```

The script resolves nodes by path; `ResultPanel`, `ResultLabel` and `ContinueButton`
are looked up with `get_node_or_null()`, so a trimmed-down board still works
(it just falls back to a plain delay instead of a result screen).

**Important — `Content` is the coordinate space.** All zone rects and chip start
positions are authored in `Content`'s local pixels. `Content` is scaled to fit the
board's own rect at runtime (`scale_mode`), so authoring at the project's base
resolution (640×360) means a 1:1 scale.

`Background` uses `expand_mode = KEEP_SIZE` / `stretch_mode = SCALE`, so the image is
drawn at its **natural pixel size**. Do not stretch it to `Content`'s size by
changing its anchors to full-rect — that distorts the diagram and zones stop lining
up with the boxes. Size the image itself (e.g. 374×360 for a full-height diagram at
640×360) instead.

---

## 5. Authoring a new game

1. **Duplicate** `drag_drop_board.tscn` into `Game/Component/games/YourGame.tscn`
   (copy/paste in the FileSystem dock). Optionally instead create a new scene and
   *Inherit* it — inheriting means future template fixes propagate.
2. Select **`Content`** and set its size to your base resolution (this project:
   `640 × 360`). It currently uses full-rect anchors in existing scenes, which also
   works — but a fixed size gives you a predictable, fixed coordinate space.
3. Select **`Background`**, assign your diagram texture, and set its size to the
   image's real pixel size (keep aspect).
4. Add drop zones: right-click **`Content/Zones`** → *Instantiate Child Scene* →
   `drop_zone.tscn`. Move/resize it over a box in the diagram, then set:
   - `zone_id` (required, unique) — e.g. `"sultan"`
   - `hint_text` (optional) — faint text inside the box
   A red outline + the `zone_id` are drawn **in the editor only**, so you can align
   them. Set `show_zone_outlines = true` on the board to see them at runtime.
5. Add chips: right-click **`Content/WordBank`** → *Instantiate Child Scene* →
   `drop_item.tscn`. Set:
   - `text` (multiline allowed, use `\n` in the inspector via Shift+Enter)
   - `font_size` (`0` = keep the scene's font size)
   - `accepted_zone_ids` — one or more zone ids
   - `texture` (optional, replaces text)
6. Position each chip where it should start (the "word bank").
7. Configure the board root (`wrong_behavior`, result screen, sounds, tints, …).

### Zone / chip properties

**`DropZone`** (`Control`)

| Property | Default | Notes |
|---|---|---|
| `zone_id` | `""` | Matched against `DropItem.accepted_zone_ids`. Must be unique. Empty = can never accept anything (warning). |
| `hint_text` | `""` | Optional placeholder text; hidden when empty. |
| `show_outline` | `false` | Runtime outline. Editor always shows one. |

Zones are `mouse_filter = IGNORE`; hit-testing is done by the board, not by the zone.

**`DropItem`** (`PanelContainer`, auto-sizes to its text)

| Property | Default | Notes |
|---|---|---|
| `text` | `""` | Ignored when `texture` is set. |
| `texture` | `null` | Image instead of text. |
| `font_size` | `0` | `0` = use the `Label`'s own size from `drop_item.tscn`. |
| `accepted_zone_ids` | `[]` | **Several ids = several valid drop targets.** |

Chips are `PanelContainer`s, so their width follows the text automatically — you set
only the start position. Style (fill/border radius) lives in `drop_item.tscn`'s
`StyleBoxFlat`; font size/colour on its `Label`.

---

## 6. Board properties (Inspector, saved in the game scene)

| Property | Default | Description |
|---|---|---|
| `wrong_behavior` | `BOUNCE` | `BOUNCE`: correct drops lock in, wrong drops bounce back. `CHECK`: chips snap into any zone, the **Check** button validates everything. |
| `completion_delay` | `0.3` | Only used when there is no result screen. |
| `show_result_screen` | `true` | Show `ResultPanel` on completion; `completed` fires only after **Continue**. |
| `result_format` | `"Complete!\n%d / %d correct\nAttempts: %d"` | `%d` args are `correct, total, attempts` (in that order). Empty string keeps the scene's label text. |
| `scale_mode` | `FIT` | `FIT` inside the rect, `FILL` cover, `NONE` authored size centred. |
| `show_zone_outlines` | `false` | Draw zone outlines at runtime. |
| `dim_backdrop` | `true` | Dim the area behind the board. |
| `backdrop_color` | `Color(0,0,0,0.45)` | |
| `correct_tint` | `Color(0.55, 1.75, 0.65)` | `modulate` multiplier on a chip (>1 brightens). |
| `wrong_tint` | `Color(1.9, 0.45, 0.45)` | |
| `correct_sound` / `wrong_sound` / `complete_sound` | `null` | `AudioStream`, one-shot `AudioStreamPlayer` per play. |

---

## 7. Rules & behaviour

- **Matching:** a drop is accepted when the zone under the chip's centre has a
  `zone_id` listed in that chip's `accepted_zone_ids`. One chip may accept any number
  of zones; each zone holds **one** chip (first-come).
- **`BOUNCE`:** accepted drop → chip centres in the zone, green flash, `correct_sound`
  and the zone becomes locked. Rejected drop (wrong zone, occupied zone, or nothing)
  → red flash, `wrong_sound`, `attempts += 1`, chip animates home.
- **`CHECK`:** any chip snaps into any free zone (displacing an unvalidated chip).
  Pressing **Check** locks every correct one and sends the wrong ones home, counting
  one attempt for the batch.
- **Completion:** when every chip is placed. If `show_result_screen` is on, the
  result panel appears and the game **waits** for Continue before emitting
  `completed`.
- **Chip auto-fit:** if a chip is wider/taller than its zone it is scaled down to fit
  (e.g. "Penghulu Bendahari" → 0.66). Scale resets when the chip is picked up or
  sent home, and on `restart()`.
- **Input:** mouse **and** touch. Dragging is handled in `_input` at the node level
  (not `gui_input`), so it works over other UI and does not depend on
  `emulate_mouse_from_touch`. Only one drag at a time; extra fingers are ignored.
  Buttons (`Check`, `Continue`) are normal `Button`s and rely on Godot's default
  touch→mouse emulation, which is on by default — leave it on.

---

## 8. Resolution: this project is 640×360

`project.godot` → `window/size/viewport_width = 640`, `viewport_height = 360`,
`stretch/mode = canvas_items`, `aspect = expand`.

- Author `Content` at **640×360** so `scale = 1.0`. A portrait diagram + bottom word
  bank does not fit 360 px of height, so the reference game puts the diagram on the
  **left (≈374 px wide)** and the chips in a **column on the right (x ≈ 400)**.
- Font size ~14 for chips, ~16–18 for result text.
- If `Content` is authored much larger (e.g. 1280×720) everything is halved and 14 px
  text becomes ~7 px — unreadable. Keep it at the base resolution.
- `aspect = expand` means wider phones/tablets get a wider viewport; with
  `scale_mode = FIT` the board stays centred and correct. With `Content` full-rect
  anchored (as in the current scenes) the layout is instead left-aligned and simply
  gets extra empty space on the right — also fine, just a different look.

---

## 9. Integration pattern for this project

```gdscript
# e.g. on an Interactable Area / NPC trigger
extends Node

const SULTAN_GAME := "res://Game/Component/games/Sultan_game.tscn"

@export_file("*.tscn") var drag_game_scene: String = SULTAN_GAME
var _playing := false

func _on_interact() -> void:
	if _playing:
		return
	_playing = true
	var result: Dictionary = await DragDropBoard.play(drag_game_scene)
	_playing = false

	if result.is_empty():
		push_error("drag & drop game failed to run: %s" % drag_game_scene)
		return

	# `correct == total` is guaranteed on the normal path, but check anyway.
	if result.correct == result.total:
		GameState.complete_drag_drop(...)   # whatever your progression uses
```

Notes:

- `play()` returns **after the player presses Continue**, so it is safe to gate story
  progression / rewards on it.
- It builds its own `CanvasLayer` (layer 128) and frees it afterwards — you do not
  need to add anything to the tree.
- Do not call `play()` twice for the same game concurrently; the second overlay would
  appear on top. Use a `_playing` guard as above (the reference implementation in the
  standalone prototype used exactly this).
- If you prefer the board to live in the chapter scene, instance the game scene as a
  child, set `visible = false`, and `await board.start()`.

---

## 10. Pitfalls / checklist

Run through this when something "does nothing":

- [ ] **`Content/Zones` and `Content/WordBank` children are real `DropZone` /
      `DropItem` instances.** If a node shows `script = null` in the `.tscn`, its
      script was detached and the board will silently collect nothing. Instances
      should not override `script` at all.
- [ ] **Every zone has a non-empty, unique `zone_id`.**
- [ ] **Every chip lists at least one existing `accepted_zone_ids` entry.** Typos are
      reported as `push_error("DropItem '...' accepts unknown zone id '...'")` and
      the chip becomes impossible to place.
- [ ] **Zones have non-zero width/height.** In a `.tscn`, a zone needs *both*
      `offset_left`/`offset_right` (and top/bottom). A missing `offset_right` yields a
      zero-width, unhittable zone.
- [ ] **`Content` size matches your design resolution**, and `Background` is at its
      natural pixel size (not stretched to `Content`).
- [ ] **Number of chips ≤ number of zones**, otherwise the game can never complete
      (warning is printed).
- [ ] Duplicate `zone_id`s are reported with `push_error` at `_ready`.
- [ ] The board must be inside the tree (and have a parent rect) before `start()`;
      `start()` awaits `ready` automatically but needs a visible ancestor to show up.

Warnings/errors the board emits at `_ready` (check the Output panel):

| Message | Cause |
|---|---|
| `DropZone '<node>' has no zone_id ...` | empty `zone_id` |
| `Duplicate DropZone id '<id>' ...` | two zones share an id |
| `DropItem '<node>' accepts unknown zone id '<id>'` | typo in `accepted_zone_ids` |
| `DropItem '<node>' has no accepted_zone_ids ...` | chip can never be placed |
| `There are more items (n) than zones (m); the game can never complete.` | too many chips |

---

## 11. Verifying a game scene quickly

Temporary script (delete afterwards) — prints what the board actually collected:

```gdscript
extends SceneTree

func _init() -> void:
	_run()

func _run() -> void:
	await process_frame
	var board = load("res://Game/Component/games/Sultan_game.tscn").instantiate()
	root.add_child(board)
	await process_frame
	await process_frame
	print("zones=", board._zones.size(), " items=", board._items.size())
	for z in board._zones:
		print("  zone '%s' %s" % [z.zone_id, board._rect_in_content(z)])
	for it in board._items:
		print("  item '%s' accepts %s" % [it.text, it.accepted_zone_ids])
	quit(0)
```

Run with: `godot --headless --path <project> --script res://_verify.gd`

Expected for `Sultan_game.tscn`: `zones=5 items=5`, every zone 100–155 px wide.

---

## 12. Known limitations

- One chip per zone; no shared/stacked zones.
- No keyboard or gamepad navigation (pointer/touch only).
- No shuffle/randomisation of the word bank — chip start positions are authored, and
  chips have different widths, so shuffling positions would overlap them. Randomise
  by reordering the chips' `text` at runtime if you need variety.
- No per-item hint/sound; feedback is board-wide (`correct_tint`, `wrong_tint`, sounds).
- Chip auto-fit scales the whole chip (text included) when the zone is smaller.
- `completed` fires once per run; call `restart()` (and `start()`) for a replay.
