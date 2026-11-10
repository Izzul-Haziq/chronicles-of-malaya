# Class list & attempt history — implementation notes

Applied: 9 November 2026. Godot 4.7.2.

Two features:

1. **Class picker** — a student in more than one class chooses which class's quizzes to see.
2. **Attempt history** — a History button on each quiz card opens a popup listing that student's
   attempts; each row's *Review* button opens the website's review page.

The review page is **not** rebuilt in Godot. The per-question detail (correct answers,
explanations, partial credit) lives in the `resultDetails` document and is rendered once, on the
web. The game only lists the attempts.

---

## Files changed

| File | Change |
|---|---|
| `Script/grade.gd` | **New.** Grade thresholds + helpers, one copy |
| `Quiz/Quiz Menu/Attempt History/attempt_history.gd` | **New.** The popup (UI built in code) |
| `Quiz/Quizzes/quizzes.gd` | Rewritten: class picker, empty states, popup wiring |
| `Quiz/Quizzes/quizzes.tscn` | Added `ClassTitle` and `ClassContainer` nodes |
| `Quiz/Quiz Menu/Quiz Card/quiz_card.gd` | `history_requested` signal, History button, Lock overlay off |
| `Quiz/Quiz Main/quiz_main.gd` | "Join Another Class" instead of disabling the button |
| `Quiz/Quiz Main/class_join.gd` | Refresh the buttons after a successful join |
| `Quiz/result Screen/result_screen.gd` | Uses `GradeUtil`, guards `total == 0` |
| `singleton/FirebaseManager.gd` | `list_results` / `list_results_student`: no `order_by` |

Backups of the two rewritten files: `quizzes.gd.bak`, `quiz_card.gd.bak`. Delete them once
playtesting passes.

---

## A. Class list

### Why it was needed

`quizzes.gd` did:

```gdscript
var teach_id : Array = FirebaseManager.UserData.get("TeacherID")
if teach_id[0]:
```

Three defects:

| Defect | Trigger |
|---|---|
| `get("TeacherID")` returns **null** if the key is missing → assigning null to an `Array`-typed var is a runtime error | Any profile written before joining a class |
| `[0]` on an empty array → index out of range | Left every class, or a new account |
| Only `[0]` used | A student in two classes never sees the second |

### What it does now

`FirebaseManager.TeacherID` is the **parsed** copy — filled by `parse_data()` only when
`Role == 0`, only from a real `Array`. UI code must never read `UserData` directly.

- **0 classes** → "You have not joined a class yet."
- **1 class** → straight to that class's quizzes (no extra tap, same as before)
- **2+ classes** → `ClassTitle` + one button per class; tapping loads that class only

Teacher names come from `users/{uid}`. The users rules already allow this:

```javascript
allow read: if signedIn() && request.auth.uid != userId
              && exists(userPath(request.auth.uid))
              && userId in get(userPath(request.auth.uid)).data.get('TeacherID', []);
```

`get_doc(teacher_id, true)` is cache-first, so it costs at most one read per class per session.
If the name cannot be read, the button falls back to `Class <first 6 chars of uid>`.

### Scene nodes added to `quizzes.tscn`

Between `TitleLabel` and `ScrollContainer`, both `unique_name_in_owner = true`:

```
MarginContainer/Vbox
├─ TitleLabel
├─ ClassTitle       Label, visible = false, font_size 14
├─ ClassContainer   VBoxContainer, separation 8
└─ ScrollContainer
   └─ QuizContainer
```

They sit **outside** the ScrollContainer so the picker does not scroll away with the cards.

### Joining a second class

`quiz_main.gd` used to disable *Join Class* as soon as one class existed, so the picker could
never show more than one entry. Now:

- 0 classes → "Join Class", *Quizzes* disabled
- 1+ classes → "Join Another Class", *Quizzes* enabled

`class_join.gd` calls `owner.button_update()` after a successful join, because
`Join_class()` re-parses the profile but the buttons were drawn before that.

---

## B. Attempt history

### The popup

`Quiz/Quiz Menu/Attempt History/attempt_history.gd` — UI built in code (a dim ColorRect, a
PanelContainer with a header, a ScrollContainer of rows, and an empty-state label). No `.tscn`.

`quizzes.gd` creates **one** instance in `_ready()` and adds it last, so it draws over the cards
and the back button:

```gdscript
_history = AttemptHistoryScript.new()
add_child(_history)
```

`quiz_card` emits `history_requested(quiz_id, quiz_name)`; the Quizzes scene opens the popup. A
popup per card would have been clipped by the ScrollContainer, so there is exactly one.

