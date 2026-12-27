shader_type spatial;
render_mode cull_disabled;
// Okvětní lístek: UV.x napříč (0..1), UV.y od středu ke špičce.
uniform vec4 color : source_color = vec4(0.27, 0.008, 0.035, 1.0);
uniform vec4 heart : source_color = vec4(0.14, 0.01, 0.16, 1.0);
uniform vec4 glow : source_color = vec4(0.75, 0.15, 1.0, 1.0);
uniform sampler2D flow : filter_linear_mipmap, repeat_enable;
uniform float heat = 1.0;
uniform float wilt = 0.0;

void vertex() {
	float t = UV.y;
	VERTEX += NORMAL * sin(TIME * 5.0 + t * 5.0 + float(INSTANCE_ID) + VERTEX.x * 3.0) * 0.03 * t;
	VERTEX.y -= wilt * t * t * 0.9;
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float rib = exp(-pow(x / 0.05, 2.0)) * (1.0 - UV.y);
	float side = smoothstep(0.82, 1.0, sin((UV.y * 1.1 - x * 0.35) * 58.0)) * (1.0 - x * 0.8) * 0.8;
	float n = texture(flow, UV * vec2(0.5, 0.9)).g;
	vec3 c = mix(heart.rgb, color.rgb, smoothstep(0.15, 0.75, UV.y + (n - 0.5) * 0.35));
	c *= 0.55 + 0.8 * n;
	c = mix(c, color.rgb * 1.5 + 0.02, clamp(rib + side * 0.45, 0.0, 1.0) * 0.55);
	c *= 1.0 - 0.45 * smoothstep(0.86, 1.0, x + (n - 0.5) * 0.3);
	ALBEDO = mix(c, vec3(0.05, 0.03, 0.02), wilt * 0.8);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	BACKLIGHT = color.rgb * 0.3;
	float pulse = texture(flow, vec2(UV.x, UV.y * 0.6 - TIME * 0.5)).r;
	EMISSION = glow.rgb * (1.0 - smoothstep(0.0, 0.75, UV.y)) * (0.25 + (rib + side) * (0.6 + 2.0 * pulse)) * heat * (1.0 - wilt);
	RIM = 0.1;
}
