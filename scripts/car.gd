extends CharacterBody2D
class_name Car
## Arcade combat car with drift physics, collision handling,
## and pit-fall elimination. Delegates punching to PunchSystem.

signal punched(car: Car, is_mega: bool)
signal hit_landed(attacker: Car, victim: Car, knockback_dir: Vector2, is_mega: bool)
signal eliminated(car: Car, killer: Car, pit_pos: Vector2)
signal power_used(car: Car, power_type: int)

const KILL_CREDIT_WINDOW := 4.5
const MAX_HP := 100.0
const BUFF_DURATION := 10.0

@export var car_name := "Player"
@export var is_player := false
@export var car_color := Color(0.16, 0.71, 0.96)
@export var accent_color := Color(1.0, 0.84, 0.25)

var max_speed := 430.0
var accel := 1450.0
var drag := 4.2
var drift_grip := 13.5
var turn_speed := 5.6
var knockback_decay := 5.8

var is_alive := true
var is_falling := false
var network_controlled := false
var auto_drive_engaged := false
var kills := 0
var roster_index := 0
var skin_idx := -1
var max_hp := MAX_HP
var hp := MAX_HP
var current_power: int = PowerBox.PowerType.NONE
var active_power: int = PowerBox.PowerType.NONE
var power_time_remaining := 0.0
var tyre_jam_timer := 0.0
var punch_jam_timer := 0.0
var knockback_vel := Vector2.ZERO

var _spin_tick := 0.0
var _drone_tick := 0.0
var last_attacker: Car = null
var last_attack_time := -10.0

var steer_input := Vector2.ZERO
var use_vector_steering := true
var punch_held := false
var charge_ratio := 0.0

var _bump_cooldown := 0.0
var _power_key_was_down := false
var _visual_steer := 0.0
var _visual_speed_ratio := 0.0
var _is_braking := false
var _prev_rotation := 0.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var body_visual: Node2D = $BodyVisual
@onready var equipment_visual: Node2D = $EquipmentVisual
@onready var punch_system: PunchSystem = $GlovePivot
@onready var skid_particles: CPUParticles2D = $SkidParticles
@onready var name_label: Label = $NameLabel
@onready var ai_controller: Node = $AIController


func _ready() -> void:
	name_label.text = car_name
	punch_system.punched.connect(func(is_mega: bool): punched.emit(self, is_mega))
	punch_system.hit_landed.connect(_on_punch_hit_landed)
	if ai_controller != null:
		var use_ai := (not is_player) and (not network_controlled)
		ai_controller.set_process(use_ai)
		ai_controller.set_physics_process(use_ai)
	_queue_visual_redraw()


func setup(p_name: String, p_is_player: bool, p_color: Color, p_accent: Color) -> void:
	car_name = p_name
	is_player = p_is_player
	car_color = p_color
	accent_color = p_accent
	if not is_player:
		auto_drive_engaged = not network_controlled
		max_speed = 260.0
		accel = 820.0
		turn_speed = 3.8
		max_hp = 60.0
		hp = 60.0
	else:
		auto_drive_engaged = false
		max_speed = 430.0
		accel = 1450.0
		turn_speed = 5.6
		max_hp = MAX_HP
		hp = MAX_HP
	if GameSettings.arena_theme == GameSettings.ArenaTheme.ICE_AGE:
		drift_grip = 4.2
		knockback_decay = 3.8
	else:
		drift_grip = 13.5
		knockback_decay = 5.8
	if is_node_ready():
		name_label.text = car_name
		if ai_controller != null:
			var use_ai := (not is_player) and (not network_controlled)
			ai_controller.set_process(use_ai)
			ai_controller.set_physics_process(use_ai)
		_queue_visual_redraw()


func _physics_process(delta: float) -> void:
	if not is_alive or is_falling:
		return

	_bump_cooldown = maxf(0.0, _bump_cooldown - delta)
	tyre_jam_timer = maxf(0.0, tyre_jam_timer - delta)
	punch_jam_timer = maxf(0.0, punch_jam_timer - delta)
	_tick_power(delta)

	if is_player and not network_controlled:
		_read_keyboard_fallback()

	if tyre_jam_timer > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, 1600.0 * delta)
	var prev_speed := velocity.length()
	_prev_rotation = rotation
	_update_movement(delta)

	var ang_vel := wrapf(rotation - _prev_rotation, -PI, PI) / maxf(delta, 0.001)
	_visual_steer = lerpf(_visual_steer, clampf(ang_vel * 0.14, -0.48, 0.48), clampf(delta * 14.0, 0.0, 1.0))
	var cur_speed := velocity.length()
	_visual_speed_ratio = clampf(cur_speed / maxf(max_speed, 1.0), 0.0, 1.0)
	_is_braking = (cur_speed < prev_speed - 12.0) or (tyre_jam_timer > 0.0 and cur_speed > 20.0)

	var effective_punch := punch_held and punch_jam_timer <= 0.0
	var lunge := punch_system.step(delta, effective_punch)
	if lunge > 0.0 and tyre_jam_timer <= 0.0:
		velocity += Vector2.RIGHT.rotated(rotation) * lunge
	charge_ratio = punch_system.charge_ratio

	_update_skid_particles()

	# Keep name label upright above the car
	name_label.rotation = -rotation
	name_label.global_position = global_position + Vector2(-48.0, -46.0)
	_queue_visual_redraw()


