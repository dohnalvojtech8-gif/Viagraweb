shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Nakloněná zem: vrstevnice a šmouhy klouzají jedním směrem (k -Z desky).
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.35, 0.6, 1.0, 1.0);
uniform float pace = 0.45;     // o kolik poloměrů za sekundu se klouže
uniform float fade = 1.0;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float y = q.y + TIME * pace;
	float n = texture(flow, vec2(q.x * 1.3, y * 0.28)).g;
	float s = texture(flow, vec2(q.x * 3.1, y * 0.35 + 0.4)).r;
	float bend = y * 3.0 + abs(q.x) * 1.5 + (n - 0.5) * 0.5;
	float chevron = pow(abs(sin(bend * 3.14159)), 18.0) * smoothstep(0.75, 0.2, abs(q.x));
	float streak = pow(s, 4.0) * 1.4 + pow(n, 5.0);
	float down = 0.35 + 0.65 * smoothstep(1.0, -1.0, q.y);
	float disk = smoothstep(1.0, 0.95, r);
	float rim = smoothstep(0.9, 0.975, r) * disk * (0.4 + n);
	ALBEDO = color.rgb * (chevron * 0.9 + streak * down + rim * 1.6) * disk * fade;
	ALPHA = disk * fade * (0.18 + 0.25 * smoothstep(-0.6, 1.0, q.y));
}
