extends Node

signal version_resolved

const VERSION_URL := "https://chronicles-of-malaya.web.app/version.json"
const TIMEOUT_SECONDS := 20.0

var resolved: bool = false
var blocked: bool = false
var state: Dictionary = {}   # { latest, url, changelog, forced, maintenance, message }
var current_version: String = ""

func _ready() -> void:
	current_version = ProjectSettings.get_setting("application/config/version", "0.0.0")

func check() -> void:
	if resolved:
		return
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SECONDS
	http.use_threads = true
	add_child(http)
	http.request_completed.connect(_on_fetched.bind(http))
	if http.request(VERSION_URL) != OK:
		http.queue_free()
		_resolve_ok()

func _on_fetched(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()

	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		push_warning("VersionChecker: fetch failed — result=%d code=%d url=%s — failing open" % [result, code, VERSION_URL])
		_resolve_ok()
		return

	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		push_warning("VersionChecker: invalid JSON — failing open")
		_resolve_ok()
		return

	if parsed.get("maintenance", false) == true:
		state = {
			"maintenance": true,
			"message": str(parsed.get("maintenance_message", "Under maintenance.")),
			"latest": "", "url": "", "changelog": "", "forced": false
		}
		blocked = true
		resolved = true
		version_resolved.emit()
		return

	var min_v: String = str(parsed.get("min_version", "0.0.0"))
	var latest_v: String = str(parsed.get("latest_version", min_v))
	var force: bool = parsed.get("force_update", false) == true
	var target: String = latest_v if force else min_v

	if _compare_versions(current_version, target) < 0:
		state = {
			"maintenance": false,
			"message": "",
			"latest": latest_v,
			"url": str(parsed.get("download_url", "")),
			"changelog": str(parsed.get("changelog", "")),
			"forced": force
		}
		blocked = true
		resolved = true
		version_resolved.emit()
	else:
		_resolve_ok()

func _resolve_ok() -> void:
	blocked = false
	resolved = true
	state = {}
	version_resolved.emit()

func _compare_versions(a: String, b: String) -> int:
	var ap := a.split(".")
	var bp := b.split(".")
	var n := maxi(ap.size(), bp.size())
	for i in range(n):
		var x := int(ap[i]) if i < ap.size() else 0
		var y := int(bp[i]) if i < bp.size() else 0
		if x < y: return -1
		if x > y: return 1
	return 0
