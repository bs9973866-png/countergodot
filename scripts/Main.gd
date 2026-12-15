extends Control
const BG = Color("#080d16")
const PANEL = Color("#111b2a")
const PANEL2 = Color("#19263a")
const RED = Color("#ef4052")
const WHITE = Color("#f4f6fb")
const MUTED = Color("#91a0b6")
var content: VBoxContainer
var page_title: Label
var nav_buttons := {}
var selected_skin := "CRIMSON CIRCUIT"
var selected_course := "FOUNDATION"
var settings := {"ratio":"AUTO","quality":"MEDIUM","fps":"60","scale":"100%","fov":"80","sensitivity":"100%","sound":"ON","camera_bob":"ON"}

func _ready():
	_load_settings()
	_apply_display_settings()
	var bg = ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root = VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	var top = HBoxContainer.new()
	top.custom_minimum_size.y = 68
	root.add_child(top)
	var pad = Control.new()
	pad.custom_minimum_size.x = 16
	top.add_child(pad)
	var logo = _label("C/", 30, RED)
	top.add_child(logo)
	var brand = _label("COUNTER\nMOBILE", 13, WHITE)
	top.add_child(brand)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(_label("LOCAL PROFILE  •  LVL %02d" % _profile_level(), 10, MUTED))
	var right = Control.new()
	right.custom_minimum_size.x = 14
	top.add_child(right)
	var line = ColorRect.new()
	line.color = Color("#26364d")
	line.custom_minimum_size.y = 1
	root.add_child(line)
	var nav = HBoxContainer.new()
	nav.custom_minimum_size.y = 48
	nav.add_theme_constant_override("separation", 4)
	root.add_child(nav)
	for item in ["HOME","TRAINING","INVENTORY","STATS","SETTINGS"]:
		var b = Button.new()
		b.text = item
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_show_page.bind(item))
		_style_button(b, false)
		nav.add_child(b)
		nav_buttons[item] = b
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 20)
	scroll.add_child(margin)
	var inner = VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	margin.add_child(inner)
	page_title = _label("// HOME", 12, RED)
	inner.add_child(page_title)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	inner.add_child(content)
	_show_page("HOME")

func _show_page(name: String):
	page_title.text = "// " + name
	for key in nav_buttons:
		_style_button(nav_buttons[key], key == name)
	for child in content.get_children():
		child.queue_free()
	match name:
		"HOME": _build_home()
		"TRAINING": _build_training()
		"INVENTORY": _build_inventory()
		"STATS": _build_stats()
		"SETTINGS": _build_settings()

func _build_home():
	var hero = _card()
	hero.add_child(_label("MOBILE MOVEMENT EXPERIENCE", 11, RED))
	hero.add_child(_label("YOUR GAME.\nYOUR STYLE.", 38, WHITE))
	hero.add_child(_label("Explore the arena. Master movement. Build your look.", 14, MUTED))
	var play = _button("ENTER TRAINING  →", true)
	play.custom_minimum_size.y = 52
	play.pressed.connect(_start_training)
	hero.add_child(play)
	content.add_child(hero)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	for item in [["01","MOVEMENT","Jump • sprint • explore"],["02","COLLECTION","Cosmetic showcase"],["03","CHALLENGES","8 route checkpoints"]]:
		var card = _card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(_label(item[0], 11, RED))
		card.add_child(_label(item[1], 13, WHITE))
		card.add_child(_label(item[2], 10, MUTED))
		row.add_child(card)
	var stats := _load_profile_data()
	var snapshot = _card()
	snapshot.add_child(_label("LOCAL PROGRESS", 11, RED))
	var best := float(stats.get_value("records", "best_time", 0.0))
	var runs := int(stats.get_value("records", "completed_runs", 0))
	var xp := int(stats.get_value("profile", "xp", 0))
	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation", 14)
	for item in [["BEST", _format_time(best)], ["RUNS", str(runs)], ["XP", str(xp)]]:
		var stat_col := VBoxContainer.new()
		stat_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_col.add_child(_label(item[0], 10, MUTED))
		stat_col.add_child(_label(item[1], 19, WHITE))
		summary.add_child(stat_col)
	snapshot.add_child(summary)
	content.add_child(snapshot)
	content.add_child(_label("BUILD 0.5.0  /  OFFLINE TIME TRIAL  /  MOBILE FIRST", 10, MUTED))

