shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D engraving : filter_linear, repeat_disable;
uniform vec2 plaque_size = vec2(1.65, 0.42);
uniform float grain_seed = 0.0;
uniform float highlight : hint_range(0.0, 1.0) = 0.0;
uniform float brightness : hint_range(0.0, 1.0) = 1.0;
uniform vec3 fire_point = vec3(-0.15, -0.15, -0.62);
uniform float fire_energy = 0.0;

varying vec3 local_point;
varying vec3 local_normal;
varying vec3 face_right;
varying vec3 face_up;

float lattice(vec2 point) {
	return fract(sin(dot(point, vec2(123.47, 312.71))) * 43758.5453);
}

float grain_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 phase = fract(point);
	phase = phase * phase * (3.0 - 2.0 * phase);
	return mix(mix(lattice(cell), lattice(cell + vec2(1.0, 0.0)), phase.x),
		mix(lattice(cell + vec2(0.0, 1.0)), lattice(cell + vec2(1.0, 1.0)), phase.x), phase.y);
}

vec3 wood_color(vec3 point) {
	vec2 timber = vec2(point.x + grain_seed, point.y + point.z * 0.66);
	float figure = grain_noise(timber * vec2(3.2, 12.0));
	float warped = timber.y + 0.032 * figure;
	warped += 0.009 * grain_noise(timber * vec2(9.0, 26.0));
	float bands = grain_noise(vec2(timber.x * 3.5, warped * 84.0));
	float fiber = grain_noise(vec2(timber.x * 12.0, warped * 248.0));
	float pores = smoothstep(0.60, 0.94, grain_noise(vec2(timber.x * 46.0, warped * 328.0)));
	float grain = clamp(0.21 + figure * 0.31 + bands * 0.31 + fiber * 0.17, 0.0, 1.0);
	vec3 walnut = mix(vec3(0.29, 0.120, 0.050), vec3(0.61, 0.327, 0.144), grain);
	return walnut * (1.0 - 0.22 * pores);
}

float engraved_at(vec2 point) {
	return smoothstep(0.14, 0.86, texture(engraving, point).a);
}

void vertex() {
	local_point = VERTEX;
	local_normal = NORMAL;
	face_right = normalize(MODELVIEW_MATRIX[0].xyz);
	face_up = normalize(MODELVIEW_MATRIX[1].xyz);
}

void fragment() {
	vec3 key_light = normalize(vec3(-0.49, 0.72, 0.61));
	vec3 face_normal = normalize(NORMAL);
	float lit = max(dot(face_normal, key_light), 0.0);
	float fill = max(dot(face_normal, normalize(vec3(0.82, -0.12, 0.44))), 0.0);
	float satin = pow(max(dot(face_normal, normalize(key_light + VIEW)), 0.0), 36.0);
	vec3 fire_ray = fire_point - VERTEX;
	vec3 fire_direction = normalize(fire_ray);
	float fire_falloff = fire_energy / (1.0 + 4.3 * dot(fire_ray, fire_ray));
	float fire_diffuse = max(dot(face_normal, fire_direction), 0.0);
	float fire_satin = pow(max(dot(face_normal, normalize(fire_direction + VIEW)), 0.0), 19.0);

	vec3 wood = wood_color(local_point);
	vec3 shade = wood * (0.45 + 0.44 * lit + 0.17 * fill);
	shade += vec3(0.18, 0.086, 0.036) * satin;
	shade += wood * vec3(1.2, 0.73, 0.42) * fire_falloff * (0.12 + 0.81 * fire_diffuse);
	shade += vec3(0.46, 0.191, 0.059) * fire_satin * fire_falloff;
	shade *= 1.0 + highlight * 0.15;

	if (local_normal.z > 0.99 && local_point.z > 0.117) {
		vec2 edge = plaque_size * 0.5 - abs(local_point.xy);
		float clipped_corner = (edge.x + edge.y - 0.096) * 0.7071;
		float padding = min(min(edge.x, edge.y), clipped_corner);
		float seam = 1.0 - smoothstep(0.0015, 0.007, abs(padding - 0.056));
		float seam_glint = 1.0 - smoothstep(0.001, 0.0045, abs(padding - 0.047));
		shade *= 1.0 - 0.48 * seam;
		shade += vec3(0.24, 0.129, 0.049) * seam_glint * (0.25 + 0.40 * highlight + fire_falloff);

		vec2 uv = vec2(local_point.x, -local_point.y) / plaque_size + vec2(0.5);
		float cut = engraved_at(uv);
		vec3 carving_light = normalize(key_light * 0.50 + fire_direction * fire_falloff * 2.5);
		vec2 light_plane = vec2(dot(carving_light, face_right), -dot(carving_light, face_up));
		vec2 wall_width = vec2(0.0105, 0.0105) / plaque_size;
		vec2 light_step = normalize(light_plane + vec2(0.0001)) * wall_width;
		float lit_wall = max(cut - engraved_at(uv - light_step), 0.0);
		float shaded_wall = max(cut - engraved_at(uv + light_step), 0.0);
		vec2 view_plane = vec2(dot(VIEW, face_right), -dot(VIEW, face_up));
		float depth_occlusion = max(cut - engraved_at(uv + view_plane * wall_width * 1.8), 0.0);
		vec3 cavity = shade * (0.34 - 0.16 * shaded_wall - 0.10 * depth_occlusion);
		cavity += vec3(0.38, 0.220, 0.088) * lit_wall * (0.45 + 0.25 * lit + 0.13 * highlight + fire_falloff);
		shade = mix(shade, cavity, cut);
	}

	ALBEDO = shade * brightness;
}
