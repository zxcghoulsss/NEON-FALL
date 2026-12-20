extends Node3D

# NEON FALL 3D — игровой прототип для Godot 4
# Управление: WASD, ЛКМ, R, Space, E, I, TAB, ESC, колесо мыши.

const PLAYER_SPEED := 8.0
const DASH_SPEED := 19.0
const BULLET_SPEED := 34.0
const ENEMY_SPEED := 3.2
const ARENA_SIZE := 46.0

var player: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var enemies: Array[CharacterBody3D] = []
var bullets: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var player_hp := 100.0
var player_energy := 100.0
var ammo := 30
var reserve_ammo := 180
var level := 1
var xp := 0
var kills := 0
var reloading := false
var reload_timer := 0.0
var dash_timer := 0.0
var dash_cooldown := 0.0
var emp_cooldown := 0.0
var fire_timer := 0.0
var camera_zoom := 25.0
var paused := false
var inventory_open := false
var map_open := false
var game_over := false
var wave := 1
var message := "NEON DISTRICT // SECTOR 07"
var message_timer := 5.0
var rng := RandomNumberGenerator.new()
var world_environment: WorldEnvironment
var hud_label: Label
var stats_label: Label
var status_label: Label
var overlay_label: Label
var overlay: ColorRect
var pickups: Array[Node3D] = []
var inventory_items: Array[Dictionary] = []
var equipped := {"weapon": "SMART PISTOL", "armor": "STREET ARMOR", "implant": "NEURAL LINK"}
var skill_points := 0
var skill_ranks := {"damage": 0, "vitality": 0, "tech": 0, "loot": 0}
var bonus_damage := 0.0
var bonus_max_hp := 0.0
var bonus_emp := 0.0
var loot_bonus := 0.0

func _ready() -> void:
	rng.randomize()
	_build_environment()
	_build_city()
	_build_player()
	_build_camera()
	_build_hud()
	_spawn_wave()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_message("NEON FALL // ВХОД В НЕОНОВЫЙ РАЙОН")

func _process(delta: float) -> void:
	if game_over:
		return
	if message_timer > 0.0:
		message_timer -= delta
	if not paused:
		_update_camera(delta)
		_update_bullets(delta)
		_update_effects(delta)
		_update_timers(delta)
	_update_hud()

func _physics_process(delta: float) -> void:
	if paused or game_over:
		return
	_update_player(delta)
	_update_enemies(delta)
	_update_pickups(delta)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if inventory_open or map_open:
			inventory_open = false
			map_open = false
			_refresh_overlay()
		else:
			paused = not paused
			_show_message("ПАУЗА" if paused else "БОЙ ПРОДОЛЖАЕТСЯ")
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R: _reload()
			KEY_SPACE: _dash()
			KEY_E: _emp()
			KEY_I:
				inventory_open = not inventory_open
				map_open = false
				_refresh_overlay()
			KEY_TAB:
				map_open = not map_open
				inventory_open = false
				_refresh_overlay()
			KEY_KP_ADD, KEY_EQUAL: camera_zoom = maxf(13.0, camera_zoom - 2.0)
			KEY_KP_SUBTRACT, KEY_MINUS: camera_zoom = minf(38.0, camera_zoom + 2.0)
			KEY_HOME: camera_zoom = 25.0
			KEY_F: _interact()
			KEY_P:
				if overlay.visible and not inventory_open and not map_open:
					overlay.visible = false
				else:
					_show_skill_tree()
			KEY_1:
				if overlay.visible and not inventory_open:
					_buy_skill(1)
				else:
					_equip_inventory_item(0)
			KEY_2:
				if overlay.visible and not inventory_open:
					_buy_skill(2)
				else:
					_equip_inventory_item(1)
			KEY_3:
				if overlay.visible and not inventory_open:
					_buy_skill(3)
				else:
					_equip_inventory_item(2)
			KEY_4:
				if overlay.visible and not inventory_open:
					_buy_skill(4)
				else:
					_equip_inventory_item(3)
			KEY_5: _use_medkit()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_zoom = maxf(13.0, camera_zoom - 2.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_zoom = minf(38.0, camera_zoom + 2.0)

func _build_environment() -> void:
	world_environment = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.008, 0.012, 0.035)
	sky_mat.sky_horizon_color = Color(0.055, 0.018, 0.09)
	sky_mat.ground_bottom_color = Color(0.008, 0.01, 0.02)
	sky_mat.ground_horizon_color = Color(0.025, 0.018, 0.05)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.38, 0.62)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.1
	world_environment.environment = env
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -25, 0)
	sun.light_color = Color(0.28, 0.38, 0.75)
	sun.light_energy = 0.55
	add_child(sun)

func _mat(color: Color, emission: Color = Color.BLACK, energy: float = 0.0, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = 0.42
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, collision := true) -> MeshInstance3D:
	var body := StaticBody3D.new() if collision else Node3D.new()
	body.position = pos
	parent.add_child(body)
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	body.add_child(visual)
	if collision:
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
	return visual

