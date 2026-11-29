extends Control

## Shown instead of the game when the account is not known to be a student:
##
##   unknown role + profile read ok  -> the account is pending / needs repair
##   unknown role + read failed      -> offline, role unknown
##
## Either way the game does not open, because "unknown" must not be treated as
## "student". If the read starts working again, Retry re-routes the account.

const DASHBOARD_URL := "https://chronicles-of-malaya.web.app/#/login"

@onready var title_label: Label = %TitleLabel
@onready var body_label: Label = %BodyLabel
@onready var status_label: Label = %StatusLabel
@onready var retry_button: Button = %RetryButton
@onready var open_button: Button = %OpenButton
@onready var logout_button: Button = %LogoutButton


func _ready() -> void:
	retry_button.pressed.connect(_retry)
	logout_button.pressed.connect(FirebaseManager.logout_account)
	#open_button.pressed.connect(OS.shell_open.bind(DASHBOARD_URL))
	open_button.pressed.connect(Global.open_cct.bind(DASHBOARD_URL))
	status_label.hide()

	if FirebaseManager.ProfileKnown:
		title_label.text = "Account not ready"
		body_label.text = (
			"This account still needs to finish setting up on the Chronicles of Malaya "
			+ "dashboard. Once an administrator has approved it, log in again."
		)
	else:
		title_label.text = "Can't confirm this account"
		body_label.text = (
			"The game needs to check whether this is a student or a teacher account, "
			+ "and that check needs a connection. Connect to the internet and try again."
		)


func _retry() -> void:
	retry_button.disabled = true
	status_label.show()
	status_label.text = "Checking…"

	await FirebaseManager.reload_userdata()

	# Route on the result rather than calling route_account() blindly: for an
	# unresolved role that would reload this same scene and throw away the
	# message below.
	if FirebaseManager.Role == FirebaseManager.ROLE_STUDENT:
		status_label.hide()
		retry_button.disabled = false
		SceneTransition.change_scene_to_packed(Global.MAIN_MENU)
		return
	if Global.is_staff_account():
		Global.route_account()          # sends staff to the block screen
		return

	retry_button.disabled = false
	status_label.text = "Still couldn't confirm this account."
