shader_type spatial;
// Stromy ztmavnou tam, kam tým hráče nevidí.
uniform sampler2D fog : filter_linear, repeat_disable;
varying vec2 fog_uv;
void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	fog_uv = root.xz / vec2(260.0, 130.0) + 0.5;
	COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
}
void fragment() {
	ALBEDO = COLOR.rgb * mix(0.3, 1.0, texture(fog, fog_uv).r);
	ROUGHNESS = 0.9;
}
