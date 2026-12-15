extends Control

const BG := Color("#090d16")
const PANEL := Color("#111927")
const PANEL_ALT := Color("#172234")
const RED := Color("#f04452")
const MUTED := Color("#8794a8")
const WHITE := Color("#f4f6fb")

var page := "HOME"
var content: VBoxContainer
var page_title: Label
var nav_buttons: Dictionary = {}

func _ready() -> void:
	_build_shell()
	_show_page("HOME")

func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	var top := HBoxContainer.new()
	top.custom_minimum_size.y = 76
	top.add_theme_constant_override("separation", 18)
	top.add_theme_constant_override("margin_left", 34)
	top.add_theme_constant_override("margin_right", 34)
	root.add_child(top)

	var logo := Label.new()
	logo.text = "C / "
	logo.add_theme_font_size_override("font_size", 28)
	logo.add_theme_color_override("font_color", RED)
	top.add_child(logo)
	var brand := Label.new()
	brand.text = "COUNTER\nMOBILE"
	brand.add_theme_font_size_override("font_size", 15)
	brand.add_theme_color_override("font_color", WHITE)
	top.add_child(brand)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var status := Label.new()
	status.text = "●  LOCAL PROFILE     //     LEVEL 01"
	status.add_theme_color_override("font_color", Color("#a9b5c7"))
	status.add_theme_font_size_override("font_size", 12)
	top.add_child(status)

	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = Color("#263246")
	root.add_child(line)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	root.add_child(body)

	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 220
	sidebar.add_theme_constant_override("separation", 8)
	sidebar.add_theme_constant_override("margin_left", 22)
	sidebar.add_theme_constant_override("margin_top", 30)
	body.add_child(sidebar)

	for item in ["HOME", "INVENTORY", "TRAINING", "SETTINGS"]:
		var b := _make_button(item, false)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 54
		b.pressed.connect(_show_page.bind(item))
		sidebar.add_child(b)
		nav_buttons[item] = b

	var main_col := VBoxContainer.new()
	main_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_col.add_theme_constant_override("separation", 14)
	main_col.add_theme_constant_override("margin_left", 24)
	main_col.add_theme_constant_override("margin_right", 34)
	main_col.add_theme_constant_override("margin_top", 28)
	main_col.add_theme_constant_override("margin_bottom", 24)
	body.add_child(main_col)

	page_title = Label.new()
	page_title.add_theme_font_size_override("font_size", 13)
	page_title.add_theme_color_override("font_color", RED)
	main_col.add_child(page_title)

	content = VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	main_col.add_child(content)

func _show_page(name: String) -> void:
	page = name
	page_title.text = "// " + name
	for key in nav_buttons:
		var active: bool = key == name
		nav_buttons[key].add_theme_color_override("font_color", WHITE if active else MUTED)
		var style := _panel_style(PANEL_ALT if active else BG, RED if active else Color("#263246"))
		nav_buttons[key].add_theme_stylebox_override("normal", style)
	for child in content.get_children():
		child.queue_free()
	match name:
		"HOME": _build_home()
		"INVENTORY": _build_inventory()
		"TRAINING": _build_training()
		"SETTINGS": _build_settings()

func _build_home() -> void:
	var hero := _panel()
	hero.custom_minimum_size.y = 300
	content.add_child(hero)
	var title := _label("ENTER THE NEXT GENERATION", 13, RED)
	hero.add_child(title)
	hero.add_child(_label("YOUR GAME.\nYOUR STYLE.", 42, WHITE))
	hero.add_child(_label("A mobile tactical playground built around movement,\ncustomization and precision training.", 15, MUTED))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	hero.add_child(actions)
	var play := _make_button("START TRAINING  →", true)
	play.custom_minimum_size = Vector2(220, 52)
	play.pressed.connect(_show_page.bind("TRAINING"))
	actions.add_child(play)
	var inventory := _make_button("OPEN INVENTORY", false)
	inventory.custom_minimum_size = Vector2(180, 52)
	inventory.pressed.connect(_show_page.bind("INVENTORY"))
	actions.add_child(inventory)

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	content.add_child(row)
	for data in [["01", "TRAINING ZONE", "Explore movement challenges"], ["02", "LOADOUT", "Build your personal style"], ["03", "DISPLAY", "Tune your mobile experience"]]:
		var card := _panel()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		card.add_child(_label(data[0], 12, RED))
		card.add_child(_label(data[1], 19, WHITE))
		card.add_child(_label(data[2], 12, MUTED))

