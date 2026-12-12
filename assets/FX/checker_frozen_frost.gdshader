shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

uniform sampler2D noise_tex : source_color, repeat_enable;
uniform vec3 frost_inner : source_color = vec3(0.45, 0.85, 1.0);
uniform vec3 frost_outer : source_color = vec3(0.88, 0.97, 1.0);

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float r = length(centered);
	float angle = atan(centered.y, centered.x);
	float star = 0.5 + 0.5 * cos(angle * 6.0);

	vec2 uv_radial = vec2(angle * 0.48 + 0.5, r * 1.45);
	vec2 uv_detail = UV * 3.6 + vec2(0.17, 0.31);
	vec3 n1 = texture(noise_tex, uv_radial).rgb;
	vec3 n2 = texture(noise_tex, uv_detail).rgb;

	float mask = smoothstep(0.94, 0.40, r + (n1.r - 0.5) * 0.30 - star * 0.10);
	float ring = smoothstep(0.68, 0.48, r) * smoothstep(0.28, 0.48, r);
	float veins = smoothstep(0.48, 0.86, n2.g * 0.72 + n1.b * 0.38);

	ALBEDO = mix(frost_inner, frost_outer, clamp(r * 0.75 + veins * 0.55 + star * 0.15, 0.0, 1.0));
	ALPHA = clamp(mask * (0.34 + veins * 0.46 + ring * 0.30), 0.0, 0.82);
}
