shader_type canvas_item;
render_mode unshaded;

uniform vec4 sky : source_color = vec4(0.32, 0.67, 0.93, 1.0);
uniform vec4 light_sky : source_color = vec4(0.67, 0.88, 1.0, 1.0);

void fragment() {
	vec2 p = floor(FRAGCOORD.xy / 2.0) * 2.0 * SCREEN_PIXEL_SIZE;
	float t = TIME * 0.85;
	// Broad currents travel across the sky while their crests change shape.
	float bend = 1.4 * sin(6.0 * p.x - t) + 0.55 * sin(9.0 * p.x + 2.0 * p.y - 0.58 * t);
	float current = sin(12.0 * p.y + 2.0 * p.x + bend + 0.62 * t);
	float swell = 0.5 + 0.5 * sin(4.0 * p.x - 3.0 * p.y - 0.74 * t);
	float glow = smoothstep(-0.85, 0.90, current) * (0.60 + 0.32 * swell);
	COLOR = mix(sky, light_sky, glow);
}
