extends Node2D
## Glove artwork is drawn independently of the hitbox and spring extension.

func _draw() -> void:
	# Black socket, brushed metal cuff and white securing band.
	draw_circle(Vector2(4, 2), 16.5, Color(0.02, 0.025, 0.04, 0.45))
	draw_rect(Rect2(-13, -9, 15, 18), Color("#101b2a"))
	draw_rect(Rect2(-12, -8, 10, 16), Color("#a9b7c8"))
	draw_rect(Rect2(-11, -7, 4, 14), Color("#e2e9ef"))
	draw_line(Vector2(-5, -8), Vector2(-5, 8), Color("#526276"), 2.8, true)
	# Silhouette and padded body with layered color and light.
	draw_circle(Vector2(4, 0), 14.7, Color("#340b19"))
	draw_circle(Vector2(3, 0), 13.1, Color("#a92237"))
	draw_circle(Vector2(4, -1), 11.8, Color("#f33b50"))
	draw_circle(Vector2(2, -3), 9.4, Color("#ff5964"))
	draw_circle(Vector2(8, -5), 3.7, Color("#ffb2a7"))
	draw_arc(Vector2(3, -1), 10.3, -2.85, -0.7, 18, Color("#ff9a87"), 2.4, true)
	draw_arc(Vector2(5, 1), 11.1, 0.25, 1.55, 16, Color("#a81d30"), 2.0, true)
	draw_circle(Vector2(0.5, 10), 5.4, Color("#8b162d"))
	draw_circle(Vector2(0, 9.0), 4.2, Color("#f23c50"))
	draw_line(Vector2(-3, 6), Vector2(1, 8), Color("#ff9c8e"), 1.3, true)
