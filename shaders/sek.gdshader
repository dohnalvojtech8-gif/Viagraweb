shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Stopa seku: čelo letí po oblouku a za ním hasne rozčísnutý vzduch. UV.x podél, UV.y od vnitřku k ostří.
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(1.0);
uniform float progress = 0.0;
uniform float claws = 0.0;       // 0 čepel, jinak počet drápů
uniform float seed = 0.0;

void fragment() {
	float head = progress * 1.9;
	float behind = head - UV.x;
	float body = smoothstep(0.0, 0.05, behind) * exp(-max(behind, 0.0) * 3.2);
	float n = texture(flow, vec2(UV.x * 0.9 + seed, UV.y * 1.6)).r * 0.7 + texture(flow, vec2(UV.x * 2.3, UV.y * 4.0 + seed)).b * 0.6;
	float ends = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.85, UV.x);
	float shape;
	if (claws > 0.5) {
		float y = fract(UV.y * claws) - 0.5;
		float w = 0.36 * sin(UV.x * PI);
		shape = smoothstep(w, w * 0.25, abs(y)) * (0.7 + n) + pow(max(0.0, 1.0 - abs(y) / max(w, 0.01)), 6.0) * 1.6;
	} else {
		shape = pow(UV.y, 2.2) * (0.35 + n) * smoothstep(1.0, 0.94, UV.y) + exp(-pow((UV.y - 0.9) / 0.05, 2.0)) * 2.2;
	}
	float k = shape * body * ends;
	ALBEDO = (color.rgb * k * 2.4 + vec3(1.0) * pow(k, 3.0) * 0.35);
}
