@tool
extends Node3D

const POSES = {
    "neutral": {},
    "smile": {"Smile":1.0,"JawOpen":0.54,"CheekRaise":0.68,"Squint_L":0.42,"Squint_R":0.42,"BrowUp":0.55},
    "sad": {"Frown":1.0,"BrowSad":1.0,"JawOpen":0.09},
    "angry": {"Frown":0.7,"BrowAngry":1.0,"JawOpen":0.45,"Squint_R":0.23,"Squint_L":0.23},
    "surprise": {"BrowUp":1.0,"Pucker":0.68,"JawOpen":0.87},
    "wink": {"Blink_L":1.0,"Smile":0.77,"BrowUp":0.4,"CheekRaise":0.48},
    "laugh": {"Smile":1.0,"JawOpen":0.85,"CheekRaise":1.0,"Blink_L":1.0,"Blink_R":1.0},
    "doubt": {"Squint_R":0.94,"BrowUp":0.35,"Pucker":0.3}
}
static func apply(model: Node, values: Dictionary) -> void:
    for mesh in model.find_children("*","MeshInstance3D",true,false):
        for i in mesh.get_blend_shape_count():
            var key = mesh.mesh.get_blend_shape_name(i)
            var amount: float = values.get(String(key),0.0)
            if mesh.name.begins_with("Lids_") and String(key).begins_with("Brow"):
                amount *= 1.0 - values.get("Blink_"+mesh.name.right(1),0.0)
            if String(key).begins_with("Arc_"):
                var channel := String(key).trim_prefix("Arc_")
                var weight: float = values.get(channel,0.0)
                if channel.begins_with("Brow"):
                    weight *= 1.0 - values.get("Blink_"+mesh.name.right(1),0.0)
                amount = 4.0 * weight * (1.0-weight)
            mesh.set_blend_shape_value(i, clampf(amount,0.0,1.0))

@export_enum("neutral", "smile", "sad", "angry", "surprise", "wink", "laugh", "doubt") var emotion: String = "neutral":
    set(value):
        emotion = value
        if is_node_ready():
            set_emotion(value, 0.0 if Engine.is_editor_hint() else 0.18)

@export_group("Overrides")
## -1 follows the preset. 0 closes the jaw, 1 opens it fully.
@export_range(-1.0,1.0,0.01) var jaw_open := -1.0:
    set(value):
        jaw_open = value
        _update_face()
@export_range(-1.0,1.0,0.01) var squint_left := -1.0:
    set(value):
        squint_left = value
        _update_face()
@export_range(-1.0,1.0,0.01) var squint_right := -1.0:
    set(value):
        squint_right = value
        _update_face()
@export_range(-1.0,1.0,0.01) var blink_left := -1.0:
    set(value):
        blink_left = value
        _update_face()
@export_range(-1.0,1.0,0.01) var blink_right := -1.0:
    set(value):
        blink_right = value
        _update_face()

var _weights: Dictionary = {}
var _transition: Tween

func _ready() -> void:
    for part in find_children("*","MeshInstance3D",true,false):
        if part.name.begins_with("Lids_") or part.name in ["Mouth","Tongue","Palate"]:
            for i in part.mesh.get_surface_count():
                var mat := part.mesh.surface_get_material(i) as StandardMaterial3D
                if mat:
                    if part.name.begins_with("Lids_") and mat.albedo_texture:
                        var lid := ShaderMaterial.new()
                        lid.shader = preload("res://shaders/soft_lids.gdshader")
                        lid.set_shader_parameter("coat",mat.albedo_texture)
                        lid.set_shader_parameter("side",1.0 if part.name == "Lids_L" else -1.0)
                        part.set_surface_override_material(i,lid)
                        continue
                    var matte := mat.duplicate() as StandardMaterial3D
                    matte.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
                    matte.roughness = 1.0
                    part.set_surface_override_material(i,matte)
    set_emotion(emotion, 0.0)

func set_emotion(pose: String, seconds: float = 0.18) -> void:
    if not POSES.has(pose):
        return
    if _transition and _transition.is_valid():
        _transition.kill()
    var goal: Dictionary = POSES[pose]
    if pose == "surprise":
        match get_node("Model").scene_file_path.get_file():
            "blue.glb": goal = {"Astonished":1.0,"BrowUp":0.66,"JawOpen":1.0,"Pucker":0.14}
            "chef.glb": goal = {"Astonished":1.0,"BrowUp":0.48,"JawOpen":0.87,"Smile":0.13}
    if seconds <= 0.0:
        _weights = goal.duplicate()
        _update_face()
        return
    var start := _weights.duplicate()
    var channels := start.duplicate()
    channels.merge(goal)
    _transition = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _transition.tween_method(func(t: float):
        for key in channels:
            _weights[key] = lerpf(start.get(key, 0.0), goal.get(key, 0.0), t)
        _update_face()
    , 0.0, 1.0, seconds)

func _update_face() -> void:
    if not is_inside_tree():
        return
    var values := _weights.duplicate()
    var overrides := {"JawOpen":jaw_open,"Blink_L":blink_left,"Blink_R":blink_right,
        "Squint_L":squint_left,"Squint_R":squint_right}
    for key in overrides:
        if overrides[key] >= 0.0:
            values[key] = overrides[key]
    for side in ["L","R"]:
        var blink: float = values.get("Blink_"+side,0.0)
        values["Squint_"+side] = values.get("Squint_"+side,0.0) * (1.0-blink)
    apply(self, values)
