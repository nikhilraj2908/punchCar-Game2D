extends Area2D
class_name PowerProjectile
## Handles Bomb, Rocket, Fire, Gun, and Cannon power attacks in the 2D arena.

signal detonated(pos: Vector2, power_type: int, is_big: bool)

var power_type: int = PowerBox.PowerType.ROCKET
var owner_car: Car = null
var move_dir := Vector2.RIGHT
var speed := 0.0
var lifetime := 1.5
var _age := 0.0
var _exploded := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func configure(p_type: int, p_owner: Car, p_pos: Vector2, p_dir: Vector2) -> void:
	power_type = p_type
	owner_car = p_owner
	global_position = p_pos
	move_dir = p_dir.normalized()
	rotation = move_dir.angle()
	_age = 0.0
	_exploded = false

	match power_type:
		PowerBox.PowerType.BOMB:
			speed = 110.0
			lifetime = 1.4
		PowerBox.PowerType.ROCKET:
			speed = 880.0
			lifetime = 1.6
		PowerBox.PowerType.FIRE:
			speed = 620.0
			lifetime = 0.52
		PowerBox.PowerType.GUN:
			speed = 1120.0
			lifetime = 0.95
		PowerBox.PowerType.CANNON:
			speed = 760.0
			lifetime = 1.5
		PowerBox.PowerType.TYRE_NET:
			speed = 740.0
			lifetime = 1.4
		PowerBox.PowerType.PUNCH_JAM:
			speed = 920.0
			lifetime = 1.3
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _exploded:
		return
	_age += delta

	if power_type == PowerBox.PowerType.BOMB:
		speed = maxf(0.0, speed - 220.0 * delta)
	global_position += move_dir * speed * delta

	if _age >= lifetime:
		if power_type in [PowerBox.PowerType.BOMB, PowerBox.PowerType.ROCKET, PowerBox.PowerType.CANNON]:
			_explode()
		else:
			_exploded = true
			queue_free()
		return

	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _exploded:
		return
	if body == owner_car and _age < 0.25:
		return

	if body is StaticBody2D:
		if power_type in [PowerBox.PowerType.ROCKET, PowerBox.PowerType.CANNON]:
			_explode()
		elif power_type in [PowerBox.PowerType.FIRE, PowerBox.PowerType.GUN, PowerBox.PowerType.TYRE_NET, PowerBox.PowerType.PUNCH_JAM]:
			_exploded = true
			queue_free()
		else:
			move_dir = -move_dir * 0.5
	elif body is Car:
		var car := body as Car
		if not car.is_alive or car.is_falling or car == owner_car:
			return
		if power_type == PowerBox.PowerType.FIRE:
			_hit_single_car(car, 26.0, 440.0)
			_exploded = true
			queue_free()
		elif power_type == PowerBox.PowerType.GUN:
			_hit_single_car(car, 18.0, 320.0)
			_exploded = true
			queue_free()
		elif power_type == PowerBox.PowerType.TYRE_NET:
			car.apply_tyre_jam(4.0, owner_car)
			detonated.emit(global_position, power_type, false)
			_exploded = true
			queue_free()
		elif power_type == PowerBox.PowerType.PUNCH_JAM:
			car.apply_punch_jam(5.0, owner_car)
			detonated.emit(global_position, power_type, false)
			_exploded = true
			queue_free()
		else:
			_explode()


func _hit_single_car(car: Car, damage: float, knockback: float) -> void:
	var dir := (car.global_position - global_position).normalized()
	if dir.length_squared() < 0.01:
		dir = move_dir
	car.apply_power_hit(owner_car, dir * knockback, damage)
	detonated.emit(global_position, power_type, false)


