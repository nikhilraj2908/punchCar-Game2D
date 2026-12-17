extends Node2D
## Root match manager for Punch Car Royale.
## Coordinates 2:30 timed 8-car brawl, respawns, Black Hole gift boxes, and power weapons.

enum MatchState { MENU, PLAYING, GAME_OVER }

const ARENA_HALF_SIZE := Vector2(980.0, 620.0)
const TOTAL_CARS := 8
const INITIAL_PITS := 5
const MATCH_DURATION := 150.0 # 2 minutes 30 seconds
const KILL_RACE_TARGET := 10
const DYNAMIC_PIT_TIME := 60.0
const OVERTIME_START_TIME := 115.0
const BOX_SPAWN_INTERVAL := 4.5
const MAX_POWER_BOXES := 6
const RESPAWN_DELAY := 2.2

const CAR_SCENE := preload("res://scenes/Car.tscn")
const PIT_SCENE := preload("res://scenes/DangerCircle.tscn")
const POWER_BOX_SCENE := preload("res://scenes/PowerBox.tscn")
const PROJECTILE_SCENE := preload("res://scenes/PowerProjectile.tscn")
const HOME_SCENE_PATH := "res://scenes/ui/HomeScreen.tscn"

const SPAWN_POSITIONS := [
	Vector2(0, 480), Vector2(720, 470), Vector2(810, 0), Vector2(720, -470),
	Vector2(0, -480), Vector2(-720, -470), Vector2(-810, 0), Vector2(-720, 470)
]

const AI_NAMES := [
	"BumperKing", "TurboFist", "DriftLord", "Knockout",
	"PistonPete", "SpinDoctor", "ApexBruiser"
]

const AI_PALETTES := [
	[Color(0.96, 0.32, 0.36), Color(1.0, 0.85, 0.3)],
	[Color(0.28, 0.85, 0.48), Color(0.95, 1.0, 0.4)],
	[Color(0.98, 0.62, 0.18), Color(1.0, 0.95, 0.7)],
	[Color(0.72, 0.40, 0.96), Color(0.35, 0.95, 1.0)],
	[Color(0.95, 0.35, 0.72), Color(1.0, 0.9, 0.45)],
	[Color(0.25, 0.88, 0.82), Color(1.0, 0.5, 0.3)],
	[Color(0.92, 0.84, 0.25), Color(0.2, 0.25, 0.35)],
]

var state: MatchState = MatchState.MENU
var match_time := 0.0
var match_time_left := MATCH_DURATION
var dynamic_pits_spawned := false
var overtime_active := false

var player_car: Car = null
var alive_cars: Array[Car] = []
var danger_circles: Array[DangerCircle] = []
var roster_kills: Array[int] = []

var _box_spawn_timer := 1.5
var _hit_stop_until_msec := 0
var _rng := RandomNumberGenerator.new()

@onready var cars_container: Node2D = $Cars
@onready var pits_container: Node2D = $DangerCircles
@onready var boxes_container: Node2D = $PowerBoxes
@onready var projectiles_container: Node2D = $Projectiles
@onready var vfx: VFXManager = $Effects
@onready var camera: ArenaCamera = $Camera2D
@onready var hud: CanvasLayer = $HUD


func _ready() -> void:
	_rng.randomize()
	hud.start_requested.connect(start_match)
	hud.restart_requested.connect(start_match)
	hud.home_requested.connect(_on_home_requested)
	start_match()


func _on_home_requested() -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(HOME_SCENE_PATH)


func start_match() -> void:
	Engine.time_scale = 1.0
	_hit_stop_until_msec = 0
	camera.reset_shake()
	_clear_entities()

	state = MatchState.PLAYING
	match_time = 0.0
	match_time_left = MATCH_DURATION
	dynamic_pits_spawned = false
	overtime_active = false
	_box_spawn_timer = 1.2

	roster_kills.clear()
	for i in TOTAL_CARS:
		roster_kills.append(0)

	_spawn_initial_pits(true)
	_spawn_all_cars()
	# Spawn 2 initial gift boxes near black holes right away
	_spawn_box_near_black_hole()
	_spawn_box_near_black_hole()
	hud.start_match_ui(TOTAL_CARS)
	var start_clock := match_time_left if GameSettings.game_mode == GameSettings.GameMode.BLITZ_230 else 0.0
	hud.update_stats(alive_cars.size(), start_clock, 0, 0.0)


