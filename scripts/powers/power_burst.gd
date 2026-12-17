extends Node2D
## Lightweight color-coded shockwave and sparks; purely visual, no gameplay collision.

var tint := Color.WHITE
var big := false
var age := 0.0
var lifetime := 0.40
var _angles := PackedFloat32Array()
var _speeds := PackedFloat32Array()

func configure(color: Color, large: bool) -> void:
	tint = color
	big = large
	lifetime = 0.48 if big else 0.30
	z_index = 5
	for i in range(18 if big else 8):
		_angles.append(float(i) * TAU / float(18 if big else 8) + randf_range(-0.12, 0.12))
		_speeds.append(randf_range(0.60, 1.0))
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	if age >= lifetime:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var t := clampf(age / lifetime, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - t, 2.5)
	var radius := lerpf(12.0, 100.0 if big else 36.0, e)
	draw_circle(Vector2.ZERO, radius, Color(tint, 0.14 * (1.0-t)))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 60, Color(tint, 0.86 * (1.0-t)), 4.0 if big else 2.0, true)
	draw_arc(Vector2.ZERO, maxf(2.0, radius * 0.68), 0, TAU, 50, Color(Color.WHITE.lerp(tint,0.45), 0.48*(1.0-t)), 2.0, true)
	for i in range(_angles.size()):
		var dir := Vector2.from_angle(_angles[i])
		var p := dir * radius * _speeds[i]
		draw_line(p, p - dir * (10.0 if big else 6.0) * (1.0-t), Color(tint, 1.0-t), 3.0 if big else 2.0, true)
