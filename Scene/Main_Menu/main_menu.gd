extends Control

func _on_start_button_pressed() -> void:
	%StartMenu.show()


func _on_settings_button_pressed() -> void:
	%Settings.show()


func _on_exit_button_pressed() -> void:
	Global.close_app()


func _on_logout_button_pressed() -> void:
	FirebaseManager.logout_account()
	

@onready var username: Label = $Username
func _ready() -> void:
	username.text = FirebaseManager.Username
