extends Node

signal room_event_received(event: Dictionary)
signal auth_updated(session: Dictionary)

var auth_token: String = ""
var user_id: String = ""
var display_name: String = "Maker"
var ws: WebSocketPeer = null
var ws_connected: bool = false
var _last_poll_ms: int = 0


func _ready() -> void:
	set_process(false)


func get_base_url() -> String:
	if is_instance_valid(SaveManager):
		return String(SaveManager.settings.get("server_url", "http://127.0.0.1:8787")).rstrip("/")
	return "http://127.0.0.1:8787"


func is_offline_only() -> bool:
	if is_instance_valid(SaveManager):
		return bool(SaveManager.profile.get("privacy", {}).get("offline_only", false))
	return false


func ensure_guest_session() -> Dictionary:
	if is_offline_only():
		return {"ok": false, "offline": true, "error": "Offline mode enabled in Privacy settings"}
	if not auth_token.is_empty():
		return {"ok": true, "user_id": user_id, "display_name": display_name}
	var pname := "Maker"
	if is_instance_valid(SaveManager):
		pname = String(SaveManager.profile.get("player_name", "Maker"))
	var res := await request_json("POST", "/api/v1/auth/guest", {"display_name": pname}, false)
	if bool(res.get("ok", false)):
		var data: Dictionary = res.get("data", {})
		auth_token = String(data.get("token", ""))
		user_id = String(data.get("user_id", ""))
		display_name = String(data.get("display_name", pname))
		GameState.is_online = true
		GameState.server_connection_changed.emit(true)
		auth_updated.emit(data)
	return res


func request_json(method: String, path: String, body: Variant = null, with_auth: bool = true) -> Dictionary:
	if is_offline_only():
		return {"ok": false, "status": 0, "error": "Offline mode enabled"}
	var url := get_base_url() + path
	var http := HTTPRequest.new()
	http.timeout = 12.0
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if with_auth and not auth_token.is_empty():
		headers.append("Authorization: Bearer " + auth_token)
	var m := HTTPClient.METHOD_GET
	match method.to_upper():
		"POST": m = HTTPClient.METHOD_POST
		"PUT": m = HTTPClient.METHOD_PUT
		"DELETE": m = HTTPClient.METHOD_DELETE
	var payload_str := ""
	if body != null:
		payload_str = JSON.stringify(body)
	var err := http.request(url, headers, m, payload_str)
	if err != OK:
		http.queue_free()
		GameState.is_online = false
		return {"ok": false, "status": 0, "error": "Request init failed: %s" % error_string(err)}
	var result: Array = await http.request_completed
	http.queue_free()
	var req_res := int(result[0])
	var code := int(result[1])
	var raw_bytes: PackedByteArray = result[3]
	if req_res != HTTPRequest.RESULT_SUCCESS:
		GameState.is_online = false
		GameState.server_connection_changed.emit(false)
		return {"ok": false, "status": code, "error": "Server unreachable (%d)" % req_res}
	GameState.is_online = true
	GameState.server_connection_changed.emit(true)
	var text := raw_bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {"ok": code >= 200 and code < 300, "status": code, "data": {}, "error": "Invalid JSON response"}
	var dict: Dictionary = parsed
	if code >= 200 and code < 300:
		return {"ok": true, "status": code, "data": dict}
	return {"ok": false, "status": code, "data": dict, "error": String(dict.get("error", "HTTP %d" % code))}


func fetch_daily_challenge() -> Dictionary:
	return await request_json("GET", "/api/v1/daily", null, false)


func submit_daily_blueprint(blueprint: BlueprintModel) -> Dictionary:
	await ensure_guest_session()
	return await request_json("POST", "/api/v1/daily/submit", {
		"ruleset_version": ScoringEngine.RULESET_VERSION,
		"blueprint": blueprint.to_dict(),
	}, true)


func fetch_leaderboard(scope: String = "daily") -> Dictionary:
	return await request_json("GET", "/api/v1/leaderboards/%s" % scope.uri_encode(), null, false)


