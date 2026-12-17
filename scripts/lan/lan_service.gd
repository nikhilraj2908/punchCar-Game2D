extends Node
## LAN host authority, IPv4 UDP room discovery and ENet connection.
## Discovery traffic contains metadata only. All gameplay/roster messages use ENet.
signal rooms_changed
signal lobby_changed
signal status_changed(message: String)
signal connected
signal match_began
signal snapshot_received(frame: Dictionary)
signal match_finished(result: Dictionary)
signal returned_to_lobby
signal connection_lost(message: String)

const GAME_PORT := 28960
const DISCOVERY_PORT := 28961
const CAPACITY := 8
const PROTOCOL := "punchcar-lan-2"
const HOME := "res://scenes/ui/HomeScreen.tscn"
const MENU := "res://scenes/ui/LanMenu.tscn"
const MATCH := "res://scenes/LanMatch.tscn"
const THEME_NAMES := ["Rooftop Rush","Ice Glacier","Volcano","Neon Cyber"]
const MODE_NAMES := ["2:30 Blitz","10-Kill Race","Last Car Standing"]
const SKIN_NAMES := ["Rally Raptor","Brute Gold","Red Fury","Night Viper"]

var auto_scene := true
var local_selection: Dictionary = {"car_index":0,"theme_index":0,"mode_index":0,"music":0.75,"sound_effects":0.9,"vibration":true}
var roster: Dictionary = {}
var rooms: Dictionary = {}
var room_name := ""
var room_id := ""
var theme_index := 0
var mode_index := 0
var in_room := false
var in_match := false
var joining := false
var hosting := false
var match_roster: Dictionary = {}
var match_result: Dictionary = {}
var inputs: Dictionary = {}
var _host_udp: PacketPeerUDP
var _scan_udp: PacketPeerUDP
var _scan_elapsed := 0.0
var _connection_deadline := 0
var _pending: Dictionary = {}
var _name := "Player"
var _skin := 0
var _starting := false
var _loaded: Dictionary = {}
var _match_epoch := 0
var _match_ready := false
var _last_snapshot := -1
var _status := ""

func _ready() -> void:
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_host_lost)

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _host_udp != null:
		for i in range(mini(_host_udp.get_available_packet_count(), 24)):
			var data = _unpack(_host_udp.get_packet())
			var ip := _host_udp.get_packet_ip()
			var port := _host_udp.get_packet_port()
			if hosting and in_room and not in_match and data.get("kind","") == "query":
				var reply := {"protocol":PROTOCOL,"kind":"room","id":room_id,"name":room_name,"host":roster.get(1,{}).get("name","Host"),"port":GAME_PORT,"count":roster.size(),"capacity":CAPACITY,"theme":theme_index,"mode":mode_index}
				if _host_udp.set_dest_address(ip,port) == OK:
					_host_udp.put_packet(JSON.stringify(reply).to_utf8_buffer())
	if _scan_udp != null:
		_scan_elapsed += delta
		if _scan_elapsed >= 0.8:
			_scan_elapsed = 0.0
			_send_query()
		var changed := false
		for i in range(mini(_scan_udp.get_available_packet_count(), 40)):
			var data := _unpack(_scan_udp.get_packet())
			var ip := _scan_udp.get_packet_ip()
			if data.get("kind","") != "room" or not ip.is_valid_ip_address():
				continue
			var raw_id = data.get("id","")
			if not raw_id is String or raw_id.is_empty() or raw_id.length() > 64:
				continue
			if not (data.get("count",null) is float or data.get("count",null) is int) or not (data.get("theme",null) is float or data.get("theme",null) is int) or not (data.get("mode",null) is float or data.get("mode",null) is int):
				continue
			var count := clampi(int(data.get("count",0)),0,CAPACITY)
			var entry := {"id":str(raw_id),"name":_safe_name(data.get("name","Room"),"Room"),"host":_safe_name(data.get("host","Host"),"Host"),"ip":ip,"port":GAME_PORT,"count":count,"capacity":CAPACITY,"theme":clampi(int(data.get("theme",0)),0,3),"mode":clampi(int(data.get("mode",0)),0,2),"seen":now}
			var key: String = raw_id
			# A local desktop host may answer broadcasts and loopback; show it once.
			if rooms.has(key) and ip == "127.0.0.1" and rooms[key]["ip"] != ip:
				entry["ip"] = rooms[key]["ip"]
			if not rooms.has(key) or _room_signature(rooms[key]) != _room_signature(entry):
				changed = true
			rooms[key] = entry
		for key in rooms.keys():
			if now - int(rooms[key]["seen"]) > 3200:
				rooms.erase(key)
				changed = true
		if changed:
			rooms_changed.emit()
	if joining and now > _connection_deadline:
		_fail("Connection timed out. Check the host IP and local Wi-Fi.")
	if hosting:
		for peer in _pending.keys():
			if now > int(_pending[peer]):
				_pending.erase(peer)
				if multiplayer.multiplayer_peer != null:
					multiplayer.multiplayer_peer.disconnect_peer(peer)
		if _starting and not _match_ready and now > _connection_deadline:
			# Abort rather than launch a match with un-loaded peers.
			return_lobby()

