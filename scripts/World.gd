extends Node3D

const SPEED := 5.5
const RUN_SPEED := 8.0
const JUMP := 6.2
const GRAVITY := 19.0
const SAMPLE_RATE := 22050

var player: CharacterBody3D
var course_id := "FOUNDATION"
var camera: Camera3D
var player_model: MeshInstance3D
var hand_left: MeshInstance3D
var hand_right: MeshInstance3D
var hud: CanvasLayer
var progress_label: Label
var clock_label: Label
var notice: Label
var markers: Array[Node3D] = []
var checkpoint_positions: Array[Vector3] = []
var split_times: Array[float] = []
var move_input := Vector2.ZERO
var stick_input := Vector2.ZERO
var move_holds := {"forward": false, "back": false, "left": false, "right": false}
var look_id := -1
var last_touch := Vector2.ZERO
var look_delta := Vector2.ZERO
var jump_queued := false
var running := false
var elapsed := 0.0
var last_split_elapsed := 0.0
var started := false
var paused := false
var completed := false
var current_checkpoint := 0
var pause_ui: Control
var look_sensitivity := 1.0
var configured_quality := "MEDIUM"
var configured_fov := 80.0
var camera_bob_clock := 0.0
var notice_time := 0.0
var sound_player: AudioStreamPlayer
var cosmetic_tint := Color("#d6e0ec")
var sound_enabled := true
var camera_bob_enabled := true

func _ready() -> void:
	var course_cfg := ConfigFile.new()
	if course_cfg.load("user://countermobile.cfg") == OK:
		course_id = str(course_cfg.get_value("gameplay", "course", "FOUNDATION"))
	_create_environment()
	_create_course()
	_create_player()
	_create_sound_player()
	_load_game_options()
	_create_hud()
	_update_progress()
	_set_notice("MOVE TO BEGIN  •  TOUCH THE RED BEACONS", 4.0)

func _physics_process(delta: float) -> void:
	if paused or completed:
		return

	if started:
		elapsed += delta
		clock_label.text = "TIME  " + _time_string(elapsed)

	var axis := move_input
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		axis.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		axis.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		axis.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		axis.x += 1.0
	axis = axis.normalized()

	var moving := axis.length_squared() > 0.001
	if moving:
		started = true

	var forward := -player.global_transform.basis.z
	var right := player.global_transform.basis.x
	var direction := (right * axis.x + forward * -axis.y).normalized()
	var speed := RUN_SPEED if running or Input.is_key_pressed(KEY_SHIFT) else SPEED
	player.velocity.x = direction.x * speed
	player.velocity.z = direction.z * speed

	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif jump_queued or Input.is_key_pressed(KEY_SPACE):
		player.velocity.y = JUMP
		started = true
		_play_tone(520.0, 0.08, 0.12)
	jump_queued = false

	player.move_and_slide()

	if player.global_position.y < -7.0:
		_respawn()

	_update_viewmodel(delta, moving)
	_check_beacons()

func _process(delta: float) -> void:
	if look_delta.length_squared() > 0.0 and not paused and not completed:
		player.rotate_y(-look_delta.x * 0.004 * look_sensitivity)
		camera.rotate_x(-look_delta.y * 0.004 * look_sensitivity)
		camera.rotation.x = clampf(camera.rotation.x, -1.15, 1.15)
		look_delta = Vector2.ZERO

	if notice_time > 0.0:
		notice_time = maxf(0.0, notice_time - delta)
		if notice_time == 0.0 and is_instance_valid(notice) and not completed:
			notice.text = ""

	camera_bob_clock += delta
	for marker in markers:
		if is_instance_valid(marker):
			marker.rotation.y += delta * 1.15
			var orb := marker.get_node_or_null("Orb") as MeshInstance3D
			if orb:
				var pulse := 1.0 + sin(camera_bob_clock * 3.0 + marker.position.z) * 0.07
				orb.scale = Vector3.ONE * pulse

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x > get_viewport().size.x * 0.43:
			look_id = event.index
			last_touch = event.position
		elif not event.pressed and event.index == look_id:
			look_id = -1
	elif event is InputEventScreenDrag and event.index == look_id:
		look_delta += event.position - last_touch
		last_touch = event.position
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		look_delta += event.relative
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_toggle_pause()

