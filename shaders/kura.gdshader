shader_type spatial;
render_mode cull_disabled;
// Kořen: kůra, žíly temné hmoty a rudé hroty. UV.y jde podél kořene, UV2.x = 0 kořen až 1 hrot.
uniform sampler2D bark : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 tip : source_color = vec4(0.5, 0.03, 0.07, 1.0);
uniform float tip_from = 0.6;
uniform vec4 glow : source_color = vec4(0.6, 0.2, 1.0, 1.0);
uniform float heat = 0.4;

void fragment() {
	vec4 b = texture(bark, UV);
	float k = smoothstep(tip_from, tip_from + 0.32, UV2.x);
	ALBEDO = mix(b.rgb * tint.rgb * 0.62, tip.rgb * (0.2 + 0.6 * b.a), k);
	NORMAL_MAP = texture(bark_n, UV).rgb;
	NORMAL_MAP_DEPTH = 1.5;
	ROUGHNESS = mix(0.85, 0.3, k);
	SPECULAR = mix(0.35, 0.7, k);
	float v = smoothstep(0.62, 1.0, texture(flow, UV * vec2(0.8, 0.55) - vec2(0.0, TIME * 0.35)).r) * (1.0 - k);
	EMISSION = glow.rgb * v * heat * 2.6 + tip.rgb * k * k * heat * 0.22;
	RIM = 0.12;
}
