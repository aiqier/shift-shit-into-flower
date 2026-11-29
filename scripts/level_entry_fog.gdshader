shader_type canvas_item;
render_mode unshaded;

uniform vec4 ink : source_color = vec4(0.16, 0.23, 0.17, 1.0);
uniform float reveal : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Dissolve the bottom of the board first and keep a quiet patch under the title.
	vec2 uv = floor(FRAGCOORD.xy / 3.0) * 3.0 * SCREEN_PIXEL_SIZE;
	float curl = sin(uv.x * 9.0 + reveal * 2.0 + sin(uv.y * 8.0));
	float eddy = sin(uv.x * 17.0 - uv.y * 7.0 - reveal * 3.0);
	float field = 0.18 + 0.58 * (1.0 - uv.y) + curl * 0.075 + eddy * 0.025;
	float fog = smoothstep(-0.08, 0.08, field - reveal);
	float edge = 4.0 * fog * (1.0 - fog);
	vec3 mist = mix(ink.rgb, vec3(0.68, 0.71, 0.63), 0.32 * edge);
	COLOR = vec4(mist, fog);
}
