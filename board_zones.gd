extends Node3D

enum Kind { TELEPORT, SPEED, POWER, SHRINK, GROW }

const SPEED_MULTIPLIER := 1.5
const POWER_MULTIPLIER := 1.35
const SHRINK_SCALE := 0.75
const GROW_SCALE := 1.30
const SHADER := preload("res://assets/FX/board_zone.gdshader")
const FLASH_SHADER := preload("res://assets/FX/board_zone_flash.gdshader")
const NOISE_TEXTURE := preload("res://assets/FX/board_zone_noise.png")
const OUTLINE_SEGMENTS := 96
const PUDDLE_HEIGHT := 0.062
const PUDDLE_RINGS := [0.12, 0.25, 0.38, 0.51, 0.63, 0.74, 0.83, 0.90, 0.95, 0.976, 0.992, 1.0]
const COLORS := [
	Color("827dff"), Color("ffb347"), Color("f078d7"), Color("56e3dc"), Color("a3db5d"),
]

class Zone extends MeshInstance3D:
	var kind: Kind
	var center: Vector2
	var radii: Vector2
	var shape_phase: float
	var ink: ShaderMaterial
	var _pulse: Tween

	func boundary_radius(angle: float) -> float:
		return 1.0 + 0.13 * sin(3.0 * angle + shape_phase) + 0.07 * cos(5.0 * angle - shape_phase * 1.7)

	func contains(point: Vector2) -> bool:
		var p := (point - center) / radii
		if p.length_squared() > 1.21 * 1.21:
			return false
		var boundary := boundary_radius(p.angle())
		return p.length_squared() <= boundary * boundary

	func entry_fraction(from: Vector2, to: Vector2) -> float:
		if contains(from):
			return 0.0
		if from.is_equal_approx(to):
			return INF
		var closest := Geometry2D.get_closest_point_to_segment(center, from, to)
		var extent := maxf(radii.x, radii.y) * 1.21
		if closest.distance_squared_to(center) > extent * extent:
			return INF
		var steps := maxi(1, ceili(from.distance_to(to) / 0.055))
		for step in range(1, steps + 1):
			var fraction := float(step) / steps
			if not contains(from.lerp(to, fraction)):
				continue
			var outside := float(step - 1) / steps
			for _i in 5:
				var midpoint := (outside + fraction) * 0.5
				if contains(from.lerp(to, midpoint)):
					fraction = midpoint
				else:
					outside = midpoint
			return fraction
		return INF

	func pulse() -> void:
		if _pulse and _pulse.is_running():
			_pulse.kill()
		_pulse = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_pulse.tween_method(func(value: float) -> void:
			ink.set_shader_parameter("impact", value), 1.0, 0.0, 0.62)


var fields: Array[Zone] = []
static var _flash_mesh: PlaneMesh


func at(point: Vector3) -> Zone:
	for zone in fields:
		if zone.contains(Vector2(point.x, point.z)):
			return zone
	return null


func first_entry(from: Vector3, to: Vector3, visited: int) -> Zone:
	var first: Zone
	var earliest := INF
	for zone in fields:
		if visited & (1 << zone.kind):
			continue
		var entry := zone.entry_fraction(Vector2(from.x, from.z), Vector2(to.x, to.z))
		if entry < earliest:
			first = zone
			earliest = entry
	return first


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	fields.clear()


func add_field(kind: Kind, point: Vector3, shape_phase: float) -> void:
	var zone := Zone.new()
	zone.kind = kind
	zone.center = Vector2(point.x, point.z)
	zone.radii = Vector2(0.47, 0.43)
	zone.shape_phase = shape_phase
	zone.name = Kind.keys()[kind].capitalize()
	zone.position = point + Vector3.UP * 0.002
	zone.ink = _style(zone.kind, zone.radii, zone.shape_phase)
	zone.ink.set_shader_parameter("reveal", 0.0)
	zone.extra_cull_margin = 0.012
	_mount(zone, _puddle_mesh(zone), zone.ink)
	fields.append(zone)
	var reveal := zone.create_tween().set_trans(Tween.TRANS_SINE)
	reveal.tween_method(func(amount: float) -> void:
		zone.ink.set_shader_parameter("reveal", amount), 0.0, 1.0, 0.48)