func _build_training():
	var intro := _card()
	intro.add_child(_label("MOVEMENT LAB", 11, RED))
	intro.add_child(_label("CHOOSE YOUR ROUTE", 26, WHITE))
	intro.add_child(_label("Three offline time-trial courses. Every route has eight checkpoints, a timer and a local medal record.", 13, MUTED))
	content.add_child(intro)

	var courses := [
		["FOUNDATION", "STARTER COURSE", "A balanced route to learn jumping, turning and sprint timing."],
		["SKYLINE", "ELEVATED COURSE", "A high-altitude path with longer gaps and tighter landings."],
		["TOWER", "VERTICAL COURSE", "A rising platform sequence that tests control and momentum."]
	]
	for course in courses:
		var card := _card()
		card.add_child(_label(course[0], 11, RED))
		card.add_child(_label(course[1], 18, WHITE))
		card.add_child(_label(course[2], 12, MUTED))
		var record_key := "best_" + str(course[0]).to_lower()
		var cfg := _load_profile_data()
		var best := float(cfg.get_value("records", record_key, 0.0))
		card.add_child(_label("PERSONAL BEST  /  " + _format_time(best), 10, MUTED))
		var play := _button("PLAY " + str(course[0]) + "  →", selected_course == course[0])
		play.custom_minimum_size.y = 46
		play.pressed.connect(_start_training.bind(str(course[0])))
		card.add_child(play)
		content.add_child(card)

	var help := _card()
	help.add_child(_label("TOUCH CONTROLS", 13, WHITE))
	help.add_child(_label("LEFT STICK: move   •   RIGHT SIDE: look\nJUMP: clear gaps   •   HOLD RUN: sprint\nReach all 8 glowing checkpoints to finish.", 12, MUTED))
	content.add_child(help)

func _build_inventory():
	var intro = _card()
	intro.add_child(_label("COSMETIC COLLECTION", 11, RED))
	intro.add_child(_label("Choose your visual theme", 22, WHITE))
	content.add_child(intro)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	var items = [["CRIMSON CIRCUIT","#a52d43"],["FROSTBYTE","#347c9e"],["OBSIDIAN","#39445b"],["NEON GRID","#5a4e9b"],["SOLAR FLARE","#b87532"],["GHOST PROTOCOL","#647b83"]]
	for item in items:
		var b = Button.new()
		b.custom_minimum_size = Vector2(0,72)
		b.text = ("✓  " if selected_skin == item[0] else "") + item[0]
		b.pressed.connect(_select_skin.bind(item[0]))
		b.add_theme_color_override("font_color", WHITE)
		b.add_theme_stylebox_override("normal", _stylebox(Color(item[1]), RED if selected_skin == item[0] else Color("#34445d")))
		b.add_theme_stylebox_override("hover", _stylebox(Color(item[1]).lightened(0.12), RED))
		grid.add_child(b)
	var note = _card()
	note.add_child(_label("EQUIPPED: " + selected_skin, 12, WHITE))
	note.add_child(_label("Cosmetics are visual-only and saved locally.", 11, MUTED))
	content.add_child(note)

func _select_skin(value: String):
	selected_skin = value
	_save_settings()
	_show_page("INVENTORY")

