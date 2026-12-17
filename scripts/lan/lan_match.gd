extends Node2D
## Host simulates all cars and hazards; clients render interpolated authoritative state.
const CAR_SCENE := preload("res://scenes/Car.tscn")
const PIT_SCENE := preload("res://scenes/DangerCircle.tscn")
const POWER_BOX_SCENE := preload("res://scenes/PowerBox.tscn")
const PROJECTILE_SCENE := preload("res://scenes/PowerProjectile.tscn")
const ARENA_HALF_SIZE := Vector2(980.0, 620.0)
const SPAWNS := [Vector2(0,480),Vector2(-720,470),Vector2(-810,0),Vector2(-720,-470),Vector2(0,-480),Vector2(720,-470),Vector2(810,0),Vector2(720,470)]
const SKINS := [0,1,2,3]
const COLORS := [Color("#36d8ef"),Color("#ffbc50"),Color("#ff5168"),Color("#b680ff")]
var cars: Dictionary = {}
var pits: Array[DangerCircle] = []
var scores: Dictionary = {}
var targets: Dictionary = {}
var respawn_at: Dictionary = {}
var eliminated_order: Array = []
var events: Array = []
var match_time := 0.0
var seq := 0
var event_seq := 0
var received_event := 0
var snapshot_timer := 0.0
var input_timer := 0.0
var box_spawn_timer := 1.5
var previous_punch := false
var pending_power := false
var _power_key_down := false
var _rng := RandomNumberGenerator.new()
var playing := false
var settled := false
var dynamic_spawned := false
var overtime := false
var initial_count := 0
var waiting_label: Label
@onready var cars_container: Node2D = $Cars
@onready var pits_container: Node2D = $DangerCircles
@onready var boxes_container: Node2D = $PowerBoxes
@onready var projectiles_container: Node2D = $Projectiles
@onready var hud: CanvasLayer = $HUD
@onready var vfx: VFXManager = $Effects
@onready var camera: ArenaCamera = $Camera2D

func _ready() -> void:
	_rng.randomize()
	GameSettings.arena_theme = Lan.theme_index
	$Arena.arena_theme = Lan.theme_index
	hud.start_match_ui(Lan.match_roster.size())
	hud.touch_controls.power_pressed.connect(func(): pending_power = true)
	hud.restart_requested.connect(_replay)
	hud.home_requested.connect(_leave)
	Lan.snapshot_received.connect(_apply_snapshot)
	Lan.match_finished.connect(_on_finish)
	initial_count = Lan.match_roster.size()
	for id in Lan.match_roster:
		scores[id] = 0
	if Lan.hosting:
		var ids := Lan.match_roster.keys()
		ids.sort()
		for i in ids.size():
			_add_car(ids[i], SPAWNS[i], false)
		for pos in [Vector2.ZERO,Vector2(-480,-320),Vector2(480,-320),Vector2(-480,320),Vector2(480,320)]:
			_add_pit(pos,100.0 if pos == Vector2.ZERO else 84.0,0.0,false)
		_spawn_box_near_black_hole()
		_spawn_box_near_black_hole()
	waiting_label = Label.new()
	waiting_label.text = "WAITING FOR ALL DEVICES TO LOAD…"
	waiting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	waiting_label.position = Vector2(340,112)
	waiting_label.size = Vector2(600,50)
	waiting_label.add_theme_font_size_override("font_size",24)
	waiting_label.add_theme_color_override("font_color",Color("#fbc85a"))
	waiting_label.add_theme_color_override("font_outline_color",Color("#08111e"))
	waiting_label.add_theme_constant_override("outline_size",8)
	hud.add_child(waiting_label)
	Lan.notify_loaded()

func _add_car(id: int, pos: Vector2, proxy: bool) -> Car:
	var item: Dictionary = Lan.match_roster.get(id,{})
	var skin := clampi(int(item.get("skin",0)),0,3)
	var car := CAR_SCENE.instantiate() as Car
	car.network_controlled = true
	car.skin_idx = SKINS[skin]
	car.set_meta("peer_id",id)
	car.position = pos
	car.rotation = (-pos).angle()
	car.setup("YOU" if id == Lan.local_id() else str(item.get("name","Player")),id == Lan.local_id(),COLORS[skin],Color.WHITE)
	cars_container.add_child(car)
	car.set_physics_process(not proxy and playing)
	if proxy:
		car.collision_layer = 0
		car.collision_mask = 0
		car.punch_system.glove_area.monitoring = false
	else:
		if Lan.theme_index == 1:
			car.drag *= 0.65
			car.drift_grip *= 0.52
			car.knockback_decay *= 0.8
		car.eliminated.connect(_on_eliminated)
		car.hit_landed.connect(_on_hit)
		car.power_used.connect(_on_car_power_used)
	cars[id] = car
	if id == Lan.local_id():
		hud.bind_player(car)
	return car

