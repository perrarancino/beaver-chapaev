shader_type spatial;
render_mode cull_disabled;

uniform vec4 linen : source_color = vec4(0.72, 0.62, 0.44, 1.0);
uniform vec4 thread : source_color = vec4(0.45, 0.08, 0.045, 1.0);
uniform vec4 accent : source_color = vec4(0.23, 0.31, 0.27, 1.0);
uniform vec2 scale_threads = vec2(105.0, 136.0);

void fragment() {
	vec2 p = UV;
	vec2 fw = max(fwidth(p), vec2(0.0005));
	float end = min(p.y, 1.0 - p.y);
	float edge = min(p.x, 1.0 - p.x);
	float band = smoothstep(0.055 - fw.y, 0.055 + fw.y, end) * (1.0 - smoothstep(0.24 - fw.y, 0.24 + fw.y, end));
	float diamond = abs(fract(p.x * 4.0) - 0.5) + abs(end - 0.148) * 5.6;
	float stitched = (1.0 - smoothstep(0.42, 0.49, diamond)) * smoothstep(0.25, 0.30, diamond);
	float center = 1.0 - smoothstep(0.10, 0.17, diamond);
	float hem = 1.0 - smoothstep(0.018 - fw.x, 0.018 + fw.x, edge);
	hem = max(hem, smoothstep(0.034 - fw.y, 0.034 + fw.y, end) * (1.0 - smoothstep(0.051 - fw.y, 0.051 + fw.y, end)));
	hem = max(hem, smoothstep(0.246 - fw.y, 0.246 + fw.y, end) * (1.0 - smoothstep(0.263 - fw.y, 0.263 + fw.y, end)));
	float speckle = sin(p.x * scale_threads.x * 6.28318) * cos(p.y * scale_threads.y * 6.28318);
	float thread_detail = 1.0 - smoothstep(0.25, 0.75, max(fw.x * scale_threads.x, fw.y * scale_threads.y));
	vec3 fabric = mix(linen.rgb, thread.rgb, max(hem, band * stitched));
	fabric = mix(fabric, accent.rgb, band * center);
	ALBEDO = fabric * (0.92 + 0.075 * speckle * thread_detail);
	ROUGHNESS = 0.95;
}
