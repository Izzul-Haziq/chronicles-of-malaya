extends CanvasLayer

signal confirmed
signal cancel
@onready var title_label: Label = %TitleLabel
@onready var text_label: Label = %TextLabel
@onready var confirm_button: Button = %ConfirmButton
@onready var cancel_button: Button = %CancelButton
@onready var bg_button: Button = %BgButton

func show_confirm(confirm_call : Callable, text : String = "Are you sure?", cancel_call = null,):
	confirmed.connect(confirm_call)
	if cancel_call is Callable:
		cancel.connect(cancel_call)
	text_label.text = text
	
	show()

func _ready() -> void:
	confirm_button.pressed.connect(confirmed_pressed)
	cancel_button.pressed.connect(cancel_pressed)
	hide()

func confirmed_pressed():
	confirmed.emit()
	delete_conection(confirmed)
	delete_conection(cancel)
	hide()

func cancel_pressed():
	cancel.emit()
	delete_conection(confirmed)
	delete_conection(cancel)
	hide()

func delete_conection(sig : Signal):
	# Loop through all active connections for this signal
	for connection in sig.get_connections():
		# connection["callable"] extracts the specific target function
		sig.disconnect(connection["callable"])