func _clear_entities() -> void:
	for container in [cars_container, pits_container, boxes_container, projectiles_container]:
		for child in container.get_children():
			child.queue_free()
	vfx.clear_all()
	alive_cars.clear()
	danger_circles.clear()
	player_car = null


func _spawn_initial_pits(active_immediately: bool) -> void:
	var pit_positions := [
		Vector2(0.0, 0.0),
		Vector2(-480.0, -320.0),
		Vector2(-480.0, 320.0),
		Vector2(480.0, -320.0),
		Vector2(480.0, 320.0),
	]
	for i in INITIAL_PITS:
		var radius := 100.0 if i == 0 else 84.0
		_spawn_pit(pit_positions[i], radius, 0.0 if active_immediately else 999.0)


func _spawn_pit(pos: Vector2, radius: float, warn_duration: float) -> void:
	var pit := PIT_SCENE.instantiate() as DangerCircle
	pit.position = pos
	pits_container.add_child(pit)
	pit.configure(radius, warn_duration)
	pit.car_entered_pit.connect(_on_car_entered_pit)
	danger_circles.append(pit)


func _spawn_all_cars() -> void:
	for i in TOTAL_CARS:
		_spawn_contestant(i, SPAWN_POSITIONS[i])


func _spawn_contestant(roster_idx: int, spawn_pos: Vector2) -> void:
	var car := CAR_SCENE.instantiate() as Car
	car.position = spawn_pos
	car.rotation = (-spawn_pos).angle()
	car.roster_index = roster_idx
	car.kills = roster_kills[roster_idx]
	car.skin_idx = (GameSettings.selected_car_idx + roster_idx) % GameSettings.CAR_SKINS.size()
	cars_container.add_child(car)

	if roster_idx == 0:
		car.setup("YOU", true, Color(0.16, 0.71, 0.96), Color(1.0, 0.85, 0.25))
		player_car = car
		hud.bind_player(player_car)
	else:
		var pal: Array = AI_PALETTES[(roster_idx - 1) % AI_PALETTES.size()]
		car.setup(AI_NAMES[roster_idx - 1], false, pal[0], pal[1])

	car.hit_landed.connect(_on_car_hit_landed)
	car.eliminated.connect(_on_car_eliminated)
	car.power_used.connect(_on_car_power_used)
	alive_cars.append(car)


func _spawn_box_near_black_hole() -> void:
	if danger_circles.is_empty() or boxes_container.get_child_count() >= MAX_POWER_BOXES:
		return

	var pit: DangerCircle = danger_circles[_rng.randi_range(0, danger_circles.size() - 1)]
	if not is_instance_valid(pit):
		return

	var angle := _rng.randf_range(0.0, TAU)
	var dist := pit.current_radius + _rng.randf_range(44.0, 88.0)
	var target := pit.global_position + Vector2.from_angle(angle) * dist
	target.x = clampf(target.x, -ARENA_HALF_SIZE.x + 80.0, ARENA_HALF_SIZE.x - 80.0)
	target.y = clampf(target.y, -ARENA_HALF_SIZE.y + 80.0, ARENA_HALF_SIZE.y - 80.0)

	var powers := [
		PowerBox.PowerType.BOMB,
		PowerBox.PowerType.ROCKET,
		PowerBox.PowerType.FIRE,
		PowerBox.PowerType.PUNCH_BOOSTER,
		PowerBox.PowerType.SHIELD,
		PowerBox.PowerType.GUN,
		PowerBox.PowerType.CANNON,
		PowerBox.PowerType.BLACK_HOLE_DRIVE,
		PowerBox.PowerType.TYRE_NET,
		PowerBox.PowerType.PUNCH_JAM,
		PowerBox.PowerType.SPIN_PUNCH_360,
		PowerBox.PowerType.SPAWN_BLACK_HOLE,
		PowerBox.PowerType.BULLDOZER,
		PowerBox.PowerType.DRONE_PUNCH,
	]
	var chosen_power: int = powers[_rng.randi_range(0, powers.size() - 1)]

	var box := POWER_BOX_SCENE.instantiate() as PowerBox
	boxes_container.add_child(box)
	box.configure_from_pit(pit.global_position, target, chosen_power)
	box.collected.connect(_on_box_collected)


