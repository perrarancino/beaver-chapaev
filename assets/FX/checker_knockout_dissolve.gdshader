shader_type spatial;
render_mode depth_prepass_alpha;

#include "res://assets/FX/checker_knockout_dissolve.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D emission_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform float roughness = 0.55;
uniform float metallic = 0.0;
uniform float normal_strength = 0.0;
uniform vec4 emission : source_color = vec4(0.0);
uniform float emission_strength = 0.0;

void vertex() {
	knockout_uv = knockout_coordinates(VERTEX);
}

void fragment() {
	float visibility = knockout_visibility();
	if (visibility <= 0.001) {
		discard;
	}
	vec4 color = tint * texture(albedo_texture, UV);
	ALBEDO = color.rgb;
	ALPHA = color.a * visibility;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	if (normal_strength > 0.0) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	EMISSION = emission.rgb * emission_strength * texture(emission_texture, UV).rgb;
}