func _build_city() -> void:
	# Rain-soaked corporate plaza: layered pavement, wet reflections, planters and neon storefronts.
	var ground_mat := _mat(Color(0.055, 0.075, 0.095), Color(0.015, 0.035, 0.055), 0.22, 0.72)
	var tile_a := _mat(Color(0.075, 0.095, 0.115), Color(0.01, 0.025, 0.04), 0.12, 0.62)
	var tile_b := _mat(Color(0.035, 0.052, 0.072), Color(0.01, 0.025, 0.04), 0.18, 0.78)
	var asphalt := _mat(Color(0.018, 0.028, 0.042), Color(0.005, 0.018, 0.03), 0.18, 0.5)
	var cyan := _mat(Color(0.02, 0.55, 0.68), Color(0.0, 0.72, 1.0), 2.8, 0.35)
	var pink := _mat(Color(0.62, 0.025, 0.22), Color(1.0, 0.0, 0.22), 2.5, 0.25)
	var red := _mat(Color(0.36, 0.025, 0.055), Color(0.75, 0.015, 0.04), 0.65, 0.25)
	var yellow := _mat(Color(0.65, 0.34, 0.055), Color(1.0, 0.42, 0.035), 1.8, 0.25)
	var dark_metal := _mat(Color(0.018, 0.027, 0.04), Color(0.015, 0.045, 0.065), 0.3, 0.85)
	_box(self, Vector3(0, -0.55, 0), Vector3(ARENA_SIZE, 1.0, ARENA_SIZE), ground_mat)
	# Broad dark central plaza / road crossing.
	_box(self, Vector3(0, -0.025, 0), Vector3(ARENA_SIZE, 0.055, 9.0), asphalt, false)
	_box(self, Vector3(0, -0.02, 0), Vector3(9.5, 0.06, ARENA_SIZE), asphalt, false)
	# Modular pavement slabs with narrow recessed seams.
	for x in range(-21, 22, 3):
		for z in range(-21, 22, 3):
			if absf(x) < 5.0 or absf(z) < 4.5:
				continue
			var tile_mat: Material = tile_a if (int((x + 21) / 3) + int((z + 21) / 3)) % 2 == 0 else tile_b
			_box(self, Vector3(float(x), 0.012, float(z)), Vector3(2.92, 0.035, 2.92), tile_mat, false)
	# Inlaid luminous route markings.
	for i in range(-20, 21, 4):
		_box(self, Vector3(0, 0.045, float(i)), Vector3(0.075, 0.025, 1.55), cyan, false)
		_box(self, Vector3(float(i), 0.045, 0), Vector3(1.55, 0.025, 0.075), pink, false)
	# Long drainage channels and metallic utility plates.
	for z in [-8.0, 8.0]:
		_box(self, Vector3(0, 0.055, z), Vector3(ARENA_SIZE - 3.0, 0.035, 0.12), dark_metal, false)
	for x in [-8.0, 8.0]:
		_box(self, Vector3(x, 0.056, 0), Vector3(0.12, 0.035, ARENA_SIZE - 3.0), dark_metal, false)
	for i in range(18):
		var px := rng.randf_range(-20.0, 20.0)
		var pz := rng.randf_range(-20.0, 20.0)
		if absf(px) < 5.5 or absf(pz) < 5.0:
			continue
		var puddle := _box(self, Vector3(px, 0.043, pz), Vector3(rng.randf_range(0.5, 1.8), 0.012, rng.randf_range(0.35, 1.1)), _mat(Color(0.025, 0.12, 0.16, 0.72), Color(0.0, 0.12, 0.18), 0.65, 0.9), false)
		puddle.rotation_degrees.y = rng.randf_range(-35.0, 35.0)
	# Dark perimeter architecture with lit windows and sign bands.
	var building_mats := [
		_mat(Color(0.035, 0.05, 0.075), Color(0.015, 0.05, 0.09), 0.45, 0.72),
		_mat(Color(0.075, 0.028, 0.065), Color(0.12, 0.008, 0.055), 0.45, 0.62),
		_mat(Color(0.025, 0.065, 0.075), Color(0.0, 0.11, 0.15), 0.5, 0.7)
	]
	for x in [-18.0, -12.0, 12.0, 18.0]:
		for z in [-18.0, -12.0, 12.0, 18.0]:
			var h := rng.randf_range(6.5, 11.5)
			var w := rng.randf_range(4.0, 5.5)
			var d := rng.randf_range(4.0, 5.5)
			_box(self, Vector3(x, h * 0.5 - 0.08, z), Vector3(w, h, d), building_mats[rng.randi_range(0, 2)])
			for floor_index in range(1, 4):
				var wy := float(floor_index) * 2.0
				_box(self, Vector3(x, wy, z - d * 0.5 - 0.045), Vector3(w * 0.68, 0.52, 0.055), cyan if floor_index % 2 == 0 else pink, false)
			_box(self, Vector3(x, h - 0.18, z), Vector3(w + 0.18, 0.12, d + 0.18), yellow, false)
	# Red-leaf ornamental trees in heavy metal planters.
	for p in [Vector3(-17, 0, -7), Vector3(-16, 0, 8), Vector3(16, 0, -8), Vector3(17, 0, 7), Vector3(-8, 0, -18), Vector3(8, 0, 18)]:
		_make_tree(p)
	# Neon vending kiosks and large illuminated ad panels on the plaza edges.
	_make_vending_kiosk(Vector3(17.5, 0.0, 0.0), cyan, pink)
	_make_vending_kiosk(Vector3(-17.5, 0.0, 1.5), pink, cyan)
	_make_billboard(Vector3(-12.0, 2.0, -9.0), pink, 2.2, 3.5)
	_make_billboard(Vector3(12.0, 2.0, 9.0), cyan, 2.2, 3.5)
	# Street lamps, bollards, benches and scattered debris.
	for p in [Vector3(-9, 0, -13), Vector3(9, 0, -13), Vector3(-9, 0, 13), Vector3(9, 0, 13)]:
		_make_street_lamp(p, cyan if p.x < 0 else pink)
	for i in range(22):
		var px := rng.randf_range(-19.0, 19.0)
		var pz := rng.randf_range(-19.0, 19.0)
		if absf(px) < 5.5 or absf(pz) < 5.0:
			continue
		var debris_size := Vector3(rng.randf_range(0.12, 0.45), 0.07, rng.randf_range(0.12, 0.4))
		var debris := _box(self, Vector3(px, 0.12, pz), debris_size, dark_metal, false)
		debris.rotation_degrees.y = rng.randf_range(0.0, 180.0)
	# Arena boundary barriers.
	for p in [Vector3(0, 1.2, -23), Vector3(0, 1.2, 23), Vector3(-23, 1.2, 0), Vector3(23, 1.2, 0)]:
		var size := Vector3(46, 2.4, 0.5) if p.z != 0 else Vector3(0.5, 2.4, 46)
		_box(self, p, size, building_mats[0])