func _on_box_collected(_box: PowerBox, car: Car, power_type: int) -> void:
	if not is_instance_valid(car):
		return
	car.collect_power(power_type)
	vfx.spawn_power_burst(car.global_position, PowerBox.color_for(power_type), false)
	if car.is_player:
		vfx.spawn_callout(car.global_position + Vector2(0.0, -34.0), PowerBox.label_for(power_type) + "!", true)


func _on_car_power_used(car: Car, power_type: int) -> void:
	if state != MatchState.PLAYING or not is_instance_valid(car):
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
	elif power_type == PowerBox.PowerType.ROCKET or power_type == PowerBox.PowerType.CANNON or power_type == PowerBox.PowerType.TYRE_NET or power_type == PowerBox.PowerType.PUNCH_JAM:
		_spawn_projectile(power_type, car, car.global_position + forward * 42.0, forward)
	elif power_type == PowerBox.PowerType.BOMB:
		_spawn_projectile(power_type, car, car.global_position - forward * 30.0, -forward)
	elif power_type == PowerBox.PowerType.SPAWN_BLACK_HOLE:
		_spawn_temporary_black_hole(car)


func _spawn_temporary_black_hole(owner_car: Car) -> void:
	var pit := PIT_SCENE.instantiate() as DangerCircle
	var spawn_pos := owner_car.global_position - Vector2.RIGHT.rotated(owner_car.rotation) * 115.0
	spawn_pos.x = clampf(spawn_pos.x, -ARENA_HALF_SIZE.x + 95.0, ARENA_HALF_SIZE.x - 95.0)
	spawn_pos.y = clampf(spawn_pos.y, -ARENA_HALF_SIZE.y + 95.0, ARENA_HALF_SIZE.y - 95.0)
	pit.position = spawn_pos
	pits_container.add_child(pit)
	pit.configure(86.0, 0.35)
	pit.car_entered_pit.connect(_on_car_entered_pit)
	danger_circles.append(pit)
	vfx.spawn_power_burst(spawn_pos, PowerBox.color_for(PowerBox.PowerType.SPAWN_BLACK_HOLE), true)
	get_tree().create_timer(5.0).timeout.connect(func():
		if is_instance_valid(pit):
			danger_circles.erase(pit)
			pit.queue_free()
	)


func _spawn_projectile(p_type: int, owner_car: Car, pos: Vector2, dir: Vector2) -> void:
	var proj := PROJECTILE_SCENE.instantiate() as PowerProjectile
	projectiles_container.add_child(proj)
	proj.configure(p_type, owner_car, pos, dir)
	proj.detonated.connect(_on_projectile_detonated)


func _on_projectile_detonated(pos: Vector2, p_type: int, is_big: bool) -> void:
	vfx.spawn_power_burst(pos, PowerBox.color_for(p_type), is_big)
	if is_big:
		var label := "BOOM!" if p_type == PowerBox.PowerType.BOMB else "BLAST!"
		vfx.spawn_callout(pos + Vector2(0.0, -28.0), label, true)
		camera.shake((pos - camera.global_position).normalized(), 16.0)


func _process(delta: float) -> void:
	if _hit_stop_until_msec > 0 and Time.get_ticks_msec() >= _hit_stop_until_msec:
		_hit_stop_until_msec = 0
		Engine.time_scale = 1.0

	var target_pos := Vector2.ZERO
	if state == MatchState.PLAYING and player_car != null and is_instance_valid(player_car):
		target_pos = player_car.global_position
	elif not alive_cars.is_empty() and is_instance_valid(alive_cars[0]):
		target_pos = alive_cars[0].global_position * 0.65
	camera.follow_target(delta, target_pos)

	if state != MatchState.PLAYING:
		return

	match_time += delta
	var is_blitz := GameSettings.game_mode == GameSettings.GameMode.BLITZ_230
	var is_lcs := GameSettings.game_mode == GameSettings.GameMode.LAST_CAR_STANDING
	if is_blitz:
		match_time_left = maxf(0.0, match_time_left - delta)

	_box_spawn_timer -= delta
	if _box_spawn_timer <= 0.0:
		_box_spawn_timer = BOX_SPAWN_INTERVAL
		_spawn_box_near_black_hole()

	var dyn_time := 15.0 if is_lcs else DYNAMIC_PIT_TIME
	var ot_time := 30.0 if is_lcs else OVERTIME_START_TIME

	if not dynamic_pits_spawned and match_time >= dyn_time:
		dynamic_pits_spawned = true
		_spawn_pit(Vector2(-640.0, 0.0), 82.0, 2.2)
		_spawn_pit(Vector2(640.0, 0.0), 82.0, 2.2)
		hud.add_feed_message("WARNING: 2 NEW BLACK HOLES!")

	if not overtime_active and match_time >= ot_time:
		overtime_active = true
		for pit in danger_circles:
			if is_instance_valid(pit):
				pit.set_overtime(true)
		hud.set_sudden_death(true)
		hud.add_feed_message("SUDDEN DEATH! BLACK HOLES EXPANDING!")

	var player_kos := roster_kills[0] if not roster_kills.is_empty() else 0
	var charge_pct := player_car.charge_ratio if (player_car != null and is_instance_valid(player_car)) else 0.0
	var shown_time := match_time_left if is_blitz else match_time
	hud.update_stats(alive_cars.size(), shown_time, player_kos, charge_pct)

	if is_blitz and match_time_left <= 0.0:
		_finish_timed_match()