func _create_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#101a29")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#91a9c6")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "ArenaSun"
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = configured_quality != "LOW"
	add_child(sun)

func _create_course() -> void:
	_box("Lower visual floor", Vector3(0, -10.0, -10), Vector3(42, 1, 65), Color("#172538"))
	_box("Start deck", Vector3(0, 0, 5), Vector3(9, 0.5, 9), Color("#34465c"))

	var route: Array = _course_route()

	for i in range(route.size()):
		var point: Vector3 = route[i][0]
		var size: Vector3 = route[i][1]
		_box("Platform %02d" % (i + 1), point, size, Color("#344b64"))
		checkpoint_positions.append(point + Vector3(0, 1.5, 0))
		_add_beacon(point + Vector3(0, 1.2, 0))
		_add_checkpoint_label(i + 1, point + Vector3(0, 2.0, 0))

	# Perimeter rails and repeated architectural details make the route easier to read.
	_box("Left boundary", Vector3(-19, 1, -10), Vector3(1, 4, 65), Color("#17283a"))
	_box("Right boundary", Vector3(19, 1, -10), Vector3(1, 4, 65), Color("#17283a"))
	_box("Rear boundary", Vector3(0, 1, 22), Vector3(39, 4, 1), Color("#17283a"))

	for i in range(12):
		var pillar := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.3
		mesh.bottom_radius = 0.48
		mesh.height = 3.5
		pillar.mesh = mesh
		pillar.position = Vector3(-14 + float(i % 6) * 5.5, 1.75, -12 + float(int(i / 6)) * 18)
		pillar.material_override = _material(Color("#263d56"))
		add_child(pillar)

	for i in range(6):
		var light := OmniLight3D.new()
		light.light_color = Color("#ef4052")
		light.light_energy = 0.45
		light.omni_range = 7.0
		light.position = Vector3(-12 + i * 4.8, 2.5, -4 - i * 4.0)
		add_child(light)

	# Lane markings on the start and selected route's finish deck.
	_box("Start stripe A", Vector3(-2.8, 0.27, 5), Vector3(0.08, 0.025, 6), Color("#ef4052"))
	_box("Start stripe B", Vector3(2.8, 0.27, 5), Vector3(0.08, 0.025, 6), Color("#ef4052"))
	var finish_point: Vector3 = route[route.size() - 1][0]
	_box("Finish stripe A", finish_point + Vector3(-1.6, 0.27, 0), Vector3(0.08, 0.025, 3.8), Color("#ef4052"))
	_box("Finish stripe B", finish_point + Vector3(1.6, 0.27, 0), Vector3(0.08, 0.025, 3.8), Color("#ef4052"))

	_add_gate("START", Vector3(0, 0.25, 0.5), 8.2, 4.0, Color("#ef4052"))
	_add_gate("FINISH", finish_point + Vector3(0, 0.25, 0), 4.8, 3.6, Color("#ef4052"))
	_add_skyline()



func _add_gate(gate_name: String, floor_center: Vector3, width: float, height: float, tint: Color) -> void:
	var post_width := 0.32
	_box(gate_name + " gate left", floor_center + Vector3(-width * 0.5, height * 0.5, 0), Vector3(post_width, height, post_width), tint.darkened(0.12))
	_box(gate_name + " gate right", floor_center + Vector3(width * 0.5, height * 0.5, 0), Vector3(post_width, height, post_width), tint.darkened(0.12))
	_box(gate_name + " gate beam", floor_center + Vector3(0, height, 0), Vector3(width + post_width, 0.32, post_width), tint)
	_add_arena_sign(gate_name + "  //  " + course_id, floor_center + Vector3(0, height + 0.55, 0), tint)

func _add_arena_sign(text_value: String, pos: Vector3, tint: Color) -> void:
	var sign := Label3D.new()
	sign.text = text_value
	sign.font_size = 48
	sign.pixel_size = 0.005
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = tint.lightened(0.35)
	sign.position = pos
	add_child(sign)

