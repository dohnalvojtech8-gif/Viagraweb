shader_type spatial;
render_mode cull_disabled;
// Listí, tráva a kmeny. Ztmavnou tam, kam tým hráče nevidí. UV.x = 1 list / 0 kmen, UV.y = jak moc se hýbe ve větru.
uniform sampler2D fog : filter_linear, repeat_disable;
uniform float glow = 0.0;
uniform vec3 own = vec3(0.0);  // barva listí u samostatného stromu, hromadně kreslené ji mají v INSTANCE_CUSTOM
varying vec2 fog_uv;
varying vec3 tint;
varying float leaf;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	fog_uv = root.xz / 200.0 + 0.5;
	leaf = UV.x;
	tint = INSTANCE_CUSTOM.rgb + own;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.4 + root.x * 0.35 + root.z * 0.27;
	float sway = (sin(t) + 0.45 * sin(t * 2.7 + w.y * 2.0)) * 0.5 + 0.35 * sin(TIME * 3.7 + w.x * 4.0 + w.z * 3.0);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(0.8, 0.0, 0.5)) * sway * UV.y * 0.09;
}

void fragment() {
	if (!FRONT_FACING && leaf > 0.5) {
		NORMAL = -NORMAL;  // list je z obou stran osvětlený stejně
	}
	vec3 c = COLOR.rgb;
	ALBEDO = mix(c, c * tint, leaf) * mix(0.25, 1.0, texture(fog, fog_uv).r);
	ROUGHNESS = mix(0.95, 0.72, leaf);
	SPECULAR = 0.25;
	if (leaf > 0.5) {
		BACKLIGHT = ALBEDO * 0.55;
	}
	EMISSION = ALBEDO * glow;
}

void light() {
	float d = max(dot(NORMAL, LIGHT), 0.0) * 0.8 + 0.22 * leaf;
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI + max(dot(-NORMAL, LIGHT), 0.0) * BACKLIGHT * ATTENUATION * LIGHT_COLOR / PI;
}
