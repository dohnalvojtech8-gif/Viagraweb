shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
// Dvojník ze záznamu: jen světlo na obrysu a běžící řádky.
uniform vec4 color : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform float fade = 1.0;

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.7);
	float y = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
	float scan = 0.65 + 0.35 * sin(y * 55.0 - TIME * 9.0);
	float jump = step(0.985, fract(y * 0.6 - TIME * 0.7));
	ALBEDO = color.rgb * ((0.1 + f * 1.5) * scan + jump * 0.8) * fade;
}