func flash(point: Vector3, kind: Kind, strength := 1.0) -> void:
	var effect := MeshInstance3D.new()
	var ink := ShaderMaterial.new()
	ink.shader = FLASH_SHADER
	ink.set_shader_parameter("noise_texture", NOISE_TEXTURE)
	ink.set_shader_parameter("tint", COLORS[kind])
	ink.set_shader_parameter("strength", strength)
	effect.position = point
	if _flash_mesh == null:
		_flash_mesh = PlaneMesh.new()
		_flash_mesh.size = Vector2.ONE * (0.37 * 2.8)
	_mount(effect, _flash_mesh, ink)
	var tween := effect.create_tween()
	tween.tween_method(func(progress: float) -> void:
		ink.set_shader_parameter("progress", progress), 0.0, 1.0, 0.57)
	tween.tween_callback(effect.queue_free)


func _style(kind: Kind, radii: Vector2, shape_phase: float) -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = SHADER
	# Draw the liquid before transparent board cues and teleport flashes.
	ink.render_priority = -6
	ink.set_shader_parameter("noise_texture", NOISE_TEXTURE)
	ink.set_shader_parameter("kind", int(kind))
	ink.set_shader_parameter("tint", COLORS[kind])
	ink.set_shader_parameter("radii", radii)
	ink.set_shader_parameter("shape_phase", shape_phase)
	ink.set_shader_parameter("stream_axis", Vector2.from_angle(shape_phase * 0.52))
	return ink


func _puddle_mesh(zone: Zone) -> ArrayMesh:
	# The top follows the gameplay outline. Extra rings round off the wet edge.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_uv2(Vector2.ZERO)
	surface.add_vertex(Vector3.UP * PUDDLE_HEIGHT)
	for radius: float in PUDDLE_RINGS:
		var height := PUDDLE_HEIGHT * sqrt(1.0 - pow(radius, 4.0))
		for segment in OUTLINE_SEGMENTS:
			var angle := TAU * segment / OUTLINE_SEGMENTS
			var point := Vector2.from_angle(angle) * zone.boundary_radius(angle) * zone.radii * radius
			var swell := 1.0 + 0.15 * radius * sin(angle * 2.0 + zone.shape_phase)
			surface.set_uv2(Vector2(radius, 0.0))
			surface.add_vertex(Vector3(point.x, height * swell, point.y))

	var bottom := 1 + PUDDLE_RINGS.size() * OUTLINE_SEGMENTS
	surface.set_uv2(Vector2.RIGHT)
	surface.add_vertex(Vector3.DOWN * 0.010)
	for ring in PUDDLE_RINGS.size():
		var start := 1 + ring * OUTLINE_SEGMENTS
		var inner := start - OUTLINE_SEGMENTS
		for segment in OUTLINE_SEGMENTS:
			var next := (segment + 1) % OUTLINE_SEGMENTS
			surface.add_index(0 if ring == 0 else inner + segment)
			surface.add_index(start + segment)
			surface.add_index(start + next)
			if ring > 0:
				surface.add_index(inner + segment)
				surface.add_index(start + next)
				surface.add_index(inner + next)
	var edge := bottom - OUTLINE_SEGMENTS
	for segment in OUTLINE_SEGMENTS:
		surface.add_index(bottom)
		surface.add_index(edge + (segment + 1) % OUTLINE_SEGMENTS)
		surface.add_index(edge + segment)
	surface.generate_normals()
	return surface.commit()


func _mount(mark: MeshInstance3D, mesh: Mesh, ink: ShaderMaterial) -> void:
	mark.mesh = mesh
	mark.material_override = ink
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
