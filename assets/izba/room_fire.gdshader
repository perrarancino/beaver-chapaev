shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

#include "res://assets/FX/surface_flame.gdshaderinc"

varying vec2 fire_seed;

void vertex() {
	fire_seed = MODEL_MATRIX[3].xz * 1.83;
}

void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	float clock = TIME * 0.91;
	float edge = smoothstep(0.0, 0.11, min(p.x, 1.0 - p.x));
	float floor_fade = smoothstep(0.0, 0.085, p.y);
	float billow = flame_noise(vec2(p.x * 5.2, p.y * 3.4 - clock * 1.75) + fire_seed);
	float bend = (billow - 0.5) * (0.25 + 0.25 * p.y);
	vec2 flow = vec2((p.x + bend) * 8.6, p.y * 4.5 - clock * 3.25) + fire_seed;
	float tongues = flame_noise(flow);
	float filament = flame_noise(flow * 2.03 + vec2(3.9, -clock * 0.80));
	float flame_head = 0.17 + tongues * 0.53 + billow * 0.23;
	float body = smoothstep(-0.02, 0.105, flame_head - p.y) * smoothstep(0.26, 0.62, tongues + filament * 0.31);
	float heat = clamp((flame_head - p.y) * 1.9 + filament * 0.45, 0.0, 1.0);
	vec3 red = mix(vec3(0.72, 0.035, 0.009), vec3(1.0, 0.22, 0.025), smoothstep(0.11, 0.60, heat));
	vec3 flame = mix(red, vec3(1.0, 0.74, 0.26), smoothstep(0.60, 0.99, heat));
	float smoke = billow * smoothstep(0.24, 0.64, p.y) * (1.0 - smoothstep(0.74, 0.99, p.y)) * 0.28;

	vec2 ember_grid = vec2(p.x * 14.0 - 0.55 * sin(clock + p.y * 7.0), p.y * 8.0 - clock * 2.2) + fire_seed;
	vec2 cell = floor(ember_grid);
	float seed = flame_hash(cell);
	vec2 center = vec2(0.18 + 0.64 * seed, 0.15 + 0.66 * flame_hash(cell + vec2(6.7, 2.3)));
	float ember = (1.0 - smoothstep(0.025, 0.095, length((fract(ember_grid) - center) * vec2(1.0, 0.57))))
		* step(0.79, seed) * (1.0 - smoothstep(0.65, 1.0, p.y));
	float flame_alpha = body * 0.92;
	float opacity = max(max(flame_alpha, smoke), ember);
	if (opacity * edge * floor_fade < 0.004) {
		discard;
	}
	ALBEDO = mix(vec3(0.22, 0.044, 0.030), flame, flame_alpha / max(opacity, 0.004));
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.63, 0.24), ember);
	ALPHA = opacity * edge * floor_fade;
}
