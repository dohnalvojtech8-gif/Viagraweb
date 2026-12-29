shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Ohon střely, paprsek i sloup světla: žhavé jádro a kolem něj trhaná záře, která proudí dozadu.
// UV2.x = 0 čelo až 1 konec.
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float taper = 1.0;     // 1 ohon slábne ke konci, 0 paprsek svítí celý stejně
uniform float pace = 2.0;
uniform float core = 1.0;
uniform float ragged = 1.0;    // jak moc je záře potrhaná
uniform float seed = 0.0;
uniform float fade = 1.0;

void vertex() {
	float w = texture(flow, vec2(UV2.x * 0.8 - TIME * pace * 0.4 + seed, seed)).r - 0.5;
	VERTEX.xy += vec2(w, texture(flow, vec2(UV2.x * 0.7 - TIME * pace * 0.3, seed + 0.4)).g - 0.5) * UV2.x * ragged * 0.7 * taper;
}

void fragment() {
	float f = abs(dot(normalize(NORMAL), VIEW));
	float x = UV2.x;
	float n = texture(flow, vec2(UV.x * 0.5 + seed, x * 1.4 - TIME * pace)).r;
	float s = texture(flow, vec2(UV.x + seed, x * 3.1 - TIME * pace * 1.6)).g;
	float along = mix(1.0, pow(1.0 - x, 1.5), taper) * smoothstep(0.0, 0.03, x) * smoothstep(1.0, 0.94, x);
	float torn = mix(0.7, smoothstep(0.25 + 0.4 * x * taper, 0.85, n * 0.7 + s * 0.6), ragged);
	float glow = pow(f, 1.7) * torn * along;
	float hot = pow(f, 7.0) * along * along * core * (0.6 + 0.6 * s);
	ALBEDO = (color.rgb * glow * 1.5 + mix(color.rgb, vec3(1.0), 0.6) * hot * 1.8) * energy * fade;
}