func _room_signature(room: Dictionary) -> Array:
	return [room.get("name"),room.get("host"),room.get("count"),room.get("theme"),room.get("mode"),room.get("ip")]

func _unpack(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() > 1024 or bytes.is_empty():
		return {}
	var parser := JSON.new()
	if parser.parse(bytes.get_string_from_utf8()) != OK:
		return {}
	var data = parser.data
	if not data is Dictionary or data.get("protocol","") != PROTOCOL:
		return {}
	return data

func _safe_name(value: Variant, fallback: String) -> String:
	if not value is String:
		return fallback
	var clean := str(value).strip_edges().replace("\n"," ").replace("\r"," ").replace("\t"," ")
	return fallback if clean.is_empty() else clean.left(24)

func _set_status(message: String) -> void:
	_status = message
	status_changed.emit(message)

func start_discovery() -> Error:
	if in_room or joining:
		return ERR_BUSY
	if _scan_udp != null:
		return OK
	_scan_udp = PacketPeerUDP.new()
	var err := _scan_udp.bind(0,"0.0.0.0")
	if err != OK:
		_scan_udp = null
		_set_status("Discovery unavailable. Enter the host IP manually.")
		return err
	_scan_udp.set_broadcast_enabled(true)
	_scan_elapsed = 1.0
	_set_status("Searching for rooms on your Wi-Fi…")
	return OK

func stop_discovery() -> void:
	if _scan_udp != null:
		_scan_udp.close()
		_scan_udp = null
	rooms.clear()

func _send_query() -> void:
	var query := JSON.stringify({"protocol":PROTOCOL,"kind":"query"}).to_utf8_buffer()
	# The loopback query enables multiple desktop instances on one machine.
	for ip in ["255.255.255.255","127.0.0.1"]:
		if _scan_udp.set_dest_address(ip,DISCOVERY_PORT) == OK:
			_scan_udp.put_packet(query)

func host_room(display_name: String, title: String, skin: int=0, arena: int=0, mode: int=0) -> Error:
	close_room()
	_name = _safe_name(display_name,"Host")
	_skin = clampi(skin,0,3)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(GAME_PORT,CAPACITY-1,3)
	if err != OK:
		_set_status("Could not create room. Game port may already be in use.")
		start_discovery()
		return err
	multiplayer.multiplayer_peer = peer
	hosting = true
	in_room = true
	room_name = _safe_name(title,_name+"'s Room")
	room_id = "%s-%s" % [Time.get_ticks_usec(),randi()]
	theme_index = clampi(arena,0,3)
	mode_index = clampi(mode,0,2)
	roster = {1: {"id":1,"name":_name,"skin":_skin,"ready":false}}
	_host_udp = PacketPeerUDP.new()
	var udp_error := _host_udp.bind(DISCOVERY_PORT,"0.0.0.0")
	if udp_error != OK:
		_host_udp = null
		_set_status("Room created; discovery port unavailable. Use manual IP.")
	else:
		_set_status("Room created. Waiting for friends.")
	lobby_changed.emit()
	return OK

func join_room(ip: String, display_name: String, skin: int=0) -> Error:
	var address := ip.strip_edges()
	if not address.is_valid_ip_address():
		_set_status("Enter a valid host IP address, for example 192.168.1.5.")
		return ERR_INVALID_PARAMETER
	close_room()
	_name = _safe_name(display_name,"Player")
	_skin = clampi(skin,0,3)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address,GAME_PORT,3)
	if err != OK:
		_set_status("Could not connect. Check Wi-Fi and the host address.")
		start_discovery()
		return err
	joining = true
	_connection_deadline = Time.get_ticks_msec()+8500
	multiplayer.multiplayer_peer = peer
	_set_status("Connecting to %s…" % address)
	return OK