func _build_stats():
	var cfg := _load_profile_data()
	var runs := int(cfg.get_value("records", "completed_runs", 0))
	var xp := int(cfg.get_value("profile", "xp", 0))
	var best := float(cfg.get_value("records", "best_time", 0.0))
	var last := float(cfg.get_value("records", "last_time", 0.0))
	var level := _profile_level()

	var overview = _card()
	overview.add_child(_label("PLAYER RECORD", 11, RED))
	overview.add_child(_label("LEVEL %02d" % level, 28, WHITE))
	overview.add_child(_label("%d / 500 XP TO NEXT LEVEL" % (xp % 500), 12, MUTED))
	var xp_track := ProgressBar.new()
	xp_track.min_value = 0
	xp_track.max_value = 500
	xp_track.value = xp % 500
	xp_track.show_percentage = false
	xp_track.custom_minimum_size.y = 10
	overview.add_child(xp_track)
	content.add_child(overview)

	var records = _card()
	records.add_child(_label("TIME TRIAL RECORDS", 11, RED))
	for item in [["BEST TIME", _format_time(best)], ["LAST RUN", _format_time(last)], ["COMPLETED RUNS", str(runs)], ["TOTAL EXPERIENCE", str(xp) + " XP"]]:
		var row := HBoxContainer.new()
		var name_label := _label(item[0], 11, MUTED)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		row.add_child(_label(item[1], 13, WHITE))
		records.add_child(row)
	content.add_child(records)

	var course_records := _card()
	course_records.add_child(_label("COURSE PERSONAL BESTS", 11, RED))
	for course_id in ["FOUNDATION", "SKYLINE", "TOWER"]:
		var course_key: String = "best_" + str(course_id).to_lower()
		var course_best := float(cfg.get_value("records", course_key, 0.0))
		var course_runs := int(cfg.get_value("records", "runs_" + course_id.to_lower(), 0))
		course_records.add_child(_label("%s     %s     •  %d RUNS" % [course_id, _format_time(course_best), course_runs], 11, WHITE))
	content.add_child(course_records)

	var achievements = _card()
	achievements.add_child(_label("MILESTONES", 11, RED))
	_add_achievement(achievements, "FIRST RUN", "Complete your first route", runs >= 1)
	_add_achievement(achievements, "REGULAR EXPLORER", "Complete three routes", runs >= 3)
	_add_achievement(achievements, "SPEED RUNNER", "Finish a route in under 60 seconds", best > 0.0 and best < 60.0)
	var all_routes := int(cfg.get_value("records", "runs_foundation", 0)) > 0 and int(cfg.get_value("records", "runs_skyline", 0)) > 0 and int(cfg.get_value("records", "runs_tower", 0)) > 0
	_add_achievement(achievements, "TRIPLE THREAT", "Complete all three routes", all_routes)
	_add_achievement(achievements, "COLLECTOR", "Equip a cosmetic theme", selected_skin != "")
	content.add_child(achievements)

	var split_card = _card()
	split_card.add_child(_label("LAST RUN CHECKPOINT SPLITS", 11, RED))
	var splits: Array = cfg.get_value("records", "last_splits", [])
	if splits.is_empty():
		split_card.add_child(_label("Complete the training route to record checkpoint times.", 11, MUTED))
	else:
		for i in range(splits.size()):
			split_card.add_child(_label("CHECKPOINT %02d     %s" % [i + 1, _format_time(float(splits[i]))], 11, WHITE))
	content.add_child(split_card)

func _add_achievement(parent: VBoxContainer, title_text: String, description: String, unlocked: bool) -> void:
	var row := HBoxContainer.new()
	var status := _label("✓" if unlocked else "○", 16, RED if unlocked else MUTED)
	status.custom_minimum_size.x = 24
	row.add_child(status)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(_label(title_text, 11, WHITE))
	details.add_child(_label(description, 10, MUTED))
	row.add_child(details)
	parent.add_child(row)

func _load_profile_data() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load("user://countermobile.cfg")
	return cfg

func _profile_level() -> int:
	var cfg := _load_profile_data()
	var xp := int(cfg.get_value("profile", "xp", 0))
	return 1 + int(xp / 500)

func _format_time(value: float) -> String:
	if value <= 0.0 or value >= 999999.0:
		return "--:--.--"
	var minutes := int(value / 60.0)
	var seconds := fmod(value, 60.0)
	return "%02d:%05.2f" % [minutes, seconds]

