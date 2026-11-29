shader_type spatial;

uniform vec4 glaze : source_color = vec4(0.73, 0.71, 0.56, 1.0);
uniform vec4 ornament : source_color = vec4(0.12, 0.32, 0.34, 1.0);

void fragment() {
	vec2 p = abs(UV - 0.5);
	float edge = max(p.x, p.y);
	float frame = smoothstep(0.37, 0.39, edge) * (1.0 - smoothstep(0.411, 0.43, edge));
	float d = p.x + p.y;
	float leaf = 1.0 - smoothstep(0.023, 0.035, abs(d - 0.28));
	float seed = 1.0 - smoothstep(0.043, 0.063, length(p));
	float lines = max(max(frame, leaf), seed);
	ALBEDO = mix(glaze.rgb, ornament.rgb, lines) * (0.91 + 0.09 * cos(UV.y * 4.4));
	ROUGHNESS = 0.43;
}
