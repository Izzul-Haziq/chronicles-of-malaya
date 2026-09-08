extends CanvasLayer


@onready var throbber = %Throbber

signal Authenticationing(on_going)
signal FetchingSending_data(on_going)

func _ready():
	hide()
	Authenticationing.connect(is_loading)
	FetchingSending_data.connect(is_loading)
	pass

func is_loading(state : bool):
	visible = state
