shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	vec2 centered = (UV - 0.5) * vec2(1.0, 0.8);
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(0.22, 0.78, length(centered)) * strength);
}
