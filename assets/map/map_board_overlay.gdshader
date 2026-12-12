shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

uniform vec3 ink_color : source_color = vec3(0.86, 0.69, 0.42);
uniform vec3 parchment_tint : source_color = vec3(0.09, 0.06, 0.04);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 0.985) {
		discard;
	}

	float angle = atan(p.y, p.x);
	float edge_fade = 1.0 - smoothstep(0.92, 0.985, r);

	// Subtle dark vignette frame so map tokens and paths pop against the wood table
	float vignette = smoothstep(0.30, 0.94, r) * 0.34 + 0.14;

	// Concentric cartographic compass rings
	float ring_outer = 1.0 - smoothstep(0.002, 0.006, abs(r - 0.945));
	float ring_inner_rim = 1.0 - smoothstep(0.0015, 0.0045, abs(r - 0.915));
	float ring_mid = 1.0 - smoothstep(0.0015, 0.004, abs(r - 0.64));
	float ring_core = 1.0 - smoothstep(0.0015, 0.004, abs(r - 0.32));

	// Compass rose ticks along the outer border (48 minor, 12 major)
	float tick_minor = smoothstep(0.94, 0.98, cos(angle * 48.0)) * step(0.916, r) * step(r, 0.944);
	float tick_major = smoothstep(0.96, 0.995, cos(angle * 12.0)) * step(0.890, r) * step(r, 0.944);

	// Subtle cardinal axis hairlines
	float axis = (1.0 - smoothstep(0.0012, 0.0035, min(abs(p.x), abs(p.y)))) * step(0.32, r) * step(r, 0.915) * 0.28;

	float line_alpha = clamp(ring_outer * 0.72 + ring_inner_rim * 0.45 + ring_mid * 0.25 + ring_core * 0.20 + tick_minor * 0.35 + tick_major * 0.65 + axis, 0.0, 1.0);

	ALBEDO = mix(parchment_tint, ink_color, line_alpha);
	ALPHA = clamp(vignette + line_alpha * 0.65, 0.0, 0.85) * edge_fade;
}