func _add_pit(pos: Vector2, radius: float, warning: float, proxy: bool) -> DangerCircle:
	var pit := PIT_SCENE.instantiate() as DangerCircle
	pit.position = pos
	pits_container.add_child(pit)
	pit.configure(radius,warning)
	if proxy:
		pit.monitoring = false
		pit.set_process(false)
	else:
		pit.car_entered_pit.connect(_on_pit)
	pits.append(pit)
	return pit

func _physics_process(delta: float) -> void:
	if settled or not Lan.in_match or not Lan.is_match_ready():
		return
	if not playing:
		playing = true
		waiting_label.hide()
		if Lan.hosting:
			for car in cars.values():
				car.set_physics_process(true)
	var direction: Vector2 = hud.touch_controls.steer_vector
	var keyboard := Input.get_vector("move_left","move_right","move_up","move_down")
	if keyboard.length_squared() > 0.01:
		direction = keyboard
	var held: bool = hud.touch_controls.punch_held or Input.is_action_pressed("punch")
	var key_pwr := Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_K)
	if key_pwr and not _power_key_down:
		pending_power = true
	_power_key_down = key_pwr
	input_timer += delta
	if input_timer >= 0.05 or previous_punch != held or pending_power:
		input_timer = 0.0
		previous_punch = held
		var fire_pwr := pending_power
		pending_power = false
		Lan.send_input(direction,held,fire_pwr)
	if Lan.hosting:
		for id in cars:
			var car: Car = cars[id]
			var command := Lan.get_input(id)
			car.steer_input = command.get("direction",Vector2.ZERO)
			car.punch_held = bool(command.get("punch",false))
			if Lan.consume_power_input(id):
				car.use_power()

func _process(delta: float) -> void:
	if not Lan.in_match:
		return
	if not Lan.hosting:
		for id in targets:
			if not cars.has(id):
				continue
			var car: Car = cars[id]
			var target: Dictionary = targets[id]
			var t := clampf(delta*15.0,0.0,1.0)
			car.position = car.position.lerp(target["p"],t)
			car.rotation = lerp_angle(car.rotation,target["r"],t)
			car.scale = car.scale.lerp(target["s"],t)
			car.modulate.a = lerpf(car.modulate.a,target["a"],t)
			car.charge_ratio = target["charge"]
			car.punch_system.charge_ratio = target["charge"]
			car.punch_system._glove_ext = lerpf(car.punch_system._glove_ext,target["glove"],t)
			car.punch_system._update_glove_transform()
			car.name_label.rotation = -car.rotation
			car.name_label.global_position = car.global_position + Vector2(-48,-46)
			car._queue_visual_redraw()
		for pit in pits:
			pit._pulse_time += delta
			pit.visual.set("pulse_time",pit._pulse_time)
			pit.visual.queue_redraw()
	var local: Car = cars.get(Lan.local_id())
	if is_instance_valid(local):
		camera.follow_target(delta,local.global_position)
	else:
		camera.follow_target(delta,Vector2.ZERO)
	if not playing or settled or not Lan.hosting:
		return
	match_time += delta
	for id in Lan.match_roster:
		if not Lan.roster.has(id):
			if cars.has(id):
				cars[id].queue_free()
				cars.erase(id)
				eliminated_order.append(id)
				_feed("%s disconnected" % Lan.match_roster[id]["name"])
			respawn_at.erase(id)
	if not dynamic_spawned and match_time >= 15:
		dynamic_spawned = true
		_add_pit(Vector2(-640,0),82,2.2,false)
		_add_pit(Vector2(640,0),82,2.2,false)
		_feed("WARNING: TWO NEW PITS OPENING!")
	var ot_time := 30.0 if Lan.mode_index == 2 else (60.0 if Lan.mode_index == 1 else 115.0)
	if not overtime and match_time >= ot_time:
		overtime = true
		for pit in pits:
			pit.set_overtime(true)
		_feed("SUDDEN DEATH: PITS EXPANDING!")
	box_spawn_timer -= delta
	if box_spawn_timer <= 0.0:
		box_spawn_timer = 4.5
		_spawn_box_near_black_hole()
	hud.set_sudden_death(overtime)
	for id in respawn_at.keys():
		if match_time >= float(respawn_at[id]) and Lan.roster.has(id):
			respawn_at.erase(id)
			_add_car(id,_safe_spawn(),false)
	_update_hud(cars.size())
	snapshot_timer += delta
	if snapshot_timer >= 0.05:
		snapshot_timer=0
		_send_snapshot()
	if Lan.roster.size() <= 1 or (Lan.mode_index == 2 and cars.size() <= 1) or (Lan.mode_index == 0 and match_time >= 150):
		_finish()
	elif Lan.mode_index == 1:
		for id in scores:
			if scores[id] >= 10:
				_finish()
				break

