shader_type canvas_item;
render_mode unshaded;

uniform vec4 meadow : source_color = vec4(0.25490, 0.40000, 0.21569, 1.0);
uniform vec4 sunlit : source_color = vec4(0.32157, 0.46667, 0.25490, 1.0);

void fragment() {
	vec2 p = floor(FRAGCOORD.xy / 2.0) * 2.0 * SCREEN_PIXEL_SIZE;
	float t = TIME * 0.45;
	float along = p.x * 6.0 - t;
	float bend = 0.65 * sin(along + p.y * 3.0);
	float patch = sin(along + bend) + 0.72 * cos(p.y * 14.0 + bend)
		+ 0.35 * sin(p.x * 8.0 + p.y * 9.0 - 0.7 * t);
	COLOR = mix(meadow, sunlit, smoothstep(-0.95, 1.65, patch));
}
