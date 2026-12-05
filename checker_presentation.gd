extends Node3D

signal play_requested
signal reward_selected(index: int)

enum MenuItem { ROGUELIKE, FRIENDS, CHECKERS, SETTINGS }

const Run := preload("res://checker_run.gd")
const Props := preload("res://checker_props.gd")
const Profile := preload("res://checker_profile.gd")
const Zones := preload("res://board_zones.gd")
const CatalogIcon := preload("res://checker_catalog_icon.gd")
const FONT := preload("res://assets/fonts/FF_troublemarker.otf")
const WARM_WHITE := Color("ffead0")
const GOLD := Color("efbd7b")
const PLAQUE_SIZE := Vector2(1.65, 0.42)
const ENGRAVING_RESOLUTION := Vector2i(768, 192)
const PLAQUE_HITBOX := AABB(
	Vector3(-PLAQUE_SIZE.x * 0.5, -PLAQUE_SIZE.y * 0.5, Props.PLAQUE_BACK),
	Vector3(PLAQUE_SIZE.x, PLAQUE_SIZE.y, Props.PLAQUE_FRONT - Props.PLAQUE_BACK))
const REWARD_SPACING := 0.82
const REWARD_DEPTH := 2.15
const SHADE_DEPTH := 2.62
const MENU_DEPTH := 0.95
const MENU_SCALE := 0.26
const ACTIVE_MENU_ITEMS := [MenuItem.ROGUELIKE, MenuItem.CHECKERS, MenuItem.SETTINGS]
const CATALOG_ITEM_SIZE := Vector2(104, 103)
const CATALOG_ITEM_GAP := 12
const CATALOG_SECTION_GAP := 30

var camera: Camera3D
var profile: Profile
var mode := ""
var _group: Node3D
var _items: Array[Dictionary] = []
var _shade: MeshInstance3D
var _shade_material: StandardMaterial3D
var _light: OmniLight3D
var _fill: OmniLight3D
var _hearth_light: OmniLight3D
var _menu_firelight: OmniLight3D
var _interface: CanvasLayer
var _page: Control
var _catalog_scroll: ScrollContainer
var _clock := 0.0
var _focus := -1
var _hovered := -1
var _accepting := false
var _notice := ""


func setup(view: Camera3D, wallet: Profile, hearth_light: OmniLight3D) -> void:
	camera = view
	profile = wallet
	_hearth_light = hearth_light
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_shade_material = StandardMaterial3D.new()
	_shade_material.albedo_color = Color(0.025, 0.018, 0.017, 0.0)
	_shade_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shade_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shade_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shade_material.render_priority = -20
	_shade = Props.mesh(self, quad, _shade_material, Vector3(0, 0, -SHADE_DEPTH))
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade.hide()

	_light = _prop_light(Vector3(-1.2, 1.4, -0.45), Color("ffdbb4"), 2.15)
	_fill = _prop_light(Vector3(1.1, 0.55, -1.25), Color("b5d9ff"), 1.06)
	_menu_firelight = _prop_light(Vector3.ZERO, _hearth_light.light_color, 0.0)
	_menu_firelight.omni_range = 1.68
	_menu_firelight.omni_attenuation = 1.4
	_menu_firelight.hide()
	_interface = CanvasLayer.new()
	_interface.layer = 3
	add_child(_interface)
	get_viewport().size_changed.connect(_layout)


