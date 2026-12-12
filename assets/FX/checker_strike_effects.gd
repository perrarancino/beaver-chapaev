extends MultiMeshInstance3D

const IMPACT_PLANE := preload("res://assets/FX/checker_impact.tres")
const IMPACT_AGE := preload("res://assets/FX/checker_impact_age.tres")
const ARC_SHADER := preload("res://assets/FX/checker_strike.gdshader")
const MAX_ARCS := 24
const ARC_LIFETIME := 0.29
const MAX_IDLE_BURSTS_PER_COUNT := 4

const ELEMENT_SHADER := preload("res://assets/FX/checker_element_hit.gdshader")
var element_planes := {}
var fragment_meshes := {}
var fragment_scale := Curve.new()
var idle_bursts: Dictionary[int, Array] = {}
var active_bursts: Array[CPUParticles3D] = []

var arc_material := ShaderMaterial.new()
var expires := PackedFloat64Array()
var active := 0
var clock := 0.0


func _ready() -> void:
	for icon in [Checker.Icon.LIGHTNING, Checker.Icon.SNOWFLAKE, Checker.Icon.EXPLOSIVE]:
		var surface := ShaderMaterial.new()
		surface.shader = ELEMENT_SHADER
		surface.set_shader_parameter("element", icon)
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		plane.material = surface
		element_planes[icon] = plane
	fragment_scale.add_point(Vector2(0.0, 1.0))
	fragment_scale.add_point(Vector2(0.65, 0.85))
	fragment_scale.add_point(Vector2(1.0, 0.0))
	for icon in [Checker.Icon.NONE, Checker.Icon.LIGHTNING, Checker.Icon.SNOWFLAKE, Checker.Icon.EXPLOSIVE]:
		fragment_meshes[icon] = _fragment_mesh(icon)
	arc_material.shader = ARC_SHADER
	material_override = arc_material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _arc_mesh()
	multimesh.instance_count = MAX_ARCS
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-4.0, -0.5, -4.0), Vector3(8.0, 2.0, 8.0))
	expires.resize(MAX_ARCS)


func clear() -> void:
	var running := active_bursts.duplicate()
	active_bursts.clear()
	for burst in running:
		if not is_instance_valid(burst) or burst.is_queued_for_deletion():
			continue
		burst.emitting = false
		burst.hide()
		var available: Array = idle_bursts.get_or_add(burst.amount, [])
		if available.size() < MAX_IDLE_BURSTS_PER_COUNT:
			available.append(burst)
		else:
			burst.queue_free()
	active = 0
	multimesh.visible_instance_count = 0


func warm_up(origin: Vector3) -> void:
	impact(origin, Vector3.FORWARD, 0.8, Checker.Icon.NONE)
	impact(origin + Vector3(0.2, 0.0, 0.0), Vector3.FORWARD, 0.8, Checker.Icon.LIGHTNING)
	lightning_arc(origin, origin + Vector3(0.4, 0.0, 0.0))


func tick(delta: float) -> void:
	if active == 0:
		return
	clock += delta
	arc_material.set_shader_parameter("effect_clock", fposmod(clock, 8.0))
	var index := 0
	while index < active:
		if expires[index] > clock:
			index += 1
			continue
		active -= 1
		if index < active:
			multimesh.set_instance_transform(index, multimesh.get_instance_transform(active))
			multimesh.set_instance_custom_data(index, multimesh.get_instance_custom_data(active))
			expires[index] = expires[active]
			multimesh.reset_instance_physics_interpolation(index)
	if multimesh.visible_instance_count != active:
		multimesh.visible_instance_count = active


func _fragment_mesh(icon: Checker.Icon) -> PrimitiveMesh:
	var mote := SphereMesh.new()
	mote.radial_segments = 5
	mote.rings = 2
	mote.radius = 0.024
	mote.height = 0.12
	var tint := Color(1.0, 0.77, 0.36)
	if icon == Checker.Icon.LIGHTNING:
		mote.radius = 0.012
		mote.height = 0.17
		tint = Color(0.16, 0.76, 1.0)
	elif icon == Checker.Icon.EXPLOSIVE or icon == Checker.Icon.SNOWFLAKE:
		mote.height = 0.064
		tint = Color(0.48, 0.87, 1.0) if icon == Checker.Icon.SNOWFLAKE else Color(1.0, 0.38, 0.075)
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.emission_enabled = true
	surface.emission = tint
	surface.emission_energy_multiplier = 0.30 if icon == Checker.Icon.NONE else 0.75
	mote.material = surface
	return mote