func _safe_spawn() -> Vector2:
	var best: Vector2 = SPAWNS[0]
	var best_dist := -INF
	for candidate in SPAWNS:
		var distance := 10000.0
		for car in cars.values():
			distance = minf(distance,candidate.distance_to(car.position))
		for pit in pits:
			distance = minf(distance,candidate.distance_to(pit.position)-pit.current_radius)
		if distance > best_dist:
			best_dist = distance
			best = candidate
	return best

func _on_pit(car: Car, pos: Vector2) -> void:
	if Lan.hosting and playing and not settled:
		car.fall_into_pit(pos)

func _on_eliminated(car: Car,killer: Car,pos: Vector2) -> void:
	if settled:
		return
	var id := int(car.get_meta("peer_id"))
	cars.erase(id)
	var name: String = Lan.match_roster[id]["name"]
	var message := "%s fell into a pit!" % name
	if is_instance_valid(killer):
		var killer_id := int(killer.get_meta("peer_id"))
		if scores.has(killer_id) and killer_id != id:
			scores[killer_id] += 1
			message = "%s KO'd %s!" % [Lan.match_roster[killer_id]["name"],name]
	_feed(message)
	_event({"kind":"fall","p":pos})
	if Lan.mode_index == 2:
		eliminated_order.append(id)
	elif Lan.roster.has(id):
		respawn_at[id] = match_time + 2.0

func _on_hit(attacker: Car,victim: Car,dir: Vector2,mega: bool) -> void:
	var pos := (attacker.position+victim.position)*0.5
	_event({"kind":"hit","p":pos,"mega":mega})
	if attacker.is_player or victim.is_player:
		camera.shake(dir,20.0 if mega else 9.0)

func _feed(message: String) -> void:
	_event({"kind":"feed","text":message})

func _event(data: Dictionary) -> void:
	event_seq += 1
	data["id"] = event_seq
	events.append(data)
	if events.size()>16:
		events.pop_front()
	_render_event(data)

func _render_event(data: Dictionary) -> void:
	match data["kind"]:
		"feed": hud.add_feed_message(data["text"])
		"hit":
			vfx.spawn_spark_burst(data["p"],data["mega"])
			vfx.spawn_callout(data["p"]+Vector2(0,-28),"MEGA PUNCH!" if data["mega"] else "POW!",data["mega"])
			if not Lan.hosting:
				SoundManager.play_hit(data["mega"])
		"fall":
			vfx.spawn_callout(data["p"],"ELIMINATED!",true)
			if not Lan.hosting:
				SoundManager.play_eliminated()

func _send_snapshot() -> void:
	seq+=1
	var states: Array = []
	var hazards: Array = []
	var boxes: Array = []
	var projs: Array = []
	for id in cars:
		var car: Car = cars[id]
		states.append({"id":id,"p":car.position,"r":car.rotation,"s":car.scale,"a":car.modulate.a,"charge":car.charge_ratio,"glove":car.punch_system._glove_ext,"hp":car.hp,"cp":car.current_power,"ap":car.active_power,"pt":car.power_time_remaining})
	for pit in pits:
		hazards.append({"p":pit.position,"radius":pit.current_radius,"active":pit.is_active,"overtime":pit.is_overtime})
	for b in boxes_container.get_children():
		if b is PowerBox:
			boxes.append({"p":b.global_position,"t":b.power_type})
	for pr in projectiles_container.get_children():
		if pr is PowerProjectile:
			projs.append({"p":pr.global_position,"r":pr.rotation,"t":pr.power_type})
	Lan.broadcast_snapshot({"seq":seq,"time":match_time,"cars":states,"pits":hazards,"boxes":boxes,"projs":projs,"scores":scores,"overtime":overtime,"events":events})

