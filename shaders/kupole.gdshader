shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Zastavený čas: sklovitá kupole, po které stojí praskliny a jen okraj se chvěje.
uniform sampler2D cracks : filter_linear_mipmap, repeat_enable;
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.6, 0.85, 1.0, 1.0);
uniform float fade = 1.0;

void fragment() {
	float f = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.4);
	float c = texture(cracks, UV * vec2(3.0, 1.5)).r;
	float n = texture(flow, UV * vec2(4.0, 2.0) + TIME * 0.01).g;
	ALBEDO = color.rgb * (f * (0.5 + n) + c * (0.15 + f) * 0.7) * fade;
}
