extends Control

@onready var animation_player: AnimationPlayer = $AnimationPlayer

func _ready() -> void:
	animation_player.connect("animation_finished", Splash_finished)
	animation_player.play("Splash")

func Splash_finished(_anim_name: String) -> void:
	# Wait for version check to resolve before routing
	if not VersionChecker.resolved:
		await VersionChecker.version_resolved

	# If version is blocked, always route to auth menu so it can show the block UI
	if VersionChecker.blocked:
		SceneTransition.change_scene_to_packed(Global.AUTH_MENU)
		return

	# Version OK — normal routing
	if not Firebase.Auth.check_auth_file():
		SceneTransition.change_scene_to_packed(Global.AUTH_MENU)
	else:
		SceneTransition.change_scene_to_packed(Global.MAIN_MENU)
