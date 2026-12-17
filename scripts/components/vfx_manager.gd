extends Node2D
class_name VFXManager
const POWER_BURST_SCRIPT := preload("res://scripts/powers/power_burst.gd")
## Spawns hit spark bursts and floating comic impact callouts.


func clear_all() -> void:
	for child in get_children():
		child.queue_free()


func spawn_spark_burst(pos: Vector2, is_mega: bool) -> void:
	var burst := CPUParticles2D.new()
	burst.position = pos
	burst.emitting = true
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 26 if is_mega else 12
	burst.lifetime = 0.35 if is_mega else 0.22
	burst.direction = Vector2.ZERO
	burst.spread = 180.0
	burst.initial_velocity_min = 140.0 if is_mega else 90.0
	burst.initial_velocity_max = 380.0 if is_mega else 220.0
	burst.scale_amount_min = 4.0 if is_mega else 2.5
	burst.scale_amount_max = 8.0 if is_mega else 5.0
	burst.color = Color(1.0, 0.85, 0.2) if is_mega else Color(1.0, 0.55, 0.2)
	add_child(burst)
	# A node-bound tween is cancelled automatically if a replay/home transition frees it.
	var cleanup := burst.create_tween()
	cleanup.tween_interval(0.6)
	cleanup.tween_callback(burst.queue_free)


func spawn_power_burst(pos: Vector2, tint: Color, big: bool = false) -> void:
	var burst := Node2D.new()
	burst.set_script(POWER_BURST_SCRIPT)
	add_child(burst)
	burst.global_position = pos
	burst.configure(tint, big)


func spawn_callout(pos: Vector2, text_str: String, is_big: bool) -> void:
	var label := Label.new()
	label.text = text_str
	label.position = pos - Vector2(70.0, 16.0)
	label.custom_minimum_size = Vector2(140.0, 32.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28 if is_big else 20)
	label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.15) if is_big else Color(1.0, 1.0, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.12))
	label.add_theme_constant_override("outline_size", 6)
	label.z_index = 20
	add_child(label)

	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 42.0, 0.55).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.55).set_delay(0.15)
	tween.chain().tween_callback(label.queue_free)
