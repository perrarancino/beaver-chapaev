shader_type spatial;
render_mode cull_disabled;

uniform vec4 linen : source_color = vec4(0.72, 0.62, 0.44, 1.0);
uniform vec4 thread : source_color = vec4(0.45, 0.08, 0.045, 1.0);
uniform vec4 accent : source_color = vec4(0.23, 0.31, 0.27, 1.0);
uniform vec2 scale_threads = vec2(105.0, 136.0);

void fragment() {
	vec2 p = UV;
	float end = min(p.y, 1.0 - p.y);
	float edge = min(p.x, 1.0 - p.x);
	float band = step(0.055, end) * (1.0 - step(0.24, end));
	float diamond = abs(fract(p.x * 4.0) - 0.5) + abs(end - 0.148) * 5.6;
	float stitched = (1.0 - smoothstep(0.42, 0.49, diamond)) * smoothstep(0.25, 0.30, diamond);
	float center = 1.0 - smoothstep(0.10, 0.17, diamond);
	float hem = 1.0 - step(0.018, edge);
	hem = max(hem, step(0.034, end) * (1.0 - step(0.051, end)));
	hem = max(hem, step(0.246, end) * (1.0 - step(0.263, end)));
	float speckle = sin(p.x * scale_threads.x * 6.28318) * cos(p.y * scale_threads.y * 6.28318);
	vec3 fabric = mix(linen.rgb, thread.rgb, max(hem, band * stitched));
	fabric = mix(fabric, accent.rgb, band * center);
	ALBEDO = fabric * (0.92 + 0.075 * speckle);
	ROUGHNESS = 0.95;
}