func impact(point: Vector3, direction: Vector3, intensity: float, icon := Checker.Icon.NONE) -> void:
	var strength := lerpf(0.72, 1.15, intensity)
	var origin := point + Vector3.UP * (Checker.HALF_HEIGHT + 0.025)
	var ordinary := not element_planes.has(icon)
	var duration := 0.34 if ordinary else 0.18
	var flash := _emitter(origin, 1, duration)
	flash.mesh = element_planes.get(icon, IMPACT_PLANE)
	flash.color_ramp = IMPACT_AGE
	flash.scale = Vector3.ONE * strength
	var camera := get_viewport().get_camera_3d()
	flash.quaternion = Quaternion.IDENTITY
	if camera:
		var toward_camera := origin.direction_to(to_local(camera.global_position))
		flash.quaternion = Quaternion(Vector3.UP, toward_camera)
	flash.rotate_object_local(Vector3.UP, randf_range(-PI, PI))
	_start_burst(flash)

	var mesh: Mesh = fragment_meshes.get(icon, fragment_meshes[Checker.Icon.NONE])
	# The fine layer travels a little farther through its longer lifetime.
	_fragments(origin, direction, mesh, strength, 9, 0.27, 1.0, ordinary)
	_fragments(origin, direction, mesh, strength, 15, 0.39, 0.46, ordinary)


func _emitter(origin: Vector3, count: int, duration: float) -> CPUParticles3D:
	var available: Array = idle_bursts.get_or_add(count, [])
	var burst: CPUParticles3D
	if available.is_empty():
		burst = CPUParticles3D.new()
		burst.emitting = false
		burst.one_shot = true
		burst.amount = count
		burst.explosiveness = 1.0
		burst.gravity = Vector3.ZERO
		burst.local_coords = true
		burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		burst.finished.connect(_recycle_burst.bind(burst))
		add_child(burst)
	else:
		burst = available.pop_back()
	burst.lifetime = duration
	burst.position = origin
	return burst


func _start_burst(burst: CPUParticles3D) -> void:
	active_bursts.append(burst)
	burst.show()
	burst.reset_physics_interpolation()
	burst.restart()


func _recycle_burst(burst: CPUParticles3D) -> void:
	if burst.is_queued_for_deletion():
		return
	active_bursts.erase(burst)
	burst.hide()
	var available := idle_bursts[burst.amount]
	if available.size() < MAX_IDLE_BURSTS_PER_COUNT:
		available.append(burst)
	else:
		burst.queue_free()


func _fragments(origin: Vector3, hit_direction: Vector3, mesh: Mesh, strength: float,
		count: int, duration: float, size_factor: float, ordinary: bool) -> void:
	var burst := _emitter(origin, count, duration)
	burst.mesh = mesh
	burst.direction = (Vector3.UP + hit_direction.normalized() * 0.3).normalized()
	burst.spread = 113.0
	if ordinary:
		# Larger chips rise first, fine sparks carry the impact direction.
		var lift := Vector3.UP * (1.35 if size_factor >= 1.0 else 0.48)
		burst.direction = (lift + hit_direction.normalized()).normalized()
		burst.spread = 44.0 if size_factor >= 1.0 else 31.0
	burst.gravity = Vector3.DOWN * (3.2 if ordinary else 1.85)
	burst.initial_velocity_min = 1.0 * strength
	burst.initial_velocity_max = 1.65 * strength
	burst.particle_flag_align_y = true
	burst.scale_amount_min = strength * size_factor * 0.78
	burst.scale_amount_max = strength * size_factor * 1.25
	burst.scale_amount_curve = fragment_scale
	_start_burst(burst)


func lightning_arc(from: Vector3, to: Vector3) -> void:
	var offset := to - from
	if active == MAX_ARCS or offset.length_squared() < 0.001:
		return
	var length := offset.length()
	var across := offset.cross(Vector3.UP).normalized()
	if across.is_zero_approx():
		across = Vector3.FORWARD
	var up := across.cross(offset / length)
	multimesh.set_instance_transform(active, Transform3D(Basis(offset, up, across), from))
	var shape := fposmod(clock * 19.0 + float(active) * 0.37, 1.0)
	multimesh.set_instance_custom_data(active, Color(fposmod(clock, 8.0), 1.0 / length, shape, 0.0))
	multimesh.reset_instance_physics_interpolation(active)
	expires[active] = clock + ARC_LIFETIME
	active += 1
	multimesh.visible_instance_count = active


