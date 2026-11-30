shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float effect_clock;

varying float brightness;

void vertex() {
	float elapsed = effect_clock - INSTANCE_CUSTOM.r;
	elapsed = max(elapsed + (elapsed < -4.0 ? 8.0 : 0.0), 0.0);
	float seed = INSTANCE_CUSTOM.b;
	float kind = UV2.x;
	if (kind < 0.5) {
		float side = seed < 0.5 ? -1.0 : 1.0;
		float span = 4.0 * UV.x * (1.0 - UV.x);
		float shift = (seed - 0.5) * 0.18 + sin(UV.x * 24.0 + elapsed * 96.0) * 0.019;
		VERTEX.z = VERTEX.z * side * (0.82 + seed * 0.45) + span * shift;
		VERTEX.y *= 0.74 + seed * 0.52;
		float reveal = smoothstep(UV.x - 0.11, UV.x, elapsed * 33.0 + 0.10);
		float pulse = 1.0 - smoothstep(0.0, 0.46, abs(UV.x - elapsed * 8.5));
		float decay = 1.0 - smoothstep(0.060 + UV.x * 0.035, 0.285, elapsed);
		brightness = reveal * decay * (0.62 + pulse * 0.38);
	} else {
		float age = clamp((elapsed - 0.028) * 4.7, 0.0, 1.0);
		float travel = age * (2.0 - age);
		float spread = mix(0.74, 1.68, travel);
		if (kind > 1.5 && kind < 2.5) {
			VERTEX.y += 0.13 * age * (1.0 - age) - age * 0.04;
		}
		VERTEX.x = 1.0 + VERTEX.x * INSTANCE_CUSTOM.g * spread;
		VERTEX.z *= spread;
		float fade_end = kind > 2.5 ? 0.55 : 1.0;
		brightness = smoothstep(0.023, 0.045, elapsed) * (1.0 - smoothstep(0.05, fade_end, age));
	}
	brightness *= UV2.y;
}

void fragment() {
	float kind = UV2.x;
	float d = abs(UV.y * 2.0 - 1.0);
	if (kind > 2.5) {
		vec2 p = UV * 2.0 - 1.0;
		d = dot(p, p);
	}
	float halo = 1.0 - smoothstep(0.06, 1.0, d);
	float shoulder = 1.0 - smoothstep(0.10, 0.48, d);
	float core = 1.0 - smoothstep(0.045, 0.145, d);
	float shape = core * 0.65 + shoulder * 0.23 + halo * 0.29;
	if (kind > 0.5 && kind < 2.5) {
		shape *= smoothstep(0.0, 0.17, UV.x) * (1.0 - smoothstep(0.67, 1.0, UV.x));
	}
	vec3 tint = mix(vec3(0.17, 0.13, 1.0), vec3(0.12, 0.57, 1.0), shoulder);
	ALBEDO = mix(tint, vec3(0.89, 0.96, 1.0), core);
	ALPHA = min(shape * brightness, 1.0);
}
