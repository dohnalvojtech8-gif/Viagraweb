shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Rozlámaná zem: praskliny rostou od středu, svítí a chladnou.
uniform sampler2D cracks : filter_linear_mipmap, repeat_disable;
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(1.0);
uniform float grow = 1.0;
uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float edge = 0.0;      // svítící okraj dosahu

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	vec3 t = texture(cracks, UV).rgb;
	float seen = 1.0 - smoothstep(grow * 1.15 - 0.18, grow * 1.15, r);
	float f = texture(flow, q * 0.7 + vec2(TIME * 0.05, -TIME * 0.08)).r + 0.5 * texture(flow, q * 1.7 - vec2(TIME * 0.1, 0.0)).g;
	float line = t.r * seen, halo = t.g * seen;
	vec3 lava = color.rgb * (line * (1.0 + 1.7 * f) + halo * halo * 1.3 * (0.4 + f)) * heat;
	lava += vec3(1.0, 0.85, 1.0) * pow(line, 4.0) * heat * 0.3;
	float ring = smoothstep(0.93, 0.975, r) * (1.0 - smoothstep(0.98, 1.0, r)) * (0.45 + 0.9 * texture(flow, vec2(atan(q.y, q.x) * 0.955, TIME * 0.25)).r);
	lava += color.rgb * ring * edge * 1.7;
	float dirt = clamp(t.b * 0.72 * seen + line * 0.9, 0.0, 1.0);
	ALBEDO = (lava + vec3(0.045, 0.033, 0.028) * dirt) * fade;
	ALPHA = dirt * fade;
}
