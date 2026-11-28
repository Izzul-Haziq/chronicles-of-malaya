extends Control

## Bumped by the account gate when a profile read is in flight, so the first
## frame does not route on the default Role of 2.
const ROLE_WAIT_SECONDS := 12.0

var _routed: bool = false

func _on_start_button_pressed() -> void:
	#%StartMenu.show()
	%StartMenu.animation_trigger(true)


func _on_settings_button_pressed() -> void:
	%Settings.show()


func _on_exit_button_pressed() -> void:
	Global.close_app()


func _on_logout_button_pressed() -> void:
	FirebaseManager.logout_account()
	

@onready var version_label: Label = %VersionLabel
@onready var test: Button = $test
@onready var username: Label = %Username
@onready var profile: Button = $Profile
func _ready() -> void:
	FirebaseManager.Data_Updated.connect(update_user)
	update_user()
	#profile.pressed.connect(OS.shell_open.bind("https://chronicles-of-malaya.web.app/#/student"))
	profile.pressed.connect(Global.open_cct.bind("https://chronicles-of-malaya.web.app/#/student"))
	test.connect("pressed", go_to_test)
	
	var game_version: String = ProjectSettings.get_setting("application/config/version", "1.0.0")
	version_label.text = "Pre-Alpha Ver. " + game_version

	_wait_for_role()

func go_to_test():
	#SceneTransition.change_scene_to_packed(Global.QUIZ_GAME)
	Global._measure_teacher()


func update_user():
	username.text = FirebaseManager.Username
	_route_by_role()


## The menu is student-only. Wait for the profile read (or the offline cache) to
## resolve before deciding, otherwise the default unknown role would bounce a real
## student to the gate on the first frame.
func _wait_for_role() -> void:
	var waited := 0.0
	while not _routed and waited < ROLE_WAIT_SECONDS:
		if FirebaseManager.RoleSource != "":
			_route_by_role()
			return
		await get_tree().create_timer(0.2).timeout
		waited += 0.2
	# Offline with no cache: still unknown. Do not let them in.
	_route_by_role(true)


## Student = stay. Teacher = website. Unknown/pending = gate.
##
## `route_account()` is a no-op for a student, so this is safe to call again when a
## later profile read corrects a stale cache (teacher last time, student now, or
## the reverse). `force` is used when the wait expires with nothing resolved.
func _route_by_role(force: bool = false) -> void:
	if FirebaseManager.RoleSource == "" and not force:
		return                       # nothing has resolved yet; keep waiting
	_routed = true
	Global.route_account()
