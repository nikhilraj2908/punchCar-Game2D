extends Node2D
## One shared, transparent 3D viewport over the unchanged 2D arena.
## The real 2D car is authoritative for driving, collisions, powers and LAN.
## No 3D rigidbody or duplicate collision system is introduced.
const RAPTOR: PackedScene = preload("res://assets/cars_3d/rally_raptor.glb")
const PIXELS_PER_UNIT := 100.0
const MODEL_UNIT := 0.62 / 4.8
const COLORS := [
	Color("#19b4d6"), Color("#e7ae34"), Color("#e52b40"), Color("#8051d8"),
	Color("#a45df0"), Color("#e83992"), Color("#0ebfae"), Color("#f0cc43")
]
@export var enable_3d := true
var visual_cars: Dictionary = {}
var world_view: SubViewport
var view_camera: Camera3D
var world_root: Node3D
var composite: Sprite2D
var cars_container: Node2D

func _ready() -> void:
	process_priority = 100
	cars_container = get_parent().get_node("Cars") as Node2D
	if not enable_3d:
		set_process(false)
		return
	world_view = SubViewport.new()
	world_view.name = "Vehicle3DViewport"
	world_view.own_world_3d = true
	world_view.transparent_bg = true
	world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_view.size = Vector2i(1280,720)
	add_child(world_view)
	world_root = Node3D.new()
	world_root.name = "VisualWorld"
	world_view.add_child(world_root)
	view_camera = Camera3D.new()
	view_camera.name = "VehicleCamera"
	view_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	view_camera.near = 0.05
	view_camera.far = 100.0
	view_camera.rotation_degrees = Vector3(-90.0,0.0,0.0)
	world_root.add_child(view_camera)
	view_camera.current = true
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#bad8f3")
	environment.ambient_light_energy = 0.74
	# A procedural sky supplies metallic reflections only; BG stays transparent.
	var studio_sky := Sky.new()
	var studio_material := ProceduralSkyMaterial.new()
	studio_material.sky_top_color = Color("#6c9fce")
	studio_material.sky_horizon_color = Color("#c2d5e6")
	studio_material.ground_horizon_color = Color("#626568")
	studio_material.ground_bottom_color = Color("#20272f")
	studio_sky.sky_material = studio_material
	environment.sky = studio_sky
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	view_camera.environment = environment
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-58,-30,0)
	key.light_color = Color("#fff1db")
	key.light_energy = 1.45
	key.shadow_enabled = false
	world_root.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-34,138,0)
	fill.light_color = Color("#88cbff")
	fill.light_energy = 0.85
	fill.shadow_enabled = false
	world_root.add_child(fill)
	# Transparent render is anchored to the current Camera2D canvas (including shake).
	composite = Sprite2D.new()
	composite.name = "Composite"
	composite.texture = world_view.get_texture()
	composite.centered = true
	composite.z_index = 1
	composite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(composite)
	_align_camera()

func _process(delta: float) -> void:
	if not is_instance_valid(cars_container):
		return
	_align_camera()
	var found: Dictionary = {}
	for child in cars_container.get_children():
		if not child is Car or child.is_queued_for_deletion():
			continue
		var car := child as Car
		var id := car.get_instance_id()
		found[id] = true
		if not visual_cars.has(id):
			_register(car)
		_sync_car(car,visual_cars[id],delta)
	for id in visual_cars.keys():
		if not found.has(id):
			var model: Node3D = visual_cars[id]["model"]
			if is_instance_valid(model):
				model.queue_free()
			visual_cars.erase(id)

func _align_camera() -> void:
	var logical_size := get_viewport_rect().size
	if logical_size.x <= 0.0 or logical_size.y <= 0.0:
		return
	var factor := minf(1.0,1280.0/logical_size.x)
	var render_size := Vector2i(maxi(1,roundi(logical_size.x*factor)),maxi(1,roundi(logical_size.y*factor)))
	if world_view.size != render_size:
		world_view.size = render_size
	# Canvas transform describes the actual Camera2D screen projection.
	var inverse := get_viewport().get_canvas_transform().affine_inverse()
	var world_center := inverse * (logical_size * 0.5)
	var width_world := inverse.basis_xform(Vector2(logical_size.x,0.0)).length()
	var height_world := inverse.basis_xform(Vector2(0.0,logical_size.y)).length()
	view_camera.position = Vector3(world_center.x/PIXELS_PER_UNIT,25.0,world_center.y/PIXELS_PER_UNIT)
	view_camera.size = height_world / PIXELS_PER_UNIT
	composite.global_position = world_center
	composite.global_rotation = inverse.get_rotation()
	composite.scale = Vector2(width_world / float(render_size.x),height_world / float(render_size.y))