func _make_tree(pos: Vector3) -> void:
	var planter := _mat(Color(0.025, 0.04, 0.055), Color(0.0, 0.07, 0.09), 0.45, 0.85)
	var trunk_mat := _mat(Color(0.12, 0.065, 0.045), Color(0.08, 0.015, 0.01), 0.2, 0.35)
	var leaf_mat := _mat(Color(0.42, 0.025, 0.09), Color(0.55, 0.008, 0.035), 0.85, 0.15)
	_box(self, pos + Vector3(0, 0.28, 0), Vector3(2.3, 0.55, 2.3), planter)
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.13
	trunk_mesh.bottom_radius = 0.22
	trunk_mesh.height = 2.5
	trunk.mesh = trunk_mesh
	trunk.material_override = trunk_mat
	trunk.position = pos + Vector3(0, 1.75, 0)
	add_child(trunk)
	for i in range(13):
		var crown := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		var radius := rng.randf_range(0.48, 0.9)
		sphere.radius = radius
		sphere.height = radius * 1.8
		crown.mesh = sphere
		crown.material_override = leaf_mat
		crown.position = pos + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(2.2, 3.8), rng.randf_range(-1.0, 1.0))
		crown.scale = Vector3(1.0, 0.72, 1.0)
		add_child(crown)

func _make_vending_kiosk(pos: Vector3, glow_a: Material, glow_b: Material) -> void:
	var shell := _mat(Color(0.018, 0.035, 0.055), Color(0.0, 0.06, 0.09), 0.45, 0.8)
	_box(self, pos + Vector3(0, 1.15, 0), Vector3(2.4, 2.3, 1.2), shell)
	_box(self, pos + Vector3(0, 1.3, -0.62), Vector3(1.75, 1.35, 0.055), glow_a, false)
	_box(self, pos + Vector3(0, 2.12, -0.65), Vector3(2.0, 0.12, 0.08), glow_b, false)
	for i in range(4):
		_box(self, pos + Vector3(-0.58 + float(i) * 0.38, 1.25, -0.67), Vector3(0.16, 0.65, 0.045), glow_b if i % 2 == 0 else glow_a, false)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 1.4, -1.0)
	light.light_color = Color(0.0, 0.8, 1.0) if glow_a == glow_b else Color(0.0, 0.8, 1.0)
	light.light_energy = 2.2
	light.omni_range = 6.5
	add_child(light)

func _make_billboard(pos: Vector3, glow: Material, width: float, height: float) -> void:
	var frame := _mat(Color(0.025, 0.035, 0.05), Color(0.025, 0.04, 0.06), 0.35, 0.8)
	_box(self, pos, Vector3(width + 0.3, height + 0.3, 0.28), frame, false)
	_box(self, pos + Vector3(0, 0, -0.16), Vector3(width, height, 0.035), glow, false)
	_box(self, pos + Vector3(0, -height * 0.5 - 0.5, 0), Vector3(0.16, 1.0, 0.16), frame)

