shader_type spatial;
render_mode unshaded, shadows_disabled;
// Zatmění: černé jádro s ostrým zářícím okrajem
uniform vec4 rim : source_color = vec4(0.75, 0.4, 1.0, 1.0);
uniform float energy = 3.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 side = mix(vec3(1.0, 0.2, 0.3), vec3(0.25, 0.55, 1.0), smoothstep(0.35, 0.65, SCREEN_UV.x * 0.0 + NORMAL.x * 0.5 + 0.5));
	ALBEDO = mix(vec3(0.008, 0.0, 0.02), mix(rim.rgb, side, 0.45) * energy, f);
}
