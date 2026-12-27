shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Trhlina ve světě: uvnitř cizí hvězdné nebe, okraj roztřepený a žhavý.
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.75, 0.45, 1.0, 1.0);
uniform float open = 1.0;
uniform float turn = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float stars(vec2 p) {
	vec2 i = floor(p), f = fract(p) - 0.5;
	float k = hash(i);
	return step(0.86, k) * exp(-dot(f, f) * 90.0) * (0.5 + 0.5 * sin(TIME * 3.0 + k * 40.0));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q), a = atan(q.y, q.x) / 6.28318;
	float tear = texture(flow, vec2(a * 2.0, TIME * 0.07 * turn)).g * 0.2 + texture(flow, vec2(a * 7.0, -TIME * 0.12)).r * 0.08;
	float rim = (0.62 + tear) * open;
	float in_hole = smoothstep(rim, rim - 0.02, r);
	vec2 v = SCREEN_UV * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 swirl = q * (1.0 - 0.6 * r) + v * 0.6;
	float cloud = texture(flow, swirl * 0.5 + vec2(TIME * 0.02 * turn, 0.0)).g * texture(flow, swirl * 1.1 - vec2(0.0, TIME * 0.03)).r;
	vec3 sky = color.rgb * pow(cloud, 1.5) * 1.6 + vec3(0.25, 0.45, 1.0) * pow(cloud, 3.0) * 2.0;
	sky += vec3(1.0, 0.95, 1.0) * (stars(v * 46.0) + stars(v * 27.0 + 9.0)) * 2.2;
	float d = abs(r - rim);
	float line = exp(-d * 34.0) * 3.4 + exp(-d * 8.0) * 0.7;
	float rays = texture(flow, vec2(a * 9.0 + TIME * 0.05, r * 0.4 - TIME * 0.4)).r;
	float out_glow = smoothstep(1.0, rim, r) * (1.0 - in_hole) * rays * rays * 1.5;
	ALBEDO = sky * in_hole + (color.rgb * (line * (0.5 + rays) + out_glow) + vec3(1.0, 0.8, 1.0) * exp(-d * 90.0) * 2.0) * smoothstep(1.0, 0.92, r);
	ALPHA = in_hole;
}
