extends Node

## Checks whether this build is allowed to run.
##
## Two sources, in order:
##   1. `appConfig/version` in Firestore - an admin changes this from the
##      dashboard, so an update or a maintenance window needs no hosting deploy.
##   2. `version.json` on the hosting site - the original static file, kept as the
##      fallback for an offline client and for builds older than this one.
##
## The Firestore read is a plain REST GET with the public web API key and no
## sign-in: it has to work before the player logs in, and the document is public
## information (it is what version.json already serves). The rules allow `get`
## but not `list`.
##
## Every failure fails **open**: a player is never locked out because a network
## call went wrong.

signal version_resolved

const PROJECT_ID := "chronicles-of-malaya"
## Public client key - the same one the dashboard's firebase.js ships. Safe to
## ship: the Firestore rules decide what it may read.
const API_KEY := "AIzaSyAUxqPtM7NJaJ4bC7I1_nH0pQb_xc_7ZBE"
const VERSION_DOC_URL := (
	"https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/appConfig/version?key=%s"
	% [PROJECT_ID, API_KEY]
)
const VERSION_URL := "https://chronicles-of-malaya.web.app/version.json"
const TIMEOUT_SECONDS := 20.0

var resolved: bool = false
var blocked: bool = false
var state: Dictionary = {}   # { latest, url, changelog, forced, maintenance, message }
var current_version: String = ""
## Where the last answer came from: "firestore", "file" or "none".
var source: String = "none"


func _ready() -> void:
	current_version = ProjectSettings.get_setting("application/config/version", "0.0.0")


func check() -> void:
	if resolved:
		return
	_fetch(VERSION_DOC_URL, true)


## `from_doc` means the body is a Firestore document; otherwise it is version.json.
func _fetch(url: String, from_doc: bool) -> void:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SECONDS
	http.use_threads = true
	add_child(http)
	http.request_completed.connect(_on_fetched.bind(http, url, from_doc))
	if http.request(url) != OK:
		http.queue_free()
		_on_failed(url, from_doc, "request could not be started")


func _on_fetched(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray,
		http: HTTPRequest, url: String, from_doc: bool) -> void:
	http.queue_free()

	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_on_failed(url, from_doc, "result=%d code=%d" % [result, code])
		return

	var parsed = JSON.parse_string(body.get_string_from_utf8())
	var data: Dictionary = _decode_doc(parsed) if from_doc else (parsed if parsed is Dictionary else {})
	if data.is_empty():
		_on_failed(url, from_doc, "no usable JSON")
		return

	source = "firestore" if from_doc else "file"
	_apply(data)


## The document's fields arrive wrapped in their Firestore type
## ({ "stringValue": "..." }). Anything unexpected is skipped rather than
## crashing the launch.
func _decode_doc(parsed: Variant) -> Dictionary:
	if not parsed is Dictionary:
		return {}
	var fields = (parsed as Dictionary).get("fields")
	if not fields is Dictionary:
		return {}

	var out := {}
	for key in fields:
		var wrapper = fields[key]
		if not wrapper is Dictionary:
			continue
		for kind in wrapper:
			match kind:
				"stringValue":
					out[key] = str(wrapper[kind])
				"booleanValue":
					out[key] = wrapper[kind] == true
				"integerValue":
					out[key] = int(wrapper[kind])
				_:
					pass
	return out


func _on_failed(url: String, from_doc: bool, why: String) -> void:
	if from_doc:
		# No override document, or no network to reach it: use the deployed file.
		_fetch(VERSION_URL, false)
		return
	push_warning("VersionChecker: fetch failed - %s (%s) - failing open" % [url, why])
	_resolve_ok()


func _apply(parsed: Dictionary) -> void:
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
