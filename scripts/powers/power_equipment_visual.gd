extends Node2D
## Optional visual-only equipment overlay; attach as a child of a car and set_power().
## All sprite files point in +X, matching the car's orientation.
const ART := {
	PowerBox.PowerType.ROCKET: preload("res://assets/powers/equipment/rocket.png"),
	PowerBox.PowerType.PUNCH_BOOSTER: preload("res://assets/powers/equipment/punch_booster.png"),
	PowerBox.PowerType.SHIELD: preload("res://assets/powers/equipment/shield.png"),
	PowerBox.PowerType.GUN: preload("res://assets/powers/equipment/gun.png"),
	PowerBox.PowerType.CANNON: preload("res://assets/powers/equipment/cannon.png"),
	PowerBox.PowerType.BLACK_HOLE_DRIVE: preload("res://assets/powers/equipment/black_hole_drive.png")
}
var kind: int = PowerBox.PowerType.NONE
var _time := 0.0

func set_power(value: int) -> void:
	kind = value
	z_index = -1 if kind == PowerBox.PowerType.BLACK_HOLE_DRIVE else 2
	queue_redraw()

func _ready() -> void:
	set_power(kind)

func _process(delta: float) -> void:
	_time += delta
	if kind != PowerBox.PowerType.NONE:
		queue_redraw()

func _draw() -> void:
	var tint := PowerBox.color_for(kind)
	var phase := 0.5 + 0.5 * sin(_time * 7.0)
	if kind == PowerBox.PowerType.BULLDOZER:
		# JCB / Bulldozer front scoop blade
		draw_rect(Rect2(28, -26, 14, 52), Color(0.98, 0.76, 0.08), true)
		draw_rect(Rect2(28, -26, 14, 52), Color(0.12, 0.12, 0.14), false, 2.5)
		for y in [-18, -4, 10]:
			draw_line(Vector2(30, y), Vector2(40, y + 6), Color(0.12, 0.12, 0.14), 3.0)
		draw_polygon(PackedVector2Array([Vector2(42, -28), Vector2(52, -22), Vector2(52, 22), Vector2(42, 28)]), PackedColorArray([Color(0.85, 0.62, 0.05), Color(0.98, 0.85, 0.2), Color(0.98, 0.85, 0.2), Color(0.85, 0.62, 0.05)]))
		return
	elif kind == PowerBox.PowerType.SPIN_PUNCH_360:
		draw_arc(Vector2.ZERO, 54.0, 0, TAU, 48, Color(tint, 0.55 + phase * 0.25), 3.5, true)
		for i in range(4):
			var a := _time * 8.0 + float(i) * PI * 0.5
			var gp := Vector2.from_angle(a) * 54.0
			draw_circle(gp, 11.0, Color(1.0, 0.3, 0.2))
			draw_arc(gp, 11.0, 0, TAU, 16, Color.WHITE, 2.0)
		return
	elif kind == PowerBox.PowerType.DRONE_PUNCH:
		var dp := Vector2.from_angle(_time * 3.8) * 52.0
		draw_circle(dp, 12.0, Color(0.15, 0.22, 0.34))
		draw_arc(dp, 12.0, 0, TAU, 20, tint, 2.5, true)
		draw_circle(dp, 5.0, Color.WHITE)
		return
	if not ART.has(kind):
		return
	var tex: Texture2D = ART[kind]
	var pos := Vector2(-4, 0)
	var max_size := Vector2(43, 27)
	match kind:
		PowerBox.PowerType.ROCKET:
			pos = Vector2(-5, 0)
			max_size = Vector2(45, 28)
		PowerBox.PowerType.GUN:
			pos = Vector2(-3, 0)
			max_size = Vector2(43, 27)
		PowerBox.PowerType.CANNON:
			pos = Vector2(1, 0)
			max_size = Vector2(51, 33)
		PowerBox.PowerType.PUNCH_BOOSTER:
			var glove := get_parent().get_node_or_null("GlovePivot/GloveArea") as Node2D
			pos = to_local(glove.global_position) if is_instance_valid(glove) else Vector2(35, 0)
			max_size = Vector2(53, 38)
			draw_arc(pos, 24, 0, TAU, 40, Color(tint, 0.35 + phase * 0.2), 3.0, true)
		PowerBox.PowerType.SHIELD:
			pos = Vector2(21, 0)
			max_size = Vector2(35, 52)
			draw_arc(Vector2.ZERO, 39, -1.5, 1.5, 40, Color(tint, 0.7), 3.0, true)
			draw_arc(Vector2.ZERO, 39, 1.5, TAU-1.5, 40, Color(tint, 0.2), 2.0, true)
		PowerBox.PowerType.BLACK_HOLE_DRIVE:
			max_size = Vector2(84, 53)
			pos = Vector2.ZERO
			for j in range(3):
				var a := _time * 1.8 + float(j) * TAU / 3
				draw_arc(Vector2.ZERO, 46 + phase * 2.0, a, a + 1.25, 20, Color(tint, 0.76), 3.0, true)
	var sz := Vector2(tex.get_size())
	sz *= minf(max_size.x / sz.x, max_size.y / sz.y)
	draw_texture_rect(tex, Rect2(pos - sz * 0.5, sz), false)
