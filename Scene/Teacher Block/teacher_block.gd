extends Control

## Shown instead of the game when the signed-in account is staff.
##
## Teaching, reviewing and account management all live on the website (teacher
## dashboard, coordinator console, admin console), so the game has nothing to
## offer Role 1, 2 or 3. Blocking here keeps them out of the student flow without
## weakening any Firestore rule.

const DASHBOARDS := {
	1: "https://chronicles-of-malaya.web.app/#/teacher",
	2: "https://chronicles-of-malaya.web.app/#/coordinator",
	3: "https://chronicles-of-malaya.web.app/#/admin",
}
const BUTTON_LABELS := {
	1: "Open teacher dashboard",
	2: "Open coordinator dashboard",
	3: "Open admin console",
}
const FALLBACK_URL := "https://chronicles-of-malaya.web.app/#/login"

var _dashboard_url := FALLBACK_URL

@onready var open_button: Button = %OpenButton
@onready var logout_button: Button = %LogoutButton


func _ready() -> void:
	open_button.text = BUTTON_LABELS.get(FirebaseManager.Role, "Open the dashboard")
	_dashboard_url = DASHBOARDS.get(FirebaseManager.Role, FALLBACK_URL)
	open_button.pressed.connect(_open_dashboard)
	logout_button.pressed.connect(FirebaseManager.logout_account)


func _open_dashboard() -> void:
	Global.open_cct(_dashboard_url)