func _on_connected() -> void:
	if joining:
		_register.rpc_id(1,PROTOCOL,_name,_skin)

func _on_failed() -> void:
	if joining:
		_fail("Connection failed. Is the room still open?")

func _on_host_lost() -> void:
	if joining or in_room or in_match:
		close_room()
		_set_status("Host disconnected. The room has closed.")
		connection_lost.emit(_status)
		if auto_scene:
			call_deferred("_go",MENU)

func _fail(message: String) -> void:
	close_room()
	start_discovery()
	_set_status(message)
	lobby_changed.emit()

func _peer_connected(id: int) -> void:
	if hosting:
		if in_match or roster.size() >= CAPACITY:
			multiplayer.multiplayer_peer.disconnect_peer(id)
		else:
			_pending[id] = Time.get_ticks_msec()+8000

func _peer_disconnected(id: int) -> void:
	if hosting:
		_pending.erase(id)
		inputs.erase(id)
		if roster.has(id):
			roster.erase(id)
			_loaded.erase(id)
			if not in_match:
				_publish_lobby()
			else:
				lobby_changed.emit()

@rpc("any_peer","call_remote","reliable",0)
func _register(version: String, display_name: String, skin: int) -> void:
	if not hosting:
		return
	var sender := multiplayer.get_remote_sender_id()
	if version != PROTOCOL or not _pending.has(sender) or in_match or roster.size() >= CAPACITY:
		return
	_pending.erase(sender)
	roster[sender] = {"id":sender,"name":_safe_name(display_name,"Player"),"skin":clampi(skin,0,3),"ready":false}
	_publish_lobby()

func _publish_lobby() -> void:
	if not hosting:
		return
	_lobby_sync.rpc(roster,room_name,theme_index,mode_index,room_id)
	lobby_changed.emit()

@rpc("authority","call_remote","reliable",0)
func _lobby_sync(data: Dictionary, title: String, arena: int, mode: int, id: String) -> void:
	if hosting:
		return
	roster = data.duplicate(true)
	room_name = title
	room_id = id
	theme_index = arena
	mode_index = mode
	if joining and roster.has(multiplayer.get_unique_id()):
		joining = false
		in_room = true
		_set_status("Joined room.")
		connected.emit()
	lobby_changed.emit()

func local_id() -> int:
	return multiplayer.get_unique_id() if in_room or joining else 0

func set_ready(ready: bool) -> void:
	if not in_room or in_match:
		return
	if hosting:
		roster[1]["ready"] = ready
		_publish_lobby()
	else:
		_ready_request.rpc_id(1,ready)