func _register(car: Car) -> void:
	var model := RAPTOR.instantiate() as Node3D
	world_root.add_child(model)
	model.name = "Visual_%s" % car.get_instance_id()
	var rig := {
		"model":model,
		"glove":model.find_child("PunchGlove",true,false) as Node3D,
		"spring":model.find_child("PunchSpring",true,false) as Node3D,
		"body":model.find_child("Body",true,false) as Node3D,
		"steer_fl":model.find_child("Steer_FL",true,false) as Node3D,
		"steer_fr":model.find_child("Steer_FR",true,false) as Node3D,
		"spins":[],
		"prev_pos":car.global_position,
		"prev_angle":car.global_rotation,
		"wheel_angle":0.0,
		"steer":0.0,
		"paint":[],
		"brakes":[],
		"skin":-999
	}
	for key in ["FL","FR","RL","RR"]:
		rig["spins"].append(model.find_child("Spin_"+key,true,false) as Node3D)
	for item in model.find_children("*","MeshInstance3D",true,false):
		var mesh := item as MeshInstance3D
		for i in mesh.get_surface_override_material_count():
			var original := mesh.get_active_material(i)
			if not original is StandardMaterial3D:
				continue
			var material_name := original.resource_name
			if material_name.begins_with("RaptorPaint") or material_name == "BrakeLights":
				var custom := original.duplicate() as StandardMaterial3D
				mesh.set_surface_override_material(i,custom)
				if material_name == "BrakeLights":
					rig["brakes"].append(custom)
				else:
					rig["paint"].append({"material":custom,"dark":material_name == "RaptorPaintDark"})
	# We draw health, selection ring, power equipment, projectiles and UI in 2D.
	# The duplicate flat car/boxing glove art is suppressed when the 3D rig exists.
	car.add_to_group("hybrid_3d")
	car.body_visual.queue_redraw()
	car.name_label.z_index = 3
	car.punch_system.spring_line.hide()
	car.punch_system.glove_visual.hide()
	visual_cars[car.get_instance_id()] = rig

func _sync_car(car: Car, rig: Dictionary, delta: float) -> void:
	var model: Node3D = rig["model"]
	var pos := car.global_position
	var angle := car.global_rotation
	var effective_size := maxf(0.001,absf(car.global_scale.x)) * absf(car.body_visual.scale.x)
	# +X front in both systems. Godot 2D +Y maps to world +Z, hence -yaw.
	model.position = Vector3(pos.x/PIXELS_PER_UNIT,0.0,pos.y/PIXELS_PER_UNIT)
	model.rotation = Vector3(0.0,-angle,0.0)
	model.scale = Vector3.ONE*(MODEL_UNIT*effective_size)
	model.visible = car.visible and car.modulate.a > 0.025
	# Paint variants preserve selected colors; this release shares one Raptor body.
	if int(rig["skin"]) != car.skin_idx:
		rig["skin"] = car.skin_idx
		var color: Color = COLORS[posmod(car.skin_idx,COLORS.size())] if car.skin_idx >= 0 else car.car_color
		for entry in rig["paint"]:
			var material: StandardMaterial3D = entry["material"]
			material.albedo_color = color.darkened(0.66) if entry["dark"] else color
	# Derive wheel motion from authoritative/interpolated transforms, so LAN
	# clients animate wheels without any new gameplay RPCs.
	var movement: Vector2 = pos-rig["prev_pos"]
	var angular_velocity := wrapf(angle-float(rig["prev_angle"]),-PI,PI)/maxf(delta,0.001)
	var desired_steer := clampf(angular_velocity*0.13,-0.48,0.48)
	rig["steer"] = lerpf(float(rig["steer"]),desired_steer,clampf(delta*13.0,0.0,1.0))
	rig["steer_fl"].rotation.y = -float(rig["steer"])
	rig["steer_fr"].rotation.y = -float(rig["steer"])
	var wheel_distance := movement.dot(Vector2.RIGHT.rotated(angle))/PIXELS_PER_UNIT
	var wheel_radius := maxf(0.01,0.55*MODEL_UNIT*effective_size)
	rig["wheel_angle"] = fposmod(float(rig["wheel_angle"])+wheel_distance/wheel_radius,TAU)
	for spin: Node3D in rig["spins"]:
		spin.rotation.z = -float(rig["wheel_angle"])
	# Visual body roll; wheel contact and root yaw stay fixed to the physics car.
	var speed_ratio := clampf(movement.length()/maxf(delta*car.max_speed,0.01),0,1)
	var body: Node3D = rig["body"]
	body.rotation.x = float(rig["steer"])*speed_ratio*0.18
	for material: StandardMaterial3D in rig["brakes"]:
		material.emission_energy_multiplier = 3.0 if car._is_braking else 1.0
	# The real 2D punch system drives extension, charge and booster scale.
	# Never rotate or move the original hitbox to compensate for artwork.
	var punch := car.punch_system
	var glove: Node3D = rig["glove"]
	var spring: Node3D = rig["spring"]
	var local_x := punch.glove_area.position.x / (PIXELS_PER_UNIT * MODEL_UNIT)
	glove.position.x = local_x
	glove.scale = Vector3.ONE * punch.glove_area.scale.x * 1.25
	var attach := 2.42
	spring.position.x = attach
	spring.scale.x = maxf(0.03,local_x-attach-0.65*glove.scale.x)
	rig["prev_pos"] = pos
	rig["prev_angle"] = angle