func _read_keyboard_fallback() -> void:
	var kb := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if kb.length_squared() > 0.01:
		steer_input = kb
	if Input.is_action_pressed("punch"):
		punch_held = true
	elif Input.is_action_just_released("punch"):
		punch_held = false

	var power_key_down := Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_K)
	if power_key_down and not _power_key_was_down:
		use_power()
	_power_key_was_down = power_key_down


func _update_movement(delta: float) -> void:
	var forward := Vector2.RIGHT.rotated(rotation)
	var right := forward.orthogonal()

	if use_vector_steering:
		if tyre_jam_timer > 0.0:
			velocity = velocity.move_toward(Vector2.ZERO, drag * max_speed * 0.85 * delta)
		else:
			var input_mag := minf(steer_input.length(), 1.0)
			if input_mag > 0.08:
				auto_drive_engaged = true
				var target_angle := steer_input.angle()
				var angle_diff := wrapf(target_angle - rotation, -PI, PI)
				var turn_mult := 0.72 if punch_system.is_charging() else 1.0
				rotation += clampf(angle_diff, -turn_speed * turn_mult * delta, turn_speed * turn_mult * delta)
				forward = Vector2.RIGHT.rotated(rotation)
				right = forward.orthogonal()

			# Auto-drive forward continuously once engaged on first steer input.
			if auto_drive_engaged:
				var charge_speed_mult := 0.65 if punch_system.is_charging() else 1.0
				velocity += forward * (accel * charge_speed_mult * delta)
			else:
				velocity = velocity.move_toward(Vector2.ZERO, drag * max_speed * 0.45 * delta)
	else:
		rotation += steer_input.x * turn_speed * delta
		forward = Vector2.RIGHT.rotated(rotation)
		right = forward.orthogonal()
		velocity += forward * (steer_input.y * accel * delta)

	var forward_speed := clampf(velocity.dot(forward), -max_speed * 0.5, max_speed)
	var lateral_speed := lerpf(velocity.dot(right), 0.0, clampf(drift_grip * delta, 0.0, 1.0))
	velocity = forward * forward_speed + right * lateral_speed

	var total_vel := velocity + knockback_vel
	knockback_vel = knockback_vel.lerp(Vector2.ZERO, clampf(knockback_decay * delta, 0.0, 1.0))

	var saved_vel := velocity
	velocity = total_vel
	move_and_slide()
	var post_vel := velocity
	velocity = saved_vel

	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		var normal := col.get_normal()
		if collider is StaticBody2D:
			var wall_bounce := 1.15 if GameSettings.arena_theme == GameSettings.ArenaTheme.NEON_CYBER else 0.62
			velocity = velocity.bounce(normal) * wall_bounce
			knockback_vel = knockback_vel.bounce(normal) * 0.55
		elif collider is Car and _bump_cooldown <= 0.0:
			var other := collider as Car
			if other.is_alive and not other.is_falling:
				_bump_cooldown = 0.14
				var push_dir := (other.global_position - global_position).normalized()
				if has_active_power(PowerBox.PowerType.BULLDOZER):
					other.apply_power_hit(self, push_dir * 1200.0, 999.0)
					SoundManager.play_hit(true)
					continue
				var rel_speed := (post_vel - other.velocity).length()
				var bump_force := clampf(rel_speed * 0.45, 90.0, 260.0)
				other.knockback_vel += push_dir * bump_force
				knockback_vel -= push_dir * (bump_force * 0.65)
				SoundManager.play_bump()


func _on_punch_hit_landed(victim: Car, dir: Vector2, is_mega: bool, force: float) -> void:
	var mult := 1.55 if has_active_power(PowerBox.PowerType.PUNCH_BOOSTER) else 1.0
	victim.apply_punch_hit(self, dir * (force * mult), is_mega, (36.0 if is_mega else 20.0) * mult)
	hit_landed.emit(self, victim, dir, is_mega)


