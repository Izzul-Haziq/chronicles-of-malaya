extends CanvasLayer

## Shown while a network operation is in flight.
##
## Usage is unchanged — every existing call site keeps working:
##     LoadingOverlay.is_loading(true)
##     LoadingOverlay.is_loading(false)
##     LoadingOverlay.Authenticationing.emit(true)      # same effect
##     LoadingOverlay.FetchingSending_data.emit(false)  # same effect
##
## Two behaviours were added:
##   * a short delay, so a fast call never flashes a black veil, and
##   * a watchdog, so a forgotten is_loading(false) cannot lock the game forever.
## Input is still blocked while visible: acting on half-loaded data is worse than
## waiting.

signal Authenticationing(on_going)
signal FetchingSending_data(on_going)

## How long a load must last before the overlay is shown at all.
const SHOW_DELAY := 0.2
## Safety net. Longer than any healthy call; short enough to notice.
const MAX_VISIBLE := 20.0

@onready var animated_sprite_2d: AnimatedSprite2D = $"Control/Throbber Node/AnimatedSprite2D"

var _wanted := false
var _hide_at := 0.0


func _ready():
	animated_sprite_2d.play("default")
	hide()
	set_process(false)
	Authenticationing.connect(is_loading)
	FetchingSending_data.connect(is_loading)


func is_loading(state : bool):
	if state:
		if _wanted:
			return
		_wanted = true
		await get_tree().create_timer(SHOW_DELAY).timeout
		if not _wanted:
			return                       # finished inside the delay: never shown
		visible = true
		_hide_at = _now() + MAX_VISIBLE
		set_process(true)
	else:
		_wanted = false
		visible = false
		set_process(false)


func _process(_delta : float) -> void:
	if visible and _now() > _hide_at:
		push_warning("Loading overlay: nothing cleared it after %.0fs — hiding." % MAX_VISIBLE)
		_wanted = false
		visible = false
		set_process(false)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
