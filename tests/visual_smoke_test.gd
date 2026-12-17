extends SceneTree
## Run after import: godot --headless --path . --script res://tests/visual_smoke_test.gd

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(720, 1280)
	change_scene_to_file("res://scenes/ui/HomeScreen.tscn")
	await process_frame
	await process_frame
	var home := current_scene
	if home == null:
		_fail("home scene did not load")
		return
	var play := home.get_node("CenterMenu/VBox/PlayButton") as Button
	var help := home.get_node("CenterMenu/VBox/HowToPlayButton") as Button
	var title := home.get_node("TopTitle/TitleLabel") as Control
	print("Home title: ", title.get_global_rect(), " Play: ", play.get_global_rect(), " Help: ", help.get_global_rect())
	if title.get_global_rect().intersects(play.get_global_rect()):
		_fail("home title and play overlap")
		return
	help.pressed.emit()
	await process_frame
	if not home.get_node("HowToPlayScreen").visible:
		_fail("how-to-play did not open")
		return
	home.get_node("HowToPlayScreen/Card/Margin/VBox/BackButton").pressed.emit()
	await process_frame
	if home.get_node("HowToPlayScreen").visible:
		_fail("how-to-play did not close")
		return
	play.pressed.emit()
	await process_frame
	await process_frame
	var match_node := current_scene
	if match_node == null or match_node.name != "Main":
		_fail("Play did not open Main")
		return
	if match_node.alive_cars.size() != 8 or match_node.danger_circles.size() != 5:
		_fail("match did not initialize 8 cars and 5 pits")
		return
	var skins := {}
	for car in match_node.alive_cars:
		var texture: Texture2D = car.body_visual.SKINS.get(car.car_name)
		if texture == null:
			_fail("missing skin for " + car.car_name)
			return
		skins[texture.resource_path] = true
		for pit in match_node.danger_circles:
			if car.global_position.distance_to(pit.global_position) < pit.current_radius + 35.0:
				_fail("car spawned inside or too close to a dangerous pit")
				return
	if skins.size() != 8:
		_fail("skins not unique")
		return
	var p0: Area2D = match_node.danger_circles[0]
	var p1: Area2D = match_node.danger_circles[1]
	if p0.collision_shape.shape == p1.collision_shape.shape:
		_fail("pit collision shapes unexpectedly shared")
		return
	match_node.get_node("Arena").arena_theme = 1
	await process_frame
	match_node.get_node("Arena").arena_theme = 0
	var hud := match_node.get_node("HUD")
	var stats := hud.get_node("TopBar/Panel") as Control
	var exit := hud.get_node("TopBar/ExitButton") as Control
	print("HUD stats: ", stats.get_global_rect(), " Exit: ", exit.get_global_rect())
	if stats.get_global_rect().intersects(exit.get_global_rect()):
		_fail("HUD top bar overlaps exit")
		return
	for i in range(60):
		await physics_frame
	# Regression: a knockout must finish even if its attacker vanishes first.
	change_scene_to_file("res://scenes/ui/HomeScreen.tscn")
	await process_frame
	await process_frame
	var car_scene := load("res://scenes/Car.tscn") as PackedScene
	var victim = car_scene.instantiate()
	var attacker = car_scene.instantiate()
	root.add_child(victim)
	root.add_child(attacker)
	victim.setup("YOU", true, Color.CYAN, Color.WHITE)
	attacker.setup("YOU", true, Color.CYAN, Color.WHITE)
	victim.position = Vector2(1200, 1200)
	attacker.position = Vector2(1300, 1200)
	victim.last_attacker = attacker
	victim.last_attack_time = Time.get_ticks_msec() / 1000.0
	victim.fall_into_pit(victim.global_position)
	attacker.queue_free()
	for i in range(65):
		await physics_frame
	if is_instance_valid(victim):
		_fail("victim did not finish elimination after attacker was freed")
		return
	print("PASS: home, help, play, eight unique skins, safe spawns, both arena themes, independent pit shapes, HUD bounds, 60 physics frames and freed-attacker regression.")
	quit(0)

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
