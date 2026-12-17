extends Camera2D
class_name ArenaCamera
## Smooth arena follow camera with directional impact shake.

var _shake_intensity := 0.0
var _shake_dir := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func shake(direction: Vector2, intensity: float) -> void:
	_shake_dir = direction
	_shake_intensity = maxf(_shake_intensity, intensity)


func reset_shake() -> void:
	_shake_intensity = 0.0
	offset = Vector2.ZERO


func follow_target(delta: float, target_pos: Vector2) -> void:
	global_position = global_position.lerp(target_pos, clampf(delta * 6.5, 0.0, 1.0))

	if _shake_intensity > 0.5:
		var jitter := Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * _shake_intensity
		offset = _shake_dir * (_shake_intensity * 0.6) + jitter * 0.5
		_shake_intensity = lerpf(_shake_intensity, 0.0, clampf(delta * 12.0, 0.0, 1.0))
	else:
		_shake_intensity = 0.0
		offset = Vector2.ZERO