func _build_inventory() -> void:
	content.add_child(_label("COLLECTION / COSMETIC SHOWCASE", 12, MUTED))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	content.add_child(grid)
	for item in [["CRIMSON CIRCUIT", "RARE", "#a52d43"], ["FROSTBYTE", "EPIC", "#347c9e"], ["OBSIDIAN", "RARE", "#39445b"], ["NEON GRID", "UNCOMMON", "#5a4e9b"], ["SOLAR FLARE", "EPIC", "#b87532"], ["GHOST PROTOCOL", "LEGENDARY", "#647b83"]]:
		var card := _panel()
		card.custom_minimum_size = Vector2(150, 145)
		grid.add_child(card)
		var swatch := ColorRect.new()
		swatch.custom_minimum_size.y = 54
		swatch.color = Color(item[2])
		card.add_child(swatch)
		card.add_child(_label(item[0], 13, WHITE))
		card.add_child(_label(item[1], 10, RED))
	var note := _label("Select a cosmetic card to preview it. Items are visual-only in this build.", 12, MUTED)
	content.add_child(note)

func _build_training() -> void:
	var panel := _panel()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(panel)
	panel.add_child(_label("MOVEMENT LAB", 12, RED))
	panel.add_child(_label("TRAINING ZONE", 34, WHITE))
	panel.add_child(_label("A safe 3D practice space for exploring movement,\njumping and route challenges.", 15, MUTED))
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 12)
	panel.add_child(info)
	for pair in [["01", "PARKOUR ROUTE"], ["02", "TIME TRIAL"], ["03", "FREE EXPLORE"]]:
		var c := _panel()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(c)
		c.add_child(_label(pair[0], 12, RED))
		c.add_child(_label(pair[1], 13, WHITE))
	var hint := _label("COMING NEXT: 3D MAP, TOUCH JOYSTICK, CHECKPOINTS AND LOCAL BEST TIMES.", 11, MUTED)
	panel.add_child(hint)

func _build_settings() -> void:
	var panel := _panel()
	content.add_child(panel)
	panel.add_child(_label("DISPLAY & ACCESSIBILITY", 12, RED))
	_add_setting_option(panel, "SCREEN RATIO", ["16:9", "4:3", "18:9", "20:9"], "16:9")
	_add_setting_option(panel, "RENDER QUALITY", ["LOW", "MEDIUM", "HIGH"], "MEDIUM")
	_add_setting_option(panel, "FRAME RATE LIMIT", ["30 FPS", "60 FPS", "90 FPS", "120 FPS"], "60 FPS")
	_add_setting_option(panel, "INTERFACE SCALE", ["80%", "90%", "100%", "110%", "120%"], "100%")
	panel.add_child(_label("Touch layout editor and audio controls are planned for the next iteration.", 12, MUTED))

func _add_setting_option(parent: VBoxContainer, caption: String, options: Array, initial: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 42
	parent.add_child(row)
	var label := _label(caption, 13, WHITE)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var select := OptionButton.new()
	select.custom_minimum_size.x = 160
	for option in options:
		select.add_item(option)
		if option == initial:
			select.select(select.item_count - 1)
	select.add_theme_color_override("font_color", WHITE)
	select.add_theme_stylebox_override("normal", _panel_style(PANEL_ALT, Color("#35435a")))
	row.add_child(select)

func _panel() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.add_theme_constant_override("margin_left", 22)
	box.add_theme_constant_override("margin_right", 22)
	box.add_theme_constant_override("margin_top", 20)
	box.add_theme_constant_override("margin_bottom", 20)
	box.add_theme_stylebox_override("panel", _panel_style(PANEL, Color("#263246")))
	var wrapper := PanelContainer.new()
	wrapper.add_theme_stylebox_override("panel", _panel_style(PANEL, Color("#263246")))
	wrapper.add_child(box)
	return _panel_wrapper(box, wrapper)

func _panel_wrapper(box: VBoxContainer, wrapper: PanelContainer) -> VBoxContainer:
	# Return the inner layout while retaining the panel as its parent.
	# Callers add the returned layout; the wrapper is created by _panel().
	return box

func _label(value: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _make_button(value: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = value
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", WHITE if primary else MUTED)
	b.add_theme_stylebox_override("normal", _panel_style(RED if primary else BG, RED if primary else Color("#263246")))
	b.add_theme_stylebox_override("hover", _panel_style(Color("#c83243") if primary else PANEL_ALT, RED))
	b.add_theme_stylebox_override("pressed", _panel_style(Color("#9e2635"), RED))
	return b

func _panel_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style