func _arc_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# X is the fraction of the distance to the next checker. Y and Z are in board units.
	var spine := PackedVector3Array([
		Vector3.ZERO, Vector3(0.07, 0.052, -0.033), Vector3(0.14, 0.095, 0.034),
		Vector3(0.22, 0.125, -0.052), Vector3(0.31, 0.143, -0.016), Vector3(0.39, 0.164, 0.090),
		Vector3(0.44, 0.111, 0.041), Vector3(0.54, 0.151, 0.070), Vector3(0.62, 0.111, -0.053),
		Vector3(0.72, 0.123, -0.028), Vector3(0.78, 0.081, -0.092), Vector3(0.86, 0.073, 0.037),
		Vector3(0.93, 0.051, -0.022), Vector3.RIGHT,
	])
	_arc_strip(surface, spine, 0.052, 0.042, 0.0, 1.0)
	_arc_strip(surface, PackedVector3Array([spine[3], Vector3(0.29, 0.098, -0.14),
		Vector3(0.37, 0.142, -0.17), Vector3(0.43, 0.085, -0.255),
		Vector3(0.50, 0.064, -0.23)]), 0.036, 0.013, 0.0, 0.56)
	_arc_strip(surface, PackedVector3Array([spine[5], Vector3(0.44, 0.19, 0.16),
		Vector3(0.53, 0.137, 0.21), Vector3(0.59, 0.174, 0.31)]), 0.035, 0.014, 0.0, 0.62)
	_arc_strip(surface, PackedVector3Array([spine[8], Vector3(0.68, 0.061, -0.14),
		Vector3(0.76, 0.089, -0.145), Vector3(0.83, 0.031, -0.231)]), 0.033, 0.013, 0.0, 0.52)
	_arc_strip(surface, PackedVector3Array([spine[9], Vector3(0.78, 0.098, 0.085),
		Vector3(0.85, 0.132, 0.113), Vector3(0.91, 0.097, 0.205)]), 0.031, 0.013, 0.0, 0.48)

	# A broken ring and a handful of short streaks at the receiver.
	for sector in 3:
		var ring := PackedVector3Array()
		for step in 8:
			var direction := Vector2.from_angle(float(sector) * TAU / 3.0 + float(step) * 0.24)
			var radius := 0.115 + 0.014 * sin(float(step) * 2.4 + sector)
			ring.append(Vector3(direction.x * radius, 0.006, direction.y * radius))
		_arc_strip(surface, ring, 0.022, 0.016, 1.0, 0.66)
	for spark in 7:
		var angle := float(spark) * TAU / 7.0 + 0.22
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var root := direction * (0.067 + float(spark % 3) * 0.027)
		var tip := root + direction * (0.048 + float(spark % 3) * 0.018)
		_arc_strip(surface, PackedVector3Array([root, tip + Vector3.UP * 0.073]),
			0.012, 0.004, 2.0, 0.86)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
			Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		surface.set_uv(corner)
		surface.set_uv2(Vector2(3.0, 1.0))
		surface.add_vertex(Vector3(corner.x - 0.5, 0.018, corner.y - 0.5) * 0.34)
	surface.index()
	return surface.commit()


func _arc_strip(surface: SurfaceTool, points: PackedVector3Array, start_width: float,
		end_width: float, kind: float, energy: float) -> void:
	var last := points.size() - 1
	for segment in last:
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1),
				Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var index := segment + corner.x
			var point := points[index]
			var progress := float(index) / last
			var across := Vector3.BACK
			if kind > 0.0:
				var tangent := points[mini(index + 1, last)] - points[maxi(index - 1, 0)]
				across = tangent.cross(Vector3.UP).normalized()
			var width := lerpf(start_width, end_width, progress)
			surface.set_uv(Vector2(point.x if kind == 0.0 else progress, float(corner.y)))
			surface.set_uv2(Vector2(kind, energy))
			surface.add_vertex(point + across * width * (float(corner.y) * 2.0 - 1.0))
