extends Node
## AI driver controller for Punch Car Royale.
## Selects targets, times jabs and charged Mega Punches, and applies
## strong avoidance steering away from DangerCircles and arena walls.

const ARENA_HALF := Vector2(940.0, 580.0)
const WALL_MARGIN := 120.0
const PIT_AVOID_MARGIN := 115.0

var _car: Car = null
var _target: Car = null
var _retarget_timer := 0.0
var _punch_cooldown := 0.0
var _charging_duration := 0.0
var _is_charging := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_car = get_parent() as Car
	_retarget_timer = _rng.randf_range(0.2, 0.8)


func _physics_process(delta: float) -> void:
	if _car == null or _car.is_player or not _car.is_alive or _car.is_falling:
		return

	_retarget_timer -= delta
	_punch_cooldown = maxf(0.0, _punch_cooldown - delta)

	if _retarget_timer <= 0.0 or _target == null or not is_instance_valid(_target) or not _target.is_alive or _target.is_falling:
		_pick_target()
		_retarget_timer = _rng.randf_range(0.8, 1.6)

	var desired_dir := Vector2.ZERO
	if _car.current_power == PowerBox.PowerType.NONE:
		var nearby_box := _find_nearest_power_box()
		if nearby_box != null and _car.global_position.distance_to(nearby_box.global_position) < 260.0:
			desired_dir = (nearby_box.global_position - _car.global_position).normalized()
			_car.punch_held = false
	if desired_dir == Vector2.ZERO and _target != null and is_instance_valid(_target):
		var to_target := _target.global_position - _car.global_position
		var dist := to_target.length()
		desired_dir = to_target.normalized()
		_handle_punch_logic(dist, to_target, delta)
		_handle_power_logic(dist, to_target)
	elif desired_dir == Vector2.ZERO:
		desired_dir = (-_car.global_position).normalized()
		_car.punch_held = false

	# Strong avoidance steering away from DangerCircles
	var avoid := _compute_hazard_avoidance()
	if avoid.length_squared() > 0.01:
		desired_dir = (desired_dir * 0.45 + avoid * 1.45).normalized()

	_car.steer_input = desired_dir


func _pick_target() -> void:
	var parent := _car.get_parent()
	if parent == null:
		return

	var best_car: Car = null
	var best_score := INF
	for node in parent.get_children():
		if node == _car or not (node is Car):
			continue
		var other := node as Car
		if not other.is_alive or other.is_falling:
			continue
		var dist := _car.global_position.distance_to(other.global_position)
		# Slight preference for attacking the player or closer targets
		var score := dist * (0.88 if other.is_player else 1.0)
		if score < best_score:
			best_score = score
			best_car = other
	_target = best_car


func _handle_punch_logic(dist: float, to_target: Vector2, delta: float) -> void:
	var forward := Vector2.RIGHT.rotated(_car.rotation)
	var alignment := forward.dot(to_target.normalized())

	if _is_charging:
		_charging_duration -= delta
		_car.punch_held = true
		if _charging_duration <= 0.0 or (dist < 145.0 and alignment > 0.85):
			_is_charging = false
			_car.punch_held = false
			_punch_cooldown = _rng.randf_range(1.6, 2.6)
		return

	if _punch_cooldown <= 0.0 and alignment > 0.72:
		if dist < 135.0:
			# Quick jab
			_car.punch_held = true
			_is_charging = true
			_charging_duration = 0.05
		elif dist < 240.0 and _rng.randf() < 0.12:
			# Charge a Mega Punch
			_car.punch_held = true
			_is_charging = true
			_charging_duration = _rng.randf_range(0.55, 0.78)
		else:
			_car.punch_held = false
	else:
		_car.punch_held = false


func _find_nearest_power_box() -> PowerBox:
	var main := _car.get_parent().get_parent()
	if main == null:
		return null
	var boxes := main.get_node_or_null("PowerBoxes")
	if boxes == null:
		return null
	var best: PowerBox = null
	var best_dist := INF
	for node in boxes.get_children():
		if node is PowerBox:
			var d := _car.global_position.distance_to((node as PowerBox).global_position)
			if d < best_dist:
				best_dist = d
				best = node as PowerBox
	return best


func _handle_power_logic(dist: float, to_target: Vector2) -> void:
	if _car.current_power == PowerBox.PowerType.NONE:
		return
	var forward := Vector2.RIGHT.rotated(_car.rotation)
	var alignment := forward.dot(to_target.normalized())
	if _car.current_power == PowerBox.PowerType.BOMB and dist < 170.0:
		_car.use_power()
	elif _car.current_power in [PowerBox.PowerType.ROCKET, PowerBox.PowerType.CANNON, PowerBox.PowerType.TYRE_NET, PowerBox.PowerType.PUNCH_JAM] and dist < 520.0 and alignment > 0.88:
		_car.use_power()
	elif _car.current_power in [PowerBox.PowerType.FIRE, PowerBox.PowerType.GUN] and dist < 340.0 and alignment > 0.82:
		_car.use_power()
	elif _car.current_power == PowerBox.PowerType.SPAWN_BLACK_HOLE and dist < 240.0:
		_car.use_power()


func _compute_hazard_avoidance() -> Vector2:
	var steer := Vector2.ZERO
	var pos := _car.global_position

	# Avoid arena walls
	if pos.x < -ARENA_HALF.x + WALL_MARGIN:
		steer.x += ((-ARENA_HALF.x + WALL_MARGIN) - pos.x) / WALL_MARGIN * 2.2
	elif pos.x > ARENA_HALF.x - WALL_MARGIN:
		steer.x -= (pos.x - (ARENA_HALF.x - WALL_MARGIN)) / WALL_MARGIN * 2.2

	if pos.y < -ARENA_HALF.y + WALL_MARGIN:
		steer.y += ((-ARENA_HALF.y + WALL_MARGIN) - pos.y) / WALL_MARGIN * 2.2
	elif pos.y > ARENA_HALF.y - WALL_MARGIN:
		steer.y -= (pos.y - (ARENA_HALF.y - WALL_MARGIN)) / WALL_MARGIN * 2.2

	# Avoid DangerCircles
	var main := _car.get_parent().get_parent()
	if main != null:
		var pits_node := main.get_node_or_null("DangerCircles")
		if pits_node != null:
			for pit_node in pits_node.get_children():
				if not (pit_node is DangerCircle):
					continue
				var pit := pit_node as DangerCircle
				var away := pos - pit.global_position
				var dist := away.length()
				var safe_dist := pit.current_radius + PIT_AVOID_MARGIN
				if dist < safe_dist and dist > 0.1:
					var urgency := (safe_dist - dist) / PIT_AVOID_MARGIN
					steer += away.normalized() * (urgency * 1.8)

	return steer
