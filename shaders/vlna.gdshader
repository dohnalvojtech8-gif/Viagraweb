shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Tlaková vlna: roztrhaný prstenec, za ním zvířený prach.
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(1.0);
uniform float progress = 0.0;
uniform float energy = 3.0;
uniform float seed = 0.0;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q), a = atan(q.y, q.x) / 6.28318;
	float n = texture(flow, vec2(a * 3.0 + seed, r * 0.5 - progress * 0.4)).g;
	float s = texture(flow, vec2(a * 5.0 + seed, progress * 0.15)).r;
	float front = progress * 0.97 - (n - 0.5) * 0.14;
	float d = (front - r) / mix(0.1, 0.34, progress);
	float band = step(0.0, d) * exp(-d * 3.4);
	float left = pow(1.0 - progress, 1.3) * (1.0 - smoothstep(0.94, 1.0, r));
	ALBEDO = (color.rgb * band * (0.5 + s * 1.6) + vec3(1.0) * pow(band, 6.0) * 0.5) * energy * left;
	ALPHA = band * n * 0.35 * left;
}