func has_active_power(kind: int) -> bool:
	return active_power == kind and power_time_remaining > 0.0


func collect_power(power_type: int) -> void:
	if not is_alive or is_falling:
		return
	if PowerBox.is_timed_buff(power_type):
		active_power = power_type
		power_time_remaining = PowerBox.duration_for(power_type)
		_spin_tick = 0.0
		_drone_tick = 0.0
	else:
		current_power = power_type
	_sync_equipment_visual()


func apply_tyre_jam(duration: float, attacker: Car = null) -> void:
	if not is_alive or is_falling:
		return
	if has_active_power(PowerBox.PowerType.SHIELD):
		duration *= 0.35
	tyre_jam_timer = maxf(tyre_jam_timer, duration)
	velocity *= 0.15
	if attacker != null and attacker != self:
		last_attacker = attacker
		last_attack_time = Time.get_ticks_msec() / 1000.0


func apply_punch_jam(duration: float, attacker: Car = null) -> void:
	if not is_alive or is_falling:
		return
	if has_active_power(PowerBox.PowerType.SHIELD):
		duration *= 0.35
	punch_jam_timer = maxf(punch_jam_timer, duration)
	punch_system.reset()
	if attacker != null and attacker != self:
		last_attacker = attacker
		last_attack_time = Time.get_ticks_msec() / 1000.0


func use_power() -> void:
	if not is_alive or is_falling:
		return
	if current_power == PowerBox.PowerType.NONE:
		return
	var used := current_power
	current_power = PowerBox.PowerType.NONE
	_sync_equipment_visual()
	power_used.emit(self, used)


func _tick_power(delta: float) -> void:
	if active_power == PowerBox.PowerType.NONE:
		return
	if active_power == PowerBox.PowerType.SPIN_PUNCH_360:
		_spin_tick -= delta
		if _spin_tick <= 0.0:
			_spin_tick = 0.28
			_do_spin_punch_wave()
	elif active_power == PowerBox.PowerType.DRONE_PUNCH:
		_drone_tick -= delta
		if _drone_tick <= 0.0:
			_drone_tick = 0.55
			_do_drone_punch()

	power_time_remaining -= delta
	if power_time_remaining <= 0.0:
		var expired_kind := active_power
		active_power = PowerBox.PowerType.NONE
		power_time_remaining = 0.0
		_sync_equipment_visual()
		if expired_kind == PowerBox.PowerType.BLACK_HOLE_DRIVE:
			_check_occupied_pit_on_expiry()


func _do_spin_punch_wave() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for node in parent.get_children():
		if node == self or not (node is Car):
			continue
		var other := node as Car
		if not other.is_alive or other.is_falling:
			continue
		if global_position.distance_to(other.global_position) <= 165.0:
			var dir := (other.global_position - global_position).normalized()
			if dir.length_squared() < 0.01:
				dir = Vector2.RIGHT
			other.apply_punch_hit(self, dir * 680.0, false, 22.0)


func _do_drone_punch() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var best: Car = null
	var best_dist := 260.0
	for node in parent.get_children():
		if node == self or not (node is Car):
			continue
		var other := node as Car
		if not other.is_alive or other.is_falling:
			continue
		var d := global_position.distance_to(other.global_position)
		if d < best_dist:
			best_dist = d
			best = other
	if best != null:
		var dir := (best.global_position - global_position).normalized()
		best.apply_punch_hit(self, dir * 560.0, false, 24.0)
		hit_landed.emit(self, best, dir, false)


func _check_occupied_pit_on_expiry() -> void:
	var main := get_parent().get_parent() if get_parent() != null else null
	if main == null:
		return
	var pits_node := main.get_node_or_null("DangerCircles")
	if pits_node == null:
		return
	for node in pits_node.get_children():
		if node is DangerCircle:
			var pit := node as DangerCircle
			if pit.is_active and (pit.overlaps_body(self) or global_position.distance_to(pit.global_position) <= pit.current_radius):
				fall_into_pit(pit.global_position)
				return


func _sync_equipment_visual() -> void:
	if equipment_visual == null:
		return
	var display_kind := active_power if active_power != PowerBox.PowerType.NONE else current_power
	equipment_visual.call("set_power", display_kind)


