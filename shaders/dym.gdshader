shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Kouř: převalující se oblak, osvětlený shora a zespodu barvou kouzla.
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform vec4 lit : source_color = vec4(0.62, 0.58, 0.55, 1.0);
uniform vec4 dark : source_color = vec4(0.12, 0.1, 0.13, 1.0);
uniform vec4 glow : source_color = vec4(0.0);
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
varying float age;
varying float turn;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	turn = INSTANCE_CUSTOM.x;
	mat4 m = mat4(normalize(INV_VIEW_MATRIX[0]) * length(MODEL_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]) * length(MODEL_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float c = cos(turn), s = sin(turn);
	VERTEX.xy = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	float f = clamp(age, 0.0, 0.999) * 24.0;
	vec2 a = (vec2(mod(floor(f), 5.0), floor(floor(f) / 5.0)) + UV) / 5.0;
	vec2 b = (vec2(mod(floor(f) + 1.0, 5.0), floor((floor(f) + 1.0) / 5.0)) + UV) / 5.0;
	vec4 t = mix(texture(sheet, a), texture(sheet, b), fract(f));
	vec2 n = t.rg * 2.0 - 1.0;
	float c = cos(turn), s = sin(turn);
	n = mat2(vec2(c, s), vec2(-s, c)) * n;
	float sun = clamp(0.5 - n.y * 0.75 - n.x * 0.35, 0.0, 1.0);
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float soft = clamp((VERTEX.z - v.z / v.w) * 1.6, 0.0, 1.0);
	ALBEDO = (mix(dark.rgb, lit.rgb, sun * t.b) + glow.rgb * glow.a * 4.0 * clamp(n.y * 0.7 + 0.35, 0.0, 1.0) * (1.0 - age)) * COLOR.rgb;
	ALPHA = t.a * COLOR.a * soft;
}
