extends VBoxContainer
class_name KillFeed
## Modular fading kill-feed list for arena eliminations and warnings.

const MAX_ENTRIES := 4
var _entries: Array[Label] = []


func add_message(msg: String) -> void:
	var label := Label.new()
	label.text = msg
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	label.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.1))
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)
	_entries.append(label)

	while _entries.size() > MAX_ENTRIES:
		var oldest := _entries.pop_front() as Label
		if is_instance_valid(oldest):
			oldest.queue_free()

	var tween := label.create_tween()
	tween.tween_interval(3.2)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(func():
		_entries.erase(label)
		if is_instance_valid(label):
			label.queue_free()
	)


func clear_all() -> void:
	for entry in _entries:
		if is_instance_valid(entry):
			entry.queue_free()
	_entries.clear()
