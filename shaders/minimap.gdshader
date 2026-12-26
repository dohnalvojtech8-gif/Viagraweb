shader_type canvas_item;
// Podklad minimapy: linie, džungle, řeka a základny, neodkrytá místa tmavší.
uniform sampler2D fog : filter_linear, repeat_disable;
uniform sampler2D terrain : filter_linear, repeat_disable;
uniform float reach = 7500.0;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * reach;
	vec2 uv = p / 20000.0 + 0.5;
	vec4 t = (texture(terrain, uv) * 2.0 - 1.0) * 640.0;
	float side = smoothstep(-300.0, 300.0, p.x - p.y);
	vec3 col = mix(vec3(0.04, 0.13, 0.12), vec3(0.17, 0.05, 0.08), side);
	vec3 trail = mix(vec3(0.15, 0.29, 0.25), vec3(0.35, 0.17, 0.16), side);
	vec3 stone = mix(vec3(0.42, 0.47, 0.56), vec3(0.56, 0.43, 0.42), side);
	col = mix(trail, col, smoothstep(-50.0, 50.0, t.g));
	col = mix(vec3(0.10, 0.42, 0.50), col, smoothstep(-50.0, 50.0, t.b));
	float ground = 1.0 - smoothstep(-50.0, 50.0, min(t.r, t.a));
	col = mix(col, stone, ground * mix(0.5, 1.0, smoothstep(-50.0, 50.0, t.b)));
	col *= mix(0.5, 1.0, texture(fog, uv).r);
	COLOR = vec4(col, 1.0);
}