func _build_settings():
	var card = _card()
	card.add_child(_label("DISPLAY & CONTROLS", 11, RED))
	card.add_child(_label("Customize your session", 22, WHITE))
	_add_option(card, "SCREEN RATIO", "ratio", ["AUTO","16:9","4:3","18:9","20:9"])
	_add_option(card, "RENDER QUALITY", "quality", ["LOW","MEDIUM","HIGH"])
	_add_option(card, "FRAME RATE", "fps", ["30","60","90","120"])
	_add_option(card, "INTERFACE SCALE", "scale", ["80%","90%","100%","110%","120%"])
	_add_option(card, "CAMERA FOV", "fov", ["70","80","90","100"])
	_add_option(card, "TOUCH SENSITIVITY", "sensitivity", ["70%","85%","100%","115%","130%"])
	_add_option(card, "SOUND EFFECTS", "sound", ["ON","OFF"])
	_add_option(card, "CAMERA BOB", "camera_bob", ["ON","OFF"])
	content.add_child(card)
	var note = _card()
	note.add_child(_label("TOUCH LAYOUT", 12, WHITE))
	note.add_child(_label("On-screen movement, look and jump controls are enabled in training. Preferences are saved locally.", 11, MUTED))
	content.add_child(note)

func _add_option(parent: Control, caption: String, key: String, options: Array):
	var row = HBoxContainer.new()
	row.custom_minimum_size.y = 42
	parent.add_child(row)
	var label = _label(caption, 11, WHITE)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var select = OptionButton.new()
	select.custom_minimum_size.x = 112
	for option in options:
		select.add_item(option)
		if option == settings[key]:
			select.select(select.item_count - 1)
	select.item_selected.connect(func(index): settings[key] = options[index]; _save_settings(); _apply_display_settings())
	row.add_child(select)

func _start_training(course_id: String = "FOUNDATION"):
	selected_course = course_id
	var cfg := ConfigFile.new()
	cfg.load("user://countermobile.cfg")
	cfg.set_value("gameplay", "course", selected_course)
	cfg.save("user://countermobile.cfg")
	get_tree().change_scene_to_file("res://scenes/World.tscn")

class CardBox extends VBoxContainer:
	var panel_style: StyleBox
	func _draw():
		if panel_style:
			draw_style_box(panel_style, Rect2(Vector2.ZERO, size))

func _card() -> VBoxContainer:
	var box = CardBox.new()
	box.panel_style = _stylebox(PANEL, Color("#293a52"))
	box.add_theme_constant_override("separation", 9)
	box.custom_minimum_size.x = 0
	return box

func _label(value: String, size: int, color: Color) -> Label:
	var l = Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _button(value: String, primary: bool) -> Button:
	var b = Button.new()
	b.text = value
	_style_button(b, primary)
	return b

func _style_button(b: Button, active: bool):
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", WHITE if active else MUTED)
	b.add_theme_stylebox_override("normal", _stylebox(RED if active else PANEL, RED if active else Color("#293a52")))
	b.add_theme_stylebox_override("hover", _stylebox(Color("#c83243") if active else PANEL2, RED))
	b.add_theme_stylebox_override("pressed", _stylebox(Color("#922638"), RED))

func _stylebox(fill: Color, border: Color) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(9)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _apply_display_settings():
	var ratio_sizes = {"AUTO": Vector2i(1920, 1080), "16:9": Vector2i(1920, 1080), "4:3": Vector2i(1440, 1080), "18:9": Vector2i(1920, 960), "20:9": Vector2i(2160, 972)}
	var ratio = str(settings.get("ratio", "AUTO"))
	get_window().content_scale_size = ratio_sizes.get(ratio, Vector2i(1920, 1080))
	var scale_text = str(settings.get("scale", "100%")).replace("%", "")
	get_window().content_scale_factor = clampf(float(scale_text) / 100.0, 0.8, 1.2)

func _save_settings():
	var cfg = ConfigFile.new()
	cfg.load("user://countermobile.cfg")
	for key in settings:
		cfg.set_value("display", key, settings[key])
	cfg.set_value("cosmetics", "selected", selected_skin)
	cfg.set_value("gameplay", "course", selected_course)
	cfg.save("user://countermobile.cfg")

func _load_settings():
	var cfg = ConfigFile.new()
	if cfg.load("user://countermobile.cfg") == OK:
		for key in settings:
			settings[key] = cfg.get_value("display", key, settings[key])
		selected_skin = cfg.get_value("cosmetics", "selected", selected_skin)
		selected_course = cfg.get_value("gameplay", "course", selected_course)
