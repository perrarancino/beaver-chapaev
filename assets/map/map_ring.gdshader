shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

uniform vec4 ring_color : source_color = vec4(1.0, 0.82, 0.36, 0.9);
uniform float pulse_speed = 3.2;
uniform float glow_strength = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}

	float angle = atan(p.y, p.x) + TIME * 0.45;
	float pulse = 0.86 + 0.14 * sin(TIME * pulse_speed);

	// Main outer crisp ring + inner delicate ring + soft aura
	float main_ring = 1.0 - smoothstep(0.025, 0.065, abs(r - 0.82));
	float inner_ring = 1.0 - smoothstep(0.014, 0.042, abs(r - 0.72));
	float ticks = smoothstep(0.78, 0.96, cos(angle * 8.0)) * (1.0 - smoothstep(0.02, 0.07, abs(r - 0.88)));
	float soft_halo = exp(-pow((r - 0.80) / 0.13, 2.0)) * 0.42;

	float intensity = clamp(main_ring * 0.95 + inner_ring * 0.45 + ticks * 0.60 + soft_halo, 0.0, 1.0);
	ALBEDO = ring_color.rgb * (1.05 + 0.25 * glow_strength);
	ALPHA = intensity * ring_color.a * pulse * glow_strength;
}
