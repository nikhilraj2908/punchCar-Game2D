extends Node2D
## Grounded overhead car renderer: steering front wheels, suspension body roll,
## engine vibration, headlight cones, brake lights, and speed streaks.

const SKINS := {
	"YOU": preload("res://assets/visuals/cars/01_ion_cyan.png"),
	"BumperKing": preload("res://assets/visuals/cars/02_brawler_red.png"),
	"TurboFist": preload("res://assets/visuals/cars/03_brute_green.png"),
	"DriftLord": preload("res://assets/visuals/cars/04_brawler_amber.png"),
	"Knockout": preload("res://assets/visuals/cars/05_wraith_violet.png"),
	"PistonPete": preload("res://assets/visuals/cars/06_ion_pink.png"),
	"SpinDoctor": preload("res://assets/visuals/cars/07_wraith_teal.png"),
	"ApexBruiser": preload("res://assets/visuals/cars/08_brute_gold.png")
}

var car_color := Color(0.16, 0.71, 0.96)
var accent_color := Color(1.0, 0.84, 0.25)
var charge_ratio := 0.0
var is_player := false
var hp_ratio := 1.0
var skin_idx := -1
var steer_angle := 0.0
var speed_ratio := 0.0
var is_braking := false
var _anim_time := 0.0


func _process(delta: float) -> void:
	_anim_time += delta
	if speed_ratio > 0.05:
		queue_redraw()


func _draw() -> void:
	var hybrid := get_parent().is_in_group("hybrid_3d")
	var parent_name := str(get_parent().get("car_name"))
	var skin: Texture2D = GameSettings.get_car_texture(skin_idx) if skin_idx >= 0 else SKINS.get(parent_name, SKINS["YOU"])

	# Ground contact shadow
	var roll_offset := Vector2(0.0, -steer_angle * 4.2 * speed_ratio)
	for i in range(5, 0, -1):
		draw_set_transform(Vector2(-2, 4) + roll_offset * 0.4, 0.0, Vector2(1.0, 0.68))
		draw_circle(Vector2.ZERO, 30.0 + float(i), Color(0.02, 0.025, 0.04, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Headlight cones on the road
	if speed_ratio > 0.04:
		var beam_len := 48.0 + speed_ratio * 34.0
		var beam_alpha := 0.09 + speed_ratio * 0.08
		for side in [-11.0, 11.0]:
			draw_colored_polygon(
				PackedVector2Array([
					Vector2(24.0, side),
					Vector2(24.0 + beam_len, side - 13.0),
					Vector2(24.0 + beam_len, side + 13.0),
				]),
				Color(0.88, 0.96, 1.0, beam_alpha)
			)

	# Speed streaks behind rear bumper when driving fast
	if speed_ratio > 0.45:
		var streak_alpha := (speed_ratio - 0.45) * 0.45
		for side in [-14.0, 14.0]:
			var jitter := sin(_anim_time * 32.0 + side) * 6.0
			draw_line(
				Vector2(-28.0, side),
				Vector2(-44.0 - speed_ratio * 18.0 + jitter, side),
				Color(0.85, 0.95, 1.0, streak_alpha),
				2.0,
				true
			)

	if not hybrid:
		# 4 grounded rubber tires (front 2 pivot with steer_angle)
		var wheel_rect := Rect2(-6.5, -3.2, 13.0, 6.4)
		for wp in [Vector2(-17.0, -18.0), Vector2(-17.0, 18.0)]:
			draw_set_transform(wp, 0.0, Vector2.ONE)
			draw_rect(wheel_rect, Color(0.08, 0.09, 0.11, 0.96), true)
			draw_rect(wheel_rect, Color(0.28, 0.32, 0.38, 0.7), false, 1.0)
		for wp in [Vector2(16.0, -18.0), Vector2(16.0, 18.0)]:
			draw_set_transform(wp, steer_angle, Vector2.ONE)
			draw_rect(wheel_rect, Color(0.08, 0.09, 0.11, 0.96), true)
			draw_rect(wheel_rect, Color(0.32, 0.36, 0.42, 0.8), false, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if is_player:
		draw_arc(Vector2.ZERO, 39.0, 0.0, TAU, 60, Color(0.13, 0.95, 1.0, 0.21), 6.0, true)
		draw_arc(Vector2.ZERO, 39.0, -PI * 0.42, PI * 0.42, 28, Color(0.26, 0.98, 1.0, 0.95), 2.2, true)
		draw_arc(Vector2.ZERO, 39.0, PI * 0.58, PI * 1.42, 28, Color(0.26, 0.98, 1.0, 0.95), 2.2, true)
	if charge_ratio > 0.025:
		var ready := charge_ratio >= 0.85
		var glow := Color(1.0, 0.67, 0.14, 0.9) if ready else Color(0.25, 0.92, 1.0, 0.85)
		draw_circle(Vector2.ZERO, 44.0 + 4.0 * charge_ratio, Color(glow, 0.13 * charge_ratio))
		draw_arc(Vector2.ZERO, 46.0, -PI / 2.0, -PI / 2.0 + TAU * charge_ratio, 45, glow, 3.0, true)

	if not hybrid:
		# Suspension body roll + subtle engine rumble
		var rumble := Vector2(0.0, sin(_anim_time * 42.0) * 0.55 * speed_ratio)
		var body_shift := roll_offset + rumble
		var body_lean := steer_angle * 0.08 * speed_ratio
		var scale_fit := minf(62.0 / float(skin.get_width()), 42.0 / float(skin.get_height()))
		var size := Vector2(skin.get_size()) * scale_fit
		draw_set_transform(body_shift, body_lean, Vector2.ONE)
		draw_texture_rect(skin, Rect2(-size * 0.5, size), false)

		# Red brake/tail lights when slowing down
		if is_braking:
			for side in [-11.0, 11.0]:
				draw_circle(Vector2(-26.0, side), 4.5, Color(1.0, 0.18, 0.22, 0.85))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if hp_ratio < 0.99:
		draw_set_transform(Vector2.ZERO, -get_parent().rotation, Vector2.ONE)
		var bar_w := 44.0
		var bar_pos := Vector2(-bar_w * 0.5, 34.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, 5.0)), Color(0.05, 0.06, 0.1, 0.85))
		var fill_col := Color(0.25, 0.95, 0.45) if hp_ratio > 0.5 else (Color(1.0, 0.78, 0.2) if hp_ratio > 0.25 else Color(1.0, 0.28, 0.3))
		draw_rect(Rect2(bar_pos + Vector2(1.0, 1.0), Vector2((bar_w - 2.0) * clampf(hp_ratio, 0.0, 1.0), 3.0)), fill_col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
