shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Žhavý vír kolem díry: hmota obíhá, u středu rychleji, a padá dovnitř.
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.8, 0.4, 1.0, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.75, 0.5, 1.0);
uniform float inner = 0.3;     // odkud kotouč začíná
uniform float spin = 1.0;
uniform float energy = 2.0;
uniform float fade = 1.0;
uniform float dark = 0.6;      // jak moc zatemní to, co je pod ním

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q), a = atan(q.y, q.x) / 6.28318;
	float x = clamp((r - inner) / (1.0 - inner), 0.0, 1.0);
	float turn = TIME * spin * 0.12 + 0.55 / (r + 0.25);
	float n = texture(flow, vec2(a * 2.0 + turn, r * 0.9 + TIME * 0.18)).g;
	float s = texture(flow, vec2(a * 5.0 + turn * 2.0, r * 2.2 + TIME * 0.3)).r;
	float streak = pow(n, 1.5) * 0.9 + pow(s, 3.0) * 1.3;
	float body = step(inner, r) * pow(1.0 - x, 1.4) * smoothstep(1.0, 0.86, r);
	vec3 c = mix(hot.rgb, color.rgb, smoothstep(0.0, 0.45, x));
	ALBEDO = c * body * (0.12 + streak * 1.9) * energy * fade;
	ALPHA = clamp(body * (0.35 + n) * dark, 0.0, 0.95) * fade;
}
