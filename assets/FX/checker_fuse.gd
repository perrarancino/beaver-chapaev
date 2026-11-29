extends Node3D

static var spark_mesh: SphereMesh
static var spark_colors: Gradient
static var spark_size: Curve
static var glow_mesh: QuadMesh

var sparks: CPUParticles3D
var glow: MeshInstance3D


func _ready() -> void:
	if not spark_mesh:
		_build_resources()
	glow = MeshInstance3D.new()
	glow.mesh = glow_mesh
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	sparks = _make_emitter(26, 0.30)
	sparks.explosiveness = 0.24
	sparks.lifetime_randomness = 0.30
	set_heat(0.0)
	sparks.restart()


func set_heat(progress: float) -> void:
	var heat := smoothstep(0.48, 1.0, progress)
	var flicker := 1.0 + 0.15 * sin(progress * 163.0) + 0.10 * sin(progress * 257.0)
	glow.scale = Vector3.ONE * lerpf(0.8, 1.52, heat) * flicker
	sparks.initial_velocity_max = lerpf(0.56, 0.90, heat)
	sparks.scale_amount_max = lerpf(0.88, 1.22, heat)


func burst() -> void:
	sparks.emitting = false
	glow.hide()
	var final_sparks := _make_emitter(18, 0.38)
	final_sparks.one_shot = true
	final_sparks.explosiveness = 1.0
	final_sparks.spread = 76.0
	final_sparks.initial_velocity_min = 0.82
	final_sparks.initial_velocity_max = 1.68
	final_sparks.scale_amount_max = 1.48
	final_sparks.finished.connect(queue_free)
	final_sparks.restart()


func _make_emitter(amount: int, lifetime: float) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.emitting = false
	emitter.amount = amount
	emitter.lifetime = lifetime
	emitter.mesh = spark_mesh
	emitter.color_ramp = spark_colors
	emitter.scale_amount_curve = spark_size
	emitter.scale_amount_min = 0.38
	emitter.direction = Vector3(0.33, 1.0, -0.22).normalized()
	emitter.spread = 56.0
	emitter.initial_velocity_min = 0.24
	emitter.gravity = Vector3.DOWN * 2.2
	emitter.particle_flag_align_y = true
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emitter)
	return emitter


func _build_resources() -> void:
	spark_colors = Gradient.new()
	spark_colors.offsets = PackedFloat32Array([0.0, 0.23, 0.56, 1.0])
	spark_colors.colors = PackedColorArray([
		Color(1.0, 0.97, 0.73, 1.0), Color(1.0, 0.72, 0.22, 1.0),
		Color(1.0, 0.30, 0.05, 0.87), Color(0.62, 0.08, 0.01, 0.0)])
	spark_size = Curve.new()
	spark_size.add_point(Vector2(0.0, 1.0))
	spark_size.add_point(Vector2(0.35, 0.8))
	spark_size.add_point(Vector2(1.0, 0.0))
	var spark_material := StandardMaterial3D.new()
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_material.render_priority = 1
	spark_material.vertex_color_use_as_albedo = true
	spark_mesh = SphereMesh.new()
	spark_mesh.radius = 0.0027
	spark_mesh.height = 0.041
	spark_mesh.radial_segments = 5
	spark_mesh.rings = 2
	spark_mesh.material = spark_material

	var light_falloff := Gradient.new()
	light_falloff.offsets = PackedFloat32Array([0.0, 0.12, 0.34, 1.0])
	light_falloff.colors = PackedColorArray([
		Color(1.0, 1.0, 0.87, 1.0), Color(1.0, 0.76, 0.27, 0.95),
		Color(1.0, 0.30, 0.04, 0.48), Color(1.0, 0.16, 0.01, 0.0)])
	var light_texture := GradientTexture2D.new()
	light_texture.gradient = light_falloff
	light_texture.fill = GradientTexture2D.FILL_RADIAL
	light_texture.fill_from = Vector2(0.5, 0.5)
	light_texture.fill_to = Vector2(1.0, 0.5)
	var glow_material := spark_material.duplicate() as StandardMaterial3D
	glow_material.vertex_color_use_as_albedo = false
	glow_material.albedo_texture = light_texture
	glow_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow_material.billboard_keep_scale = true
	glow_mesh = QuadMesh.new()
	glow_mesh.size = Vector2(0.089, 0.089)
	glow_mesh.material = glow_material
