shader_type spatial;

#include "res://assets/FX/surface_flame.gdshaderinc"
#include "res://assets/FX/checker_knockout_dissolve.gdshaderinc"

uniform sampler2D wood_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D arc_atlas : source_color, filter_linear, repeat_disable;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float base_roughness = 0.55;
uniform float metal = 0.0;
uniform bool has_normal = false;
uniform bool blue_flame = false;
uniform bool electric = false;
instance uniform bool is_rim = false;
instance uniform vec3 part_offset = vec3(0.0);

varying vec3 surface_point;

void vertex() {
	knockout_uv = knockout_coordinates(VERTEX);
	vec3 mesh_scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 point = VERTEX * mesh_scale;
	surface_point = (is_rim ? vec3(point.x, point.z, -point.y) : point) + part_offset;
}

void fragment() {
	float visibility = knockout_visibility();
	if (visibility <= 0.001) {
		discard;
	}
	ALPHA = visibility;
	ALPHA_HASH_SCALE = 1.0;
	vec3 wood = base_color.rgb * texture(wood_texture, UV).rgb;
	vec3 p = surface_point;
	vec2 grain = p.xz + p.y * vec2(0.81, 0.67);
	float edge = smoothstep(0.060, 0.151, length(p.xz));
	METALLIC = metal;
	if (has_normal) {
		NORMAL_MAP = texture(surface_normal, UV).rgb;
	}
	if (electric) {
		float radius = length(p.xz);
		float sector = atan(p.z, p.x + 0.000001) * (5.0 / TAU) + 0.22;
		float arc_frame = mod(floor(TIME * 9.0) + floor(sector), 2.0);
		// Run the same bolt out across the face, then down around the edge.
		float run = clamp((radius - 0.062) * 5.8, 0.0, 0.56)
			+ clamp((0.047 - p.y) * 4.2, 0.0, 0.42);
		vec4 arc = texture(arc_atlas, vec2((arc_frame + run) / 3.0, fract(sector)));
		float charge = 0.79 + 0.21 * sin(TIME * 4.2 - run * 11.0 + floor(sector) * 1.8);
		float energy = arc.a * smoothstep(0.059, 0.097, radius) * charge;
		ALBEDO = mix(wood, arc.rgb * vec3(0.55, 0.80, 1.0), energy * 0.52);
		ROUGHNESS = mix(base_roughness, 0.37, energy);
		EMISSION = arc.rgb * vec3(0.58, 0.87, 1.16) * (energy * 0.42 + energy * energy * 2.20);
	} else {
		vec2 flame = surface_flame(grain, TIME * 0.9, edge * 0.13);
		float heat = flame.x;
		float seams = flame.y;
		vec3 ember = mix(vec3(0.47, 0.027, 0.006), vec3(1.0, 0.35, 0.035), heat);
		vec3 wood_tint = vec3(0.62, 0.37, 0.27);
		vec3 seam_color = vec3(1.0, 0.44, 0.10);
		if (blue_flame) {
			ember = mix(vec3(0.18, 0.54, 0.76), vec3(0.59, 0.88, 0.99), heat);
			wood_tint = vec3(0.46, 0.76, 0.98);
			seam_color = vec3(0.65, 0.92, 1.0);
		}
		ALBEDO = mix(wood * wood_tint, ember, heat * 0.76);
		ROUGHNESS = mix(base_roughness, 0.38, heat);
		EMISSION = ember * heat * 0.67 + seam_color * seams * 0.88;
	}
}
