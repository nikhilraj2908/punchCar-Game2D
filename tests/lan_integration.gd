extends Node
## Launch with: godot --headless --path . res://tests/LanIntegration.tscn -- --host
## Each guest: godot --headless --path . res://tests/LanIntegration.tscn -- --guest=N
var host := false
var guest := 0
var stage := 0
var started := 0
var match_scene: Node
var frame_count := 0
var largest_frame := 0
var moved := false
var first_pos := Vector2.INF
var local_punch_seen := false
var result_received := false
var ready_gate_verified := false
var discovery_verified := false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--host":
			host=true
		if arg.begins_with("--guest="):
			guest=int(arg.get_slice("=",1))
	Lan.auto_scene=false
	Lan.match_began.connect(_match_begin)
	Lan.snapshot_received.connect(_snapshot)
	Lan.match_finished.connect(func(_r:Dictionary):result_received=true)
	Lan.returned_to_lobby.connect(_back)
	started=Time.get_ticks_msec()
	if host:
		if Lan.host_room("Host","Integration Room",0,3,0)!=OK:
			_fail("host bind failed")
		else:
			Lan.set_ready(true)
			ready_gate_verified=not Lan.can_start()
			print("HOST listening; gate verified: ",ready_gate_verified)
	else:
		Lan.start_discovery()

func _process(_delta:float)->void:
	var elapsed:=Time.get_ticks_msec()-started
	if elapsed>32000:
		_fail("timeout stage=%d, roster=%d, frames=%d" % [stage,Lan.roster.size(),frame_count])
		return
	if host:
		if stage==0 and Lan.roster.size()==8 and Lan.can_start():
			stage=1
			print("HOST all eight ready")
			Lan.start_match()
		if stage==1 and Lan.is_match_ready() and is_instance_valid(match_scene) and match_scene.match_time>3:
			if match_scene.cars.size()!=8:
				_fail("expected 8 authoritative cars")
				return
			var p: Car=match_scene.cars.get(1)
			if p==null:
				_fail("host car missing")
				return
			for id in Lan.roster:
				if id!=1:
					var command:=Lan.get_input(id)
					if command.get("direction",Vector2.ZERO).length_squared()<0.1:
						_fail("missing remote gameplay input")
						return
			stage=2
			print("HOST eight authoritative cars and remote input verified")
			match_scene._finish()
		if stage==2 and elapsed>6000 and result_received:
			stage=3
			Lan.return_lobby()
		if stage==3 and elapsed>8500 and Lan.roster.size()==8:
			print("PASS HOST: capacity, ready gate, match, input, result, return")
			Lan.close_room()
			get_tree().quit(0)
	else:
		if stage==0 and not Lan.rooms.is_empty():
			var room:Dictionary=Lan.rooms.values()[0]
			discovery_verified=true
			stage=1
			Lan.join_room(room["ip"],"Guest %d"%guest,guest%4)
		if stage==1 and Lan.in_room:
			stage=2
			Lan.set_ready(true)
			print("GUEST ",guest," discovered, joined, ready")
		if stage==3 and Lan.is_match_ready():
			# Drive tangentially, away from initial pit; punch input is held/released.
			var local:Car=match_scene.cars.get(Lan.local_id())
			if is_instance_valid(local):
				var dir:=local.position.normalized()
				match_scene.hud.touch_controls.steer_vector=dir
				match_scene.hud.touch_controls.punch_held=match_scene.match_time<1.0
		if stage==4:
			if not (discovery_verified and largest_frame==8 and frame_count>5 and result_received and moved and local_punch_seen):
				_fail("snapshot checks failed: %s"%str([largest_frame,frame_count,result_received,moved,local_punch_seen]))
				return
			if not Lan.in_room or Lan.in_match or bool(Lan.roster[Lan.local_id()]["ready"]):
				_fail("lobby reset failed")
				return
			stage=5
			print("PASS GUEST ",guest,": discovery, ready, snapshots, movement, punch, result, return")
		if stage==5 and not Lan.in_room:
			get_tree().quit(0)

func _match_begin()->void:
	match_scene=load("res://scenes/LanMatch.tscn").instantiate()
	add_child.call_deferred(match_scene)
	if not host:
		stage=3

func _snapshot(frame:Dictionary)->void:
	frame_count+=1
	largest_frame=maxi(largest_frame,frame["cars"].size())
	for data in frame["cars"]:
		if data["id"]==Lan.local_id():
			if first_pos==Vector2.INF:
				first_pos=data["p"]
			elif first_pos.distance_to(data["p"])>12.0:
				moved=true
			if float(data["glove"])>5.0:
				local_punch_seen=true

func _back()->void:
	if is_instance_valid(match_scene):
		match_scene.queue_free()
	if not host:
		stage=4

func _fail(message:String)->void:
	printerr("FAIL: ",message)
	Lan.close_room()
	get_tree().quit(1)