func _prop_light(point: Vector3, color: Color, energy: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = point
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.light_cull_mask = Props.PROP_LAYER
	lamp.omni_range = 5.0
	add_child(lamp)
	return lamp


func show_menu(notice := "") -> void:
	_clear_page()
	_new_group()
	_notice = notice
	mode = "menu"
	_group.position.z = -MENU_DEPTH
	var names := ["Рогалик", "With Friends", "Шашки", "Настройки"]
	var rows := [0.59, 0.10, -0.52, -1.00]
	for i in names.size():
		var item := Node3D.new()
		item.position = Vector3(0, rows[i], 0)
		_group.add_child(item)
		item.rotation = Vector3(-0.075, 0.15 + i * 0.021, (i - 1) * 0.018)
		var engraving := _engraving_mask(item, names[i])
		var wood := Props.plaque(item, PLAQUE_SIZE, engraving, float(i) * 5.3)
		if i == MenuItem.FRIENDS:
			wood.set_shader_parameter("brightness", 0.72)
		_items.append({"node": item, "wood": wood, "highlight": 0.0, "rest": item.rotation})
	_sign(_group, "Скоро", Vector3(0, -0.21, 0), 0.0026, GOLD)
	if not notice.is_empty():
		_sign(_group, notice, Vector3(-0.2, -1.32, 0), 0.0034, GOLD)
	Props.overlay_layers(_group)
	_layout()
	_menu_firelight.show()
	_update_firelight()
	_accepting = true


func _update_firelight() -> void:
	# Reproject the room's firelight onto the near plane where the wooden signs sit.
	var projected := camera.unproject_position(_hearth_light.global_position)
	var point := camera.to_local(camera.project_position(projected, 0.62))
	point.x += 0.017 * sin(_clock * 3.8)
	point.y += 0.023 * sin(_clock * 5.6 + 0.5)
	var shimmer := 1.0 + 0.077 * sin(_clock * 9.3) + 0.032 * sin(_clock * 17.8 + 0.8)
	var intensity := maxf(0.0, (_hearth_light.light_energy - 1.48) * 1.02) * shimmer
	_menu_firelight.position = point
	_menu_firelight.light_energy = intensity * 1.10
	for item in _items:
		var wood: ShaderMaterial = item.wood
		wood.set_shader_parameter("fire_point", point)
		wood.set_shader_parameter("fire_energy", intensity)


func _engraving_mask(parent: Node, title: String) -> Texture2D:
	var canvas := SubViewport.new()
	canvas.name = &"EngravingMask"
	canvas.size = ENGRAVING_RESOLUTION
	canvas.disable_3d = true
	canvas.transparent_bg = true
	parent.add_child(canvas)
	var letter_mask := Label.new()
	letter_mask.text = title
	letter_mask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter_mask.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	letter_mask.add_theme_font_override("font", FONT)
	const BASE_SIZE := 82
	var title_width := FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, BASE_SIZE).x
	var font_size := floori(BASE_SIZE * minf(1.0, ENGRAVING_RESOLUTION.x * 0.68 / maxf(title_width, 1.0)))
	letter_mask.add_theme_font_size_override("font_size", font_size)
	letter_mask.add_theme_color_override("font_color", Color.WHITE)
	letter_mask.add_theme_constant_override("outline_size", 0)
	canvas.add_child(letter_mask)
	letter_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var optical_offset := roundf(font_size * 0.25)
	letter_mask.offset_top = optical_offset
	letter_mask.offset_bottom = optical_offset
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	return canvas.get_texture()


func leave_menu() -> void:
	_accepting = false
	mode = ""
	var moving := _group
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(moving, "position:y", moving.position.y - 0.22, 0.28)
	tween.parallel().tween_property(moving, "scale", moving.scale * 0.62, 0.28)
	tween.tween_callback(_clear_group)


func show_rewards(rewards: Array[Dictionary], note: String) -> void:
	mode = "rewards"
	_new_group()
	_group.position.z = -REWARD_DEPTH
	_group.hide()
	_sign(_group, "Выбери награду", Vector3(0, 0.64, 0), 0.0037)
	_sign(_group, note, Vector3(0, 0.49, 0), 0.0022, GOLD)
	for i in rewards.size():
		_add_reward(rewards[i], i)
	Props.overlay_layers(_group)
	_layout()
	_shade.show()
	var entrance := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	entrance.tween_method(_dim, 0.0, 0.72, 0.38)
	entrance.tween_callback(_group.show)
	entrance.tween_method(_lift_rewards, 0.0, 1.0, 0.36)
	await entrance.finished
	_accepting = true


