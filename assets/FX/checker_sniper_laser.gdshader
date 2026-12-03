shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float glow = exp(-across * across * 6.0) * (1.0 - smoothstep(0.65, 1.0, across));
	float core = 1.0 - smoothstep(0.045, 0.23, across);
	float pulse = pow(0.5 + 0.5 * cos(TAU * (UV.x * 2.25 - TIME * 1.85)), 12.0);
	ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.95, 0.77), core * 0.84);
	ALPHA = COLOR.a * (glow * (0.25 + 0.35 * pulse) + 0.65 * core);
}
