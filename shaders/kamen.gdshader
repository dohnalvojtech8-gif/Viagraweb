shader_type spatial;
// Vyrvaný kámen: hrubý povrch ze tří stran, spáry a v nich případně žár.
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.5, 0.46, 0.44, 1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.35, 0.06, 1.0);
uniform float heat = 0.0;
uniform float scale = 0.55;
varying vec3 spot;
varying vec3 face;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	spot = VERTEX * size;
	face = NORMAL;
}

vec3 three(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z;
}

void fragment() {
	vec3 w = pow(abs(normalize(face)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 n = three(flow, spot * scale, w);
	vec3 fine = three(flow, spot * scale * 3.7 + 0.3, w);
	vec3 rough = three(bark, spot * scale * 1.3, w);
	float seam = smoothstep(0.045, 0.0, abs(n.r - 0.5)) + 0.6 * smoothstep(0.03, 0.0, abs(n.g - 0.47));
	float g = dot(rough, vec3(0.5)) * 0.9 + 0.35 * fine.r + 0.25 * n.b;
	ALBEDO = tint.rgb * g * (1.0 - 0.65 * clamp(seam, 0.0, 1.0));
	vec3 bump = three(bark_n, spot * scale * 1.3, w) * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump.x, 0.0, bump.y, 0.0)).xyz * 0.55);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	EMISSION = glow.rgb * seam * heat * (0.4 + 1.6 * texture(flow, spot.xy * 0.3 + TIME * 0.06).r) * 3.0;
}
