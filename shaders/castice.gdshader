shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// Částice z obrázku castice.png. add: 1 svítí, 0 kryje. along: natočí se podél letu.
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 cell = vec2(0.0);
uniform float add = 1.0;
uniform float energy = 1.0;
uniform bool along = false;
uniform float stretch = 1.0;
varying float flip;

void vertex() {
	vec3 right = INV_VIEW_MATRIX[0].xyz, up = INV_VIEW_MATRIX[1].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 q = VERTEX.xy;
	flip = 1.0;
	if (along) {
		up = normalize(MODEL_MATRIX[1].xyz);
		right = normalize(cross(up, normalize(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz)));
		q.y *= stretch;
	} else {
		float a = INSTANCE_CUSTOM.x;
		q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
		if (add < 0.5) {
			// lístky a třísky se ve vzduchu převracejí
			flip = cos(a * 2.3 + float(INSTANCE_ID));
			q.x *= mix(0.25, 1.0, abs(flip));
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + (right * q.x + up * q.y) * size, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec4 t = texture(sheet, (cell + UV) * vec2(0.25, 0.5));
	float a = t.a * COLOR.a;
	ALBEDO = t.rgb * COLOR.rgb * energy * a * (add > 0.5 ? 1.0 : 0.75 + 0.35 * flip);
	ALPHA = a * (1.0 - add);
}
