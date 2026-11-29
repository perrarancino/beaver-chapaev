shader_type spatial;

uniform sampler2D wood_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 accent : source_color;
uniform vec3 stain;
uniform float segmented;
uniform float arc_span;
instance uniform float hit_strength = 0.0;
instance uniform float hit_at = 0.5;

varying float along;

void vertex() {
	along = 0.5 + atan(VERTEX.z, VERTEX.x) / arc_span;
}

void fragment() {
	vec3 wood = texture(wood_texture, UV).rgb;
	// The mesh unwraps the rail profile into atlas rows, with the top at 28–57.
	float profile = UV.y * 128.0;
	float end_fade = smoothstep(0.012, 0.036, min(along, 1.0 - along));
	float top = 1.0 - smoothstep(0.65, 1.65, abs(profile - 32.0));
	float trim = 1.0 - smoothstep(0.35, 1.15, abs(profile - 53.0));
	float face = 1.0 - smoothstep(0.6, 1.6, abs(profile - 19.0));
	float dash = 1.0 - smoothstep(0.33, 0.45, abs(fract(along * 9.0) - 0.5));
	float inlay = max(top * mix(1.0, dash, segmented), max(trim, face) * 0.48) * end_fade;

	float light = inlay * 0.065;
	if (hit_strength > 0.0) {
		float wave_travel = mix(0.43, 0.28, segmented) * (1.0 - hit_strength);
		float distance_to_wave = abs(abs(along - hit_at) - wave_travel);
		float pulse = (1.0 - smoothstep(0.012, mix(0.145, 0.095, segmented), distance_to_wave))
			* hit_strength;
		light += inlay * pulse * 0.36;
	}

	ALBEDO = mix(wood * stain, accent.rgb, inlay * 0.47);
	ROUGHNESS = mix(0.51, 0.36, inlay);
	EMISSION = accent.rgb * light;
}
