extends Node2D
class_name PunchSystem
## Modular spring-loaded boxing glove punch system.
## Handles tap-to-jab, hold-to-charge Mega Punch, spring extension/retraction,
## and GloveArea hit detection.

signal punched(is_mega: bool)
signal hit_landed(victim: Car, knockback_dir: Vector2, is_mega: bool, force: float)

enum PunchState { IDLE, CHARGING, EXTENDING, RETRACTING, COOLDOWN }

const MAX_CHARGE_TIME := 0.42
const JAB_REACH := 125.0
const MEGA_REACH := 200.0
const JAB_KNOCKBACK := 650.0
const MEGA_KNOCKBACK := 1200.0
const JAB_LUNGE := 290.0
const MEGA_LUNGE := 560.0
const GLOVE_BASE_OFFSET := 34.0

var state: PunchState = PunchState.IDLE
var charge_time := 0.0
var charge_ratio := 0.0

var _owner_car: Car = null
var _charge_ready_played := false
var _glove_ext := 0.0
var _target_reach := JAB_REACH
var _current_is_mega := false
var _state_timer := 0.0
var _hit_targets: Array[Car] = []
var _was_punch_held := false

@onready var spring_line: Line2D = $SpringLine
@onready var glove_area: Area2D = $GloveArea
@onready var glove_visual: Node2D = $GloveArea/GloveVisual


func _ready() -> void:
	_owner_car = get_parent() as Car
	glove_area.monitoring = false
	glove_area.body_entered.connect(_on_glove_body_entered)
	_update_glove_transform()


func reset() -> void:
	state = PunchState.IDLE
	charge_time = 0.0
	charge_ratio = 0.0
	_glove_ext = 0.0
	_was_punch_held = false
	glove_area.set_deferred("monitoring", false)
	_update_glove_transform()


func step(delta: float, punch_held: bool) -> float:
	var lunge_impulse := 0.0
	var just_pressed := punch_held and not _was_punch_held
	var just_released := (not punch_held) and _was_punch_held
	_was_punch_held = punch_held

	match state:
		PunchState.IDLE:
			if just_pressed:
				state = PunchState.CHARGING
				charge_time = 0.0
				charge_ratio = 0.0
				_charge_ready_played = false

		PunchState.CHARGING:
			charge_time = minf(charge_time + delta, MAX_CHARGE_TIME)
			charge_ratio = clampf(charge_time / MAX_CHARGE_TIME, 0.0, 1.0)
			if charge_ratio >= 0.98 and not _charge_ready_played:
				_charge_ready_played = true
				SoundManager.play_charge_ready()
			if just_released or not punch_held:
				lunge_impulse = _fire_punch()

		PunchState.EXTENDING:
			_state_timer += delta
			var extend_dur := 0.065 if _current_is_mega else 0.048
			var t := clampf(_state_timer / extend_dur, 0.0, 1.0)
			_glove_ext = lerpf(0.0, _target_reach, 1.0 - pow(1.0 - t, 3.0))
			if t >= 1.0:
				state = PunchState.RETRACTING
				_state_timer = 0.0
				glove_area.monitoring = false

		PunchState.RETRACTING:
			_state_timer += delta
			var t := clampf(_state_timer / 0.09, 0.0, 1.0)
			_glove_ext = lerpf(_target_reach, 0.0, t)
			if t >= 1.0:
				_glove_ext = 0.0
				state = PunchState.COOLDOWN
				_state_timer = 0.0

		PunchState.COOLDOWN:
			_state_timer += delta
			if _state_timer >= 0.06:
				state = PunchState.IDLE
				charge_ratio = 0.0

	if state != PunchState.CHARGING and state != PunchState.EXTENDING:
		charge_ratio = move_toward(charge_ratio, 0.0, delta * 4.0)

	_update_glove_transform()
	return lunge_impulse


func is_charging() -> bool:
	return state == PunchState.CHARGING


func _fire_punch() -> float:
	_current_is_mega = charge_ratio >= 0.85
	_target_reach = lerpf(JAB_REACH, MEGA_REACH, charge_ratio)
	var lunge := lerpf(JAB_LUNGE, MEGA_LUNGE, charge_ratio)

	_hit_targets.clear()
	_state_timer = 0.0
	state = PunchState.EXTENDING
	glove_area.monitoring = true
	SoundManager.play_whoosh(_current_is_mega)
	punched.emit(_current_is_mega)
	return lunge


func _on_glove_body_entered(body: Node2D) -> void:
	if state != PunchState.EXTENDING or _owner_car == null:
		return
	if body == _owner_car or not (body is Car):
		return
	var victim := body as Car
	if not victim.is_alive or victim.is_falling or victim in _hit_targets:
		return

	_hit_targets.append(victim)
	var dir := (victim.global_position - _owner_car.global_position).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT.rotated(_owner_car.rotation)

	var force := lerpf(JAB_KNOCKBACK, MEGA_KNOCKBACK, charge_ratio)
	hit_landed.emit(victim, dir, _current_is_mega, force)


func _update_glove_transform() -> void:
	if glove_area == null or spring_line == null:
		return
	var glove_x := GLOVE_BASE_OFFSET + _glove_ext
	glove_area.position = Vector2(glove_x, 0.0)
	var boost_mult := 1.45 if (_owner_car != null and _owner_car.has_active_power(PowerBox.PowerType.PUNCH_BOOSTER)) else 1.0
	glove_area.scale = Vector2.ONE * ((1.0 + charge_ratio * 0.35) * boost_mult)

	var pts := PackedVector2Array()
	var start_x := 22.0
	var end_x := glove_x - 8.0
	var coils := 7
	pts.append(Vector2(start_x, 0.0))
	for i in range(1, coils):
		var frac := float(i) / float(coils)
		var x := lerpf(start_x, end_x, frac)
		var y := 7.0 if i % 2 == 1 else -7.0
		pts.append(Vector2(x, y))
	pts.append(Vector2(end_x, 0.0))
	spring_line.points = pts
	if glove_visual != null:
		glove_visual.queue_redraw()
