// Đá low-poly phủ rêu: màu đá lấy từ vertex color, rêu dùng texture moss_texture
// chiếu từ trên xuống (theo tọa độ thế giới x, z) lên các mặt hướng lên trời.
// Độ phủ rêu của từng viên đá lưu trong COLOR.a (0 = không rêu, 1 = phủ nhiều) – đặt trong tools/build_forest_props.gd.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

uniform sampler2D moss_texture : source_color, filter_linear_mipmap, repeat_enable;
// Số lần lặp texture trên 1 mét
uniform float moss_scale = 0.35;
// Mặt nghiêng đến đâu thì có rêu (pháp tuyến thế giới .y): nhỏ hơn = rêu lan xuống sườn đá
uniform float moss_coverage = 0.68;
uniform float moss_softness = 0.06;
// Viền rêu loang lổ theo độ sáng texture
uniform float moss_breakup = 1.6;
uniform vec4 moss_tint : source_color = vec4(1.0);

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 moss = texture(moss_texture, wpos.xz * moss_scale).rgb * moss_tint.rgb;
	float n = dot(texture(moss_texture, wpos.xz * moss_scale * 0.31 + vec2(0.37, 0.11)).rgb, vec3(0.333));
	float up = wnorm.y + (n - 0.33) * moss_breakup + (COLOR.a - 0.5) * 0.35;
	float m = smoothstep(moss_coverage - moss_softness, moss_coverage + moss_softness, up) * step(0.01, COLOR.a);
	ALBEDO = mix(COLOR.rgb, moss, m);
	ROUGHNESS = 1.0;
}
