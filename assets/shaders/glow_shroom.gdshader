// Nấm phát quang viền đường chính (map Rừng đêm) – MultiMesh, INSTANCE_CUSTOM.r = mức đã "thức" (0 ngủ, 1 sáng).
// Nấm là NGUỒN SÁNG: thân / mũ giữ hình khối và vân của model, sáng từ trong ra (mũ rực, chân tối, viền sáng nhẹ) –
// không đổ một màu phẳng. Ánh sáng hắt ra đất / cây quanh nấm: glow_cast.gdshader · quầng thấy xuyên sương: glow_halo.gdshader.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 glow_color : source_color = vec4(0.35, 0.95, 1.0, 1.0);
/// Mức sáng lúc ngủ / lúc thức
uniform float dim = 0.05;
uniform float bright = 0.8;

varying float awake;
varying float phase;
varying float up;

void vertex() {
	awake = INSTANCE_CUSTOM.r;
	vec3 o = MODEL_MATRIX[3].xyz;
	phase = o.x * 1.7 + o.z * 2.3;
	up = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - o.y;
}

void fragment() {
	vec3 t = texture(albedo_tex, UV).rgb;
	float lum = dot(t, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(t, t * glow_color.rgb, 0.45);
	ROUGHNESS = 0.75;
	float breathe = 1.0 + 0.1 * sin(TIME * 1.3 + phase);
	float cap = mix(0.18, 1.0, smoothstep(0.05, 0.6, up));      // chân tối, mũ sáng
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	vec3 deep = glow_color.rgb * glow_color.rgb;                // lõi đậm màu, viền nhạt hơn
	vec3 col = mix(deep, glow_color.rgb, rim);
	EMISSION = col * (lum * lum * 0.9 + rim * 0.35) * cap * mix(dim, bright, awake) * breathe;
}
