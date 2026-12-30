shader_type spatial;
render_mode cull_disabled;
// Postavy: barva a zastínění jsou ve vrcholech, jemná struktura povrchu se počítá z klidové polohy.
// UV.xy a UV2.x je poloha v klidu, UV2.y druh povrchu (viz dev/postavy/telo.py).
uniform vec3 team : source_color = vec3(0.25, 0.62, 1.0);
uniform vec3 rim_color : source_color = vec3(0.55, 0.65, 1.0);
uniform float dye = 0.4;       // jak moc látka přebírá barvu týmu
uniform float flash = 0.0;
uniform vec3 tint = vec3(1.0);
varying vec3 rest;
varying flat float kind;

float hash(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	rest = vec3(UV, UV2.x);
	kind = UV2.y;
}

void fragment() {
	int k = int(kind + 0.5);
	vec3 c = COLOR.rgb * tint;
	float big = noise(rest * 14.0) * 0.6 + noise(rest * 37.0) * 0.4;
	float fine = noise(rest * 120.0);
	float bump = 0.0;
	ROUGHNESS = 0.8;
	SPECULAR = 0.4;
	if (k == 0) {
		c *= 0.86 + 0.28 * big;
		ROUGHNESS = 0.5 + 0.15 * fine;
		SSS_STRENGTH = 0.25;
	} else if (k == 1 || k == 7) {
		if (k == 7) {
			c = mix(c, team * (0.02 + dot(c, vec3(0.6))), dye);
		}
		c *= 0.75 + 0.5 * big;
		bump = fine * 0.5 + big;
		ROUGHNESS = 0.92;
	} else if (k == 2) {
		float worn = smoothstep(0.5, 0.95, noise(rest * 60.0) * 0.6 + big * 0.5);
		c = c * (0.78 + 0.44 * big + 0.5 * worn);
		bump = fine * 0.4 + big;
		ROUGHNESS = 0.55 + 0.25 * fine;
	} else if (k == 3) {
		float scratch = smoothstep(0.62, 0.8, noise(rest * vec3(150.0, 14.0, 70.0)));
		c = c * (0.75 + 0.5 * big) * 2.0 + scratch * 0.05;
		METALLIC = 0.72;
		bump = big * 0.8 + fine * 0.2;
		ROUGHNESS = mix(0.32, 0.62, big);
		SPECULAR = 0.6;
	} else if (k == 4) {
		c *= 0.7 + 0.6 * fine;
		ROUGHNESS = 0.95;
	} else if (k == 5) {
		c = mix(c, c * team, step(2.9, dot(c, vec3(1.0))));  // bílá svítí barvou týmu
		EMISSION = c * (1.7 + 0.5 * sin(TIME * 3.0 + rest.y * 9.0));
	} else if (k == 6) {
		c *= 0.5 + 0.9 * big;
		bump = big + fine;
		ROUGHNESS = 0.9;
	} else if (k == 8) {
		// kámen popraskaný lávou
		c *= 0.55 + 0.8 * big;
		vec3 q = rest * 6.5 + vec3(noise(rest * 9.0), noise(rest * 9.0 + 5.0), noise(rest * 9.0 + 9.0)) * 1.3;
		float vein = abs(noise(q) - 0.5);
		float hot = smoothstep(0.022, 0.004, vein) * smoothstep(0.42, 0.62, noise(rest * 3.1 + 4.0));
		c = mix(c, c * 0.35, smoothstep(0.045, 0.01, vein));
		bump = big + fine * 0.6 + smoothstep(0.0, 0.05, vein) * 1.2;
		ROUGHNESS = 0.95;
		EMISSION = vec3(1.0, 0.22, 0.03) * hot * (2.4 + 0.8 * sin(TIME * 2.0 + rest.y * 5.0));
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.6;
	}
	vec3 n = NORMAL;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n), r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2);
	NORMAL = normalize(abs(det) * n - 0.0035 * grad);
	ALBEDO = c;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += rim_color * edge * 0.16 * (0.3 + COLOR.g) + vec3(1.0, 0.85, 0.7) * flash * (0.06 + edge * 0.4);
}
