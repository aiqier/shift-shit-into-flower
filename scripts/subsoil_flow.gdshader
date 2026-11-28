shader_type canvas_item;
render_mode unshaded;

uniform vec4 charcoal : source_color = vec4(0.122, 0.114, 0.110, 1.0);
uniform vec4 silt : source_color = vec4(0.224, 0.208, 0.192, 1.0);

void fragment() {
	vec2 p = floor(FRAGCOORD.xy / 2.0) * 2.0 * SCREEN_PIXEL_SIZE;
	float t = TIME * 0.24;
	float fold = 0.7 * sin(5.0 * p.x + t) + 0.4 * sin(7.0 * p.x - 0.6 * t);
	float seam = sin(11.0 * p.y - 2.0 * p.x + fold - t);
	float depth = 0.66 + 0.22 * cos(4.0 * p.x + p.y + 0.5 * t);
	COLOR = mix(charcoal, silt, smoothstep(-0.8, 1.0, seam) * depth);
}