@rpc("any_peer","call_remote","reliable",0)
func _ready_request(value: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if hosting and not in_match and roster.has(sender):
		roster[sender]["ready"] = value
		_publish_lobby()

func set_skin(skin: int) -> void:
	if not in_room or in_match:
		return
	skin = clampi(skin,0,3)
	if hosting:
		roster[1]["skin"] = skin
		roster[1]["ready"] = false
		_publish_lobby()
	else:
		_skin_request.rpc_id(1,skin)

@rpc("any_peer","call_remote","reliable",0)
func _skin_request(skin: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if hosting and not in_match and roster.has(sender):
		roster[sender]["skin"] = clampi(skin,0,3)
		roster[sender]["ready"] = false
		_publish_lobby()

func set_match_options(arena: int, mode: int) -> void:
	if not hosting or in_match:
		return
	theme_index = clampi(arena,0,3)
	mode_index = clampi(mode,0,2)
	for id in roster:
		roster[id]["ready"] = false
	_publish_lobby()

func can_start() -> bool:
	if not hosting or in_match or not in_room or roster.size()<2 or roster.size()>CAPACITY or not _pending.is_empty():
		return false
	for id in roster:
		if not roster[id]["ready"]:
			return false
	return true

func start_match() -> bool:
	if not can_start():
		return false
	match_roster = roster.duplicate(true)
	_match_epoch += 1
	_starting = true
	_match_ready = false
	_loaded.clear()
	_connection_deadline = Time.get_ticks_msec()+18000
	_begin.rpc(match_roster,theme_index,mode_index,_match_epoch)
	_setup_match_local(match_roster,theme_index,mode_index,_match_epoch)
	return true

@rpc("authority","call_remote","reliable",0)
func _begin(data: Dictionary, arena: int, mode: int, epoch: int) -> void:
	_setup_match_local(data,arena,mode,epoch)

func _setup_match_local(data: Dictionary, arena: int, mode: int, epoch: int) -> void:
	match_roster = data.duplicate(true)
	theme_index = arena
	mode_index = mode
	_match_epoch = epoch
	_last_snapshot = -1
	in_match = true
	match_result.clear()
	inputs.clear()
	match_began.emit()
	if auto_scene:
		call_deferred("_go",MATCH)

func notify_loaded() -> void:
	if not in_match:
		return
	if hosting:
		_loaded[1] = true
		_check_loaded()
	else:
		_client_loaded.rpc_id(1,_match_epoch)

@rpc("any_peer","call_remote","reliable",0)
func _client_loaded(epoch: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if hosting and in_match and epoch == _match_epoch and roster.has(sender):
		_loaded[sender] = true
		_check_loaded()

func _check_loaded() -> void:
	if not hosting or _match_ready:
		return
	for id in roster:
		if not _loaded.has(id):
			return
	_match_ready = true
	_starting = false
	_release_match.rpc(_match_epoch)

@rpc("authority","call_remote","reliable",0)
func _release_match(epoch: int) -> void:
	if in_match and epoch == _match_epoch:
		_match_ready = true

func is_match_ready() -> bool:
	return _match_ready

func send_input(direction: Vector2, punch: bool, power_pressed: bool = false) -> void:
	if not in_match or not _match_ready or not match_result.is_empty():
		return
	if hosting:
		_store_input(1,direction,punch,power_pressed)
	else:
		_input_request.rpc_id(1,_match_epoch,direction,punch,power_pressed)

@rpc("any_peer","call_remote","reliable",2)
func _input_request(epoch: int,direction: Vector2,punch: bool,power_pressed: bool = false) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if hosting and in_match and _match_ready and epoch == _match_epoch and roster.has(sender) and match_result.is_empty():
		_store_input(sender,direction,punch,power_pressed)

func _store_input(id: int,direction: Vector2,punch: bool,power_pressed: bool = false) -> void:
	if not direction.is_finite():
		return
	var now := Time.get_ticks_msec()
	var prev: Dictionary = inputs.get(id,{})
	var previous := float(prev.get("time",0))
	var latched_power := bool(prev.get("power",false)) or power_pressed
	# Limit a malicious client's queue; genuine press/release or power transitions still accepted.
	if not power_pressed and now-previous<12 and bool(prev.get("punch",false)) == punch:
		return
	inputs[id] = {"direction":direction.limit_length(1.0),"punch":punch,"power":latched_power,"time":now}

func consume_power_input(id: int) -> bool:
	if not inputs.has(id):
		return false
	var pressed := bool(inputs[id].get("power",false))
	inputs[id]["power"] = false
	return pressed

func get_input(id: int) -> Dictionary:
	var input: Dictionary = inputs.get(id,{})
	if Time.get_ticks_msec()-int(input.get("time",0)) > 700:
		return {"direction":Vector2.ZERO,"punch":false}
	return input

func broadcast_snapshot(frame: Dictionary) -> void:
	if hosting and in_match and _match_ready:
		var payload := var_to_bytes(frame).compress(FileAccess.COMPRESSION_DEFLATE)
		# Keep one state packet below the normal ENet path MTU. Cosmetic event
		# history is optional; remove oldest entries before splitting a packet.
		if payload.size()>1200:
			var compact := frame.duplicate(true)
			while payload.size()>1200 and not compact["events"].is_empty():
				compact["events"].pop_front()
				payload = var_to_bytes(compact).compress(FileAccess.COMPRESSION_DEFLATE)
		_snapshot.rpc(_match_epoch,payload)

@rpc("authority","call_remote","unreliable_ordered",1)
func _snapshot(epoch: int, payload: PackedByteArray) -> void:
	if not in_match or epoch != _match_epoch or not match_result.is_empty():
		return
	if payload.is_empty() or payload.size()>4096:
		return
	var raw := payload.decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return
	var decoded = bytes_to_var(raw)
	if not decoded is Dictionary:
		return
	var frame: Dictionary = decoded
	var seq := int(frame.get("seq",-1))
	if seq <= _last_snapshot:
		return
	_last_snapshot = seq
	snapshot_received.emit(frame)

func finish_match(result: Dictionary) -> void:
	if hosting and in_match and match_result.is_empty():
		_finish.rpc(_match_epoch,result)
		_finish_local(result)

@rpc("authority","call_remote","reliable",0)
func _finish(epoch: int,result: Dictionary) -> void:
	if in_match and epoch==_match_epoch:
		_finish_local(result)

func _finish_local(result: Dictionary) -> void:
	match_result = result.duplicate(true)
	match_finished.emit(match_result)

func return_lobby() -> void:
	if not hosting or not in_room:
		return
	for id in roster:
		roster[id]["ready"] = false
	_back_to_lobby.rpc(roster,room_name,theme_index,mode_index,room_id)
	_reset_match_flags()
	_publish_lobby()
	returned_to_lobby.emit()
	if auto_scene:
		call_deferred("_go",MENU)

@rpc("authority","call_remote","reliable",0)
func _back_to_lobby(data: Dictionary,title: String,arena: int,mode: int,id: String) -> void:
	roster=data.duplicate(true)
	room_name=title
	theme_index=arena
	mode_index=mode
	room_id=id
	_reset_match_flags()
	returned_to_lobby.emit()
	if auto_scene:
		call_deferred("_go",MENU)

func _reset_match_flags() -> void:
	in_match=false
	_starting=false
	_match_ready=false
	_loaded.clear()
	inputs.clear()
	match_roster.clear()
	match_result.clear()

func close_room() -> void:
	hosting=false
	in_room=false
	joining=false
	_pending.clear()
	_reset_match_flags()
	roster.clear()
	room_name=""
	room_id=""
	stop_discovery()
	if _host_udp != null:
		_host_udp.close()
		_host_udp=null
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer=null

func _go(path: String) -> void:
	get_tree().change_scene_to_file(path)
