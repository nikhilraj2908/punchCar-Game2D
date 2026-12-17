extends Area2D
class_name DangerCircle
## Elimination pit hazard with pulsing visual rings, optional warning phase,
## and overtime sudden-death radius expansion.

signal car_entered_pit(car: Car, pit_pos: Vector2)

const OVERTIME_GROWTH_RATE := 6.5
const MAX_OVERTIME_RADIUS := 165.0

var base_radius := 88.0
var current_radius := 88.0
var is_active := true
var is_overtime := false

var _warn_timer := 0.0
var _pulse_time := 0.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: Node2D = $Visual


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_sync_shape()


func configure(p_radius: float, warn_duration: float = 0.0) -> void:
	base_radius = p_radius
	current_radius = p_radius
	_warn_timer = warn_duration
	is_active = warn_duration <= 0.0
	monitoring = is_active
	_sync_shape()
	if visual != null:
		visual.queue_redraw()


func set_overtime(enabled: bool) -> void:
	is_overtime = enabled


func _process(delta: float) -> void:
	_pulse_time += delta

	if not is_active:
		_warn_timer -= delta
		if _warn_timer <= 0.0:
			is_active = true
			monitoring = true
	elif is_overtime and current_radius < MAX_OVERTIME_RADIUS:
		current_radius = minf(current_radius + OVERTIME_GROWTH_RATE * delta, MAX_OVERTIME_RADIUS)
		_sync_shape()

	if visual != null:
		visual.set("radius", current_radius)
		visual.set("is_active", is_active)
		visual.set("is_overtime", is_overtime)
		visual.set("pulse_time", _pulse_time)
		visual.queue_redraw()


func _sync_shape() -> void:
	if collision_shape != null and collision_shape.shape is CircleShape2D:
		(collision_shape.shape as CircleShape2D).radius = maxf(8.0, current_radius - 10.0)


func _on_body_entered(body: Node2D) -> void:
	if not is_active:
		return
	if body is Car:
		var car := body as Car
		if car.is_alive and not car.is_falling:
			car_entered_pit.emit(car, global_position)
