extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	change_scene_to_file("res://scenes/ui/LoadingScreen.tscn")
	for i in range(180):
		await process_frame
	if current_scene == null or current_scene.name != "HomeScreen":
		push_error("Loading did not reach home")
		quit(1)
		return
	current_scene.get_node("CenterMenu/VBox/PlayButton").pressed.emit()
	for i in range(4):
		await process_frame
	if current_scene == null or current_scene.name != "Main" or current_scene.get("player_car") == null:
		push_error("Home did not start an arena match")
		quit(1)
		return
	print("PASS loading → home → Play Solo → arena")
	quit(0)
