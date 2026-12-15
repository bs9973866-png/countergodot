extends Node3D

const SPEED := 5.5
const RUN_SPEED := 8.0
const JUMP := 6.2
var player: CharacterBody3D
var camera: Camera3D
var player_model: MeshInstance3D
var hud: CanvasLayer
var progress_label: Label
var clock_label: Label
var notice: Label
var markers: Array[Node3D] = []
var move_input := Vector2.ZERO
var look_id := -1
var last_touch := Vector2.ZERO
var look_delta := Vector2.ZERO
var jump_queued := false
var running := false
var elapsed := 0.0
var started := false
var paused := false
var completed := false
var current_checkpoint := 0
var pause_ui: Control
var look_sensitivity := 1.0
var configured_quality := "MEDIUM"

func _ready() -> void:
	_create_environment()
	_create_course()
	_create_player()
	_load_game_options()
	_create_hud()
	_update_progress()
	notice.text = "MOVE TO BEGIN  •  TOUCH THE RED BEACONS"

func _physics_process(delta: float) -> void:
	if paused or completed:
		return
	if started:
		elapsed += delta
		clock_label.text = "TIME  " + _time_string(elapsed)
	var axis := move_input
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): axis.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): axis.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): axis.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): axis.x += 1.0
	axis = axis.normalized()
	if axis.length() > 0.0:
		started = true
	var forward := -player.global_transform.basis.z
	var right := player.global_transform.basis.x
	var direction := (right * axis.x + forward * -axis.y).normalized()
	var speed := RUN_SPEED if running or Input.is_key_pressed(KEY_SHIFT) else SPEED
	player.velocity.x = direction.x * speed
	player.velocity.z = direction.z * speed
	if not player.is_on_floor():
		player.velocity.y -= 18.0 * delta
	elif jump_queued or Input.is_key_pressed(KEY_SPACE):
		player.velocity.y = JUMP
		started = true
	jump_queued = false
	player.move_and_slide()
	if player.global_position.y < -7.0:
		player.global_position = Vector3(0, 1.2, 7)
		player.velocity = Vector3.ZERO
		notice.text = "TRY AGAIN  •  BACK TO START"
	_check_beacons()

func _process(_delta: float) -> void:
	if look_delta.length_squared() > 0.0 and not paused:
		player.rotate_y(-look_delta.x * 0.004 * look_sensitivity)
		camera.rotate_x(-look_delta.y * 0.004 * look_sensitivity)
		camera.rotation.x = clampf(camera.rotation.x, -1.15, 1.15)
		look_delta = Vector2.ZERO

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x > get_viewport().size.x * 0.42:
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

func _load_game_options() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://countermobile.cfg") != OK:
		return
	var fps_value := str(cfg.get_value("display", "fps", "60"))
	Engine.max_fps = int(fps_value)
	var fov_value := str(cfg.get_value("display", "fov", "80"))
	camera.fov = clampf(float(fov_value), 60.0, 110.0)
	var sensitivity_value := str(cfg.get_value("display", "sensitivity", "100%")).replace("%", "")
	look_sensitivity = clampf(float(sensitivity_value) / 100.0, 0.5, 1.5)
	configured_quality = str(cfg.get_value("display", "quality", "MEDIUM"))
	for child in get_children():
		if child is DirectionalLight3D:
			child.shadow_enabled = configured_quality != "LOW"
	var skin := str(cfg.get_value("cosmetics", "selected", "CRIMSON CIRCUIT"))
	var skin_colors := {"CRIMSON CIRCUIT":Color("#d6e0ec"), "FROSTBYTE":Color("#8bd9ef"), "OBSIDIAN":Color("#68758c"), "NEON GRID":Color("#a99aff"), "SOLAR FLARE":Color("#ffbd72"), "GHOST PROTOCOL":Color("#9ec7c5")}
	if is_instance_valid(player_model):
		player_model.material_override = _material(skin_colors.get(skin, Color("#d6e0ec")))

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
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = configured_quality != "LOW"
	add_child(sun)

func _create_course() -> void:
	_box("Lower safety floor", Vector3(0,-5.0,-10), Vector3(42,1,65), Color("#172538"))
	_box("Start deck", Vector3(0,0,5), Vector3(9,0.5,9), Color("#34465c"))
	var route := [
		[Vector3(0,0.25,-2),Vector3(5,0.5,4)],
		[Vector3(-3,0.9,-6),Vector3(3.2,0.5,3)],
		[Vector3(1,1.5,-10),Vector3(3.2,0.5,3)],
		[Vector3(4,2.1,-14),Vector3(3.2,0.5,3)],
		[Vector3(0,2.8,-18),Vector3(3.5,0.5,3.5)],
		[Vector3(-4,2.1,-22),Vector3(3.5,0.5,3.5)],
		[Vector3(0,1.3,-26),Vector3(4,0.5,4)],
		[Vector3(4,0.6,-30),Vector3(5,0.5,5)]
	]
	for i in range(route.size()):
		_box("Platform %02d" % (i + 1), route[i][0], route[i][1], Color("#344b64"))
		_add_beacon(route[i][0] + Vector3(0,1.2,0))
	_box("Left wall", Vector3(-19,1,0), Vector3(1,4,42), Color("#17283a"))
	_box("Right wall", Vector3(19,1,0), Vector3(1,4,42), Color("#17283a"))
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