func _make_street_lamp(pos: Vector3, glow: Material) -> void:
	var metal := _mat(Color(0.025, 0.04, 0.055), Color(0.01, 0.025, 0.04), 0.25, 0.9)
	_box(self, pos + Vector3(0, 2.0, 0), Vector3(0.16, 4.0, 0.16), metal)
	_box(self, pos + Vector3(0, 4.0, -0.42), Vector3(0.85, 0.12, 0.28), glow, false)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 3.8, -0.42)
	light.light_color = Color(0.0, 0.72, 1.0)
	light.light_energy = 1.4
	light.omni_range = 5.5
	add_child(light)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0, 0.2, 0)
	player.floor_snap_length = 0.35
	add_child(player)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.48
	capsule.height = 1.9
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.95
	player.add_child(collision)
	var armor := _mat(Color(0.07, 0.11, 0.16), Color(0.0, 0.25, 0.32), 0.5, 0.75)
	var glow := _mat(Color(0.0, 0.75, 0.9), Color(0.0, 0.9, 1.0), 3.0, 0.35)
	var dark := _mat(Color(0.018, 0.025, 0.04), Color(0.02, 0.08, 0.12), 0.5, 0.65)
	if not _attach_glb_model(player, "res://assets/models/player/cyberpunk_man.glb", 1.0):
		_make_capsule_part(player, Vector3(0, 1.05, 0), 0.42, 0.78, armor)
		_make_sphere_part(player, Vector3(0, 1.83, 0), 0.29, dark)
		_make_box_part(player, Vector3(0, 1.86, -0.245), Vector3(0.36, 0.1, 0.08), glow)
		_make_box_part(player, Vector3(-0.49, 1.15, 0), Vector3(0.22, 0.5, 0.25), dark)
		_make_box_part(player, Vector3(0.49, 1.15, 0), Vector3(0.22, 0.5, 0.25), dark)
		_make_box_part(player, Vector3(0, 0.42, 0), Vector3(0.65, 0.24, 0.38), dark)
		_make_box_part(player, Vector3(0, 1.35, -0.42), Vector3(0.12, 0.13, 0.65), glow)
	player.add_to_group("player")

func _attach_glb_model(parent: Node3D, model_path: String, model_scale: float = 1.0) -> bool:
	if not ResourceLoader.exists(model_path):
		return false
	var packed_scene := load(model_path) as PackedScene
	if packed_scene == null:
		push_warning("NEON FALL: GLB could not be imported as PackedScene: " + model_path)
		return false
	var instance := packed_scene.instantiate()
	if not (instance is Node3D):
		push_warning("NEON FALL: GLB root is not Node3D: " + model_path)
		instance.queue_free()
		return false
	var model_root := instance as Node3D
	model_root.name = "Imported3DModel"
	model_root.scale = Vector3.ONE * model_scale
	parent.add_child(model_root)
	return true

