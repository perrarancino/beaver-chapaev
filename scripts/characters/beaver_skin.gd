@tool
extends RefCounted

# Each T-pose has a different palm centre and wingspan in the source GLB.
const PALMS := [Vector3(.5,.403,.086), Vector3(.47,.424,.053),
	Vector3(.476,.369,.134), Vector3(.506,.491,.101)]
static var meshes := {}

static func bind(part: MeshInstance3D, rig: Skeleton3D, variant: int, frame: Transform3D) -> void:
	var palm: Vector3 = PALMS[variant]
	var skin := Skin.new()
	for i in rig.get_bone_count():
		var rest := rig.get_bone_global_rest(i)
		var bind := frame
		var key := String(rig.get_bone_name(i))
		if "Arm" in key or key.ends_with("Hand"):
			var hand := key.ends_with("Hand")
			var side := 1.0 if key.begins_with("Left") else -1.0
			var scale_x := .95 / palm.x
			bind.basis.x = Vector3.RIGHT * scale_x
			bind.origin.y = rest.origin.y - palm.y * frame.basis.y.y
			bind.origin.z = rest.origin.z - palm.z * frame.basis.z.z
			if hand:
				var tip := rig.get_bone_global_rest(rig.find_bone(key+"Index4")).origin
				bind.origin.x = tip.x - side * palm.x * scale_x
		skin.add_bind(i,rest.affine_inverse()*bind)
	var id := str(variant)+"/"+part.name
	if not meshes.has(id):
		meshes[id] = weighted_mesh(part.mesh,rig,palm,part.name=="Apron",part.position.y)
	part.mesh = meshes[id]
	part.reparent(rig,false)
	part.transform = Transform3D.IDENTITY
	part.skin = skin
	part.skeleton = NodePath("..")
	part.custom_aabb = AABB(Vector3(-2,-2,-2),Vector3(4,4,4))

static func weighted_mesh(source: ArrayMesh, rig: Skeleton3D, palm: Vector3, apron: bool, dy: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for i in source.get_blend_shape_count():
		mesh.add_blend_shape(source.get_blend_shape_name(i))
	mesh.blend_shape_mode = source.blend_shape_mode
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for point in arrays[Mesh.ARRAY_VERTEX]:
			var p: Vector3 = point + Vector3.UP*dy
			var x := absf(p.x)
			var side := "Left" if p.x > 0 else "Right"
			var head := smoothstep(.44,.565,p.y)
			var waist := smoothstep(.13,.32,p.y)
			var ids := ["Hips","Spine","Head","Hips"]
			var w := [1.0-waist,waist-head,head,0.0]
			var distance := Vector2(p.y-palm.y,p.z-palm.z).length()
			if not apron and x>.17 and distance<.24:
				var arm := smoothstep(.17,.28,x) * (1.0-smoothstep(.105,.235,distance))
				var fore := smoothstep(.225,.34,x/palm.x*.5)
				var hand := smoothstep(.345,.425,x/palm.x*.5)
				ids = ["Spine",side+"Arm",side+"ForeArm",side+"Hand"]
				w = [1.0-arm,arm*(1.0-fore),arm*(fore-hand),arm*hand]
			elif not apron and p.y<.2:
				var leg := (1.0-smoothstep(.096,.19,p.y))*smoothstep(-.18,-.07,p.z)*smoothstep(.015,.083,x)
				var foot := 1.0-smoothstep(.04,.087,p.y)
				ids = ["Hips",side+"UpLeg",side+"Leg",side+"Foot"]
				w = [1.0-leg,leg*(1.0-leg),leg*leg*(1.0-foot),leg*leg*foot]
			for i in 4:
				bones.append(rig.find_bone(ids[i]))
				weights.append(w[i])
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,source.surface_get_blend_shape_arrays(surface))
		mesh.surface_set_material(surface,source.surface_get_material(surface))
	return mesh
