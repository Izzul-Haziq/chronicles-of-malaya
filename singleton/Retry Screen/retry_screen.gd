extends CanvasLayer

@onready var info_label: Label = %InfoLabel
@onready var refresh_button: Button = %RefreshButton

signal retry_pressed

func show_retry(retry_call : Callable, text : String = "Data load failed, try again"):
	retry_pressed.connect(retry_call)
	info_label.text = text
	show()

func _ready() -> void:
	refresh_button.pressed.connect(refresh_pressed)
	hide()

func refresh_pressed():
	retry_pressed.emit()
	delete_conection(retry_pressed)
	hide()

func delete_conection(sig : Signal):
	# Loop through all active connections for this signal
	for connection in sig.get_connections():
		# connection["callable"] extracts the specific target function
		sig.disconnect(connection["callable"])
