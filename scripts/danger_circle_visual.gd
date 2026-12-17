extends Node2D
## Industrial reactor shaft, readable active edge and amber warning state.
## Radius is controlled by the unchanged danger-circle gameplay script.
var radius := 88.0
var is_active := true
var is_overtime := false
var pulse_time := 0.0

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(pulse_time * (7.0 if is_overtime else 4.0))
	var amber := Color("#ffc14a")
	var hot := Color("#ff425e")
	if not is_active:
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.62, 0.14, 0.10 + 0.12 * pulse))
		for i in range(12):
			var a := float(i) * TAU / 12.0 + pulse_time * 0.5
			draw_arc(Vector2.ZERO, radius, a, a + 0.31, 10, amber, 4.0, true)
		var font := ThemeDB.fallback_font
		var text := "OPENING"
		var fs := 18
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(-w * 0.5, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, amber)
		return
	# Outer danger glow, black reinforced ring and stepped depth.
	for i in range(6, 0, -1):
		draw_circle(Vector2.ZERO, radius + i * 2.3, Color(1.0, 0.05, 0.20, 0.045 + pulse * 0.015))
	draw_circle(Vector2.ZERO, radius + 3.0, Color("#0d1420"))
	draw_circle(Vector2.ZERO, radius - 4.0, Color("#3c2030"))
	draw_circle(Vector2.ZERO, radius - 11.0, Color("#180f1e"))
	draw_circle(Vector2.ZERO, radius - 20.0, Color("#080c15"))
	draw_circle(Vector2.ZERO, radius * 0.60, Color("#03050a"))
	for i in range(16):
		var a := TAU * float(i) / 16.0
		draw_arc(Vector2.ZERO, radius - 5.0, a, a + 0.18, 12, Color("#ff9852") if i % 2 == 0 else Color("#a83b35"), 5.5, true)
		draw_line(Vector2.from_angle(a) * (radius - 14.0), Vector2.from_angle(a) * (radius - 27.0), Color("#453045"), 2.5, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 80, Color(hot, 0.90 + pulse * 0.1), 3.5, true)
	draw_arc(Vector2.ZERO, radius * 0.65, pulse_time * 0.3, pulse_time * 0.3 + PI * 1.4, 38, Color(0.78, 0.14, 0.30, 0.24 + pulse * 0.22), 2.0, true)