func _create_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Explorer"
	player.position = Vector3(0,1.2,7)
	add_child(player)
	var shape_node := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.7
	shape_node.shape = capsule
	shape_node.position.y = 0.85
	player.add_child(shape_node)
	var model := MeshInstance3D.new()
	player_model = model
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.38
	capsule_mesh.height = 1.7
	model.mesh = capsule_mesh
	model.position.y = 0.85
	model.material_override = _material(Color("#d6e0ec"))
	player.add_child(model)
	camera = Camera3D.new()
	camera.position.y = 1.55
	camera.current = true
	player.add_child(camera)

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
	markers.append(beacon)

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
	progress_label = _hud_label("CHECKPOINT  0 / 8")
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
	notice.offset_left = -170
	notice.offset_right = 170
	notice.offset_bottom = 38
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(notice)
	var pad := GridContainer.new()
	pad.columns = 3
	pad.anchor_top = 1
	pad.anchor_bottom = 1
	pad.offset_left = 16
	pad.offset_top = -166
	pad.offset_bottom = -12
	pad.add_theme_constant_override("h_separation", 4)
	pad.add_theme_constant_override("v_separation", 4)
	root.add_child(pad)
	_add_spacer(pad)
	_add_move_button(pad, "▲", "forward")
	_add_spacer(pad)
	_add_move_button(pad, "◀", "left")
	_add_move_button(pad, "▼", "back")
	_add_move_button(pad, "▶", "right")
	var jump := _hud_button("JUMP")
	jump.anchor_left = 1
	jump.anchor_top = 1
	jump.anchor_right = 1
	jump.anchor_bottom = 1
	jump.offset_left = -112
	jump.offset_right = -14
	jump.offset_top = -104
	jump.offset_bottom = -12
	jump.pressed.connect(func(): jump_queued = true; started = true)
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
	var s := Control.new()
	s.custom_minimum_size = Vector2(48,48)
	parent.add_child(s)

func _add_move_button(parent: GridContainer, caption: String, direction: String) -> void:
	var b := _hud_button(caption)
	b.custom_minimum_size = Vector2(48,48)
	b.button_down.connect(func(): _set_move(direction, true))
	b.button_up.connect(func(): _set_move(direction, false))
	parent.add_child(b)

func _set_move(direction: String, down: bool) -> void:
	match direction:
		"forward": move_input.y = -1 if down else (0 if move_input.y == -1 else move_input.y)
		"back": move_input.y = 1 if down else (0 if move_input.y == 1 else move_input.y)
		"left": move_input.x = -1 if down else (0 if move_input.x == -1 else move_input.x)
		"right": move_input.x = 1 if down else (0 if move_input.x == 1 else move_input.x)

func _hud_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color("#f4f6fb"))
	return label

func _hud_button(value: String) -> Button:
	var b := Button.new()
	b.text = value
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _hud_style(Color("#18283cdd")))
	b.add_theme_stylebox_override("hover", _hud_style(Color("#ef4052")))
	b.add_theme_stylebox_override("pressed", _hud_style(Color("#a52d43")))
	return b

func _hud_style(fill: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = Color("#60738d")
	s.set_border_width_all(1)
	s.set_corner_radius_all(9)
	s.content_margin_left = 9
	s.content_margin_right = 9
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

func _check_beacons() -> void:
	if current_checkpoint >= markers.size():
		return
	if player.global_position.distance_to(markers[current_checkpoint].global_position) < 1.6:
		markers[current_checkpoint].queue_free()
		current_checkpoint += 1
		started = true
		_update_progress()
		if current_checkpoint == markers.size():
			completed = true
			_show_finish()

func _update_progress() -> void:
	progress_label.text = "CHECKPOINT  %d / 8" % current_checkpoint

func _show_finish() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://countermobile.cfg")
	var best := float(cfg.get_value("records", "best_time", 999999.0))
	var new_best := elapsed < best
	if new_best:
		cfg.set_value("records", "best_time", elapsed)
		cfg.save("user://countermobile.cfg")
	var layer := _overlay()
	var card := _overlay_card(layer)
	card.add_child(_hud_label("ROUTE COMPLETE"))
	card.add_child(_hud_label("FINISH  /  " + _time_string(elapsed)))
	card.add_child(_hud_label("NEW LOCAL BEST!" if new_best else "BEST  " + _time_string(minf(best, elapsed))))
	var again := _hud_button("RUN AGAIN")
	again.pressed.connect(func(): get_tree().reload_current_scene())
	card.add_child(again)
	var menu := _hud_button("MAIN MENU")
	menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Main.tscn"))
	card.add_child(menu)

func _toggle_pause() -> void:
	if completed:
		return
	paused = not paused
	if paused:
		pause_ui = _overlay()
		var card := _overlay_card(pause_ui)
		card.add_child(_hud_label("PAUSED"))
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
	panel.custom_minimum_size = Vector2(250, 0)
	panel.add_theme_stylebox_override("panel", _hud_style(Color("#111b2a")))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	return box

func _time_string(value: float) -> String:
	var mins := int(value / 60.0)
	var secs := fmod(value, 60.0)
	return "%02d:%05.2f" % [mins, secs]
