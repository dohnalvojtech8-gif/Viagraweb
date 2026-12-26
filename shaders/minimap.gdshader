shader_type canvas_item;
// Podklad minimapy: linie, řeka a základny, neodkrytá místa tmavší.
uniform sampler2D fog : filter_linear, repeat_disable;
uniform float reach = 6350.0;

void fragment() {
	vec2 q = (UV * 2.0 - 1.0) * reach;
	// Obrazovka je proti bojišti pootočená o 45 stupňů, stejně jako kamera.
	vec2 p = vec2(q.x - q.y, q.x + q.y) * 0.70710678;
	float lane = max(abs(p.y) - 600.0, abs(p.x) - 6900.0);
	float base = min(length(p - vec2(6850.0, 0.0)), length(p + vec2(6850.0, 0.0))) - 1350.0;
	float river = abs(p.x) - 340.0;
	float side = smoothstep(-500.0, 500.0, p.x);
	vec3 col = mix(vec3(0.05, 0.16, 0.15), vec3(0.20, 0.06, 0.09), side);
	col = mix(vec3(0.10, 0.42, 0.50), col, smoothstep(-50.0, 50.0, river));
	vec3 stone = mix(vec3(0.42, 0.47, 0.56), vec3(0.56, 0.43, 0.42), side);
	float ground = 1.0 - smoothstep(-50.0, 50.0, min(lane, base));
	col = mix(col, stone, ground * mix(0.45, 1.0, smoothstep(-50.0, 50.0, river)));
	vec2 fog_uv = p / vec2(26000.0, 13000.0) + 0.5;
	col *= mix(0.55, 1.0, texture(fog, fog_uv).r);
	COLOR = vec4(col, 1.0);
}