func create_room(mode: String, challenge_id: String, build_seconds: int = 120, rules: Dictionary = {}) -> Dictionary:
	await ensure_guest_session()
	return await request_json("POST", "/api/v1/rooms", {
		"mode": mode,
		"challenge_id": challenge_id,
		"build_seconds": build_seconds,
		"rules": rules,
	}, true)


func join_room(room_code: String, as_spectator: bool = false) -> Dictionary:
	await ensure_guest_session()
	return await request_json("POST", "/api/v1/rooms/%s/join" % room_code.uri_encode(), {
		"spectator": as_spectator,
	}, true)


func submit_room_blueprint(room_id: String, blueprint: BlueprintModel) -> Dictionary:
	await ensure_guest_session()
	return await request_json("POST", "/api/v1/rooms/%s/submit" % room_id.uri_encode(), {
		"ruleset_version": ScoringEngine.RULESET_VERSION,
		"blueprint": blueprint.to_dict(),
	}, true)


func fetch_room_state(room_id: String) -> Dictionary:
	return await request_json("GET", "/api/v1/rooms/%s" % room_id.uri_encode(), null, true)


func fetch_room_replay(room_id: String, target_user_id: String) -> Dictionary:
	return await request_json("GET", "/api/v1/rooms/%s/replays/%s" % [room_id.uri_encode(), target_user_id.uri_encode()], null, false)


func fetch_leaderboard_replay(scope: String, entry_id: String) -> Dictionary:
	return await request_json("GET", "/api/v1/leaderboards/%s/replays/%s" % [scope.uri_encode(), entry_id.uri_encode()], null, false)


func list_workshop(query: String = "") -> Dictionary:
	var suffix := "" if query.is_empty() else ("?q=" + query.uri_encode())
	return await request_json("GET", "/api/v1/workshop" + suffix, null, false)


func publish_workshop_item(kind: String, title: String, description: String, payload: Dictionary) -> Dictionary:
	await ensure_guest_session()
	return await request_json("POST", "/api/v1/workshop", {
		"kind": kind,
		"title": title,
		"description": description,
		"version": 1,
		"payload": payload,
	}, true)


func report_workshop_item(item_id: String, reason: String) -> Dictionary:
	await ensure_guest_session()
	return await request_json("POST", "/api/v1/workshop/%s/report" % item_id.uri_encode(), {
		"reason": reason,
	}, true)


func sync_profile_cloud(profile_data: Dictionary) -> Dictionary:
	await ensure_guest_session()
	return await request_json("POST", "/api/v1/profile/sync", profile_data, true)


func delete_cloud_account() -> Dictionary:
	if auth_token.is_empty():
		return {"ok": true, "deleted": false}
	var res := await request_json("DELETE", "/api/v1/profile", null, true)
	if bool(res.get("ok", false)):
		auth_token = ""
		user_id = ""
	return res


func connect_room_ws(room_id: String) -> void:
	if is_offline_only():
		return
	disconnect_room_ws()
	var base := get_base_url()
	var ws_url := base.replace("https://", "wss://").replace("http://", "ws://")
	ws_url += "/ws/rooms?roomId=%s&token=%s" % [room_id.uri_encode(), auth_token.uri_encode()]
	ws = WebSocketPeer.new()
	var err := ws.connect_to_url(ws_url)
	if err == OK:
		set_process(true)


func disconnect_room_ws() -> void:
	if ws != null:
		ws.close()
		ws = null
	ws_connected = false
	set_process(false)


func _process(_delta: float) -> void:
	if ws == null:
		set_process(false)
		return
	ws.poll()
	var state := ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		ws_connected = true
		while ws.get_available_packet_count() > 0:
			var msg := ws.get_packet().get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(msg)
			if parsed is Dictionary:
				room_event_received.emit(parsed)
	elif state == WebSocketPeer.STATE_CLOSED:
		ws_connected = false
		ws = null
		set_process(false)