func _add_skyline() -> void:
	var building_colors := [Color("#18283b"), Color("#1c2d43"), Color("#202e43"), Color("#26374d")]
	for i in range(14):
		var side := -1.0 if i % 2 == 0 else 1.0
		var width := 4.2 + float(i % 3) * 0.7
		var height := 7.0 + float(i % 5) * 2.0
		var x := side * (23.0 + float(i % 3) * 4.0)
		var z := 8.0 - float(i) * 5.0
		var tint: Color = building_colors[i % building_colors.size()]
		_decor_box("Skyline block %02d" % i, Vector3(x, height * 0.5 - 1.0, z), Vector3(width, height, 4.0), tint)
		_decor_box("Skyline light %02d" % i, Vector3(x - side * (width * 0.5 + 0.05), height * 0.48 - 1.0, z), Vector3(0.08, height * 0.72, 0.08), Color("#8a344d"))

func _decor_box(label: String, pos: Vector3, dimensions: Vector3, tint: Color) -> void:
	var visual := MeshInstance3D.new()
	visual.name = label
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	visual.mesh = mesh
	visual.position = pos
	visual.material_override = _material(tint)
	add_child(visual)


func _course_route() -> Array:
	match course_id:
		"SKYLINE":
			return [
				[Vector3(0, 0.35, -2), Vector3(4.5, 0.5, 4)],
				[Vector3(-3, 0.95, -6), Vector3(3.0, 0.5, 3)],
				[Vector3(-1, 1.45, -10), Vector3(3.0, 0.5, 3)],
				[Vector3(3, 2.0, -14), Vector3(3.0, 0.5, 3)],
				[Vector3(5, 2.7, -18), Vector3(3.0, 0.5, 3)],
				[Vector3(1, 3.25, -22), Vector3(3.2, 0.5, 3.2)],
				[Vector3(-3, 2.6, -26), Vector3(3.2, 0.5, 3.2)],
				[Vector3(0, 1.9, -30), Vector3(5, 0.5, 5)]
			]
		"TOWER":
			return [
				[Vector3(0, 0.35, -2), Vector3(4.5, 0.5, 4)],
				[Vector3(2, 0.9, -5), Vector3(3.0, 0.5, 3)],
				[Vector3(4, 1.45, -8), Vector3(3.0, 0.5, 3)],
				[Vector3(2, 2.0, -11), Vector3(3.0, 0.5, 3)],
				[Vector3(-1, 2.55, -14), Vector3(3.0, 0.5, 3)],
				[Vector3(-4, 3.1, -17), Vector3(3.0, 0.5, 3)],
				[Vector3(-2, 3.7, -20), Vector3(3.0, 0.5, 3)],
				[Vector3(1, 4.3, -23), Vector3(5, 0.5, 5)]
			]
		_:
			return [
				[Vector3(0, 0.25, -2), Vector3(5, 0.5, 4)],
				[Vector3(-3, 0.9, -6), Vector3(3.2, 0.5, 3)],
				[Vector3(1, 1.5, -10), Vector3(3.2, 0.5, 3)],
				[Vector3(4, 2.1, -14), Vector3(3.2, 0.5, 3)],
				[Vector3(0, 2.8, -18), Vector3(3.5, 0.5, 3.5)],
				[Vector3(-4, 2.1, -22), Vector3(3.5, 0.5, 3.5)],
				[Vector3(0, 1.3, -26), Vector3(4, 0.5, 4)],
				[Vector3(4, 0.6, -30), Vector3(5, 0.5, 5)]
			]


func _create_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Explorer"
	player.position = Vector3(0, 1.2, 7)
	add_child(player)

	var shape_node := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.7
	shape_node.shape = capsule
	shape_node.position.y = 0.85
	player.add_child(shape_node)

	player_model = MeshInstance3D.new()
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.38
	capsule_mesh.height = 1.7
	player_model.mesh = capsule_mesh
	player_model.position.y = 0.85
	player_model.material_override = _material(cosmetic_tint)
	player_model.visible = false
	player.add_child(player_model)

	camera = Camera3D.new()
	camera.position.y = 1.55
	camera.current = true
	camera.fov = configured_fov
	player.add_child(camera)

	hand_left = _create_view_hand(camera, -0.34, -0.28, -0.58, -0.22)
	hand_right = _create_view_hand(camera, 0.34, -0.28, -0.58, 0.22)

