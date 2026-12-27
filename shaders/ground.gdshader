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
uniform sampler2D paving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_n : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1 + 3.1) * 0.27 + noise(p * 4.3 + 7.7) * 0.15 + noise(p * 9.1) * 0.08; }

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

	// Povrchy z obrázků (dev/povrchy.py); v alfě je výška, podle ní do sebe zapadají.
	vec4 g_t = texture(turf, p / 5.2), g_big = texture(turf, p.yx / 13.7 + 0.3);
	vec4 s_t = texture(soil, p / 5.6), k_t = texture(paving, p / 7.4);
	vec3 g_n = texture(turf_n, p / 5.2).xyz, s_n = texture(soil_n, p / 5.6).xyz, k_n = texture(paving_n, p / 7.4).xyz;
	float cloud = fbm(p * 0.21);
	vec3 grass = mix(g_t.rgb, g_big.rgb, 0.3) * mix(vec3(0.62, 1.05, 0.95), vec3(1.75, 0.60, 0.62), side) * (0.75 + 0.9 * cloud);
	vec3 dirt = s_t.rgb * mix(vec3(0.85, 0.92, 0.95), vec3(1.2, 0.88, 0.82), side) * (0.6 + 0.8 * cloud);
	vec3 stone = k_t.rgb * mix(vec3(0.86, 0.95, 1.12), vec3(1.2, 0.93, 0.88), side) * (0.75 + 0.55 * cloud);
	// klidnější dlažba, aby na ní vynikli hrdinové
	stone = mix(vec3(dot(stone, vec3(0.33))) * vec3(0.95, 0.97, 1.05), stone, 0.75) * 0.62 + 0.035;
	float gap = smoothstep(0.12, 0.35, k_t.a);
	vec2 st = vec2(k_t.a, k_t.a);
	vec3 paved = stone;

	// Základna: kruhová dlažba kolem jádra
	vec2 c = p - (p.x < p.y ? core : core.yx);
	float r = length(c), a = atan(c.y, c.x);
	float ring = floor(r / 1.7);
	float cells = max(6.0, ring * 6.0);
	float seg = fract((a / 6.28318 + 0.5) * cells + ring * 0.37);
	float edge = min(min(fract(r / 1.7), 1.0 - fract(r / 1.7)) * 1.7, min(seg, 1.0 - seg) * 6.28318 * r / cells);
	vec3 plaza = stone * 1.12 * (0.86 + 0.28 * hash(vec2(ring, floor((a / 6.28318 + 0.5) * cells + ring * 0.37))));
	plaza = mix(vec3(0.02, 0.018, 0.028), plaza, smoothstep(0.03, 0.10, edge));

	// Okraj cesty: kameny se rozpadají do hlíny a trávy
	float in_lane = smoothstep(0.0, 0.18, k_t.a * 0.9 - 0.25 - lane * 0.95);
	float near_lane = smoothstep(0.1, 0.45, (1.9 - lane) * 0.42 + s_t.a * 0.5 - g_t.a * 0.7);
	float in_base = 1.0 - smoothstep(-0.1, 0.1, base);
	vec3 col = mix(grass, dirt, near_lane);
	// Džungle: vyšlapaná zem s mechem a občas kamenem
	float in_path = 1.0 - smoothstep(-0.7, 0.35, path);
	vec3 trail = mix(dirt, grass, smoothstep(0.1, 0.4, fbm(p * 0.6 + 20.0) * 1.6 - 0.72 + g_t.a * 0.4));
	col = mix(col, trail, in_path);
	col = mix(col, paved, in_lane);
	col = mix(col, plaza, in_base);
	vec3 nm = mix(g_n, s_n, max(near_lane, in_path * 0.7));
	nm = mix(nm, k_n, max(in_lane, in_base));
	float rough = nm.z;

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
	// Pod hladinou je vidět kamenité dno, u břehu prosvítá víc.
	float deep = smoothstep(0.1, -2.6, river);
	vec2 bend = (vec2(w1, w2) - 0.5) * 0.09;
	vec3 bed = texture(soil, p / 4.1 + bend).rgb * vec3(0.55, 0.95, 1.0);
	float caustic = pow(1.0 - abs(noise(flow * 2.3 + w1 * 2.0) * 2.0 - 1.0), 7.0);
	vec3 water = mix(bed * 0.9, vec3(0.006, 0.075, 0.105), 0.35 + 0.5 * deep);
	water += caustic * vec3(0.05, 0.13, 0.14) * (1.0 - 0.5 * deep) + foam * vec3(0.20, 0.32, 0.34) * 0.8;
	float ford = in_lane * smoothstep(0.55, 0.72, k_t.a);
	water = mix(water, stone * 0.85, ford * 0.85);
	col = mix(col, water, wet);
	rough = mix(rough, mix(0.12, 0.6, ford), wet);

	// Kruhové plošiny: výtrysk a Lekronova kovárna
	float rv = length(p - vent), rf = length(p - forge);
	float disc = max(1.0 - smoothstep(6.0, 6.3, rv), 1.0 - smoothstep(6.6, 6.9, rf));
	vec3 slab = stone * vec3(0.62, 0.56, 0.72);
	col = mix(col, slab, disc);
	wet *= 1.0 - disc;
	rough = mix(rough, k_n.z, disc);
	nm = mix(nm, k_n, disc);
	vec2 wave = vec2(fbm(flow * 2.6 + 0.12) - w2, fbm(flow * 2.6 + vec2(3.0, 0.3)) - w1);
	nm.xy = mix(nm.xy, vec2(0.5) + wave * 0.35, wet * (1.0 - ford));
	vec3 nw = normalize(vec3((nm.x - 0.5) * 1.3, 1.0, (nm.y - 0.5) * 1.3));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 magic = vec3(0.55, 0.25, 1.0) * vent_glow * (smoothstep(0.14, 0.0, abs(rv - 4.5)) * 2.5
		+ (1.0 - smoothstep(0.0, 4.5, rv)) * (0.25 + 0.35 * (1.0 - gap)) * step(rv, 4.5));
	vec3 lava = vec3(1.0, 0.32, 0.05) * forge_glow * (1.0 - smoothstep(5.0, 6.7, rf)) * (1.0 - gap)
		* (1.6 + 0.8 * sin(TIME * 1.3 + p.x * 1.7 + p.y));

	float seen = mix(0.3, 1.0, texture(fog, p / GROUND + 0.5).r);
	ALBEDO = col * seen;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	EMISSION = (team * glow + magic + lava + wet * (1.0 - ford) * vec3(0.0, 0.012, 0.016)) * seen;
}
