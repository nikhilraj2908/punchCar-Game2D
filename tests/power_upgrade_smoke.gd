extends SceneTree
## Deterministic regression on the actual uploaded project: godot --headless --path . --script res://tests/power_upgrade_smoke.gd --fixed-fps 60

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	change_scene_to_file("res://scenes/Main.tscn")
	await process_frame
	await process_frame
	var main = current_scene
	if main == null or main.get("player_car") == null:
		return _fail("main failed to start")
	var player = main.player_car
	var enemy = main.alive_cars[1]
	for car in main.alive_cars:
		car.set_physics_process(false)
		car.get_node("AIController").set_physics_process(false)
	player.global_position = Vector2(0,300)
	player.global_rotation = 0
	enemy.global_position = Vector2(200,300)
	for i in range(2,main.alive_cars.size()):
		main.alive_cars[i].global_position = Vector2(-520,-800+i*100)
	await physics_frame
	await physics_frame
	for kind in [2,6,7]:
		enemy.hp = 100.0
		enemy.knockback_vel = Vector2.ZERO
		player.collect_power(kind)
		if player.current_power != kind:
			return _fail("pickup failed: "+str(kind))
		player.use_power()
		if player.current_power != 0:
			return _fail("power not consumed")
		for i in range(36):
			await physics_frame
		if enemy.hp >= 100.0 or enemy.knockback_vel.length() < 100.0:
			return _fail("weapon failed to hit: "+str(kind))
		print("PASS weapon ",kind,"  HP: ",enemy.hp," KB: ",enemy.knockback_vel.length())
	enemy.hp = 100.0
	enemy.knockback_vel = Vector2.ZERO
	player.collect_power(4)
	player._on_punch_hit_landed(enemy,Vector2.RIGHT,false,620.0)
	if absf(enemy.knockback_vel.length() - 961.0) > 0.1 or absf(enemy.hp - 69.0) > 0.1:
		return _fail("boost did not increase punch knockback and damage")
	enemy.collect_power(5)
	enemy.hp = 100.0
	enemy.knockback_vel = Vector2.ZERO
	enemy.apply_power_hit(player,Vector2(1000,0),50.0)
	if absf(enemy.knockback_vel.length()-300.0)>0.1 or absf(enemy.hp-85.0)>0.1:
		return _fail("shield did not reduce damage and knockback")
	print("PASS boost and shield")
	# Power pickup while car remains inside overlap as eject motion completes.
	var box = load("res://scenes/PowerBox.tscn").instantiate()
	main.get_node("PowerBoxes").add_child(box)
	box.configure_from_pit(player.global_position - Vector2(80,0),player.global_position,8)
	box.collected.connect(main._on_box_collected)
	for i in range(50):
		await physics_frame
	if not player.has_active_power(8):
		return _fail("pickup overlap/ejection failed")
	player.global_position = Vector2.ZERO
	for i in range(5):
		await physics_frame
	if player.is_falling:
		return _fail("active Black Hole Drive failed")
	player.power_time_remaining = 0.01
	player._tick_power(0.02)
	if not player.is_falling:
		return _fail("expired drive did not trigger fall into occupied pit")
	print("PASS overlapping crate, Black Hole Drive, correct expiry")
	# Existing HUD route and active timer data -- no duplicate Power button.
	var controls = main.get_node("HUD/TouchControls")
	if not controls.has_signal("power_pressed"):
		return _fail("original touch power control missing")
	quit(0)

func _fail(msg: String) -> void:
	push_error(msg)
	quit(1)
