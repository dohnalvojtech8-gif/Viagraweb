shader_type spatial;
// Celé bojiště na jedné ploše: dlažba linie, řeka, základny a les okolo.
uniform sampler2D fog : filter_linear, repeat_disable;
varying vec3 wpos;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 hash2(vec2 p) { return vec2(hash(p), hash(p + 17.7)); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1 + 3.1) * 0.27 + noise(p * 4.3 + 7.7) * 0.15 + noise(p * 9.1) * 0.08; }

// x = vzdálenost ke spáře, y = náhodné číslo kamene
vec2 stones(vec2 p) {
	vec2 n = floor(p), f = fract(p);
	float d1 = 8.0, d2 = 8.0; vec2 id = vec2(0.0);
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j));
		float d = length(g + 0.15 + 0.7 * hash2(n + g) - f);
		if (d < d1) { d2 = d1; d1 = d; id = n + g; } else if (d < d2) { d2 = d; }
	}
	return vec2(d2 - d1, hash(id + 5.0));
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	float wob = (fbm(p * 0.55) - 0.5) * 1.6;
	float lane = max(abs(p.y) - 6.1, abs(p.x) - 70.0) + wob;
	float base = min(length(p - vec2(68.5, 0.0)), length(p + vec2(68.5, 0.0))) - 13.9;
	float river = abs(p.x + sin(p.y * 0.22) * 0.5) - 3.5 + wob * 0.6;
	float side = smoothstep(-6.0, 6.0, p.x);

	vec3 grass = mix(vec3(0.02, 0.055, 0.045), vec3(0.07, 0.024, 0.032), side);
	grass *= 0.65 + 0.9 * fbm(p * 1.3);
	vec3 dirt = mix(vec3(0.075, 0.072, 0.06), vec3(0.10, 0.055, 0.05), side) * (0.7 + 0.6 * fbm(p * 2.0));

	vec2 st = stones(p * 0.82);
	float gap = smoothstep(0.03, 0.13, st.x);
	vec3 stone = mix(vec3(0.135, 0.15, 0.185), vec3(0.20, 0.14, 0.135), side);
	stone *= (0.72 + 0.42 * st.y) * (0.75 + 0.5 * fbm(p * 3.1));
	vec3 paved = mix(vec3(0.018, 0.016, 0.024), stone, gap);

	// Základna: kruhová dlažba kolem jádra
	vec2 c = p - vec2(68.0 * sign(p.x), 0.0);
	float r = length(c), a = atan(c.y, c.x);
	float ring = floor(r / 1.7);
	float cells = max(6.0, ring * 6.0);
	float seg = fract((a / 6.28318 + 0.5) * cells + ring * 0.37);
	float edge = min(min(fract(r / 1.7), 1.0 - fract(r / 1.7)) * 1.7, min(seg, 1.0 - seg) * 6.28318 * r / cells);
	vec3 plaza = stone * 1.12 * (0.86 + 0.28 * hash(vec2(ring, floor((a / 6.28318 + 0.5) * cells + ring * 0.37))));
	plaza = mix(vec3(0.02, 0.018, 0.028), plaza, smoothstep(0.03, 0.10, edge));

	float in_lane = 1.0 - smoothstep(-0.35, 0.15, lane);
	float near_lane = 1.0 - smoothstep(0.0, 2.2, lane);
	float in_base = 1.0 - smoothstep(-0.1, 0.1, base);
	vec3 col = mix(grass, dirt, near_lane * 0.8);
	col = mix(col, paved, in_lane);
	col = mix(col, plaza, in_base);
	float rough = mix(0.95, 0.72, max(in_lane * gap, in_base));

	vec3 team = mix(vec3(0.10, 0.45, 1.0), vec3(1.0, 0.13, 0.10), side);
	float glow = in_base * smoothstep(0.10, 0.0, abs(r - 11.9)) * 1.6;
	glow += in_base * smoothstep(0.06, 0.0, abs(r - 5.1)) * 1.1;

	// Mělká řeka, přes linii vede brod z kamenů
	float wet = 1.0 - smoothstep(-0.5, 0.25, river);
	vec2 flow = p + vec2(sin(p.y * 0.7 + TIME * 0.6) * 0.2, -TIME * 0.9);
	float w1 = fbm(flow * vec2(1.7, 0.9));
	float w2 = fbm(flow * vec2(3.1, 1.6) + 9.0);
	float foam = smoothstep(0.62, 0.74, w2) * 0.35 + smoothstep(0.9, 0.0, abs(river + 0.25)) * smoothstep(0.4, 0.62, w1) * 0.55;
	vec3 water = mix(vec3(0.006, 0.055, 0.085), vec3(0.02, 0.17, 0.21), w1) + foam * vec3(0.16, 0.30, 0.32);
	float ford = in_lane * gap * step(0.42, st.y);
	water = mix(water, stone * 0.85, ford * 0.85);
	col = mix(col, water, wet);
	rough = mix(rough, mix(0.16, 0.6, ford), wet);

	float seen = mix(0.3, 1.0, texture(fog, p / vec2(260.0, 130.0) + 0.5).r);
	ALBEDO = col * seen;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	EMISSION = (team * glow + wet * (1.0 - ford) * vec3(0.0, 0.03, 0.04)) * seen;
}