func rewards_are_ready() -> bool:
	return mode == "rewards" and _accepting


func hide_rewards() -> void:
	_accepting = false
	var exit := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	exit.tween_method(_lift_rewards, 1.0, 0.0, 0.23)
	exit.parallel().tween_method(_dim, 0.72, 0.0, 0.28)
	await exit.finished
	_shade.hide()
	_clear_group()
	mode = ""


func _add_reward(reward: Dictionary, index: int) -> void:
	var anchor := Node3D.new()
	anchor.position.x = (index - 1) * REWARD_SPACING
	_group.add_child(anchor)
	var spinning := Node3D.new()
	spinning.position.y = 0.015
	anchor.add_child(spinning)
	var title := ""
	var detail := ""
	match reward.kind:
		Run.Reward.RAIL:
			var wall := Props.fortification(0.53, 0.13, 0.27)
			wall.position.y = -0.135
			spinning.add_child(wall)
			title = "Бортик"
			detail = "Отбивает шашки"
		Run.Reward.PIECE:
			var piece := Props.checker(spinning, Checker.Icon.NONE)
			piece.scale = Vector3.ONE * 1.36
			piece.rotation.x = PI * 0.30
			title = "Ещё шашка"
			detail = "Поставь на стол"
		Run.Reward.ABILITY:
			var piece := Props.checker(spinning, reward.effect)
			piece.scale = Vector3.ONE * 1.40
			piece.rotation.x = PI * 0.30
			title = Checker.ICON_NAMES[reward.effect]
			detail = "Усиль шашку"
		Run.Reward.PUDDLE:
			var flask := Props.flask(Zones.COLORS[reward.effect])
			flask.rotation.z = -0.14
			spinning.add_child(flask)
			title = Profile.POTIONS[reward.effect].name
			detail = "Разлей на столе"
	var caption := _sign(anchor, title, Vector3(0, -0.34, 0), 0.0022)
	_sign(anchor, detail, Vector3(0, -0.47, 0), 0.00165, GOLD)
	_items.append({"node": anchor, "spin": spinning, "caption": caption, "half": Vector2(0.38, 0.44)})


func _dim(amount: float) -> void:
	_shade_material.albedo_color.a = amount


func _lift_rewards(progress: float) -> void:
	_group.position.y = (progress - 1.0) * 0.24
	_group.scale = Vector3.ONE * _fit() * lerpf(0.75, 1.0, progress)


func _new_group() -> void:
	_clear_group()
	_group = Node3D.new()
	add_child(_group)


func _clear_group() -> void:
	_menu_firelight.hide()
	_items.clear()
	_focus = -1
	_hovered = -1
	if is_instance_valid(_group):
		_group.hide()
		_group.queue_free()
	_group = null


func _sign(parent: Node3D, text: String, point: Vector3, pixel_size: float, color := WARM_WHITE) -> Label3D:
	var label := Label3D.new()
	label.font = FONT
	label.font_size = 64
	label.outline_size = 9
	label.outline_modulate = Color("33221e")
	label.modulate = color
	label.pixel_size = pixel_size * 30.0 / label.font_size
	label.text = text
	label.position = point
	parent.add_child(label)
	return label


func _fit() -> float:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	return clampf(aspect / (1.28 if mode == "rewards" else 0.94), 0.4, 1.0)


func _layout() -> void:
	if mode == "shop" and is_instance_valid(_catalog_scroll):
		_layout_catalog()
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	var half_height := SHADE_DEPTH * tan(deg_to_rad(camera.fov * 0.5))
	_shade.scale = Vector3(2.02 * half_height * aspect, 2.02 * half_height, 1)
	if not is_instance_valid(_group):
		return
	_group.scale = Vector3.ONE * _fit()
	if mode == "menu":
		_group.scale *= MENU_SCALE
		var offset := clampf((aspect - 0.96) * 0.47, 0.0, 0.41)
		_group.position.x = offset


