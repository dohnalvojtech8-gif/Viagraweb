shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Stěna ze slunečního světla: svislé paprsky, čelo nahoře se třepí a po ploše běží záblesky.
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform float grow = 1.0;
uniform float fade = 1.0;

void fragment() {
	float y = 1.0 - UV.y;
	float n = texture(flow, vec2(UV.x * 1.6, y * 0.12 - TIME * 0.05)).g;
	float s = texture(flow, vec2(UV.x * 4.5 + TIME * 0.03, y * 0.2 - TIME * 0.22)).r;
	float top = grow * (0.72 + 0.3 * n);
	float body = smoothstep(top, top - 0.3, y);
	float rays = pow(n, 1.6) * 0.6 + pow(s, 3.0) * 1.4;
	float foot = exp(-y * 9.0) * 1.5;
	float side = smoothstep(0.0, 0.04, UV.x) * smoothstep(1.0, 0.96, UV.x);
	float edge = exp(-pow((UV.x - 0.012) / 0.012, 2.0)) + exp(-pow((UV.x - 0.988) / 0.012, 2.0));
	float sweep = exp(-pow((fract(UV.x * 0.5 + y * 0.15 - TIME * 0.35) - 0.5) / 0.035, 2.0)) * 0.7;
	ALBEDO = (color.rgb * (0.16 + rays + foot + sweep) + vec3(1.0, 0.95, 0.85) * (foot * 0.4 + edge)) * body * max(side, edge) * fade;
}
