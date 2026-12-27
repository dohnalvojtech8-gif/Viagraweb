shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Jáma do země. Leží jako plochá deska, hloubku dopočítá podle úhlu pohledu.
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform sampler2D bark : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.4, 1.0, 0.6, 1.0);
uniform float open = 1.0;      // jak moc je zem propadlá
uniform float deep = 1.5;      // hloubka v poloměrech
varying vec3 look;
varying vec2 here;

void vertex() {
	here = VERTEX.xz;
	look = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float edge(float a) {
	return 0.86 + 0.1 * texture(flow, vec2(a * 0.32, 0.3)).g + 0.05 * texture(flow, vec2(a * 1.3, 0.7)).r;
}

void fragment() {
	float r = length(here), a = atan(here.y, here.x);
	float rim = edge(a) * open;
	vec3 d = normalize(look);
	// Kde pohled narazí do stěny válce
	float A = dot(d.xz, d.xz), B = dot(here, d.xz), C = r * r - rim * rim * 0.94;
	float t = (-B + sqrt(max(0.0, B * B - A * C))) / max(A, 0.0001);
	float down = -d.y * t;
	vec2 w = here + d.xz * t;
	float wa = atan(w.y, w.x);
	float n = texture(flow, vec2(wa * 1.2, down * 1.1)).g;
	vec3 rock = texture(bark, vec2(wa * 1.6, down * 0.9)).rgb;
	float ledge = smoothstep(0.35, 0.5, fract(down * 3.2 + n * 0.9)) * 0.5 + 0.5;
	vec3 wall = (rock * 1.5 + vec3(0.16, 0.13, 0.105)) * ledge * (0.55 + 0.6 * n);
	wall *= exp(-down * 1.5) * (0.65 + 0.35 * sin(wa + 0.8));
	float vein = smoothstep(0.7, 0.9, texture(flow, vec2(wa * 0.9 + 0.3, down * 0.7 - TIME * 0.03)).r);
	wall += color.rgb * vein * (1.0 - exp(-down * 2.0)) * 0.22;
	// Dno, kam skoro nic nedosvítí
	float floor_t = deep / max(-d.y, 0.05);
	if (floor_t < t) {
		vec2 f = here + d.xz * floor_t;
		float m = texture(flow, f * 0.7 + vec2(TIME * 0.03, 0.0)).g;
		wall = color.rgb * pow(m, 2.0) * 0.3 + vec3(0.004, 0.006, 0.006);
	}
	float in_hole = smoothstep(rim, rim - 0.015, r);
	float lip = smoothstep(rim - 0.05, rim, r) * in_hole;
	wall += (rock + 0.12) * lip;
	// Rozdrolený okraj kolem
	float dirt = smoothstep(rim + 0.16, rim, r) * texture(flow, here * 1.7).g;
	ALBEDO = mix(vec3(0.03, 0.024, 0.02), wall, in_hole);
	ALPHA = max(in_hole, dirt * 0.9) * smoothstep(0.02, 0.1, open);
}