func update(delta: float, cursor: Vector2) -> void:
	if mode not in ["menu", "rewards"] or not is_instance_valid(_group):
		return
	_clock += delta
	if mode == "menu":
		_update_firelight()
	_hovered = _item_at(cursor) if _accepting else -1
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if _hovered >= 0 else Input.CURSOR_ARROW)
	var highlight := _hovered if _hovered >= 0 else _focus
	var blend := 1.0 - exp(-delta * 12.0)
	for i in _items.size():
		var item := _items[i]
		var active := i == highlight
		if mode == "menu":
			_tilt_plaque(item, active, i == _hovered, cursor, blend)
		else:
			var spin: Node3D = item.spin
			spin.rotation.y = wrapf(spin.rotation.y + delta * (1.6 if active else 0.78), -PI, PI)
			spin.rotation.z = sin(_clock * 1.8 + i) * 0.095
			spin.position.y = 0.025 + sin(_clock * 2.3 + i * 1.1) * 0.055
			spin.scale = spin.scale.lerp(Vector3.ONE * (1.16 if active else 1.0), blend)
			item.caption.modulate = GOLD if active else WARM_WHITE


func _tilt_plaque(item: Dictionary, active: bool, hovered: bool, cursor: Vector2, blend: float) -> void:
	var node: Node3D = item.node
	var tilt: Vector3 = item.rest
	if active:
		var pointer := Vector2.ZERO
		if hovered:
			var offset := cursor - camera.unproject_position(node.global_position)
			var spread := get_viewport().get_visible_rect().size.y * 0.16
			pointer = (offset / maxf(spread, 1.0)).limit_length()
		tilt = Vector3(-0.28 + pointer.y * 0.13, -0.68 + pointer.x * 0.12, 0.035)
	item.highlight = lerpf(item.highlight, 1.0 if active else 0.0, blend)
	var wood: ShaderMaterial = item.wood
	wood.set_shader_parameter("highlight", item.highlight)
	node.position.z = lerpf(node.position.z, 0.17 if active else 0.0, blend)
	node.rotation = node.rotation.lerp(tilt, blend)


func _item_at(cursor: Vector2) -> int:
	var origin := camera.project_ray_origin(cursor)
	var direction := camera.project_ray_normal(cursor)
	if mode == "menu":
		return _plaque_at(origin, direction)
	for i in _items.size():
		var item := _items[i]
		var node: Node3D = item.node
		var spot: Variant = Plane(node.global_basis.z.normalized(), node.global_position).intersects_ray(origin, direction)
		if spot == null:
			continue
		var point := node.to_local(spot)
		var half: Vector2 = item.half
		if absf(point.x) <= half.x and absf(point.y + 0.13) <= half.y:
			return i
	return -1


func _plaque_at(origin: Vector3, direction: Vector3) -> int:
	for i in ACTIVE_MENU_ITEMS:
		var node: Node3D = _items[i].node
		var local_origin := node.to_local(origin)
		var local_direction := node.to_local(origin + direction) - local_origin
		if PLAQUE_HITBOX.intersects_ray(local_origin, local_direction) != null:
			return i
	# Keep the pointer on the same row when the board swings inward at the edges.
	var rest_hit: Variant = Plane(_group.global_basis.z.normalized(), _group.global_position).intersects_ray(origin, direction)
	if rest_hit != null:
		var point := _group.to_local(rest_hit)
		for i in ACTIVE_MENU_ITEMS:
			var node: Node3D = _items[i].node
			if absf(point.x) <= PLAQUE_SIZE.x * 0.5 and absf(point.y - node.position.y) <= PLAQUE_SIZE.y * 0.5:
				return i
	return -1