func _on_car_hit_landed(attacker: Car, victim: Car, knockback_dir: Vector2, is_mega: bool) -> void:
	var impact_pos := (attacker.global_position + victim.global_position) * 0.5
	vfx.spawn_spark_burst(impact_pos, is_mega)
	vfx.spawn_callout(impact_pos + Vector2(0.0, -28.0), "MEGA PUNCH!" if is_mega else "POW!", is_mega)

	if attacker.is_player or victim.is_player:
		camera.shake(knockback_dir, 22.0 if is_mega else 9.0)
		if is_mega:
			_trigger_hit_stop(0.065)


func _on_car_entered_pit(car: Car, pit_pos: Vector2) -> void:
	if state != MatchState.PLAYING:
		return
	car.fall_into_pit(pit_pos)


func _on_car_eliminated(car: Car, killer: Car, pit_pos: Vector2) -> void:
	alive_cars.erase(car)
	var r_idx := car.roster_index
	vfx.spawn_callout(pit_pos + Vector2(0.0, -34.0), "KO!", true)

	if killer != null and is_instance_valid(killer) and killer.roster_index >= 0 and killer.roster_index < roster_kills.size():
		roster_kills[killer.roster_index] += 1
		killer.kills = roster_kills[killer.roster_index]
		hud.add_feed_message("%s KO'd %s!" % [killer.car_name, car.car_name])
		if GameSettings.game_mode == GameSettings.GameMode.KILL_RACE_10 and roster_kills[killer.roster_index] >= KILL_RACE_TARGET:
			_finish_timed_match()
			return
	else:
		hud.add_feed_message("%s was destroyed!" % car.car_name)

	if car == player_car:
		player_car = null
		if GameSettings.game_mode == GameSettings.GameMode.LAST_CAR_STANDING:
			_end_match(false, alive_cars.size() + 1)
			return

	if GameSettings.game_mode == GameSettings.GameMode.LAST_CAR_STANDING:
		if alive_cars.size() <= 1 and state == MatchState.PLAYING:
			var player_won := (not alive_cars.is_empty() and alive_cars[0] == player_car)
			_end_match(player_won, 1 if player_won else 2)
		return

	if state == MatchState.PLAYING and (GameSettings.game_mode != GameSettings.GameMode.BLITZ_230 or match_time_left > RESPAWN_DELAY):
		get_tree().create_timer(RESPAWN_DELAY).timeout.connect(func():
			if state == MatchState.PLAYING:
				var spawn_pos: Vector2 = SPAWN_POSITIONS[_rng.randi_range(0, SPAWN_POSITIONS.size() - 1)]
				_spawn_contestant(r_idx, spawn_pos)
		)


func _finish_timed_match() -> void:
	var player_kos := roster_kills[0]
	var placement := 1
	for i in range(1, roster_kills.size()):
		if roster_kills[i] > player_kos:
			placement += 1
	_end_match(placement == 1, placement)


func _end_match(player_won: bool, placement: int) -> void:
	state = MatchState.GAME_OVER
	Engine.time_scale = 1.0
	if player_won:
		SoundManager.play_victory()
	var kos := roster_kills[0] if not roster_kills.is_empty() else 0
	hud.show_summary(player_won, placement, TOTAL_CARS, kos, MATCH_DURATION - match_time_left)


func _trigger_hit_stop(duration_sec: float) -> void:
	Engine.time_scale = 0.08
	_hit_stop_until_msec = Time.get_ticks_msec() + int(duration_sec * 1000.0)
