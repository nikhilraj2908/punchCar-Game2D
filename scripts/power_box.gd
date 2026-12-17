extends Area2D
class_name PowerBox
## Mystery power crate ejected from a Black Hole (DangerCircle).
## Spawns and remains near the black hole rim so cars must risk approaching it.

signal collected(box: PowerBox, car: Car, power_type: int)

enum PowerType {
	NONE,
	BOMB,
	ROCKET,
	FIRE,
	PUNCH_BOOSTER,
	SHIELD,
	GUN,
	CANNON,
	BLACK_HOLE_DRIVE,
	TYRE_NET,
	PUNCH_JAM,
	SPIN_PUNCH_360,
	SPAWN_BLACK_HOLE,
	BULLDOZER,
	DRONE_PUNCH,
}

const CRATE_ART := {
	PowerType.BOMB: preload("res://assets/powers/crates/bomb.png"),
	PowerType.ROCKET: preload("res://assets/powers/crates/rocket.png"),
	PowerType.FIRE: preload("res://assets/powers/crates/fire.png"),
	PowerType.PUNCH_BOOSTER: preload("res://assets/powers/crates/punch_booster.png"),
	PowerType.SHIELD: preload("res://assets/powers/crates/shield.png"),
	PowerType.GUN: preload("res://assets/powers/crates/gun.png"),
	PowerType.CANNON: preload("res://assets/powers/crates/cannon.png"),
	PowerType.BLACK_HOLE_DRIVE: preload("res://assets/powers/crates/black_hole_drive.png"),
}

const POWER_COLORS := {
	PowerType.BOMB: Color(1.0, 0.42, 0.18),
	PowerType.ROCKET: Color(1.0, 0.22, 0.38),
	PowerType.FIRE: Color(1.0, 0.72, 0.15),
	PowerType.PUNCH_BOOSTER: Color(1.0, 0.85, 0.2),
	PowerType.SHIELD: Color(0.28, 0.72, 1.0),
	PowerType.GUN: Color(0.95, 0.82, 0.35),
	PowerType.CANNON: Color(0.75, 0.42, 1.0),
	PowerType.BLACK_HOLE_DRIVE: Color(0.2, 0.96, 0.88),
	PowerType.TYRE_NET: Color(0.45, 0.95, 0.55),
	PowerType.PUNCH_JAM: Color(0.98, 0.32, 0.75),
	PowerType.SPIN_PUNCH_360: Color(1.0, 0.55, 0.18),
	PowerType.SPAWN_BLACK_HOLE: Color(0.68, 0.25, 1.0),
	PowerType.BULLDOZER: Color(1.0, 0.78, 0.08),
	PowerType.DRONE_PUNCH: Color(0.32, 0.88, 1.0),
}

const POWER_LABELS := {
	PowerType.BOMB: "BOMB",
	PowerType.ROCKET: "RCKT",
	PowerType.FIRE: "FIRE",
	PowerType.PUNCH_BOOSTER: "GLOVE+",
	PowerType.SHIELD: "SHIELD",
	PowerType.GUN: "GUN",
	PowerType.CANNON: "CANNON",
	PowerType.BLACK_HOLE_DRIVE: "IMMORTAL",
	PowerType.TYRE_NET: "NET",
	PowerType.PUNCH_JAM: "JAM",
	PowerType.SPIN_PUNCH_360: "360°",
	PowerType.SPAWN_BLACK_HOLE: "BH SPAWN",
	PowerType.BULLDOZER: "JCB",
	PowerType.DRONE_PUNCH: "DRONE",
}

var power_type: int = PowerType.BOMB
var _time := 0.0
var _spawn_from := Vector2.ZERO
var _target_pos := Vector2.ZERO
var _eject_t := 0.0
var _ready_to_pickup := false


static func color_for(p_type: int) -> Color:
	return POWER_COLORS.get(p_type, Color(0.35, 0.92, 1.0))


static func label_for(p_type: int) -> String:
	return POWER_LABELS.get(p_type, "PWR")


static func is_timed_buff(p_type: int) -> bool:
	return p_type in [
		PowerType.PUNCH_BOOSTER,
		PowerType.SHIELD,
		PowerType.BLACK_HOLE_DRIVE,
		PowerType.SPIN_PUNCH_360,
		PowerType.BULLDOZER,
		PowerType.DRONE_PUNCH,
	]


static func duration_for(p_type: int) -> float:
	match p_type:
		PowerType.BLACK_HOLE_DRIVE:
			return 10.0
		PowerType.SPIN_PUNCH_360, PowerType.DRONE_PUNCH:
			return 5.0
		PowerType.BULLDOZER:
			return 6.0
		_:
			return 6.5


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func configure_from_pit(pit_pos: Vector2, target_pos: Vector2, p_type: int) -> void:
	power_type = p_type
	_spawn_from = pit_pos
	_target_pos = target_pos
	global_position = pit_pos
	_eject_t = 0.0
	_ready_to_pickup = false
	scale = Vector2(0.25, 0.25)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta

	if _eject_t < 1.0:
		_eject_t = minf(1.0, _eject_t + delta * 2.4)
		var ease_t := 1.0 - pow(1.0 - _eject_t, 3.0)
		global_position = _spawn_from.lerp(_target_pos, ease_t)
		var s := lerpf(0.25, 1.0, ease_t)
		scale = Vector2(s, s)
		if _eject_t >= 1.0:
			_ready_to_pickup = true
			_check_existing_overlap()
	else:
		var s := 1.0 + sin(_time * 4.5) * 0.07
		scale = Vector2(s, s)

	queue_redraw()


func _check_existing_overlap() -> void:
	for body in get_overlapping_bodies():
		if body is Car:
			_try_collect(body as Car)
			if not _ready_to_pickup:
				return


func _draw() -> void:
	var glow_col: Color = color_for(power_type)
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)

	draw_circle(Vector2.ZERO, 38.0 + pulse * 5.0, Color(glow_col.r, glow_col.g, glow_col.b, 0.24))
	draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 36, Color(glow_col.r, glow_col.g, glow_col.b, 0.85), 3.0, true)

	if CRATE_ART.has(power_type):
		var tex: Texture2D = CRATE_ART[power_type]
		var sz := Vector2(54.0, 54.0)
		draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false)
	else:
		var box_rect := Rect2(-22.0, -22.0, 44.0, 44.0)
		draw_rect(box_rect, Color(0.10, 0.14, 0.24, 0.96), true)
		draw_rect(box_rect, glow_col, false, 3.5)
		draw_line(Vector2(-22.0, 0.0), Vector2(22.0, 0.0), glow_col, 4.5)
		draw_line(Vector2(0.0, -22.0), Vector2(0.0, 22.0), glow_col, 4.5)
		draw_circle(Vector2.ZERO, 10.0, Color(0.06, 0.09, 0.16, 0.95))
		draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 24, glow_col, 2.2, true)


func _on_body_entered(body: Node2D) -> void:
	if not _ready_to_pickup:
		return
	if body is Car:
		_try_collect(body as Car)


func _try_collect(car: Car) -> void:
	if not _ready_to_pickup:
		return
	if car.is_alive and not car.is_falling:
		_ready_to_pickup = false
		collected.emit(self, car, power_type)
		queue_free()