func apply_punch_hit(attacker: Car, impulse: Vector2, is_mega: bool, base_damage: float = -1.0) -> void:
	var dmg := (36.0 if is_mega else 20.0) if base_damage < 0.0 else base_damage
	var kb := impulse
	if has_active_power(PowerBox.PowerType.SHIELD):
		kb *= 0.30
		dmg *= 0.30
	knockback_vel += kb
	last_attacker = attacker
	last_attack_time = Time.get_ticks_msec() / 1000.0
	SoundManager.play_hit(is_mega)
	if is_player or attacker.is_player:
		if GameSettings.vibration_enabled and (OS.has_feature("mobile") or OS.has_feature("android")):
			Input.vibrate_handheld(95 if is_mega else 40)
	_take_damage(attacker, dmg)


func apply_power_hit(attacker: Car, impulse: Vector2, damage: float) -> void:
	if not is_alive or is_falling:
		return
	var kb := impulse
	var dmg := damage
	if has_active_power(PowerBox.PowerType.SHIELD):
		kb *= 0.30
		dmg *= 0.30
	knockback_vel += kb
	if attacker != null and attacker != self:
		last_attacker = attacker
		last_attack_time = Time.get_ticks_msec() / 1000.0
	if is_player or (attacker != null and attacker.is_player):
		if GameSettings.vibration_enabled and (OS.has_feature("mobile") or OS.has_feature("android")):
			Input.vibrate_handheld(85)
	_take_damage(attacker, dmg)


func _take_damage(attacker: Car, amount: float) -> void:
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0 and is_alive and not is_falling:
		_ko_by_damage(attacker)


func _ko_by_damage(attacker: Car) -> void:
	is_falling = true
	punch_system.reset()
	collision_shape.set_deferred("disabled", true)
	skid_particles.emitting = false
	SoundManager.play_eliminated()

	var killer: Car = attacker if (attacker != null and attacker != self and is_instance_valid(attacker)) else null
	if killer == null and last_attacker != null and last_attacker != self and is_instance_valid(last_attacker):
		killer = last_attacker

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2(1.35, 1.35), 0.22).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	var killer_id := killer.get_instance_id() if is_instance_valid(killer) else 0
	tween.chain().tween_callback(_finish_elimination.bind(killer_id, global_position))


func fall_into_pit(pit_pos: Vector2) -> void:
	if not is_alive or is_falling:
		return
	if has_active_power(PowerBox.PowerType.BLACK_HOLE_DRIVE):
		return
	is_falling = true
	punch_system.reset()
	collision_shape.set_deferred("disabled", true)
	skid_particles.emitting = false

	var now := Time.get_ticks_msec() / 1000.0
	var killer: Car = null
	if last_attacker != null and is_instance_valid(last_attacker) and (now - last_attack_time) <= KILL_CREDIT_WINDOW:
		killer = last_attacker

	SoundManager.play_eliminated()
	if is_player or (killer != null and killer.is_player):
		if GameSettings.vibration_enabled and (OS.has_feature("mobile") or OS.has_feature("android")):
			Input.vibrate_handheld(150)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "global_position", pit_pos, 0.48).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "rotation", rotation + TAU * 1.5, 0.48)
	tween.tween_property(self, "scale", Vector2.ZERO, 0.48).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, 0.48)
	# Store an ID instead of binding a possibly freed Car into a delayed callback.
	var killer_id := killer.get_instance_id() if is_instance_valid(killer) else 0
	tween.chain().tween_callback(_finish_elimination.bind(killer_id, pit_pos))


func _finish_elimination(killer_id: int, pit_pos: Vector2) -> void:
	var killer: Car = null
	if killer_id != 0 and is_instance_id_valid(killer_id):
		killer = instance_from_id(killer_id) as Car
	is_alive = false
	if killer != null and is_instance_valid(killer):
		killer.kills += 1
	eliminated.emit(self, killer, pit_pos)
	queue_free()


func _update_skid_particles() -> void:
	var forward := Vector2.RIGHT.rotated(rotation)
	var lateral := absf(velocity.dot(forward.orthogonal()))
	skid_particles.emitting = lateral > 65.0 or knockback_vel.length() > 180.0 or (absf(_visual_steer) > 0.25 and _visual_speed_ratio > 0.35)


func _queue_visual_redraw() -> void:
	if body_visual != null:
		body_visual.set("car_color", car_color)
		body_visual.set("accent_color", accent_color)
		body_visual.set("charge_ratio", charge_ratio)
		body_visual.set("is_player", is_player)
		body_visual.set("hp_ratio", hp / max_hp)
		body_visual.set("skin_idx", skin_idx)
		body_visual.set("steer_angle", _visual_steer)
		body_visual.set("speed_ratio", _visual_speed_ratio)
		body_visual.set("is_braking", _is_braking)
		body_visual.queue_redraw()