func handle_input(event: InputEvent) -> bool:
	if mode in ["shop", "settings"]:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			show_menu(_notice)
			return true
		return false
	if not _accepting or _items.is_empty():
		return false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var item := _item_at(event.position)
		if item >= 0:
			_activate(item)
			return true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_TAB]:
			var direction := -1 if event.keycode in [KEY_LEFT, KEY_UP] or event.shift_pressed else 1
			var selectable := ACTIVE_MENU_ITEMS if mode == "menu" else range(_items.size())
			var current := selectable.find(_focus)
			var next := posmod((0 if direction < 0 and current < 0 else current) + direction, selectable.size())
			_focus = selectable[next]
			return true
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_activate(maxi(_focus, 0))
			return true
	return false


func _activate(index: int) -> void:
	_accepting = false
	if mode == "rewards":
		reward_selected.emit(index)
	else:
		match index:
			MenuItem.ROGUELIKE: play_requested.emit()
			MenuItem.CHECKERS: _open_shop()
			MenuItem.SETTINGS: _open_settings()


func _show_page(shade: Color) -> void:
	_clear_group()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	_page = CenterContainer.new()
	_interface.add_child(_page)
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = shade
	_interface.add_child(backdrop)
	_interface.move_child(backdrop, 0)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _new_page(title: String) -> VBoxContainer:
	_show_page(Color(0.045, 0.026, 0.019, 0.76))
	var panel := PanelContainer.new()
	_page.add_child(panel)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("2b1d19")
	frame.border_color = Color("805831")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(12)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_content_margin(side, 18)
	panel.add_theme_stylebox_override("panel", frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	_text(column, title, 30, WARM_WHITE)
	return column


func _open_shop() -> void:
	mode = "shop"
	_show_page(Color(0.033, 0.022, 0.018, 0.81))
	_page.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_page.gui_input.connect(_catalog_background_input)

	_catalog_scroll = ScrollContainer.new()
	_catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_catalog_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_catalog_scroll.follow_focus = true
	_page.add_child(_catalog_scroll)

	var catalog := VBoxContainer.new()
	catalog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	catalog.add_theme_constant_override("separation", CATALOG_SECTION_GAP)
	_catalog_scroll.add_child(catalog)
	_add_catalog_items(catalog, Profile.ABILITIES, false)
	_add_catalog_items(catalog, Profile.POTIONS, true)
	_layout_catalog()


func _layout_catalog() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var window_width := float(get_window().size.x)
	# Keep the icons readable when the game's virtual canvas shrinks to a narrow window.
	var page_scale := maxf(1.0, viewport_size.x / maxf(window_width, 1.0))
	var area := viewport_size / page_scale
	_page.scale = Vector2.ONE * page_scale
	_page.size = area

	var max_width := CATALOG_ITEM_SIZE.x * 5 + CATALOG_ITEM_GAP * 4
	var width := clampf(area.x - 32.0, CATALOG_ITEM_SIZE.x, max_width)
	var stride := CATALOG_ITEM_SIZE.x + CATALOG_ITEM_GAP
	var columns := maxi(1, floori((width + CATALOG_ITEM_GAP) / stride))
	var checker_rows := ceili(float(Profile.ABILITIES.size()) / columns)
	var potion_rows := ceili(float(Profile.POTIONS.size()) / columns)
	var rows := checker_rows + potion_rows
	var height := rows * CATALOG_ITEM_SIZE.y + (rows - 2) * CATALOG_ITEM_GAP + CATALOG_SECTION_GAP
	_catalog_scroll.custom_minimum_size = Vector2(width, minf(height, maxf(area.y - 52.0, 64.0)))


func _catalog_background_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _catalog_scroll.get_rect().has_point(event.position):
			_page.accept_event()
			show_menu(_notice)


func _add_catalog_items(parent: VBoxContainer, items: Dictionary, potion: bool) -> void:
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("h_separation", CATALOG_ITEM_GAP)
	row.add_theme_constant_override("v_separation", CATALOG_ITEM_GAP)
	parent.add_child(row)
	var empty_style := StyleBoxEmpty.new()
	for effect: int in items:
		var button := Button.new()
		button.custom_minimum_size = CATALOG_ITEM_SIZE
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(state, empty_style)
		row.add_child(button)

		var content := VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", 0)
		button.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var icon := CatalogIcon.new()
		icon.potion = potion
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(icon)
		var caption := _text(content, "", 13, GOLD)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.custom_minimum_size.y = 24
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.add_theme_color_override("font_outline_color", Color("170f0c"))
		caption.add_theme_constant_override("outline_size", 5)

		_write_catalog_caption(effect, potion, button, caption)
		if profile.is_unlocked(effect, potion):
			icon.show_item(effect)
		var highlight := func() -> void:
			icon.highlighted = button.is_hovered() or button.has_focus()
		button.mouse_entered.connect(highlight)
		button.mouse_exited.connect(highlight)
		button.focus_entered.connect(highlight)
		button.focus_exited.connect(highlight)
		button.pressed.connect(_open_catalog_item.bind(effect, potion, button, icon, caption))


func _write_catalog_caption(effect: int, potion: bool, button: Button, caption: Label) -> void:
	var unlocked := profile.is_unlocked(effect, potion)
	var title: String
	if unlocked:
		title = Profile.POTIONS[effect].name if potion else Checker.ICON_NAMES[effect]
	else:
		title = "%d монет" % profile.cost(effect, potion)
	_set_catalog_caption(caption, title, WARM_WHITE if unlocked else GOLD)
	var locked_name := "Закрытое зелье" if potion else "Закрытая шашка"
	button.accessibility_name = title if unlocked else "%s, %s" % [locked_name, title]
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if unlocked else Control.CURSOR_POINTING_HAND


func _set_catalog_caption(caption: Label, title: String, color: Color) -> void:
	const FONT_SIZE := 13
	var width := FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var fit := minf(1.0, (CATALOG_ITEM_SIZE.x - 4.0) / maxf(width, 1.0))
	caption.add_theme_font_size_override("font_size", maxi(9, floori(FONT_SIZE * fit)))
	caption.add_theme_color_override("font_color", color)
	caption.text = title


func _open_catalog_item(effect: int, potion: bool, button: Button, icon: CatalogIcon, caption: Label) -> void:
	if profile.is_unlocked(effect, potion):
		return
	var result := profile.buy(effect, potion)
	if result != OK:
		var message := "Мало монет" if result == ERR_UNAVAILABLE else "Ошибка покупки"
		if caption.text != message:
			_set_catalog_caption(caption, message, WARM_WHITE)
			var feedback := caption.create_tween()
			feedback.tween_interval(0.95)
			feedback.tween_callback(_write_catalog_caption.bind(effect, potion, button, caption))
		return

	caption.modulate.a = 0.0
	await icon.animate_open(effect).finished
	_write_catalog_caption(effect, potion, button, caption)
	caption.create_tween().tween_property(caption, "modulate:a", 1.0, 0.14)


func _open_settings() -> void:
	mode = "settings"
	var column := _new_page("Настройки")
	_text(column, "Громкость", 18, WARM_WHITE)
	var slider := HSlider.new()
	slider.custom_minimum_size.x = minf(310.0, get_viewport().get_visible_rect().size.x - 58.0)
	slider.value = 0.0 if AudioServer.is_bus_mute(0) else db_to_linear(AudioServer.get_bus_volume_db(0)) * 100.0
	slider.value_changed.connect(func(percent: float) -> void:
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(percent / 100.0, 0.001)))
		AudioServer.set_bus_mute(0, is_zero_approx(percent)))
	column.add_child(slider)
	_button(column, "Назад", func() -> void: show_menu(_notice)).grab_focus()


func _text(parent: Control, title: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(90, 38)
	button.add_theme_font_size_override("font_size", 18)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	button.pressed.connect(action)
	return button


func _clear_page() -> void:
	_catalog_scroll = null
	for child in _interface.get_children():
		_interface.remove_child(child)
		child.queue_free()