func _explode() -> void:
	if _exploded:
		return
	_exploded = true

	var radius := 175.0
	var max_dmg := 60.0
	var max_kb := 920.0
	if power_type == PowerBox.PowerType.ROCKET:
		radius = 135.0
		max_dmg = 50.0
		max_kb = 820.0
	elif power_type == PowerBox.PowerType.CANNON:
		radius = 155.0
		max_dmg = 64.0
		max_kb = 960.0

	var cars_parent := owner_car.get_parent() if is_instance_valid(owner_car) else get_parent().get_node_or_null("../Cars")
	if cars_parent != null:
		for node in cars_parent.get_children():
			if not (node is Car):
				continue
			var car := node as Car
			if not car.is_alive or car.is_falling:
				continue
			var dist := global_position.distance_to(car.global_position)
			if dist <= radius:
				var falloff := clampf(1.0 - (dist / radius) * 0.55, 0.45, 1.0)
				var dir := (car.global_position - global_position).normalized()
				if dir.length_squared() < 0.01:
					dir = Vector2.RIGHT.rotated(car.rotation)
				car.apply_power_hit(owner_car, dir * (max_kb * falloff), max_dmg * falloff)

	SoundManager.play_hit(true)
	detonated.emit(global_position, power_type, true)
	queue_free()


func _draw() -> void:
	match power_type:
		PowerBox.PowerType.BOMB:
			var blink := 0.5 + 0.5 * sin(_age * 18.0)
			draw_circle(Vector2.ZERO, 17.0, Color(0.12, 0.14, 0.18))
			draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 24, Color(1.0, 0.35 + blink * 0.45, 0.15), 3.0)
			draw_circle(Vector2(0.0, -4.0), 5.0 + blink * 2.5, Color(1.0, 0.3, 0.15))
		PowerBox.PowerType.ROCKET:
			draw_circle(Vector2(-16.0, 0.0), 8.0, Color(1.0, 0.65, 0.15, 0.85))
			draw_polygon(PackedVector2Array([
				Vector2(18.0, 0.0),
				Vector2(-10.0, -8.0),
				Vector2(-10.0, 8.0),
			]), PackedColorArray([Color(1.0, 0.28, 0.32), Color(0.9, 0.92, 0.96), Color(0.9, 0.92, 0.96)]))
		PowerBox.PowerType.FIRE:
			var t := clampf(_age / lifetime, 0.0, 1.0)
			var r := lerpf(11.0, 22.0, t)
			draw_circle(Vector2.ZERO, r, Color(1.0, 0.42, 0.08, 0.75 * (1.0 - t * 0.5)))
			draw_circle(Vector2.ZERO, r * 0.55, Color(1.0, 0.88, 0.25, 0.9))
		PowerBox.PowerType.GUN:
			draw_line(Vector2(-12.0, 0.0), Vector2(12.0, 0.0), Color(1.0, 0.9, 0.35), 4.0, true)
			draw_circle(Vector2(10.0, 0.0), 4.0, Color.WHITE)
		PowerBox.PowerType.CANNON:
			draw_circle(Vector2.ZERO, 13.0, Color(0.22, 0.18, 0.32))
			draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 24, Color(0.78, 0.45, 1.0), 3.0, true)
			draw_circle(Vector2(-4.0, -3.0), 4.0, Color(0.9, 0.75, 1.0, 0.8))
		PowerBox.PowerType.TYRE_NET:
			draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 20, Color(0.45, 0.95, 0.55), 3.0, true)
			draw_line(Vector2(-12.0, -8.0), Vector2(12.0, 8.0), Color(0.7, 1.0, 0.75), 2.0)
			draw_line(Vector2(-12.0, 8.0), Vector2(12.0, -8.0), Color(0.7, 1.0, 0.75), 2.0)
		PowerBox.PowerType.PUNCH_JAM:
			draw_circle(Vector2.ZERO, 12.0, Color(0.98, 0.25, 0.72, 0.4))
			draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 20, Color(1.0, 0.45, 0.85), 3.0, true)
			draw_line(Vector2(-6.0, -6.0), Vector2(6.0, 6.0), Color.WHITE, 2.5)
			draw_line(Vector2(-6.0, 6.0), Vector2(6.0, -6.0), Color.WHITE, 2.5)