func _apply_snapshot(frame: Dictionary) -> void:
	if Lan.hosting or settled:
		return
	match_time = frame["time"]
	scores = frame["scores"]
	overtime = frame["overtime"]
	var seen: Dictionary = {}
	for data in frame["cars"]:
		var id: int = data["id"]
		seen[id] = true
		if not cars.has(id):
			var car := _add_car(id,data["p"],true)
			car.rotation = data["r"]
		else:
			var c_node: Car = cars[id]
			c_node.hp = float(data.get("hp", 100.0))
			c_node.current_power = int(data.get("cp", 0))
			c_node.active_power = int(data.get("ap", 0))
			c_node.power_time_remaining = float(data.get("pt", 0.0))
			c_node._sync_equipment_visual()
		targets[id] = data
	for id in cars.keys():
		if not seen.has(id):
			cars[id].queue_free()
			cars.erase(id)
			targets.erase(id)
	var hazard_states: Array = frame["pits"]
	for i in hazard_states.size():
		var data: Dictionary = hazard_states[i]
		if i >= pits.size():
			_add_pit(data["p"],data["radius"],0,true)
		var pit := pits[i]
		pit.current_radius = data["radius"]
		pit.is_active = data["active"]
		pit.is_overtime = data["overtime"]
		pit.visual.set("radius",pit.current_radius)
		pit.visual.set("is_active",pit.is_active)
		pit.visual.set("is_overtime",pit.is_overtime)
		pit.visual.queue_redraw()
	_sync_proxy_boxes(frame.get("boxes", []))
	_sync_proxy_projs(frame.get("projs", []))
	for data in frame["events"]:
		if int(data["id"]) > received_event:
			received_event = int(data["id"])
			_render_event(data)
	hud.set_sudden_death(overtime)
	_update_hud(cars.size())


func _sync_proxy_boxes(box_states: Array) -> void:
	var children := boxes_container.get_children()
	while children.size() < box_states.size():
		var box := POWER_BOX_SCENE.instantiate() as PowerBox
		box.set_process(false)
		box.monitoring = false
		boxes_container.add_child(box)
		children.append(box)
	while children.size() > box_states.size():
		var last: Node = children.pop_back()
		last.queue_free()
	for i in box_states.size():
		var box := children[i] as PowerBox
		box.global_position = box_states[i]["p"]
		box.power_type = int(box_states[i]["t"])
		box.scale = Vector2.ONE
		box.queue_redraw()


func _sync_proxy_projs(proj_states: Array) -> void:
	var children := projectiles_container.get_children()
	while children.size() < proj_states.size():
		var proj := PROJECTILE_SCENE.instantiate() as PowerProjectile
		proj.set_physics_process(false)
		proj.monitoring = false
		projectiles_container.add_child(proj)
		children.append(proj)
	while children.size() > proj_states.size():
		var last: Node = children.pop_back()
		last.queue_free()
	for i in proj_states.size():
		var proj := children[i] as PowerProjectile
		proj.global_position = proj_states[i]["p"]
		proj.rotation = float(proj_states[i]["r"])
		proj.power_type = int(proj_states[i]["t"])
		proj.queue_redraw()


func _spawn_box_near_black_hole() -> void:
	if pits.is_empty() or boxes_container.get_child_count() >= 6:
		return
	var pit: DangerCircle = pits[_rng.randi_range(0, pits.size() - 1)]
	if not is_instance_valid(pit):
		return
	var angle := _rng.randf_range(0.0, TAU)
	var dist := pit.current_radius + _rng.randf_range(44.0, 88.0)
	var target := pit.global_position + Vector2.from_angle(angle) * dist
	target.x = clampf(target.x, -ARENA_HALF_SIZE.x + 80.0, ARENA_HALF_SIZE.x - 80.0)
	target.y = clampf(target.y, -ARENA_HALF_SIZE.y + 80.0, ARENA_HALF_SIZE.y - 80.0)
	var powers := [
		PowerBox.PowerType.BOMB, PowerBox.PowerType.ROCKET, PowerBox.PowerType.FIRE,
		PowerBox.PowerType.PUNCH_BOOSTER, PowerBox.PowerType.SHIELD, PowerBox.PowerType.GUN,
		PowerBox.PowerType.CANNON, PowerBox.PowerType.BLACK_HOLE_DRIVE, PowerBox.PowerType.TYRE_NET,
		PowerBox.PowerType.PUNCH_JAM, PowerBox.PowerType.SPIN_PUNCH_360, PowerBox.PowerType.SPAWN_BLACK_HOLE,
		PowerBox.PowerType.BULLDOZER, PowerBox.PowerType.DRONE_PUNCH,
	]
	var chosen: int = powers[_rng.randi_range(0, powers.size() - 1)]
	var box := POWER_BOX_SCENE.instantiate() as PowerBox
	boxes_container.add_child(box)
	box.configure_from_pit(pit.global_position, target, chosen)
	box.collected.connect(func(_b: PowerBox, car: Car, p_type: int):
		if is_instance_valid(car):
			car.collect_power(p_type)
			vfx.spawn_power_burst(car.global_position, PowerBox.color_for(p_type), false)
	)


