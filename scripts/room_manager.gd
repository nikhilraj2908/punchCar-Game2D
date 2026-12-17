extends Node
## Manages "Play With Friends" room state, room codes, player slots, and LAN ENet networking.
## For internet-wide play (across different cellular/Wi-Fi networks), replace the ENet
## connect/host transport with a WebSocket relay or WebRTC signaling backend.

signal room_updated
signal room_joined
signal room_error(message: String)
signal match_started

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 8
const ROOM_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

const CAR_COLOR_NAMES := [
	"Ion Cyan", "Brawler Red", "Brute Green", "Brawler Amber",
	"Wraith Violet", "Ion Pink", "Wraith Teal", "Brute Gold"
]

const CAR_COLORS := [
	Color(0.22, 0.88, 0.98),
	Color(0.96, 0.32, 0.36),
	Color(0.28, 0.85, 0.48),
	Color(0.98, 0.62, 0.18),
	Color(0.72, 0.40, 0.96),
	Color(0.95, 0.35, 0.72),
	Color(0.25, 0.88, 0.82),
	Color(0.92, 0.84, 0.25),
]

var in_room := false
var is_host := false
var room_code := ""
var fill_with_bots := true
var local_name := "Player"
var local_color_idx := 0
var players: Array[Dictionary] = []

var _pending_join_code := ""


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func generate_room_code() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var code := ""
	for i in 6:
		code += ROOM_CHARS[rng.randi_range(0, ROOM_CHARS.length() - 1)]
	return code


func create_room(player_name: String, color_idx: int) -> bool:
	leave_room()
	local_name = _sanitize_name(player_name)
	local_color_idx = clampi(color_idx, 0, CAR_COLORS.size() - 1)

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(DEFAULT_PORT, MAX_PLAYERS)
	if err != OK:
		room_error.emit("Could not start host server (port %d busy)." % DEFAULT_PORT)
		return false

	multiplayer.multiplayer_peer = peer
	is_host = true
	in_room = true
	room_code = generate_room_code()
	players = [{
		"peer_id": 1,
		"name": local_name,
		"color_idx": local_color_idx,
		"ready": true,
		"is_host": true,
	}]
	room_joined.emit()
	room_updated.emit()
	return true


func join_room(code: String, host_ip: String, player_name: String, color_idx: int) -> bool:
	leave_room()
	var clean_code := code.strip_edges().to_upper()
	if clean_code.length() < 4:
		room_error.emit("Enter a valid Room Code.")
		return false

	var target_ip := host_ip.strip_edges()
	if target_ip.is_empty():
		target_ip = "127.0.0.1"

	local_name = _sanitize_name(player_name)
	local_color_idx = clampi(color_idx, 0, CAR_COLORS.size() - 1)
	_pending_join_code = clean_code

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(target_ip, DEFAULT_PORT)
	if err != OK:
		room_error.emit("Unable to connect to %s:%d." % [target_ip, DEFAULT_PORT])
		return false

	multiplayer.multiplayer_peer = peer
	is_host = false
	in_room = true
	room_code = clean_code
	return true


func leave_room() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	in_room = false
	is_host = false
	room_code = ""
	_pending_join_code = ""
	players.clear()
	room_updated.emit()


func toggle_ready() -> void:
	if not in_room:
		return
	if is_host:
		return
	var my_id := multiplayer.get_unique_id()
	_rpc_set_ready.rpc_id(1, my_id)


func set_fill_with_bots(enabled: bool) -> void:
	if not is_host:
		return
	fill_with_bots = enabled
	_rpc_sync_room.rpc(room_code, players, fill_with_bots)
	room_updated.emit()


func request_start_match() -> void:
	if not is_host or not in_room:
		return
	_rpc_start_match.rpc()


func get_local_ip_hint() -> String:
	for addr in IP.get_local_addresses():
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			return addr
	return "127.0.0.1"


func _sanitize_name(raw: String) -> String:
	var trimmed := raw.strip_edges()
	return "Player" if trimmed.is_empty() else trimmed.substr(0, 14)


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	if not is_host:
		return
	for i in range(players.size() - 1, -1, -1):
		if int(players[i].get("peer_id", -1)) == id:
			players.remove_at(i)
	_rpc_sync_room.rpc(room_code, players, fill_with_bots)
	room_updated.emit()


func _on_connected_to_server() -> void:
	_rpc_register_player.rpc_id(1, _pending_join_code, local_name, local_color_idx)


func _on_connection_failed() -> void:
	leave_room()
	room_error.emit("Connection failed. Check Host IP and Wi-Fi.")


func _on_server_disconnected() -> void:
	leave_room()
	room_error.emit("Host closed the room.")


@rpc("any_peer", "reliable")
func _rpc_register_player(submitted_code: String, player_name: String, color_idx: int) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if submitted_code != room_code:
		_rpc_reject_join.rpc_id(sender_id, "Invalid Room Code.")
		return
	if players.size() >= MAX_PLAYERS:
		_rpc_reject_join.rpc_id(sender_id, "Room is full (8/8).")
		return

	players.append({
		"peer_id": sender_id,
		"name": _sanitize_name(player_name),
		"color_idx": clampi(color_idx, 0, CAR_COLORS.size() - 1),
		"ready": false,
		"is_host": false,
	})
	_rpc_accept_join.rpc_id(sender_id, room_code, players, fill_with_bots)
	_rpc_sync_room.rpc(room_code, players, fill_with_bots)
	room_updated.emit()


@rpc("any_peer", "reliable")
func _rpc_set_ready(peer_id: int) -> void:
	if not is_host:
		return
	for p in players:
		if int(p.get("peer_id", -1)) == peer_id:
			p["ready"] = not bool(p.get("ready", false))
	_rpc_sync_room.rpc(room_code, players, fill_with_bots)
	room_updated.emit()


@rpc("authority", "reliable")
func _rpc_accept_join(code: String, synced_players: Array, bots_enabled: bool) -> void:
	room_code = code
	players.assign(synced_players)
	fill_with_bots = bots_enabled
	room_joined.emit()
	room_updated.emit()


@rpc("authority", "reliable")
func _rpc_reject_join(reason: String) -> void:
	leave_room()
	room_error.emit(reason)


@rpc("authority", "reliable")
func _rpc_sync_room(code: String, synced_players: Array, bots_enabled: bool) -> void:
	room_code = code
	players.assign(synced_players)
	fill_with_bots = bots_enabled
	room_updated.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_start_match() -> void:
	match_started.emit()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
