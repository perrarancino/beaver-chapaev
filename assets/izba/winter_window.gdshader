shader_type spatial;
render_mode unshaded, cull_disabled;

float random(float seed) {
	return fract(sin(seed * 127.1) * 43758.5453);
}

float fir(vec2 point, float center, float bottom, float height, float width) {
	float y = (point.y - bottom) / height;
	float tiers = 0.72 + 0.26 * fract(y * 5.0);
	float edge = abs(point.x - center) / width;
	return step(0.0, y) * step(y, 1.0)
		* (1.0 - smoothstep((1.0 - y) * tiers - 0.015, (1.0 - y) * tiers + 0.015, edge));
}

float tree_line(vec2 point, float count, float baseline, float height, float seed) {
	float cell = floor(point.x * count);
	float forest = 0.0;
	for (int offset = -1; offset <= 1; offset++) {
		float id = cell + float(offset);
		float center = (id + 0.27 + 0.5 * random(id + seed)) / count;
		float base = baseline + 0.028 * random(id + seed + 9.0);
		float top = height * (0.60 + 0.49 * random(id + seed + 18.0));
		forest = max(forest, fir(point, center, base, top, 0.61 / count));
	}
	return forest;
}

void fragment() {
	vec2 point = vec2(UV.x, 1.0 - UV.y);
	vec3 sky = mix(vec3(0.22, 0.39, 0.52), vec3(0.028, 0.071, 0.154), point.y);
	vec2 moon_offset = (point - vec2(0.30, 0.79)) * vec2(0.96, 1.0);
	float moon_distance = length(moon_offset);
	sky += vec3(0.12, 0.22, 0.31) * exp(-moon_distance * 7.5);
	sky = mix(sky, vec3(0.70, 0.86, 0.93), 1.0 - smoothstep(0.035, 0.044, moon_distance));

	float ridge = 0.36 + 0.044 * sin(point.x * 10.0) + 0.027 * sin(point.x * 19.0 + 1.7);
	vec3 landscape = mix(sky, vec3(0.18, 0.30, 0.39), 1.0 - smoothstep(ridge, ridge + 0.018, point.y));
	landscape = mix(landscape, vec3(0.10, 0.22, 0.28), tree_line(point, 13.0, 0.22, 0.45, 7.1));
	landscape = mix(landscape, vec3(0.042, 0.108, 0.149), tree_line(point, 8.0, 0.10, 0.64, 3.4));

	float drift = 0.135 + 0.033 * cos(point.x * 5.0) + 0.017 * sin(point.x * 14.0);
	landscape = mix(landscape, vec3(0.27, 0.43, 0.54), 1.0 - smoothstep(drift, drift + 0.017, point.y));

	vec2 snow_position = (point + vec2(TIME * 0.012, TIME * 0.032)) * 28.0;
	vec2 snow_cell = floor(snow_position);
	float id = dot(snow_cell, vec2(17.0, 101.0));
	vec2 speck_offset = vec2(random(id + 0.5), random(id + 1.2)) * 0.64 + 0.18;
	float snow = (1.0 - smoothstep(0.019, 0.074, length(fract(snow_position) - speck_offset)))
		* step(0.43, random(id + 9.0));
	ALBEDO = landscape + vec3(0.40, 0.52, 0.59) * snow * 0.72;
	vec2 edge = min(point, 1.0 - point);
	ALBEDO *= 0.80 + 0.20 * smoothstep(0.0, 0.10, min(edge.x, edge.y));
}
