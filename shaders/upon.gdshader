shader_type spatial;
render_mode cull_disabled;
// Úponek: prameny se kroutí kolem osy z v délce len, tloušťka zůstává stejná, ať je jakkoli dlouhý.
// VERTEX je odchylka od středu pramene, UV = (podél, kolem), UV2 = (fáze pramene, druh), druh: 0 kůra, 1 trn, 2 temná hmota, 3 list
uniform sampler2D bark : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(0.6, 0.2, 1.0, 1.0);
uniform float len = 4.0;
uniform float thick = 1.0;
uniform float sway = 0.22;
uniform float heat = 1.0;
uniform float tense = 0.0;     // 0 volný, 1 napnutý k prasknutí
varying vec3 kind;

vec3 centre(float t, float phase, float r) {
	float a = phase + t * len * (1.7 + 0.8 * sin(phase * 3.0)) - TIME * 0.7;
	float ends = smoothstep(0.0, 0.12, t) * smoothstep(1.0, 0.9, t);
	float w = r * (0.75 + 0.35 * sin(t * len * 1.3 + phase)) * mix(1.0, 0.45, tense);
	vec3 c = vec3(sin(a) * w, cos(a) * w, t * len);
	float s = sway * ends * (1.0 - tense) * min(1.0, len * 0.25);
	c.x += sin(t * len * 1.1 - TIME * 9.0) * s;
	c.y += cos(t * len * 0.9 - TIME * 7.0) * s * 0.6 - ends * (1.0 - tense) * min(len, 8.0) * 0.03 * sin(t * PI);
	c.xy += vec2(sin(TIME * 61.0 + t * 20.0), cos(TIME * 53.0 + t * 17.0)) * 0.025 * tense * tense * ends;
	return c;
}

void vertex() {
	kind = vec3(UV2.y, UV.x * len, UV.x);
	float r = (UV2.y > 1.5 && UV2.y < 2.5 ? 0.26 : 0.15) * thick;
	vec3 a = centre(UV.x, UV2.x, r), b = centre(UV.x + 0.004, UV2.x, r);
	vec3 t = normalize(b - a + vec3(0.0, 0.0, 0.0001));
	vec3 s = normalize(cross(vec3(0.0, 1.0, 0.0), t)), u = cross(t, s);
	vec3 o = VERTEX * thick;
	VERTEX = a + s * o.x + u * o.y + t * o.z;
	NORMAL = normalize(s * NORMAL.x + u * NORMAL.y + t * NORMAL.z);
	TANGENT = t;
	BINORMAL = cross(NORMAL, t);
}

void fragment() {
	vec2 q = vec2(UV.y, kind.y * 0.45);
	float pulse = texture(flow, vec2(UV.y * 0.5, kind.y * 0.16 - TIME * 1.5)).r;
	if (kind.x > 1.5 && kind.x < 2.5) {
		ALBEDO = vec3(0.012, 0.004, 0.02);
		ROUGHNESS = 0.2;
		float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.6);
		EMISSION = glow.rgb * (f * 1.6 + pulse * 1.6) * heat;
	} else if (kind.x > 2.5) {
		ALBEDO = mix(vec3(0.09, 0.15, 0.03), vec3(0.3, 0.03, 0.07), UV.y);
		ROUGHNESS = 0.6;
		BACKLIGHT = vec3(0.2, 0.25, 0.05);
	} else {
		vec4 b = texture(bark, q);
		float k = kind.x > 0.5 ? UV.y : 0.0;
		ALBEDO = mix(b.rgb * tint.rgb * 0.7, vec3(0.5, 0.05, 0.08) * (0.5 + b.a), k);
		if (kind.x < 0.5) {
			NORMAL_MAP = texture(bark_n, q).rgb;
			NORMAL_MAP_DEPTH = 1.5;
		}
		ROUGHNESS = mix(0.8, 0.3, k);
		vec3 hot = mix(glow.rgb, vec3(1.0, 0.12, 0.1), tense);
		EMISSION = hot * smoothstep(0.55, 1.0, pulse) * (1.0 - k) * (0.9 + tense * 2.0) * heat;
	}
}