func _make_box_part(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	parent.add_child(node)

func _make_sphere_part(parent: Node3D, pos: Vector3, radius: float, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	parent.add_child(node)

func _make_capsule_part(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	parent.add_child(node)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "IsoCamera"
	camera.position = Vector3(0, camera_zoom, camera_zoom * 0.78)
	camera.rotation_degrees = Vector3(-48, 0, 0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = camera_zoom
	camera.current = true
	add_child(camera)

func _update_camera(delta: float) -> void:
	var target := player.global_position + Vector3(0, 0.0, 0)
	camera.global_position = camera.global_position.lerp(target + Vector3(0, camera_zoom, camera_zoom * 0.78), minf(1.0, delta * 5.5))
	camera.look_at(target, Vector3.UP)
	camera.size = camera_zoom

func _mouse_ground_position() -> Vector3:
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	var plane := Plane(Vector3.UP, 0.0)
	var hit = plane.intersects_ray(origin, direction)
	if hit == null:
		return player.global_position + Vector3.FORWARD * 5.0
	return hit

func _update_player(delta: float) -> void:
	var input_dir := Vector2(
		(1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0),
		(1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0)
	)
	var direction := Vector3(input_dir.x, 0, input_dir.y)
	if direction.length() > 1.0:
		direction = direction.normalized()
	var speed := DASH_SPEED if dash_timer > 0.0 else PLAYER_SPEED
	player.velocity.x = direction.x * speed
	player.velocity.z = direction.z * speed
	player.velocity.y -= 24.0 * delta
	player.move_and_slide()
	var target := _mouse_ground_position()
	var look := target - player.global_position
	look.y = 0
	if look.length_squared() > 0.05:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-look.x, -look.z), minf(1.0, delta * 18.0))
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and fire_timer <= 0.0 and not reloading:
		_shoot()
	if player.global_position.y < -8.0:
		player.global_position = Vector3.ZERO
		player.velocity = Vector3.ZERO

func _shoot() -> void:
	if ammo <= 0:
		_reload()
		return
	ammo -= 1
	fire_timer = 0.105
	var target := _mouse_ground_position()
	var start := player.global_position + Vector3(0, 1.25, 0) - player.global_basis.z * 0.65
	var direction := target - start
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		direction = -player.global_basis.z
	direction = direction.normalized()
	var mesh := SphereMesh.new()
	mesh.radius = 0.105
	mesh.height = 0.21
	var bullet := MeshInstance3D.new()
	bullet.mesh = mesh
	bullet.material_override = _mat(Color(0.1, 0.9, 1.0), Color(0.0, 0.9, 1.0), 4.0)
	bullet.global_position = start
	add_child(bullet)
	bullets.append({"node": bullet, "velocity": direction * BULLET_SPEED, "life": 1.3, "damage": 22.0})
	_spawn_flash(start, Color(0.0, 0.8, 1.0), 0.12)

func _update_bullets(delta: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		var node: Node3D = b.node
		b.life -= delta
		node.position += b.velocity * delta
		var removed: bool = float(b.life) <= 0.0
		for enemy in enemies:
			if is_instance_valid(enemy) and node.global_position.distance_to(enemy.global_position + Vector3.UP * 0.8) < 0.95:
				_damage_enemy(enemy, float(b.damage))
				removed = true
				break
		if removed:
			node.queue_free()
			bullets.remove_at(i)
		else:
			bullets[i] = b

func _spawn_enemy(pos: Vector3, elite := false) -> void:
	var enemy := CharacterBody3D.new()
	enemy.name = "EliteRaider" if elite else "StreetRaider"
	enemy.position = pos
	enemy.floor_snap_length = 0.3
	add_child(enemy)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.48 if not elite else 0.58
	shape.height = 1.7 if not elite else 2.0
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.9
	enemy.add_child(collision)
	var armor := _mat(Color(0.24, 0.035, 0.08) if not elite else Color(0.18, 0.04, 0.26), Color(0.9, 0.015, 0.08) if not elite else Color(0.55, 0.0, 1.0), 1.6 if not elite else 2.5, 0.65)
	var enemy_model_path := "res://assets/models/enemies/black_humanoid_robot.glb" if elite else "res://assets/models/enemies/green_humanoid_robot.glb"
	if not _attach_glb_model(enemy, enemy_model_path, 1.0):
		_make_capsule_part(enemy, Vector3(0, 1.0, 0), 0.42 if not elite else 0.52, 0.82, armor)
		_make_sphere_part(enemy, Vector3(0, 1.72, 0), 0.26, armor)
		_make_box_part(enemy, Vector3(0, 1.74, -0.23), Vector3(0.31, 0.09, 0.07), _mat(Color(1, 0.05, 0.08), Color(1, 0.0, 0.03), 3.0))
	enemy.set_meta("hp", 55.0 if not elite else 180.0)
	enemy.set_meta("max_hp", 55.0 if not elite else 180.0)
	enemy.set_meta("elite", elite)
	enemy.set_meta("attack_timer", rng.randf_range(0.3, 1.2))
	var hp_bar := Label3D.new()
	hp_bar.name = "HealthBar"
	hp_bar.position = Vector3(0, 2.35, 0)
	hp_bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_bar.font_size = 32
	hp_bar.pixel_size = 0.006
	hp_bar.modulate = Color(1.0, 0.22, 0.28)
	hp_bar.text = "HP %d/%d" % [int(enemy.get_meta("hp")), int(enemy.get_meta("max_hp"))]
	enemy.add_child(hp_bar)
	enemy.set_meta("hp_bar", hp_bar)
	enemy.add_to_group("enemies")
	enemies.append(enemy)

func _spawn_wave() -> void:
	var count := mini(5 + wave * 2, 18)
	for i in range(count):
		var angle := TAU * float(i) / float(count) + rng.randf_range(-0.25, 0.25)
		var radius := rng.randf_range(13.0, 19.0)
		var pos := Vector3(cos(angle) * radius, 0.2, sin(angle) * radius)
		_spawn_enemy(pos, wave >= 2 and i % 5 == 0)
	_show_message("ВОЛНА %d // ЦЕЛЕЙ: %d" % [wave, count])

func _update_enemies(delta: float) -> void:
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var to_player := player.global_position - enemy.global_position
		to_player.y = 0
		var distance := to_player.length()
		if distance > 1.65:
			var dir := to_player.normalized()
			enemy.velocity.x = dir.x * (ENEMY_SPEED * (1.2 if enemy.get_meta("elite") else 1.0))
			enemy.velocity.z = dir.z * (ENEMY_SPEED * (1.2 if enemy.get_meta("elite") else 1.0))
			enemy.rotation.y = atan2(-dir.x, -dir.z)
		else:
			enemy.velocity.x = 0
			enemy.velocity.z = 0
			var attack_timer := float(enemy.get_meta("attack_timer")) - delta
			if attack_timer <= 0.0:
				player_hp -= 8.0 if enemy.get_meta("elite") else 5.0
				attack_timer = 1.1 if enemy.get_meta("elite") else 1.4
				_spawn_flash(player.global_position + Vector3.UP, Color(1.0, 0.05, 0.1), 0.18)
				if player_hp <= 0.0:
					_player_die()
			enemy.set_meta("attack_timer", attack_timer)
		enemy.velocity.y -= 24.0 * delta
		enemy.move_and_slide()
	if enemies.is_empty() and not game_over:
		wave += 1
		_spawn_wave()

func _damage_enemy(enemy: CharacterBody3D, amount: float) -> void:
	if not is_instance_valid(enemy):
		return
	var hp := float(enemy.get_meta("hp")) - (amount + bonus_damage)
	enemy.set_meta("hp", hp)
	var hp_bar: Label3D = enemy.get_meta("hp_bar")
	if is_instance_valid(hp_bar):
		hp_bar.text = "HP %d/%d" % [int(maxf(0.0, hp)), int(enemy.get_meta("max_hp"))]
		hp_bar.modulate = Color(1.0, 0.18, 0.25) if hp / float(enemy.get_meta("max_hp")) < 0.3 else Color(1.0, 0.65, 0.25)
	_spawn_flash(enemy.global_position + Vector3.UP, Color(1.0, 0.12, 0.3), 0.1)
	if hp <= 0.0:
		var elite := bool(enemy.get_meta("elite"))
		_spawn_flash(enemy.global_position + Vector3.UP, Color(0.7, 0.1, 1.0) if elite else Color(1.0, 0.1, 0.2), 0.4)
		enemy.queue_free()
		enemies.erase(enemy)
		kills += 1
		xp += 35 if elite else 15
		if rng.randf() < (0.32 + loot_bonus):
			_drop_loot(enemy.global_position, elite)
		if xp >= level * 100:
			xp -= level * 100
			level += 1
			skill_points += 1
			player_hp = minf(100.0 + bonus_max_hp, player_hp + 20.0)
			player_energy = 100.0
			_show_message("УРОВЕНЬ ПОВЫШЕН // LVL %d // +1 ОЧКО НАВЫКА (P)" % level)
		else:
			_show_message("ЦЕЛЬ УСТРАНЕНА // +XP")
	else:
		_show_message("ПОПАДАНИЕ")

func _dash() -> void:
	if dash_cooldown > 0.0:
		return
	dash_timer = 0.22
	dash_cooldown = 1.1
	var dir := Vector3(
		(1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0),
		0,
		(1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0)
	)
	if dir.length_squared() < 0.05:
		dir = -player.global_basis.z
	dir = dir.normalized()
	player.velocity.x = dir.x * DASH_SPEED
	player.velocity.z = dir.z * DASH_SPEED
	_spawn_flash(player.global_position + Vector3.UP, Color(0.0, 0.8, 1.0), 0.22)

func _emp() -> void:
	if emp_cooldown > 0.0 or player_energy < 35.0:
		_show_message("EMP НЕ ГОТОВ")
		return
	player_energy -= 35.0
	emp_cooldown = 5.0
	_spawn_flash(player.global_position + Vector3.UP, Color(0.1, 0.65, 1.0), 0.75)
	for enemy in enemies.duplicate():
		if is_instance_valid(enemy) and enemy.global_position.distance_to(player.global_position) < 9.0:
			_damage_enemy(enemy, 65.0)
	_show_message("ЭМИ-ИМПУЛЬС // РАДИУС 9М")

func _reload() -> void:
	if reloading or ammo >= 30 or reserve_ammo <= 0:
		return
	reloading = true
	reload_timer = 1.25
	_show_message("ПЕРЕЗАРЯДКА")

func _update_timers(delta: float) -> void:
	fire_timer = maxf(0.0, fire_timer - delta)
	dash_timer = maxf(0.0, dash_timer - delta)
	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	emp_cooldown = maxf(0.0, emp_cooldown - delta)
	player_energy = minf(100.0, player_energy + 5.0 * delta)
	if reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			var needed := 30 - ammo
			var loaded := mini(needed, reserve_ammo)
			ammo += loaded
			reserve_ammo -= loaded
			reloading = false
			_show_message("МАГАЗИН ПЕРЕЗАРЯЖЕН")

func _spawn_flash(pos: Vector3, color: Color, duration: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = 2.5
	light.omni_range = 4.5
	add_child(light)
	effects.append({"node": light, "life": duration, "max": duration})

func _update_effects(delta: float) -> void:
	for i in range(effects.size() - 1, -1, -1):
		var e: Dictionary = effects[i]
		e.life -= delta
		if e.life <= 0.0:
			e.node.queue_free()
			effects.remove_at(i)
		else:
			e.node.light_energy = 2.5 * float(e.life) / float(e.max)

func _interact() -> void:
	_show_message("НЕТ ДОСТУПНЫХ ОБЪЕКТОВ")

func _player_die() -> void:
	game_over = true
	paused = true
	overlay.visible = true
	overlay_label.text = "СИГНАЛ ПОТЕРЯН\n\nОПЕРАТОР УСТРАНЁН\nУБИЙСТВ: %d\n\nНажми F6 для перезапуска сцены" % kills

func _show_message(text_value: String) -> void:
	message = text_value
	message_timer = 2.2

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(root)
	var top := PanelContainer.new()
	top.position = Vector2(22, 18)
	top.custom_minimum_size = Vector2(360, 92)
	root.add_child(top)
	var box := VBoxContainer.new()
	top.add_child(box)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 17)
	hud_label.add_theme_color_override("font_color", Color(0.2, 0.9, 1.0))
	box.add_child(hud_label)
	stats_label = Label.new()
	stats_label.add_theme_font_size_override("font_size", 14)
	stats_label.add_theme_color_override("font_color", Color(0.78, 0.88, 1.0))
	box.add_child(stats_label)
	var right := PanelContainer.new()
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.offset_left = -250
	right.offset_right = -20
	right.offset_top = 18
	right.offset_bottom = 140
	root.add_child(right)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", Color(0.3, 0.9, 1.0))
	right.add_child(status_label)
	var bottom := Label.new()
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = 22
	bottom.offset_top = -54
	bottom.offset_right = 900
	bottom.offset_bottom = -18
	bottom.add_theme_font_size_override("font_size", 14)
	bottom.add_theme_color_override("font_color", Color(0.65, 0.82, 0.92))
	bottom.text = "WASD ДВИЖЕНИЕ   ЛКМ ОГОНЬ   R ПЕРЕЗАРЯДКА   SPACE РЫВОК   E EMP   I ИНВЕНТАРЬ   P ДЕРЕВО НАВЫКОВ   TAB КАРТА   ESC ПАУЗА"
	root.add_child(bottom)
	overlay = ColorRect.new()
	overlay.color = Color(0.015, 0.025, 0.055, 0.94)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	root.add_child(overlay)
	overlay_label = Label.new()
	overlay_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	overlay_label.position = Vector2(-270, -130)
	overlay_label.size = Vector2(540, 260)
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overlay_label.add_theme_font_size_override("font_size", 22)
	overlay_label.add_theme_color_override("font_color", Color(0.2, 0.9, 1.0))
	overlay.add_child(overlay_label)

func _update_hud() -> void:
	if hud_label == null:
		return
	hud_label.text = "NEON FALL  //  OPERATOR 07\nHP  %d/%d    ENERGY  %d/100" % [int(maxf(0, player_hp)), int(100.0 + bonus_max_hp), int(player_energy)]
	stats_label.text = "LVL %d   XP %d/%d   KILLS %d   WAVE %d" % [level, xp, level * 100, kills, wave]
	var reload_text := "  RELOADING" if reloading else ""
	status_label.text = "AMMO  %02d / %03d%s\nDASH  %s    EMP  %s\nHOSTILES  %d" % [ammo, reserve_ammo, reload_text, _cooldown_text(dash_cooldown), _cooldown_text(emp_cooldown), enemies.size()]
	if message_timer > 0.0 and not inventory_open and not map_open:
		# Message remains in title line to avoid extra UI nodes.
		hud_label.text = "NEON FALL  //  " + message + "\nHP %d   ENERGY %d" % [int(maxf(0, player_hp)), int(player_energy)]

func _cooldown_text(value: float) -> String:
	return "READY" if value <= 0.0 else "%.1fs" % value

func _refresh_overlay() -> void:
	overlay.visible = inventory_open or map_open
	if inventory_open:
		overlay_label.text = "КИБЕРНЕТИЧЕСКИЙ ИНТЕРФЕЙС\n\nОПЕРАТОР: CYBER SOLDIER\nУРОВЕНЬ: %d\n\nОРУЖИЕ: %s\nБРОНЯ: %s\nИМПЛАНТ: %s\nМАГАЗИН: %d / %d\n\nСЛОТЫ: ОРУЖИЕ / БРОНЯ / ИМПЛАНТ\nПОДБРАННЫЕ ПРЕДМЕТЫ: %d\n1-4 ЭКИПИРОВАТЬ • 5 АПТЕЧКА\n\n%s" % [level, equipped["weapon"], equipped["armor"], equipped["implant"], ammo, reserve_ammo, inventory_items.size(), _inventory_text()]
	elif map_open:
		overlay_label.text = "NEON DISTRICT // SECTOR 07\n\nГОЛУБОЙ ТРЕУГОЛЬНИК — ОПЕРАТОР\nКРАСНЫЕ МАРКЕРЫ — ВРАГИ\nФИОЛЕТОВЫЕ — ЭЛИТА\n\nКООРДИНАТЫ: X %.1f  Z %.1f\nОБНАРУЖЕНО ЦЕЛЕЙ: %d\n\nКАРТА СЕКТОРА: ТЕСТОВАЯ ЗОНА" % [player.position.x, player.position.z, enemies.size()]
	elif game_over:
		overlay_label.text = "СИГНАЛ ПОТЕРЯН"

func _drop_loot(pos: Vector3, elite: bool) -> void:
	var roll := rng.randf()
	var kind := "medkit" if roll < 0.28 else ("weapon" if roll < 0.55 else ("armor" if roll < 0.78 else "implant"))
	var names := {"medkit": "FIELD MEDKIT", "weapon": "RAIL PISTOL" if elite else "BURST SMG", "armor": "REINFORCED VEST", "implant": "OPTIC OVERCLOCK"}
	var item := {"type": kind, "name": names[kind], "value": 45 if kind == "medkit" else (12 if kind == "weapon" else (25 if kind == "armor" else 8))}
	if kind == "medkit":
		item["name"] = "FIELD MEDKIT"
	var pickup := Node3D.new()
	pickup.position = pos + Vector3(0, 0.35, 0)
	var mesh := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = 0.28
	shape.height = 0.56
	mesh.mesh = shape
	var color := Color(0.1, 1.0, 0.35) if kind == "medkit" else (Color(0.1, 0.8, 1.0) if kind == "weapon" else (Color(0.95, 0.65, 0.12) if kind == "armor" else Color(0.7, 0.2, 1.0)))
	mesh.material_override = _mat(color, color, 2.0)
	pickup.add_child(mesh)
	var label := Label3D.new()
	label.text = item["name"]
	label.position.y = 0.55
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 24
	pickup.add_child(label)
	add_child(pickup)
	pickups.append(pickup)
	pickup.set_meta("item", item)

func _update_pickups(delta: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var p := pickups[i]
		if not is_instance_valid(p):
			pickups.remove_at(i)
			continue
		p.rotate_y(delta * 1.4)
		if p.global_position.distance_to(player.global_position) < 1.65:
			var item: Dictionary = p.get_meta("item")
			if item["type"] == "medkit":
				inventory_items.append(item)
				_show_message("АПТЕЧКА ПОДОБРАНА // I → 5")
			else:
				inventory_items.append(item)
				_show_message("ЛУТ: %s // I → ЭКИПИРОВАТЬ" % item["name"])
			p.queue_free()
			pickups.remove_at(i)
			_refresh_overlay()

func _inventory_text() -> String:
	if inventory_items.is_empty():
		return "ИНВЕНТАРЬ ПУСТ"
	var lines := PackedStringArray()
	for i in range(mini(inventory_items.size(), 12)):
		var item: Dictionary = inventory_items[i]
		lines.append("%d. %s [%s]" % [i + 1, item["name"], item["type"].to_upper()])
	return "\n".join(lines)

func _equip_inventory_item(index: int) -> void:
	if index < 0 or index >= inventory_items.size():
		return
	var item: Dictionary = inventory_items[index]
	var kind: String = item["type"]
	if kind == "medkit":
		_use_medkit()
		return
	equipped[kind] = item["name"]
	if kind == "weapon":
		bonus_damage = float(item["value"])
	elif kind == "armor":
		bonus_max_hp = float(item["value"])
		player_hp = minf(player_hp, 100.0 + bonus_max_hp)
	elif kind == "implant":
		bonus_emp = float(item["value"])
	inventory_items.remove_at(index)
	_show_message("ЭКИПИРОВАНО: %s" % item["name"])
	_refresh_overlay()

func _use_medkit() -> void:
	for i in range(inventory_items.size()):
		if inventory_items[i]["type"] == "medkit":
			player_hp = minf(100.0 + bonus_max_hp, player_hp + float(inventory_items[i]["value"]))
			inventory_items.remove_at(i)
			_show_message("АПТЕЧКА ИСПОЛЬЗОВАНА")
			_refresh_overlay()
			return
	_show_message("НЕТ АПТЕЧЕК")

func _show_skill_tree() -> void:
	inventory_open = false
	map_open = false
	overlay.visible = true
	overlay_label.text = "ДЕРЕВО ПРОКАЧКИ // ОЧКИ: %d\n\n1 — BALLISTIC CORE: +8 УРОНА (РАНГ %d)\n2 — SUBDERMAL: +20 MAX HP (РАНГ %d)\n3 — EMP CAPACITOR: +10 EMP DAMAGE (РАНГ %d)\n4 — SCAVENGER: +10%% ШАНС ЛУТА (РАНГ %d)\n\nНАЖМИ 1-4, ЧТОБЫ ПОКУПАТЬ УЛУЧШЕНИЯ\nI — ИНВЕНТАРЬ • P — ЗАКРЫТЬ" % [skill_points, skill_ranks.damage, skill_ranks.vitality, skill_ranks.tech, skill_ranks.loot]

func _buy_skill(index: int) -> void:
	if skill_points <= 0:
		_show_message("НЕТ ОЧКОВ НАВЫКА")
		return
	skill_points -= 1
	match index:
		1:
			skill_ranks.damage += 1
			bonus_damage += 8.0
		2:
			skill_ranks.vitality += 1
			bonus_max_hp += 20.0
			player_hp += 20.0
		3:
			skill_ranks.tech += 1
			bonus_emp += 10.0
		4:
			skill_ranks.loot += 1
			loot_bonus += 0.1
	_show_skill_tree()
	_show_message("НАВЫК УЛУЧШЕН")