func _create_view_hand(parent: Node3D, x: float, y: float, z: float, angle: float) -> MeshInstance3D:
	var hand := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.075
	mesh.height = 0.42
	hand.mesh = mesh
	hand.position = Vector3(x, y, z)
	hand.rotation.z = angle
	hand.material_override = _material(cosmetic_tint)
	parent.add_child(hand)
	return hand

func _create_sound_player() -> void:
	sound_player = AudioStreamPlayer.new()
	sound_player.volume_db = -5.0
	add_child(sound_player)

func _update_viewmodel(delta: float, moving: bool) -> void:
	var on_floor := player.is_on_floor()
	var target_bob := 0.0
	if camera_bob_enabled and moving and on_floor:
		var stride_speed := 13.0 if running or Input.is_key_pressed(KEY_SHIFT) else 9.0
		target_bob = sin(camera_bob_clock * stride_speed) * 0.035
	camera.position.y = lerpf(camera.position.y, 1.55 + target_bob, minf(delta * 12.0, 1.0))

	var swing := 0.0
	if camera_bob_enabled and moving and on_floor:
		swing = sin(camera_bob_clock * (14.0 if running else 9.5)) * 0.12
	var jump_tilt := clampf(player.velocity.y * 0.018, -0.11, 0.11)
	if is_instance_valid(hand_left):
		hand_left.rotation.z = -0.22 + swing + jump_tilt
		hand_left.position.y = -0.28 + absf(swing) * 0.18
	if is_instance_valid(hand_right):
		hand_right.rotation.z = 0.22 - swing - jump_tilt
		hand_right.position.y = -0.28 - absf(swing) * 0.18

	var target_fov := configured_fov + (3.0 if running and moving else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, minf(delta * 5.0, 1.0))

