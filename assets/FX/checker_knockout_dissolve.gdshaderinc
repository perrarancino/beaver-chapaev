uniform sampler2D knockout_noise : filter_linear_mipmap, repeat_enable;
instance uniform float knockout_progress : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 knockout_u;
instance uniform vec4 knockout_v;

varying vec2 knockout_uv;

vec2 knockout_coordinates(vec3 vertex) {
	vec4 point = vec4(vertex, 1.0);
	return vec2(dot(knockout_u, point), dot(knockout_v, point));
}

float knockout_visibility() {
	if (knockout_progress <= 0.0) {
		return 1.0;
	}
	if (knockout_progress >= 1.0) {
		return 0.0;
	}
	float grain = texture(knockout_noise, knockout_uv * 1.52 + vec2(0.35, 0.17)).r;
	float detail = texture(knockout_noise, knockout_uv * 4.2 + vec2(0.18, 0.68)).g;
	float field = 0.82 * grain + 0.18 * detail;
	float cut = mix(0.07, 0.94, knockout_progress);
	return smoothstep(cut - 0.095, cut + 0.095, field);
}
