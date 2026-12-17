extends Control
## Splash screen with arena resource preparation on the main thread.
## This avoids threaded script/texture preload races with the power asset graph.

const HOME_SCENE_PATH := "res://scenes/ui/HomeScreen.tscn"
const MAIN_SCENE_PATH := "res://scenes/Main.tscn"
const MIN_LOAD_DURATION := 1.6

var _elapsed := 0.0
var _display_progress := 0.0
var _transitioned := false
var _attempted := false
var _arena_scene: PackedScene

@onready var progress_bar: ProgressBar = $BottomPanel/VBox/ProgressBar
@onready var status_label: Label = $BottomPanel/VBox/StatusLabel

func _ready() -> void:
	progress_bar.value = 0.0
	status_label.text = "LOADING ARENA... 0%"

func _process(delta: float) -> void:
	if _transitioned:
		return
	_elapsed += delta
	# Let the splash draw before loading the relatively small 2D asset graph.
	if not _attempted and _elapsed >= 0.25:
		_attempted = true
		_arena_scene = ResourceLoader.load(MAIN_SCENE_PATH) as PackedScene
		if _arena_scene == null:
			push_warning("Arena preload did not finish; opening the home screen.")
	var time_pct := clampf(_elapsed / MIN_LOAD_DURATION, 0.0, 1.0)
	var target_pct := time_pct if _attempted else minf(time_pct, 0.12)
	_display_progress = move_toward(_display_progress, target_pct, delta * 1.8)
	progress_bar.value = _display_progress * 100.0
	status_label.text = "LOADING ARENA... %d%%" % int(roundf(_display_progress * 100.0))
	if _attempted and _display_progress >= 0.995:
		_transitioned = true
		get_tree().change_scene_to_file(HOME_SCENE_PATH)
