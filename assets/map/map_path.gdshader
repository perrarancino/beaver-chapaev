shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	float edge_alpha = 1.0 - smoothstep(0.62, 1.0, across);

	// Active available paths use high brightness/warm alpha (>= 0.90)
	float is_active = step(0.88, COLOR.a);
	float is_completed = step(0.70, COLOR.a) * (1.0 - is_active);

	float scroll = TIME * mix(0.0, 0.85, is_active);
	float dash_freq = mix(5.5, 4.5, is_active + is_completed);
	float phase = fract(UV.x * dash_freq - scroll);

	// Completed routes are near-solid braided trails; future/locked routes are crisp dashes
	float dash_mask = mix(
		smoothstep(0.10, 0.20, phase) * (1.0 - smoothstep(0.72, 0.82, phase)),
		1.0,
		is_completed * 0.85
	);

	// Subtle dark ink outline around the ribbon core so it stays legible over bright wood grain
	float core_mask = 1.0 - smoothstep(0.45, 0.72, across);
	vec3 ink_outline = vec3(0.08, 0.05, 0.03);
	vec3 col = mix(ink_outline, COLOR.rgb, core_mask);

	// Flowing highlight pulse along active available trails
	float shimmer = 1.0 + is_active * (0.28 * sin(UV.x * 12.0 - TIME * 4.2));
	ALBEDO = col * shimmer;
	ALPHA = COLOR.a * edge_alpha * mix(0.25, 1.0, dash_mask);
}
