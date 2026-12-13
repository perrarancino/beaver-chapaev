extends RefCounted

const SETTINGS_PATH := "user://settings.cfg"
const CASE_FONT := preload("res://assets/fonts/PT_Serif-Web-Bold.ttf")

const BG_COLOR := Color("241812f2")
const BORDER_COLOR := Color("966638")
const GOLD := Color("efbd7b")
const WARM_WHITE := Color("ffead0")
const MUTED_TEXT := Color("cbb394")

static var _knob_normal: ImageTexture
static var _knob_hover: ImageTexture


static func ensure_audio_buses() -> void:
	for bus_name: StringName in [&"Music", &"SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")
	var voice_idx := AudioServer.get_bus_index(&"Voice")
	if voice_idx < 0:
		voice_idx = AudioServer.bus_count
		AudioServer.add_bus(voice_idx)
		AudioServer.set_bus_name(voice_idx, &"Voice")
		AudioServer.set_bus_send(voice_idx, &"SFX")
	if AudioServer.get_bus_effect_count(voice_idx) == 0:
		var eq := AudioEffectEQ6.new()
		eq.set_band_gain_db(0, -3.5)
		eq.set_band_gain_db(1, -1.5)
		eq.set_band_gain_db(2, 1.0)
		eq.set_band_gain_db(3, 0.0)
		eq.set_band_gain_db(4, -1.2)
		eq.set_band_gain_db(5, -3.0)
		AudioServer.add_bus_effect(voice_idx, eq)
		var compressor := AudioEffectCompressor.new()
		compressor.threshold = -14.0
		compressor.ratio = 2.2
		compressor.attack_us = 15000.0
		compressor.release_ms = 180.0
		compressor.gain = 1.0
		compressor.mix = 0.7
		AudioServer.add_bus_effect(voice_idx, compressor)


static func set_bus_percent(bus_name: StringName, percent: float) -> void:
	ensure_audio_buses()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped := clampf(percent, 0.0, 100.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped / 100.0, 0.001)))
	AudioServer.set_bus_mute(idx, clamped <= 0.05)


static func get_bus_percent(bus_name: StringName) -> float:
	ensure_audio_buses()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return 100.0
	if AudioServer.is_bus_mute(idx):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(idx)) * 100.0, 0.0, 100.0)


static func load_and_apply() -> Dictionary:
	ensure_audio_buses()
	var master := 100.0
	var music := 100.0
	var sfx := 100.0
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		master = clampf(float(config.get_value("audio", "master", 100.0)), 0.0, 100.0)
		music = clampf(float(config.get_value("audio", "music", 100.0)), 0.0, 100.0)
		sfx = clampf(float(config.get_value("audio", "sfx", 100.0)), 0.0, 100.0)
	set_bus_percent(&"Master", master)
	set_bus_percent(&"Music", music)
	set_bus_percent(&"SFX", sfx)
	return {"master": master, "music": music, "sfx": sfx}


static func save(master: float, music: float, sfx: float) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("audio", "master", clampf(master, 0.0, 100.0))
	config.set_value("audio", "music", clampf(music, 0.0, 100.0))
	config.set_value("audio", "sfx", clampf(sfx, 0.0, 100.0))
	config.save(SETTINGS_PATH)


static func is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


static func toggle_fullscreen() -> bool:
	if is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		return false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	return true


static func fullscreen_label() -> String:
	return "Режим: Полный экран" if is_fullscreen() else "Режим: В окне"


static func make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = BG_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 22.0
	style.content_margin_bottom = 24.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 10
	return style


