shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://assets/FX/surface_flame.gdshaderinc"

uniform sampler2D landscape : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	float value = dot(texture(landscape, UV).rgb, vec3(0.24, 0.52, 0.24));
	float lit = smoothstep(0.04, 0.53, value);
	vec3 terrain = mix(vec3(0.12, 0.005, 0.012), vec3(0.88, 0.095, 0.029), lit);
	terrain = mix(terrain, vec3(1.0, 0.53, 0.22), smoothstep(0.43, 0.9, value) * 0.65);
	float smoke = flame_noise(vec2(p.x * 5.5 - TIME * 0.42, p.y * 16.0 - TIME * 0.35));
	float haze = smoothstep(0.18, 0.8, p.y) * smoke;
	vec3 sky_glow = vec3(0.69, 0.023, 0.012) * (0.66 + 0.34 * smoke);
	terrain = mix(terrain, sky_glow, haze * 0.58);
	vec2 flecks = vec2(p.x - 0.026 * sin(7.0 * p.y + TIME), p.y - TIME * 0.15) * 24.0;
	vec2 cell = floor(flecks);
	float seed = flame_hash(cell);
	vec2 center = vec2(0.23 + 0.55 * seed, 0.2 + 0.6 * flame_hash(cell + vec2(8.1, 12.2)));
	float sparks = (1.0 - smoothstep(0.022, 0.075, length(fract(flecks) - center))) * step(0.83, seed);
	ALBEDO = mix(terrain, vec3(1.0, 0.48, 0.09), sparks * 0.86);
}