func _box(label: String, pos: Vector3, size: Vector3, tint: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = pos
	add_child(body)

	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = _material(tint)
	body.add_child(visual)

	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collision.shape = box_shape
	body.add_child(collision)

func _material(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	return mat

func _add_beacon(pos: Vector3) -> void:
	var beacon := Node3D.new()
	beacon.position = pos
	add_child(beacon)

	var orb := MeshInstance3D.new()
	orb.name = "Orb"
	var sphere := SphereMesh.new()
	sphere.radius = 0.42
	sphere.height = 0.84
	orb.mesh = sphere

	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#ef4052")
	glow.emission_enabled = true
	glow.emission = Color("#ef4052")
	glow.emission_energy_multiplier = 1.5
	orb.material_override = glow
	beacon.add_child(orb)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.62
	ring.mesh = torus
	ring.rotation_degrees.x = 90
	ring.material_override = glow
	beacon.add_child(ring)

	var lower_ring := MeshInstance3D.new()
	var lower_torus := TorusMesh.new()
	lower_torus.inner_radius = 0.68
	lower_torus.outer_radius = 0.73
	lower_ring.mesh = lower_torus
	lower_ring.rotation_degrees.x = 90
	lower_ring.position.y = -0.22
	lower_ring.material_override = glow
	beacon.add_child(lower_ring)

	markers.append(beacon)

func _add_checkpoint_label(number: int, pos: Vector3) -> void:
	var label := Label3D.new()
	label.text = "CHECKPOINT  %02d" % number
	label.font_size = 32
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color("#f4f6fb")
	label.position = pos
	add_child(label)

func _load_game_options() -> void:
	Engine.max_fps = 60
	var cfg := ConfigFile.new()
	if cfg.load("user://countermobile.cfg") != OK:
		return

	var fps_value := str(cfg.get_value("display", "fps", "60"))
	Engine.max_fps = int(fps_value)

	var fov_value := str(cfg.get_value("display", "fov", "80"))
	configured_fov = clampf(float(fov_value), 60.0, 110.0)
	camera.fov = configured_fov

	var sensitivity_value := str(cfg.get_value("display", "sensitivity", "100%")).replace("%", "")
	look_sensitivity = clampf(float(sensitivity_value) / 100.0, 0.5, 1.5)
	sound_enabled = str(cfg.get_value("display", "sound", "ON")) == "ON"
	camera_bob_enabled = str(cfg.get_value("display", "camera_bob", "ON")) == "ON"

	configured_quality = str(cfg.get_value("display", "quality", "MEDIUM"))
	var sun := get_node_or_null("ArenaSun") as DirectionalLight3D
	if sun:
		sun.shadow_enabled = configured_quality != "LOW"
		sun.light_energy = 0.95 if configured_quality == "LOW" else (1.2 if configured_quality == "MEDIUM" else 1.35)
	for child in get_children():
		if child is OmniLight3D:
			child.light_energy = 0.45 if configured_quality == "HIGH" else 0.0
		elif child is WorldEnvironment and child.environment:
			child.environment.ambient_light_energy = 0.45 if configured_quality == "LOW" else (0.6 if configured_quality == "MEDIUM" else 0.78)

	var skin := str(cfg.get_value("cosmetics", "selected", "CRIMSON CIRCUIT"))
	var skin_colors := {
		"CRIMSON CIRCUIT": Color("#d6e0ec"),
		"FROSTBYTE": Color("#8bd9ef"),
		"OBSIDIAN": Color("#68758c"),
		"NEON GRID": Color("#a99aff"),
		"SOLAR FLARE": Color("#ffbd72"),
		"GHOST PROTOCOL": Color("#9ec7c5")
	}
	cosmetic_tint = skin_colors.get(skin, Color("#d6e0ec"))
	if is_instance_valid(player_model):
		player_model.material_override = _material(cosmetic_tint)
	if is_instance_valid(hand_left):
		hand_left.material_override = _material(cosmetic_tint)
	if is_instance_valid(hand_right):
		hand_right.material_override = _material(cosmetic_tint)

func _create_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(root)

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 12
	top.offset_top = 10
	top.offset_right = -12
	top.offset_bottom = 48
	root.add_child(top)

	progress_label = _hud_label("%s  •  CP 0 / 8" % course_id)
	top.add_child(progress_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	clock_label = _hud_label("TIME  00:00.00")
	top.add_child(clock_label)

	var pause := _hud_button("Ⅱ")
	pause.anchor_left = 1
	pause.anchor_right = 1
	pause.offset_left = -58
	pause.offset_right = -12
	pause.offset_top = 58
	pause.offset_bottom = 104
	pause.pressed.connect(_toggle_pause)
	root.add_child(pause)

	notice = _hud_label("")
	notice.anchor_left = 0.5
	notice.anchor_right = 0.5
	notice.anchor_top = 0.15
	notice.anchor_bottom = 0.15
	notice.offset_left = -190
	notice.offset_right = 190
	notice.offset_bottom = 38
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_color_override("font_color", Color("#ff8290"))
	root.add_child(notice)

	var controls_hint := _hud_label("LEFT STICK: MOVE     RIGHT: LOOK")
	controls_hint.anchor_left = 0.5
	controls_hint.anchor_right = 0.5
	controls_hint.anchor_top = 1.0
	controls_hint.anchor_bottom = 1.0
	controls_hint.offset_left = -150
	controls_hint.offset_right = 150
	controls_hint.offset_top = -28
	controls_hint.offset_bottom = -8
	controls_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_hint.add_theme_font_size_override("font_size", 10)
	controls_hint.add_theme_color_override("font_color", Color("#a8b7cb"))
	root.add_child(controls_hint)

	var stick := TouchStick.new()
	stick.anchor_top = 1
	stick.anchor_bottom = 1
	stick.offset_left = 18
	stick.offset_right = 164
	stick.offset_top = -164
	stick.offset_bottom = -18
	stick.vector_changed.connect(_on_stick_changed)
	root.add_child(stick)

	var jump := _hud_button("JUMP")
	jump.anchor_left = 1
	jump.anchor_top = 1
	jump.anchor_right = 1
	jump.anchor_bottom = 1
	jump.offset_left = -112
	jump.offset_right = -14
	jump.offset_top = -104
	jump.offset_bottom = -12
	jump.pressed.connect(func():
		jump_queued = true
		started = true
	)
	root.add_child(jump)

	var run := _hud_button("RUN")
	run.anchor_left = 1
	run.anchor_top = 1
	run.anchor_right = 1
	run.anchor_bottom = 1
	run.offset_left = -112
	run.offset_right = -14
	run.offset_top = -160
	run.offset_bottom = -112
	run.button_down.connect(func(): running = true)
	run.button_up.connect(func(): running = false)
	root.add_child(run)

func _add_spacer(parent: GridContainer) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(48, 48)
	parent.add_child(spacer)

func _add_move_button(parent: GridContainer, caption: String, direction: String) -> void:
	var button := _hud_button(caption)
	button.custom_minimum_size = Vector2(48, 48)
	button.button_down.connect(func(): _set_move(direction, true))
	button.button_up.connect(func(): _set_move(direction, false))
	parent.add_child(button)

func _set_move(direction: String, down: bool) -> void:
	move_holds[direction] = down
	_refresh_move_input()

func _on_stick_changed(value: Vector2) -> void:
	stick_input = value
	_refresh_move_input()

func _refresh_move_input() -> void:
	var horizontal := (1.0 if move_holds["right"] else 0.0) - (1.0 if move_holds["left"] else 0.0)
	var vertical := (1.0 if move_holds["back"] else 0.0) - (1.0 if move_holds["forward"] else 0.0)
	move_input = (Vector2(horizontal, vertical) + stick_input).limit_length(1.0)

func _hud_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color("#f4f6fb"))
	return label

func _hud_button(value: String) -> Button:
	var button := Button.new()
	button.text = value
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _hud_style(Color("#18283cdd")))
	button.add_theme_stylebox_override("hover", _hud_style(Color("#ef4052")))
	button.add_theme_stylebox_override("pressed", _hud_style(Color("#a52d43")))
	return button

func _hud_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color("#60738d")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _check_beacons() -> void:
	if current_checkpoint >= markers.size():
		return

	if player.global_position.distance_to(markers[current_checkpoint].global_position) < 1.65:
		markers[current_checkpoint].queue_free()
		current_checkpoint += 1

		var split := elapsed - last_split_elapsed
		last_split_elapsed = elapsed
		split_times.append(split)
		_update_progress()
		_set_notice("CHECKPOINT %02d  •  %s" % [current_checkpoint, _time_string(split)], 2.2)
		_play_tone(760.0 + current_checkpoint * 35.0, 0.12, 0.16)

		if current_checkpoint == markers.size():
			completed = true
			_show_finish()

func _update_progress() -> void:
	if is_instance_valid(progress_label):
		progress_label.text = "%s  •  CP %d / %d" % [course_id, current_checkpoint, markers.size()]

func _respawn() -> void:
	var spawn := Vector3(0, 1.2, 7)
	if current_checkpoint > 0 and current_checkpoint - 1 < checkpoint_positions.size():
		spawn = checkpoint_positions[current_checkpoint - 1]
	player.global_position = spawn
	player.velocity = Vector3.ZERO
	_set_notice("FALL RESET  •  CHECKPOINT %d" % current_checkpoint, 2.0)
	_play_tone(190.0, 0.16, 0.12)

func _show_finish() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://countermobile.cfg")

	var course_key := course_id.to_lower()
	var best_key := "best_" + course_key
	var splits_key := "best_splits_" + course_key
	var best := float(cfg.get_value("records", best_key, 999999.0))
	var new_best := elapsed < best
	var overall_best := float(cfg.get_value("records", "best_time", 999999.0))
	var runs := int(cfg.get_value("records", "completed_runs", 0)) + 1
	var course_runs := int(cfg.get_value("records", "runs_" + course_key, 0)) + 1
	var xp := int(cfg.get_value("profile", "xp", 0)) + 100

	cfg.set_value("records", best_key, minf(best, elapsed))
	cfg.set_value("records", "best_time", minf(overall_best, elapsed))
	cfg.set_value("records", "last_time", elapsed)
	cfg.set_value("records", "last_course", course_id)
	cfg.set_value("records", "completed_runs", runs)
	cfg.set_value("records", "runs_" + course_key, course_runs)
	cfg.set_value("records", "last_splits", split_times)
	if new_best:
		cfg.set_value("records", splits_key, split_times)
	cfg.set_value("profile", "xp", xp)
	cfg.save("user://countermobile.cfg")

	var layer := _overlay()
	var card := _overlay_card(layer)
	card.add_child(_hud_label("ROUTE COMPLETE"))
	card.add_child(_hud_label("FINISH  /  " + _time_string(elapsed)))
	card.add_child(_hud_label("MEDAL  /  " + _medal_for_time(elapsed)))
	card.add_child(_hud_label("NEW COURSE BEST!" if new_best else "COURSE BEST  " + _time_string(minf(best, elapsed))))
	card.add_child(_hud_label("RUNS  %d     XP  %d" % [runs, xp]))

	var splits_text := ""
	for i in range(split_times.size()):
		splits_text += "CP %02d   %s\n" % [i + 1, _time_string(split_times[i])]
	var splits_label := _hud_label(splits_text.strip_edges())
	splits_label.add_theme_font_size_override("font_size", 10)
	card.add_child(splits_label)

	var again := _hud_button("RUN AGAIN")
	again.pressed.connect(func(): get_tree().reload_current_scene())
	card.add_child(again)

	var menu := _hud_button("MAIN MENU")
	menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Main.tscn"))
	card.add_child(menu)

	_play_tone(940.0, 0.26, 0.18)

func _medal_for_time(value: float) -> String:
	if value <= 40.0:
		return "GOLD"
	if value <= 60.0:
		return "SILVER"
	return "BRONZE"

func _toggle_pause() -> void:
	if completed:
		return

	paused = not paused
	if paused:
		pause_ui = _overlay()
		var card := _overlay_card(pause_ui)
		card.add_child(_hud_label("PAUSED"))
		card.add_child(_hud_label("TIME  " + _time_string(elapsed)))

		var resume := _hud_button("RESUME")
		resume.pressed.connect(_toggle_pause)
		card.add_child(resume)

		var restart := _hud_button("RESTART")
		restart.pressed.connect(func(): get_tree().reload_current_scene())
		card.add_child(restart)

		var menu := _hud_button("MAIN MENU")
		menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Main.tscn"))
		card.add_child(menu)
	elif is_instance_valid(pause_ui):
		pause_ui.queue_free()

func _overlay() -> Control:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(layer)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.08, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	return layer

func _overlay_card(layer: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(260, 0)
	panel.add_theme_stylebox_override("panel", _hud_style(Color("#111b2a")))
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	return box

func _set_notice(value: String, duration: float) -> void:
	if is_instance_valid(notice):
		notice.text = value
	notice_time = duration

func _play_tone(frequency: float, duration: float, volume: float) -> void:
	if not sound_enabled or not is_instance_valid(sound_player):
		return

	var sample_count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	for i in range(sample_count):
		var progress := float(i) / float(sample_count)
		var envelope := minf(progress * 24.0, 1.0) * (1.0 - progress)
		var sample := sin(TAU * frequency * float(i) / float(SAMPLE_RATE)) * volume * envelope
		var pcm := int(sample * 32767.0)
		data.append(pcm & 0xff)
		data.append((pcm >> 8) & 0xff)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	sound_player.stop()
	sound_player.stream = stream
	sound_player.play()

func _time_string(value: float) -> String:
	var mins := int(value / 60.0)
	var secs := fmod(value, 60.0)
	return "%02d:%05.2f" % [mins, secs]

class TouchStick extends Control:
	signal vector_changed(value: Vector2)
	var touch_index := -1
	var value := Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and touch_index == -1:
				touch_index = event.index
				_update_value(event.position)
				accept_event()
			elif not event.pressed and event.index == touch_index:
				touch_index = -1
				value = Vector2.ZERO
				vector_changed.emit(value)
				queue_redraw()
				accept_event()
		elif event is InputEventScreenDrag and event.index == touch_index:
			_update_value(event.position)
			accept_event()

	func _update_value(local_position: Vector2) -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.32
		value = ((local_position - center) / maxf(radius, 1.0)).limit_length(1.0)
		vector_changed.emit(value)
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.32
		draw_circle(center, radius + 15.0, Color(0.025, 0.045, 0.075, 0.78))
		draw_arc(center, radius + 15.0, 0.0, TAU, 48, Color("#60738d"), 2.0, true)
		draw_circle(center + value * radius, 22.0, Color("#ef4052"))
		draw_arc(center + value * radius, 22.0, 0.0, TAU, 32, Color("#ffd7dc"), 1.5, true)
