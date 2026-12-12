shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D noise_tex : source_color, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.08, 0.36, 0.62);
uniform vec3 mid_color : source_color = vec3(0.36, 0.78, 0.96);
uniform vec3 rim_color : source_color = vec3(0.86, 0.98, 1.0);
uniform float alpha_core : hint_range(0.05, 0.95) = 0.36;
uniform float alpha_rim : hint_range(0.1, 1.0) = 0.92;
uniform float emission_strength : hint_range(0.0, 2.5) = 0.85;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.4);

	vec2 uv_macro = local_pos.xz * 2.8 + vec2(local_pos.y * 2.2, -local_pos.y * 1.6);
	vec2 uv_fine = local_pos.xz * 7.5 + vec2(-local_pos.y * 4.0, local_pos.y * 3.2);
	vec3 n1 = texture(noise_tex, uv_macro).rgb;
	vec3 n2 = texture(noise_tex, uv_fine).rgb;

	float crack = smoothstep(0.68, 0.92, abs(n1.r - n2.g) * 2.2 + n2.b * 0.35);
	float edge_frost = smoothstep(0.02, 0.14, abs(local_pos.y)) * 0.55 + fresnel * 0.75;
	float glint_wave = 0.75 + 0.25 * sin(TIME * 3.1 + local_pos.x * 24.0 + local_pos.z * 21.0);
	float glint = pow(clamp(n2.r * n1.g * glint_wave, 0.0, 1.0), 5.0) * 2.2;

	vec3 base_ice = mix(deep_color, mid_color, clamp(n1.r * 0.7 + edge_frost * 0.5, 0.0, 1.0));
	ALBEDO = mix(base_ice, rim_color, clamp(fresnel * 0.85 + crack * 0.65, 0.0, 1.0));
	ROUGHNESS = mix(0.06, 0.34, clamp(edge_frost * 0.6 + crack * 0.5, 0.0, 1.0));
	METALLIC = 0.12;
	SPECULAR = 0.95;
	EMISSION = (mid_color * (0.28 + fresnel * 0.65) + rim_color * (crack * 0.55 + glint)) * emission_strength;
	ALPHA = clamp(mix(alpha_core, alpha_rim, clamp(fresnel * 0.9 + crack * 0.45 + edge_frost * 0.25, 0.0, 1.0)), 0.0, 0.96);
}