func _on_car_power_used(car: Car, power_type: int) -> void:
	if settled or not is_instance_valid(car):
		return
	var forward := Vector2.RIGHT.rotated(car.rotation)
	if power_type == PowerBox.PowerType.FIRE:
		for spread in [-0.22, 0.0, 0.22]:
			var dir := forward.rotated(spread)
			_spawn_projectile(power_type, car, car.global_position + dir * 34.0, dir)
	elif power_type == PowerBox.PowerType.GUN:
		for spread in [-0.08, 0.0, 0.08]:
			var dir := forward.rotated(spread)
			_spawn_projectile(power_type, car, car.global_position + dir * 36.0, dir)
	elif power_type in [PowerBox.PowerType.ROCKET, PowerBox.PowerType.CANNON, PowerBox.PowerType.TYRE_NET, PowerBox.PowerType.PUNCH_JAM]:
		_spawn_projectile(power_type, car, car.global_position + forward * 42.0, forward)
	elif power_type == PowerBox.PowerType.BOMB:
		_spawn_projectile(power_type, car, car.global_position - forward * 30.0, -forward)
	elif power_type == PowerBox.PowerType.SPAWN_BLACK_HOLE:
		var spawn_pos := car.global_position - forward * 115.0
		spawn_pos.x = clampf(spawn_pos.x, -ARENA_HALF_SIZE.x + 95.0, ARENA_HALF_SIZE.x - 95.0)
		spawn_pos.y = clampf(spawn_pos.y, -ARENA_HALF_SIZE.y + 95.0, ARENA_HALF_SIZE.y - 95.0)
		var pit := _add_pit(spawn_pos, 86.0, 0.35, false)
		get_tree().create_timer(5.0).timeout.connect(func():
			if is_instance_valid(pit):
				pits.erase(pit)
				pit.queue_free()
		)


func _spawn_projectile(p_type: int, owner_car: Car, pos: Vector2, dir: Vector2) -> void:
	var proj := PROJECTILE_SCENE.instantiate() as PowerProjectile
	projectiles_container.add_child(proj)
	proj.configure(p_type, owner_car, pos, dir)
	proj.detonated.connect(func(d_pos: Vector2, d_type: int, is_big: bool):
		vfx.spawn_power_burst(d_pos, PowerBox.color_for(d_type), is_big)
	)

func _update_hud(alive: int) -> void:
	var clock := maxf(0,150.0-match_time) if Lan.mode_index == 0 else match_time
	hud.update_stats(alive,clock,int(scores.get(Lan.local_id(),0)),0)

func _finish() -> void:
	if settled:
		return
	var ranks := Lan.match_roster.keys()
	ranks.sort_custom(func(a,b):
		if Lan.roster.has(a) != Lan.roster.has(b):
			return Lan.roster.has(a)
		if Lan.mode_index == 2:
			if cars.has(a) != cars.has(b):
				return cars.has(a)
			var ea := eliminated_order.find(a)
			var eb := eliminated_order.find(b)
			if ea != eb:
				return ea > eb
		if scores[a] != scores[b]:
			return scores[a] > scores[b]
		if cars.has(a) != cars.has(b):
			return cars.has(a)
		return int(a)<int(b))
	_send_snapshot()
	Lan.finish_match({"ranks":ranks,"scores":scores,"elapsed":match_time})

func _on_finish(result: Dictionary) -> void:
	settled = true
	playing = false
	waiting_label.hide()
	for car in cars.values():
		car.set_physics_process(false)
		car.skid_particles.emitting = false
	for pit in pits:
		pit.set_process(false)
	var ranks: Array = result["ranks"]
	var placement := ranks.find(Lan.local_id())+1
	var won := placement == 1
	hud.show_summary(won,placement,initial_count,int(result["scores"].get(Lan.local_id(),0)),result["elapsed"])
	hud.summary_menu.title_label.text = "CHAMPION!" if won else "MATCH COMPLETE"
	hud.summary_menu.replay_button.text = "BACK TO ROOM" if Lan.hosting else "WAITING FOR HOST…"
	hud.summary_menu.replay_button.disabled = not Lan.hosting
	hud.summary_menu.home_button.text = "LEAVE ROOM"
	if won:
		SoundManager.play_victory()

func _replay() -> void:
	if Lan.hosting:
		Lan.return_lobby()

func _leave() -> void:
	Lan.close_room()
	get_tree().change_scene_to_file(Lan.MENU)
