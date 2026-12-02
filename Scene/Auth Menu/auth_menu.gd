extends Control

@onready var main_panel: Panel = $"Main Panel"
@onready var sign_up_panel: Panel = $"SignUp Panel"
@onready var log_in_panel: Panel = $"LogIn Panel"
@onready var back_button: Button = $"Back Button"

@onready var version_block_ui: Control = %VersionBlockUI
@onready var vb_title: Label = %TitleLabel
@onready var vb_message: Label = %MessageLabel
@onready var vb_update_btn: Button = %UpdateButton
@onready var vb_continue_btn: Button = %ContinueButton

func _ready() -> void:
	version_block_ui.visible = false

	if not VersionChecker.resolved:
		await VersionChecker.version_resolved

	if VersionChecker.blocked:
		_show_version_block_ui()
		return

	sign_up_panel.auth_finished.connect(change_scene)
	log_in_panel.auth_finished.connect(change_scene)

	if Firebase.Auth.check_auth_file():
		change_scene()
	else:
		Firebase.Auth.login_succeeded.connect(log_in_panel.on_login_succeeded)

	quit_button.pressed.connect(Global.close_app)

func _show_version_block_ui() -> void:
	main_panel.hide()
	sign_up_panel.hide()
	log_in_panel.hide()
	back_button.hide()
	quit_button.hide()

	var s: Dictionary = VersionChecker.state
	version_block_ui.visible = true

	# Disconnect previous connections (safety in case of re-entry)
	for sig in [vb_update_btn.pressed, vb_continue_btn.pressed]:
		for c in sig.get_connections():
			sig.disconnect(c.callable)

	if s.get("maintenance", false):
		vb_title.text = "Sedang diselenggara"
		vb_message.text = str(s.get("message", "Kami akan kembali sebentar lagi."))
		vb_update_btn.text = "Cuba semula"
		vb_update_btn.visible = true
		vb_update_btn.pressed.connect(_on_version_retry)
		vb_continue_btn.visible = false

	else:
		var forced: bool = s.get("forced", false)
		vb_title.text = "Kemaskini diperlukan" if forced else "Kemas kini tersedia"
		vb_message.text = "Version %s tersedia.\n\n%s" % [
			str(s.get("latest", "")),
			str(s.get("changelog", ""))
		]
		vb_update_btn.text = "Kemas kini sekarang"
		vb_continue_btn.text = "Teruskan"
		vb_update_btn.visible = true
		vb_update_btn.pressed.connect(_on_version_update)
		vb_continue_btn.visible = not forced
		if not forced:
			vb_continue_btn.pressed.connect(_on_version_continue)


func _on_version_update() -> void:
	var url := str(VersionChecker.state.get("url", ""))
	if url != "":
		#OS.shell_open(url)
		Global.open_cct(url)

func _on_version_continue() -> void:
	VersionChecker.blocked = false
	get_tree().reload_current_scene()

func _on_version_retry() -> void:
	VersionChecker.resolved = false
	VersionChecker.blocked = false
	VersionChecker.check()
	get_tree().reload_current_scene()

func change_scene() -> void:
	SceneTransition.change_scene_to_packed(Global.MAIN_MENU)

func _on_sign_up_button_pressed() -> void:
	main_panel.hide()
	back_button.show()
	sign_up_panel.show()


func _on_log_in_button_pressed() -> void:
	main_panel.hide()
	log_in_panel.show()
	back_button.show()


func _on_back_button_pressed() -> void:
	log_in_panel.hide()
	sign_up_panel.hide()
	back_button.hide()
	main_panel.show()
	pass # Replace with function body.

@onready var quit_button: Button = %QuitButton
func update_exit_button():
	quit_button.visible = !back_button.visible
