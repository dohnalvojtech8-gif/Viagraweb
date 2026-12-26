shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Značky na zemi. mode: 0 kruh s okrajem, 1 pruh (míření Q), 2 vír, 3 rozpínavá vlna
uniform int mode = 0;
uniform vec4 color : source_color = vec4(1.0);
uniform float fill = 0.12;
uniform float thickness = 0.03;
uniform float progress = 0.0;
uniform float energy = 1.0;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q), al = 0.0;
	if (mode == 0) {
		float aa = fwidth(r);
		al = (1.0 - smoothstep(1.0 - aa, 1.0, r)) * fill;
		al = max(al, smoothstep(1.0 - thickness - aa, 1.0 - thickness, r) * (1.0 - smoothstep(1.0 - aa, 1.0, r)));
	} else if (mode == 1) {
		float e = max(abs(q.x), 0.0);
		al = fill + smoothstep(0.86, 0.98, e) * 0.7;
		al *= smoothstep(1.0, 0.75, UV.y) * 0.9 + 0.1;
	} else if (mode == 2) {
		float a = atan(q.y, q.x);
		float sw = sin(a * 5.0 + r * 11.0 + TIME * 5.0) * 0.5 + 0.5;
		al = (0.16 + sw * 0.42 * r) * (1.0 - smoothstep(0.93, 1.0, r));
		al += smoothstep(0.93, 0.965, r) * (1.0 - smoothstep(0.97, 1.0, r)) * 0.9;
	} else {
		float w = abs(r - progress);
		al = (1.0 - smoothstep(0.0, 0.16, w)) * (1.0 - progress) * step(r, 1.0);
	}
	ALBEDO = color.rgb * energy;
	ALPHA = clamp(al * color.a, 0.0, 1.0);
}