### Row contents

Everything comes from `results` — **no `resultDetails` read**, so a row costs nothing extra:

- `Attempt N` — from the `attempt` field, or the row's position for results written before that
  field existed
- `score / total` and percent, with a guard for results that have no `total`
- grade word (from `Script/grade.gd`)
- `N to review` — length of `wrongAnswer`, which holds every question scoring **under full
  credit**, so it counts misses *and* partials
- date (`format_time_short`)
- **Review** → `https://chronicles-of-malaya.web.app/#/result?resultId=…&from=student`

`from=student` makes the website's Back button return to the student's own results tab instead of
inferring a destination from the role.

### Auth note on the web hand-off

The game's Firebase session does not travel to the browser, so the first *Review* tap on a device
lands on the site's login page. The `?next=` chain returns the student to that exact review
afterwards, and the browser session then persists — so it is a once-per-device cost, not
once-per-review.

### The Lock overlay

`quiz_card.tscn` has a `Lock` Control covering the whole card (drawn after `Panel`), with
`mouse_filter = 2` (IGNORE). So a History button would have been **invisible but still
clickable** when the card was locked — which is exactly when a student wants it.

`update()` now reads:

```gdscript
lock.visible = is_locked if Engine.is_editor_hint() else false
```

The editor preview still shows the locked look. In game, the disabled *Enter* button ("No
attempts left") and `Attempts used: 3 of 3` already communicate the state.

### The History button

Created in code in `button_setup()` and inserted **left of** `Enter`, so:
- the card scene needs no edits,
- it inherits the card's Tengoku theme automatically,
- a long title still cannot slide under the buttons (they stay in the HBox flow).

Hidden for a teacher's own card (no attempts of their own to review there).

---

## C. Result queries — correction

**An earlier draft of this section claimed these queries would fail. That was wrong.**
The live project had these indexes, created by hand in the console:

| Collection | Fields |
|---|---|
| `quizzes` | `teacherId` ↑, `updated_at` ↓ |
| `results` | `studentId` ↑, `quizId` ↑, `submitted_at` ↑ |
| `results` | `quizId` ↑, `teacherId` ↑, `submitted_at` ↓ |

So `order_by("submitted_at")` worked, and neither function was ever broken.

Both still drop `order_by` and sort locally, but for a different reason: two of those indexes
were **not** declared in `firestore.indexes.json`, and `firebase deploy --only firestore:indexes`
deletes indexes that the file omits. Depending on them would have made the game fragile against
a routine deploy. Sorting a handful of documents locally costs nothing.

```gdscript
out.sort_custom(func(a, b): return _time_unix(a, "submitted_at") > _time_unix(b, "submitted_at"))
```

`_time_unix()` works because the plugin turns `timestampValue` into
`{year, month, day, …}` via `Time.get_datetime_dict_from_string`.

`count_results()` is unrelated — it has no `order_by`, which is why the quiz cards have always
been able to show "2 of 3".

### Index file synced

`firestore.indexes.json` now declares **all five** indexes in the project, so
`firebase deploy --only firestore:indexes` is safe to run. Before that change it listed two, and
a deploy would have **deleted** the other three — breaking quiz listing
(`(teacherId, updated_at)`) and attempt history.

If an index is ever added by hand in the console, add it to the file in the same sitting.

---
## D. Grade thresholds

`Script/grade.gd` holds them once:

| Percent | Word |
|---|---|
| `< 50` | Failed |
| `50–64` | Passed |
| `65–84` | Good |
| `85+` | Excellent |

`result_screen.gd` and the popup both use it. The website mirrors the same numbers in
`data.js -> gradeFor()`. **If one changes, all three must change.**

Used through `const GradeUtil = preload("res://Script/grade.gd")` rather than a global
`class_name`, so a fresh checkout compiles without the editor having rebuilt its class cache.

---

## E. Manual test checklist

Only a real run can settle these.

1. **Student, 0 classes** → "You have not joined a class yet"; no crash.
2. **Student, 1 class** → that class's quizzes directly, no picker.
3. **Student, 2 classes** → two teacher-name buttons; tapping one lists only that class.
4. Join another class → buttons update, Quizzes enabled, new class appears in the picker.
5. **Locked card** (attempt limit reached) → History visible and tappable; Enter disabled with
   "No attempts left".
6. History on a quiz never attempted → "You have not attempted this quiz yet."
7. History with attempts → newest-first query shown oldest-first, `Attempt 1` = first attempt.
8. **Legacy result** (no `attempt`, no `total`) → derived number, no `0`, no division by zero.
9. Review → browser opens the correct attempt; after signing in once, later taps land straight on
   the review.
10. Teacher's own quiz card (if reachable here) → Edit, no History button.

Headless parse check used:

```powershell
$godot = "…\Godot_v4.7.2-stable_win64.exe"
$proj  = "…\Project\chronicles-of-malaya"
& $godot --headless --path $proj "res://Quiz/Quizzes/quizzes.tscn" --quit-after 3
```

Do **not** use `--check-only --script`: it reports false `Identifier not found: FirebaseManager`
errors because autoloads are not registered in that mode.

---

## F. Known gaps

- `list_results()` (teacher-side) has no UI caller, so its fix is untested in practice.
- The popup lists `results` only. If a result has no `resultDetails` sibling (written before the
  snapshot existed), the website's review falls back to matching by question position — unchanged
  behaviour, just worth knowing.
- Attempt limits are still derived client-side (`count_results`); there is no server-enforced
  counter, so a modified client could exceed a limit.

## G. Fixes after first playtest (9 Nov 2026)

### `Signal 'pressed' is already connected` — quiz_main.gd

`quizzes_button.pressed.connect(_is_student)` sat **inside** `button_update()`, which runs in
`_ready()` and again after a join. Before this change the second call never happened, so the bug
was latent; `class_join.gd` refreshing the buttons made it fire.

Fixed by connecting **once** in `_ready()` to a single dispatcher, so `button_update()` only sets
text and `disabled`:

```gdscript
func _ready() -> void:
	join_button.pressed.connect(class_join.class_join_popup.show)
	join_button.pressed.connect(button_update)
	quizzes_button.pressed.connect(_on_quizzes_pressed)   # once, here
	button_update()

func _on_quizzes_pressed() -> void:
	if FirebaseManager.Role == 1:
		_is_teacher()
	else:
		_is_student()
```

Rule for this codebase: **`button_update()` must never connect a signal.** Any function that can
run more than once has no business calling `connect()`.

### All UI moved into scenes

The first version built the popup and the History button in GDScript. That was a mistake: it
cannot be edited in the editor. Everything is now a scene.

```
Quizzes (quizzes.tscn)
├─ MarginContainer/Vbox
│  ├─ TitleLabel
│  ├─ ClassTitle          ← "Choose a class"
│  ├─ ClassContainer      ← one class_button.tscn per class
│  └─ ScrollContainer/QuizContainer   ← one quiz_card.tscn per quiz
├─ BackButton
└─ AttemptHistory         ← instance of attempt_history.tscn (last child, draws on top)
```

| Scene | Contains | Edit it to change… |
|---|---|---|
| `Quiz/Quiz Menu/Attempt History/attempt_history.tscn` | dim, sheet panel, header, subtitle, scroll area, empty state | popup size, margins, colours, fonts |
| `Quiz/Quiz Menu/Attempt History/attempt_row.tscn` | one attempt: number, grade chip, details, Review button | row height, spacing, button style |
| `Quiz/Quizzes/class_button.tscn` | one class in the picker | picker button look |
| `Quiz/Quiz Menu/Quiz Card/quiz_card.tscn` | `History` button under `ProgressLabel` | the "View previous attempts" link |

Scripts now hold only logic and `@onready` references to `%` nodes. The exceptions are the
dynamically repeated items — a row per attempt and a button per class — which exist once as a
scene and are `instantiate()`d per item.

**Changing the popup shape:** it is a full-bleed modal (`MarginContainer` with 16px side and 28px
top/bottom margins). To make it a floating card instead, replace that `MarginContainer` with a
`CenterContainer` and give `Sheet` a `custom_minimum_size` — no code change needed.

**Grade colours** are the only UI value still set from code (`attempt_row.gd -> _grade_colour()`)
because the colour depends on the score. Everything else is in the scene.

### The popup inherited the wrong theme

`Quizzes` sets a scene theme where `Panel/styles/panel` is a gold `StyleBoxFlat` with a **10px
border** and every `Button` is gold. Correct for quiz cards, wrong for a modal — the first popup
arrived as a giant gold slab. `attempt_history.tscn` and `attempt_row.tscn` now override every
style they use with their own `StyleBoxFlat` sub-resources.

Palette: sheet `#1E191F` 99% with a 2px `#7B4E22` border and 14px radius; rows white 5.5%, 10px
radius; Review button gold `#D9A441` with dark text. The class button uses a dark brown fill with
a gold border, gold text, 18px, 64px tall.

### History moved off the button row

The card is `custom_minimum_size = (440, 100)`; a second button beside `Enter` left ~170px for the
title. `History` is now a flat text link under `ProgressLabel` in the card's VBox, so the `Enter`
row is unchanged. It stays hidden until `refresh_attempt_state()` finds at least one attempt.

### The `p_gutter` log spam

`ERROR: scene/gui/text_edit.cpp - Index p_gutter = -1 is out of bounds` repeated ~120 times is a
Godot **editor** `TextEdit` bug (script editor gutter redraw). It is not project code, does not
affect the running game, and needs no action.

---
### Second look — bottom sheet, newest first, outline fix (9 Nov 2026)

**The popup is a bottom sheet.** `Sheet` is a `PanelContainer` anchored `anchor_top = 0.22` →
`anchor_bottom = 1.0`, so it covers the lower ~78% of the screen at any resolution and grows
upward (`grow_vertical = 0`). Top corners 18px, bottom square. A 44x4 `Handle` bar sits in a
`CenterContainer` above the header.

Tapping the dimmed `Dim` ColorRect closes it, alongside the Close button:

```gdscript
dim.gui_input.connect(_on_dim_input)   # handles mouse and touch
```

To move or resize the sheet, drag its anchors — no code involved.

**Newest attempt is now on top.** `list_results_student()` returns newest first, so the list is no
longer reversed. Row numbers therefore count **down**, because the oldest attempt is attempt 1:

```gdscript
var total: int = results.size()
row.setup(results[i], total - i)
```

`results` is typed `Variant` (the function returns null on failure), so `var total :=` fails to
compile — `var total: int =` is required.

**The Review button's text was unreadable.** The scene theme sets
`Button/constants/outline_size = 2` with a white `font_outline_color`, so dark button text got a
2px white halo that swallowed the glyphs. Fixed with `theme_override_constants/outline_size = 0`
on `ReviewButton`, plus `font_focus_color` so focus state does not revert to white.

The same override is on `ClassButton` (gold text, white halo) and on the card's `History` link
(muted grey text, white halo). The `Close` button keeps the theme outline because its text is
white anyway.

**Rule:** whenever a button's `font_color` is overridden in this project, also set
`theme_override_constants/outline_size = 0`, or the theme's white outline will fight the new
colour.
### Third look — chapter cards, menu layout, teacher block (9 Nov 2026)

**Chapter quiz cards did nothing on "View previous attempts".** `quiz_menu.tscn` holds four
hand-placed `quiz_card` instances (unlike `quizzes.tscn`, which builds cards from Firestore), and
nothing connected their `history_requested` signal. `quiz_menu.gd` now wires them and
`quiz_menu.tscn` gained an `AttemptHistory` instance:

```gdscript
for card in question_container.get_children():
	if card.has_signal("history_requested"):
		card.history_requested.connect(_on_history_requested)
```

Card 1 carries a real `quiz_ID`, so its history is a real query; cards 2–4 are locked placeholders
with an empty id and stay silent.

**The sheet title no longer shows `[p]`.** Chapter names in the scene are written as
`"CHAPTER 1 : [p]Warisan Negara Bangsa"` because the card's Label uses `[p]` as a paragraph
break. `_display_title()` replaces it with a space and collapses doubles.

**Quiz main menu.** `JoinButton` moved out of the centre `HBoxContainer` and is now anchored
bottom-right (anchors `1,1` with offsets `-212,-84,-28,-28`, so 184x56 with a 28px margin). The
two real choices — *Chapter's Quiz* and *Quizzes* — stay centred, now 220x76 at 22px. The button
always reads **"Join Class"**; "Join Another Class" is gone, and so is its teacher branch.

`quiz_main.gd` is now student-only:

```gdscript
func button_update():
	join_button.text = "Join Class"
	quizzes_button.disabled = FirebaseManager.TeacherID.is_empty()
```

No `Role == 1` branch, no `_is_teacher()`. Teachers never reach this screen.

**Teachers are blocked from the game.** `Scene/Teacher Block/teacher_block.tscn` — dimmed
background, a card saying teaching lives on the website, an **Open teacher dashboard** button
(`OS.shell_open("…/#/teacher")`) and a **Log out** button.

`main_menu.gd` redirects:

```gdscript
func update_user():
	username.text = FirebaseManager.Username
	_block_teachers()

func _block_teachers() -> void:
	if FirebaseManager.Role == 1:
		SceneTransition.change_scene_to_packed(TEACHER_BLOCK)
```

`update_user()` is connected to `FirebaseManager.Data_Updated`, which is emitted *after*
`parse_data()`, so `Role` is always valid when the check runs. A teacher who logs in lands on the
main menu for a frame and is then sent to the block screen.

This is a **UX** block, not a security boundary. A teacher could still open the game build
directly; what actually protects marks is that `results` writes are checked by the Firestore
rules (`studentId == auth.uid` plus the quiz's real `teacherId`), which a teacher account cannot
satisfy.
### Fourth look — account gating without a network (9 Nov 2026)

**The hole.** `FirebaseManager.Role` defaults to `2` and is only corrected by a successful
`users/{uid}` read. A failed read called `parse_data(UserData)` with an empty dictionary, which
set `Role = 2` and discarded whatever was known. The gate was a deny-list of one value
(`if Role == 1: block`), so **"unknown" was treated as "student"**. Relaunching offline therefore
walked a teacher straight into the quiz.

**Fix 1 — allow-list.** `Global.route_account()` sends anything that is not `Role 0` away:

```gdscript
func route_account() -> bool:
	if FirebaseManager.Role == 0:
		return false
	if FirebaseManager.Role == 1:
		SceneTransition.change_scene_to_packed(TEACHER_BLOCK_SCENE)
	else:
		SceneTransition.change_scene_to_packed(ACCOUNT_GATE_SCENE)   # 2 = unknown / pending
	return true
```

Called from `main_menu.gd`, `quiz_main.gd` and `quizzes.gd`, so a back button or a reconnected
session cannot slip past the menu.

**Fix 2 — never lose a known role.** `pull_userdata()` no longer parses an empty dictionary. On a
failed read it calls `_load_role_cache()` and leaves `Role` alone.

**Fix 3 — offline cache.** `_save_role_cache()` writes `{uid, role, username, teacher_ids}` to
`user://account_role.cfg` from `parse_data()`. `_load_role_cache()` restores it, but **only for the
same `uid`**, so a shared device cannot lend one account's role to another. It runs *before* the
network retries, so an offline student reaches the menu in milliseconds instead of waiting ~4s for
four failed attempts.

`RoleSource` says where the value came from — `"server"`, `"cache"` or `""` — which lets the menu
distinguish "resolved" from "nothing has answered yet".

**Fix 4 — `ProfileKnown`** separates the two role-2 cases:

| State | Screen |
|---|---|
| `Role 0` | game |
| `Role 1` | `Scene/Teacher Block/teacher_block.tscn` |
| `Role 2`, profile read OK | `Scene/Account Gate/account_gate.tscn` — "Account not ready", pending/repair |
| `Role 2`, read failed | same scene — "Can't confirm this account", connection advice |

The gate has **Try again** (`FirebaseManager.reload_userdata()`, which resets `_userdata_loaded` —
without that a second call returns immediately), **Open the dashboard** and **Log out**. Retry
routes on the result rather than calling `route_account()` blindly, or role 2 would reload the same
scene and discard its own message.

**Main menu waiting.** The first frame always sees `Role = 2`, so routing immediately would bounce
real students. `_wait_for_role()` waits for `RoleSource != ""` (up to 12s) and then routes;
`update_user()` routes again whenever a later read corrects a stale cache. `route_account()` is a
no-op for students, so repeated calls are harmless.

### What this does NOT do

It is still a **client-side** gate. A modified client, or a stale cache that says "student" for an
account that is now a teacher, will let the game open. The write itself is only guaranteed to fail
once `firestore.rules` requires `Role == 0` on `results` creation — that layer was deliberately not
applied yet:

```javascript
allow create: if signedIn()
  && get(/databases/$(database)/documents/users/$(request.auth.uid)).data.Role == 0
  && request.resource.data.studentId == request.auth.uid
  && ...
```

Until then, a teacher who games the client can create results under their own uid. Worth doing
before any real class uses this.
### Fifth look — overlays, batched counts, in-game result screen (9 Nov 2026)

#### Overlays: blocking stays, dead ends go

Both overlays are full-rect nodes with `mouse_filter = STOP`, so they consume every click. That is
correct for a modal — acting on half-loaded state is worse than waiting — so it was kept.

**`RetryScreen`** gained:

| Change | Why |
|---|---|
| `_retry_call` replaces the previous callback on every `show_retry()` | repeated failures used to stack connections, so one tap fired three retries |
| disconnects only its own callable | the old `delete_conection()` severed *every* listener on `retry_pressed` |
| optional third argument `back_call` | a dead end: offline, Retry can never succeed and Back was blocked |
| Back falls back to `Global.MAIN_MENU` when no `back_call` given | safe default, so existing call sites need no change |

```gdscript
RetryScreen.show_retry(load_things)                                   # unchanged
RetryScreen.show_retry(load_things, "Could not load quizzes", back_to_quiz_menu)
```

A `BackButton` was added to `retry_screen.tscn`.

**`LoadingOverlay`** kept its exact API — `is_loading(bool)` and both signals — and gained:

- **`SHOW_DELAY = 0.2s`** — a fast call never flashes a black veil.
- **`MAX_VISIBLE = 20s` watchdog** — if nothing calls `is_loading(false)`, the overlay hides itself
  and `push_warning`s. A leaked `true` used to lock the game permanently with nothing to press.

Both are drop-in: no call site changed.

#### Quiz cards: one query instead of N

`quizzes.gd` called `attempts_used()` **per card**, and `Enter` was enabled before the answer
arrived — so a student could open an exhausted quiz and only learn the limit at submit time.

`FirebaseManager.list_my_results()` fetches every result for the signed-in student in one query
(`where studentId == uid`, allowed by the rules, no composite index). `QuizManager` caches the
per-quiz counts:

```gdscript
await QuizManager.load_my_attempt_counts()      # once, before cards are built
QuizManager.attempts_used_cached(quiz_id)       # instant, per card
QuizManager.invalidate_attempt_cache()          # after a submit
```

The cache is invalidated on every successful submit. If the batch read fails (offline), cards fall
back to the old per-card query and keep `Enter` disabled until it answers.

#### Result screen

Rebuilt `result_screen.tscn` + `result_screen.gd`, plus a new `missed_question_card.tscn`.

All of it reads `result_dict["answers"]`, which `quiz_game.get_answers()` already builds in memory
at submit time — **zero extra Firestore reads**, and it works offline.

| Added | Source |
|---|---|
| Percentage fill + grade word + grade colour | `score`, `total` |
| Tiles: Score %, Correct, To review | `answers` |
| One coloured dot per question (green / amber partial / red) | `answers[].credit` |
| A card per question under full credit: number, badge, question, options marked ✓/✗, explanation | `answers[]` |

Layout notes:

- The panel widened from `0.28–0.72` to `0.12–0.88`; the old width could not hold option lists.
- `MissedSection` is hidden when nothing needs review, and both dots and the missed list are hidden
  entirely for results recorded before the snapshot existed (`answers` missing).
- The Review button is disabled with "Not saved — no online review" when `resultId` is empty, i.e.
  when the submit failed offline.

**One GDScript trap worth remembering:** the original
`tween.tween_property(...)\` continuation broke on re-save (CRLF after the backslash) and produced
`Too few arguments for "set()"`. It is now a single chained statement.
### Sixth look — warnings, phone layout, invisible missed list (9 Nov 2026)

**`SHADOWED_VARIABLE_BASE_CLASS` in retry_screen.gd.** `Object` already declares
`call()`, so `var call := _retry_call` shadowed it (warning at 2 lines, both handlers).
Renamed to `pending`. Rule for this project: **never name a local `call`, `free`, `queue_free`,
`get`, `set`, `duplicate` or `connect`** — all are `Object`/`Node` methods.

**The result screen was too tall for a phone.** The panel filled 90% of the screen with no
scrolling, so on a small display the content overflowed *and* `MissedSection` — which used
`size_flags_vertical = 3` — was squeezed to zero height. That is why the missed questions looked
empty: the cards were built, then clipped to nothing.

Fixes:

- `PanelContainer ▸ ScrollContainer ▸ MarginContainer ▸ VBoxContainer`. Everything scrolls, so
  every element is reachable on any screen, and the missed list always gets its natural height.
- Panel now spans `0.04–0.96` × `0.03–0.97` (was `0.12–0.88` wide, which clipped option text).
- Sizes reduced: title 30→22, ring 96→76, score 20→18, rating 18→16, tiles 18→16 with 10px
  captions, separations 12→8, panel padding 15→12.
- `DotsRow` is an **`HFlowContainer`** now, not an `HBoxContainer` — 100 dots wrap instead of
  overflowing sideways.

Verified with a headless integration test (since deleted) that fed three answers — correct,
partial (0.5), wrong — straight into `result_screen`:

```
DOTS=3 CARDS=2 CORRECT=1 MISSED=2
SCORE=Score: 1.5 / 3 | RATING=Passed
  CARD Question 2 / Partially correct — 0.5 of 1 / options=3 / expl=true
  CARD Question 3 / Missed / options=2 / expl=false
PANEL_CHILD=ScrollContainer
```

So the data path was correct all along; only the layout hid it.

**Test pattern worth reusing:** set `QuizManager._result_dict` to a fixture, instantiate the scene
as a child of a test node, `await get_tree().process_frame` twice, then assert on `%` nodes. It
exercises the real scene and script with no Firebase and no account.
---

## UI conventions (Godot) — read before adding any scrollable screen

### 1. Anything inside a ScrollContainer must use `mouse_filter = MOUSE_FILTER_PASS`

Godot defaults every `Control` to `MOUSE_FILTER_STOP`. A STOP child **consumes the touch drag**, so
`ScrollContainer` never sees it and the list will not pan on Android — the user feels the screen is
"stuck" and has to swipe from a gap between elements.

```ini
[node name="SomeLabel" type="Label" parent="..."]
mouse_filter = 1        # PASS — handle input, but also propagate to the ScrollContainer
```

- **PASS (1)** for labels, panels, containers, dots, `TextureProgressBar`.
- **IGNORE (2)** also works for purely decorative nodes and is marginally cheaper; PASS is used
  throughout this project for consistency.
- **Buttons may stay PASS too** — a tap still registers, and a drag that starts on a button scrolls
  the list, which is what a phone user expects.
- Nodes created **in code** need it set explicitly; the default is STOP:

```gdscript
var label := Label.new()
label.mouse_filter = Control.MOUSE_FILTER_PASS
```

Applied to `result_screen.tscn` (28 nodes), `missed_question_card.tscn` (8 nodes), plus the dots and
option labels built at runtime.

**Still STOP on purpose:** overlay roots and their dim `ColorRect`s (`LoadingOverlay`,
`RetryScreen`, `AttemptHistory`, `AccountGate`). Those must block input — a modal that lets taps
through is worse than one that blocks.

### 2. Never name a local after an `Object`/`Node` method

`call`, `free`, `get`, `set`, `connect`, `duplicate`, `queue_free` all raise
`SHADOWED_VARIABLE_BASE_CLASS` and cluttered the log. Use `pending`, `callback`, `target`.

### 3. Godot UI checklist for a new screen

1. Content taller than the screen? Wrap it: `PanelContainer ▸ ScrollContainer ▸ MarginContainer ▸ VBox`.
2. Every node inside that `ScrollContainer` → `mouse_filter = 1`.
3. Any node created in code inside it → `mouse_filter = Control.MOUSE_FILTER_PASS` at creation.
4. Check on a phone **in landscape** (shortest height) before calling it done.
5. Verify headless: `godot --headless --path <proj> "res://…tscn" --quit-after 3` and look for
   `Script Error`; do not use `--check-only --script` (false autoload errors).

### Known screens that still need rule 1

`quizzes.tscn` and `quiz_menu.tscn` also put cards inside a `ScrollContainer`, and those cards are
still STOP — the quiz list will feel the same way on Android until they are switched to PASS.
### Seventh look — attempt history reviews in-game (9 Nov 2026)

The history row's **Review** button no longer opens a browser. It opens the same result screen the
student just used after finishing a quiz.

**Where the data comes from.** Two documents, not one:

| Document | Holds |
|---|---|
| `results/{resultId}` | `score`, `total`, `attempt`, `wrongAnswer[]`, `submitted_at` — already in the row |
| `resultDetails/{resultId}` | `answers[]`: `order`, `text`, `options`, `correct`, `picked`, `is_correct`, `credit`, `explanation` |

`add_result()` strips `answers` off the result and writes it to `resultDetails` **under the same id**,
so it is directly addressable. The rules already allow a student to read their own:

```javascript
allow read: if signedIn() && exists(resultPath(resultId))
            && get(resultPath(resultId)).data.studentId == request.auth.uid
```

No rules change, no index, no deploy.

**Flow**

```
row [Review]
  → FirebaseManager.get_result_detail(resultId)      +1 read, on tap only
  → QuizManager.show_result(rebuilt, back_scene)
  → result screen renders dots + missed panels as usual
```

Rebuilt dictionary: `{resultId, score, total, attempt, answers}` — exactly the keys
`result_screen.gd` already reads, so that screen needed no rendering changes.

**Navigation.** `QuizManager.show_result()` gained an optional `back : PackedScene`, consumed by
`get_result_back()`. After a quiz it stays null and Return goes to the quiz menu; opened from the
history it is `Global.QUIZZES` or `Global.QUIZ_MENU`, so Return lands back on the list the student
came from instead of ejecting them to the main menu.

**Legacy attempts.** Every result recorded before `get_answers()` existed has no `resultDetails`.
Instead of an empty area, `%NoteLabel` now says the snapshot is unavailable. The web review is
still reachable on that screen and can reconstruct the missed list by matching `wrongAnswer`
positions against the live quiz.

**Cost.** One extra read per reviewed attempt. Deliberately *not* prefetched for the whole list —
ten attempts nobody opens must cost nothing.

**Still on the website:** progress chart, "since last attempt" delta, printing, teacher view.
### Eighth look — the `previously freed` race, and readable card states (10 Nov 2026)

#### The crash

```
Attempt to call function 'setup' in base 'previously freed' on a null instance.
quizzes.gd:55 @ refresh()
```

The loop built a button, then **awaited inside the call to it**:

```gdscript
var button = ClassButtonScene.instantiate()
class_container.add_child(button)
button.setup(str(tid), await teacher_name(str(tid)))   # ← suspends HERE
```

`teacher_name()` does a Firestore read. While it was suspended, a second
`refresh()` / `_on_class_chosen()` could run `_clear(class_container)`, which
`remove_child()` + `queue_free()`s that very button. When the await resumed, Godot
called `setup()` on the freed node.

Two changes:

1. **Resolve every name first, then build synchronously.** No `await` between
   `add_child()` and `setup()` any more:

```gdscript
var names := {}
for tid in ids:
    names[str(tid)] = await teacher_name(str(tid))
    if gen != _generation:
        return
for tid in ids:
    var button = ClassButtonScene.instantiate()
    class_container.add_child(button)
    button.setup(str(tid), str(names.get(str(tid), "Class")))
    button.chosen.connect(_on_class_chosen)
```

2. **A generation counter.** `refresh()` and `_on_class_chosen()` bump `_generation`;
   every continuation checks it and drops out if it is stale. This protects
   `load_quiz_card()` too, which awaits two network calls.

**Rule for this project:** never `await` between creating a node and configuring it, and
never `await` inside a loop that adds to a container another handler can clear. If an
await is unavoidable, re-check both `is_instance_valid(node)` and a generation counter
after it.

#### Card states — the real gap

The card had no way to say "nothing here yet" or "the check failed". A student on a
fresh unlimited quiz saw the scene placeholder word **"Progress"**, and a failed query
was completely silent — indistinguishable from never having played.

`_apply_attempt_state()` now has four explicit outcomes:

| `used` | Progress label | History button | Enter |
|---|---|---|---|
| `-1` (read failed) | *Couldn't load attempts* (amber) | **Retry** (amber) | enabled — never trap them |
| `0` | *Not attempted yet* | hidden — nothing to open | enabled |
| `n < limit` | *Attempts: n of m* | *View previous attempts* | enabled |
| `n >= limit` | *Attempts used: n of m* | *View previous attempts* | **disabled**, "No attempts left" |
| any, unlimited | *Attempts: n* | *View previous attempts* | enabled |

The History button doubles as **Retry** when a read fails (`_retry_mode`), so one
control covers both jobs without a second button.

**Bug the state test caught:** `enter.disabled` was never reset on the unlimited path, so
after a card had been locked once, an unlimited quiz stayed disabled forever — the
student could not play at all. `_apply_attempt_state()` now resets `is_locked`,
`enter.disabled` and `enter.text = "Enter"` before applying any state.

The scene placeholder `text = "Progress"` was also cleared to `""` so nothing leaks
before the first state arrives.

#### Retries that now exist

| Failure | Retry path |
|---|---|
| Quiz list failed to load | `RetryScreen` with "Could not load this class's quizzes." **and a Back button** (previously a dead end offline) |
| Attempt counts failed | the card's own **Retry** button |
| Teacher name failed | falls back to `Class <first 6 chars of uid>`; no retry needed |

#### Verified

A headless test drove all six states through the real card scene:

```
FAILED   -> 'Couldn't load attempts' | history=true 'Retry'
ZERO     -> 'Not attempted yet' | history=false
PARTIAL  -> 'Attempts: 2 of 3' | history=true 'View previous attempts' | enter_disabled=false
LOCKED   -> 'Attempts used: 3 of 3' | history=true | enter='No attempts left' disabled=true
UNL-0    -> 'Not attempted yet' | history=false
UNL-4    -> 'Attempts: 4' | history=true | enter_disabled=false
```
