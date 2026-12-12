shader_type canvas_item;

// closed: 0 = eye fully open, 1 = fully shut.
uniform float closed : hint_range(0.0, 1.0) = 1.0;
uniform vec3 lid_color : source_color = vec3(0.03, 0.018, 0.014);
uniform vec3 rim_color : source_color = vec3(0.32, 0.12, 0.07);

void fragment() {
	float open = 1.0 - closed;
	vec2 p = (UV - 0.5) * 2.0;

	// Almond opening: the corners pinch together, the upper lid arcs higher than the lower one.
	float half_width = mix(0.45, 2.0, smoothstep(0.0, 1.0, open));
	float x = clamp(p.x / half_width, -1.0, 1.0);
	float arch = pow(max(1.0 - x * x, 0.0), 0.75);
	float aperture = open * open * 3.0;
	float upper = aperture * 0.55 * arch;
	float lower = aperture * 0.45 * arch;
	float signed_distance = p.y < 0.0 ? (-p.y - upper) : (p.y - lower);
	// Wider outside the opening than inside so the lid edge reads as a soft shadow.
	float softness = mix(0.05, 0.34, sin(clamp(open, 0.0, 1.0) * 3.14159265));
	float lid = smoothstep(-softness * 0.35, softness, signed_distance);
	lid = max(lid, step(0.999, closed));
	float rim = (1.0 - smoothstep(0.0, softness * 1.6, abs(signed_distance + softness * 0.15))) * (1.0 - closed);
	vec3 color = mix(lid_color, rim_color, rim * 0.55);
	COLOR = vec4(color, lid);
}