static func _button_style(bg: Color, border: Color, border_width := 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


static func make_button(parent: Control, title: String, action: Callable, min_size := Vector2(220, 42)) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = min_size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", CASE_FONT)
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", WARM_WHITE)
	button.add_theme_color_override("font_hover_color", Color("fff6e5"))
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_focus_color", Color("fff6e5"))
	button.add_theme_color_override("font_disabled_color", Color("8a7660"))
	button.add_theme_stylebox_override("normal", _button_style(Color("382419"), BORDER_COLOR))
	button.add_theme_stylebox_override("hover", _button_style(Color("4d3223"), GOLD))
	button.add_theme_stylebox_override("pressed", _button_style(Color("271811"), Color("ffd068")))
	button.add_theme_stylebox_override("focus", _button_style(Color("4d3223"), GOLD, 2))
	button.add_theme_stylebox_override("disabled", _button_style(Color("241812aa"), Color("5a3f28")))
	parent.add_child(button)
	button.pressed.connect(action)
	return button


static func _slider_knob(highlighted: bool) -> ImageTexture:
	if highlighted and _knob_hover != null:
		return _knob_hover
	if not highlighted and _knob_normal != null:
		return _knob_normal
	const SIZE := 20
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var center := Vector2(9.5, 9.5)
	var fill := Color("ffe094") if highlighted else GOLD
	var rim := Color("59371d")
	for y in SIZE:
		for x in SIZE:
			var r := (Vector2(float(x), float(y)) - center).length()
			var alpha := 1.0 - smoothstep(8.2, 9.5, r)
			if alpha <= 0.001:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var border_mix := smoothstep(6.2, 7.6, r)
			var col := fill.lerp(rim, border_mix)
			col.a = alpha
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	if highlighted:
		_knob_hover = tex
	else:
		_knob_normal = tex
	return tex


static func make_slider_row(parent: Control, title: String, bus_name: StringName, on_changed: Callable) -> HSlider:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	parent.add_child(box)

	var header := HBoxContainer.new()
	box.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_override("font", CASE_FONT)
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", WARM_WHITE)
	header.add_child(title_lbl)

	var val_lbl := Label.new()
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_override("font", CASE_FONT)
	val_lbl.add_theme_font_size_override("font_size", 16)
	val_lbl.add_theme_color_override("font_color", GOLD)
	header.add_child(val_lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.custom_minimum_size = Vector2(290.0, 24.0)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var groove := StyleBoxFlat.new()
	groove.bg_color = Color("140d09")
	groove.border_color = Color("6e4a2b")
	groove.set_border_width_all(1)
	groove.set_corner_radius_all(4)
	groove.content_margin_top = 4.0
	groove.content_margin_bottom = 4.0

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("c98f42")
	fill.set_corner_radius_all(4)

	var fill_hi := StyleBoxFlat.new()
	fill_hi.bg_color = GOLD
	fill_hi.set_corner_radius_all(4)

	slider.add_theme_stylebox_override("slider", groove)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
	slider.add_theme_icon_override("grabber", _slider_knob(false))
	slider.add_theme_icon_override("grabber_highlight", _slider_knob(true))

	var initial := roundf(get_bus_percent(bus_name))
	slider.value = initial
	val_lbl.text = "%d%%" % roundi(initial)
	slider.value_changed.connect(func(percent: float) -> void:
		set_bus_percent(bus_name, percent)
		val_lbl.text = "%d%%" % roundi(percent)
		if on_changed.is_valid():
			on_changed.call())
	box.add_child(slider)
	return slider


static func build_volume_controls(parent: Control) -> Array[Dictionary]:
	var save_all := func() -> void:
		save(
			get_bus_percent(&"Master"),
			get_bus_percent(&"Music"),
			get_bus_percent(&"SFX")
		)
	var rows: Array[Dictionary] = []
	for pair: Array in [
		["Общая громкость", &"Master"],
		["Музыка", &"Music"],
		["Звуки и голос", &"SFX"],
	]:
		var slider := make_slider_row(parent, pair[0], pair[1], save_all)
		rows.append({"bus": pair[1], "slider": slider})
	return rows


static func sync_volume_controls(rows: Array[Dictionary]) -> void:
	for row in rows:
		var slider: HSlider = row.slider
		if is_instance_valid(slider):
			slider.value = roundf(get_bus_percent(row.bus))
