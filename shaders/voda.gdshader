shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Potopa: temná voda s vlnkami, pěna u okraje a na hřebenech.
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.25, 0.75, 1.0, 1.0);
uniform float grow = 1.0;      // kam až se voda rozlila
uniform float fade = 1.0;

float high(vec2 p) {
	return texture(flow, p * 0.09 + vec2(TIME * 0.022, TIME * 0.013)).g + 0.6 * texture(flow, p * 0.21 - vec2(TIME * 0.035, -TIME * 0.02)).r;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q), a = atan(q.y, q.x);
	vec2 p = q * 7.0;
	float h = high(p), e = 0.08;
	vec2 g = vec2(high(p + vec2(e, 0.0)) - h, high(p + vec2(0.0, e)) - h) / e;
	// Kruhy běží od středu
	float ring = sin(r * 34.0 - TIME * 5.0) * exp(-r * 1.6);
	g += normalize(q + 0.0001) * cos(r * 34.0 - TIME * 5.0) * exp(-r * 1.6) * 0.35;
	float shore = grow - 0.05 * (h - 0.8) * 2.0 - 0.035 * sin(a * 9.0 + TIME) * 0.4;
	float in_water = smoothstep(shore, shore - 0.012, r);
	float foam = smoothstep(shore - 0.13, shore - 0.01, r) * smoothstep(0.25, 0.7, texture(flow, p * 0.4 + vec2(TIME * 0.05)).r + 0.25 * sin(r * 60.0 - TIME * 6.0) * 0.5 + 0.15);
	foam += smoothstep(1.12, 1.35, h + ring * 0.12) * 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x, 1.6, -g.y)), 0.0)).xyz);
	float sky = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec3 deep = mix(color.rgb * vec3(0.02, 0.05, 0.09), color.rgb * vec3(0.08, 0.26, 0.3), smoothstep(0.5, 1.3, h));
	ALBEDO = mix(deep, vec3(0.75, 0.9, 0.95), clamp(foam, 0.0, 1.0) * 0.85);
	EMISSION = color.rgb * (sky * 0.35 + pow(max(0.0, h - 0.75), 2.0) * 0.55) + vec3(0.5, 0.8, 0.9) * foam * 0.16;
	ROUGHNESS = 0.08 + foam * 0.6;
	SPECULAR = 0.7;
	ALPHA = in_water * fade * clamp(0.72 + foam * 0.28 - 0.12 * ring, 0.0, 0.96);
}
