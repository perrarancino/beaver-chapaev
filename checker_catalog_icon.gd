extends Control

const Props := preload("res://checker_props.gd")
const Zones := preload("res://board_zones.gd")
const SHADOW := Color("18100f")
const SILHOUETTE := Color("211716")
const EDGE := Color("785638")
const GOLD := Color("efbd7b")

var potion := false
var highlighted := false:
	set(value):
		highlighted = value
		queue_redraw()
var _preview: Texture2D
var _reveal := 0.0


func show_item(effect: int) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(256, 176)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED if OS.has_feature("web") else Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)

	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("ffdabc")
	environment.environment.ambient_light_energy = 0.65
	viewport.add_child(environment)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -32, 0)
	key.light_color = Color("fff1d7")
	key.light_energy = 1.5
	viewport.add_child(key)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.48
	camera.position = Vector3(0, 0.24, 0.72)
	viewport.add_child(camera)
	if potion:
		var flask := Props.flask(Zones.COLORS[effect])
		flask.scale *= 0.82
		flask.rotation.z = -0.17
		viewport.add_child(flask)
		camera.look_at(Vector3(0, 0.027, 0))
	else:
		var model := Node3D.new()
		viewport.add_child(model)
		var piece := Props.checker(model, effect)
		piece.rotation = Vector3(0.72, -0.18, -0.12)
		piece.scale *= 1.13
		camera.look_at(Vector3.ZERO)

	_preview = viewport.get_texture()
	queue_redraw()


func animate_open(effect: int) -> Tween:
	show_item(effect)
	_reveal = 0.001
	queue_redraw()
	var animation := create_tween()
	animation.tween_method(_set_reveal, _reveal, 1.0, 0.82)
	animation.tween_callback(_set_reveal.bind(0.0))
	return animation


func _set_reveal(value: float) -> void:
	_reveal = value
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5 - Vector2(0, 3 if highlighted else 0)
	var turn := smoothstep(0.08, 0.62, _reveal)
	var locked := _preview == null or (_reveal > 0.0 and turn < 0.5)
	var squash := maxf(absf(cos(PI * turn)), 0.025)
	var jump := sin(PI * turn) * 13.0
	var zoom := (1.30 if highlighted else 1.20) + 0.17 * sin(PI * smoothstep(0.34, 1.0, _reveal))
	_ellipse(center + Vector2(0, 24), Vector2(27 - jump * 0.55, 6), SHADOW)
	draw_set_transform(center - Vector2(0, jump), 0.0, Vector2(squash * zoom, zoom))
	if locked:
		_draw_silhouette()
	else:
		draw_texture_rect(_preview, Rect2(-58, -40, 116, 80), false)
	draw_set_transform(Vector2.ZERO)
	_draw_sparks(center)


func _draw_silhouette() -> void:
	var question_y := 1.0
	if potion:
		var neck := PackedVector2Array([
			Vector2(-10, -7), Vector2(-7, -17), Vector2(-9, -17), Vector2(-9, -23),
			Vector2(9, -23), Vector2(9, -17), Vector2(7, -17), Vector2(10, -7),
		])
		draw_colored_polygon(neck, SILHOUETTE)
		draw_polyline(neck, EDGE, 1.3, true)
		_ellipse(Vector2(0, 7), Vector2(19, 17), SILHOUETTE, EDGE)
		question_y = 9.0
	else:
		_ellipse(Vector2(0, 5), Vector2(31, 21), SHADOW, EDGE)
		_ellipse(Vector2(0, -1), Vector2(31, 20), SILHOUETTE, EDGE)
		_ellipse(Vector2(0, -1), Vector2(24, 15), SILHOUETTE, Color("4e372a"))
	var font := get_theme_default_font()
	var mark_size := 20
	var mark_width := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, mark_size).x
	var baseline := question_y + (font.get_ascent(mark_size) - font.get_descent(mark_size)) * 0.5
	draw_string(font, Vector2(-mark_width * 0.5, baseline), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, mark_size, GOLD)


func _ellipse(center: Vector2, radii: Vector2, fill: Color, edge := Color.TRANSPARENT) -> void:
	var outline := PackedVector2Array()
	for i in 48:
		outline.append(center + Vector2.from_angle(TAU * i / 48.0) * radii)
	draw_colored_polygon(outline, fill)
	if edge.a > 0.0:
		outline.append(outline[0])
		draw_polyline(outline, edge, 1.3, true)


func _draw_sparks(center: Vector2) -> void:
	var spread := clampf(inverse_lerp(0.31, 1.0, _reveal), 0.0, 1.0)
	if spread <= 0.0 or spread >= 1.0:
		return
	var distance := ease(spread, 0.48)
	var fade := pow(1.0 - spread, 1.7)
	draw_arc(center, lerpf(12.0, 45.0, distance), 0.0, TAU, 48, Color(GOLD, fade * 0.63), 1.5, true)
	for i in 10:
		var direction := Vector2.from_angle(TAU * i / 10.0 + 0.24)
		var point := center + direction * lerpf(13.0, 38.0 + 7.0 * (i % 3), distance)
		var color := Color(GOLD.lerp(Color("fff6dc"), float(i % 2) * 0.65), fade)
		draw_line(point, point - direction * (3.0 + 6.0 * fade), color, 1.7, true)
		draw_circle(point, 1.6, color, true, -1.0, true)
