// Nấm phát quang viền lối mòn (map Rừng đêm) – MultiMesh, mỗi cây nấm có INSTANCE_CUSTOM.r = mức đã "thức" (0 ngủ, 1 sáng):
// ngủ thì chỉ le lói, có ánh sáng chạm tới (đàn đom đóm, đèn, lồng, làn sáng của đèn) thì sáng bừng và giữ sáng.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 glow_color : source_color = vec4(0.35, 0.95, 1.0, 1.0);
uniform float dim = 0.06;
uniform float bright = 1.6;

varying float awake;

void vertex() {
	awake = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	// sáng theo độ sáng của texture (mũ sáng, chân tối) nhưng nhuộm hẳn màu xanh lơ – không bị trắng bệch
	float lum = dot(t.rgb, vec3(0.333));
	ALBEDO = mix(t.rgb, glow_color.rgb * lum, awake * 0.7);
	ROUGHNESS = 0.9;
	EMISSION = glow_color.rgb * lum * mix(dim, bright, awake);
}
