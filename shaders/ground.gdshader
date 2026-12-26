shader_type spatial;
// Celé bojiště na jedné ploše: dlažba linie, řeka, základny a les okolo.
uniform sampler2D fog : filter_linear, repeat_disable;
// Vzdálenost od okraje linie, džungle, řeky a základny, viz Nav.TERRAIN.
uniform sampler2D terrain : filter_linear, repeat_disable;
const float GROUND = 200.0;    // Arena.GROUND v metrech
const float RANGE = 6.4;       // Nav.RANGE v metrech
uniform vec2 core;             // modré jádro, rudé je zrcadlově
uniform vec2 vent;
uniform vec2 forge;
uniform float vent_glow = 0.0;
uniform float forge_glow = 0.3;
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
	vec4 t = (texture(terrain, p / GROUND + 0.5) * 2.0 - 1.0) * RANGE;
	float lane = t.r + wob * 0.6;
	float path = t.g + wob * 0.5;
	float river = t.b + wob * 0.5;
	float base = t.a;
	float side = smoothstep(-6.0, 6.0, p.x - p.y);

	vec3 grass = mix(vec3(0.02, 0.055, 0.045), vec3(0.07, 0.024, 0.032), side);
	grass *= 0.65 + 0.9 * fbm(p * 1.3);
	vec3 dirt = mix(vec3(0.075, 0.072, 0.06), vec3(0.10, 0.055, 0.05), side) * (0.7 + 0.6 * fbm(p * 2.0));

	vec2 st = stones(p * 0.82);
	float gap = smoothstep(0.03, 0.13, st.x);
	vec3 stone = mix(vec3(0.135, 0.15, 0.185), vec3(0.20, 0.14, 0.135), side);
	stone *= (0.72 + 0.42 * st.y) * (0.75 + 0.5 * fbm(p * 3.1));
	vec3 paved = mix(vec3(0.018, 0.016, 0.024), stone, gap);

	// Základna: kruhová dlažba kolem jádra
	vec2 c = p - (p.x < p.y ? core : core.yx);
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
	// Džungle: vyšlapaná zem s mechem a občas kamenem
	float in_path = 1.0 - smoothstep(-0.7, 0.35, path);
	vec3 trail = dirt * (0.95 + 0.5 * step(0.8, st.y) * gap);
	trail = mix(trail, grass * 1.7, smoothstep(0.52, 0.68, fbm(p * 0.8 + 20.0)) * 0.6);
	col = mix(col, trail, in_path);
	col = mix(col, paved, in_lane);
	col = mix(col, plaza, in_base);
	float rough = mix(0.95, 0.72, max(in_lane * gap, in_base));

	vec3 team = mix(vec3(0.10, 0.45, 1.0), vec3(1.0, 0.13, 0.10), side);
	float glow = in_base * smoothstep(0.10, 0.0, abs(r - 19.6)) * 1.6;
	glow += in_base * smoothstep(0.06, 0.0, abs(r - 5.1)) * 1.1;

	// Mělká řeka, přes linii vede brod z kamenů
	float wet = 1.0 - smoothstep(-0.5, 0.25, river);
	// Proud teče podél úhlopříčky.
	vec2 q = vec2(p.x - p.y, p.x + p.y) * 0.7071;
	vec2 flow = q + vec2(sin(q.y * 0.7 + TIME * 0.6) * 0.2, -TIME * 0.9);
	float w1 = fbm(flow * vec2(1.7, 0.9));
	float w2 = fbm(flow * vec2(3.1, 1.6) + 9.0);
	float foam = smoothstep(0.62, 0.74, w2) * 0.35 + smoothstep(0.9, 0.0, abs(river + 0.25)) * smoothstep(0.4, 0.62, w1) * 0.55;
	vec3 water = mix(vec3(0.006, 0.055, 0.085), vec3(0.02, 0.17, 0.21), w1) + foam * vec3(0.16, 0.30, 0.32);
	float ford = in_lane * gap * step(0.42, st.y);
	water = mix(water, stone * 0.85, ford * 0.85);
	col = mix(col, water, wet);
	rough = mix(rough, mix(0.16, 0.6, ford), wet);

	// Kruhové plošiny: výtrysk a Lekronova kovárna
	float rv = length(p - vent), rf = length(p - forge);
	float disc = max(1.0 - smoothstep(6.0, 6.3, rv), 1.0 - smoothstep(6.6, 6.9, rf));
	vec3 slab = mix(vec3(0.02), vec3(0.15, 0.14, 0.17), gap) * (0.7 + 0.5 * st.y);
	col = mix(col, slab, disc);
	wet *= 1.0 - disc;
	rough = mix(rough, 0.8, disc);
	vec3 magic = vec3(0.55, 0.25, 1.0) * vent_glow * (smoothstep(0.14, 0.0, abs(rv - 4.5)) * 2.5
		+ (1.0 - smoothstep(0.0, 4.5, rv)) * (0.25 + 0.35 * (1.0 - gap)) * step(rv, 4.5));
	vec3 lava = vec3(1.0, 0.32, 0.05) * forge_glow * (1.0 - smoothstep(5.0, 6.7, rf)) * (1.0 - gap)
		* (1.6 + 0.8 * sin(TIME * 1.3 + p.x * 1.7 + p.y));

	float seen = mix(0.3, 1.0, texture(fog, p / GROUND + 0.5).r);
	ALBEDO = col * seen;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	EMISSION = (team * glow + magic + lava + wet * (1.0 - ford) * vec3(0.0, 0.03, 0.04)) * seen;
}
