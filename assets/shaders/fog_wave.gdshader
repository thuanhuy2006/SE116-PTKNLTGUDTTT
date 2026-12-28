// Tường sóng sương (FogWave, P5 map Rừng đêm): một lớp nằm ngang của bức tường lăn từ đông sang tây.
// UV.x 0 = mặt trước (tây). Mặt trước dày, sáng lạnh; phía sau tan vào sương. Đèn / đom đóm khoét lỗ như NightFog.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform vec4 fog_color : source_color = vec4(0.4, 0.5, 0.65, 1.0);
uniform vec4 crest_color : source_color = vec4(0.62, 0.85, 1.0, 1.0);
uniform vec4 rect = vec4(0.0, 0.0, 10.0, 10.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float layer = 0.0;
uniform float fade = 1.0;
uniform int hole_count = 0;
uniform vec4 holes[64];
uniform float hole_shift_z = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	// cuộn: nhiễu trôi ngược chiều sóng, mỗi lớp lệch pha
	float n = texture(noise_tex, p * vec2(0.07, 0.05) + vec2(TIME * 0.35, layer * 0.37)).r;
	float n2 = texture(noise_tex, p * 0.13 + vec2(TIME * 0.6, layer * 0.71)).r;
	float x = UV.x + (n - 0.5) * 0.35;
	float a = smoothstep(0.0, 0.22, x) * (1.0 - smoothstep(0.5, 1.0, x));
	a *= mix(1.0, smoothstep(0.35, 0.65, n2), 0.35 + 0.4 * layer);
	a *= smoothstep(0.0, 3.0, min(p.y - rect.y, rect.w - p.y));
	// hết vùng sương (mép tây) thì tường tan dần – không lăn sang trạm nghỉ kế bên
	a *= smoothstep(-0.5, 4.5, p.x - rect.x + (n - 0.5) * 2.0);
	for (int i = 0; i < 64; i++) {
		if (i >= hole_count) {
			break;
		}
		vec4 h = holes[i];
		h.w -= step(1.5, h.w);      // + 1 = ánh trăng (chỉ night_fog_v2 đổi màu)
		float d = length(p - (h.xy + vec2(0.0, hole_shift_z)));
		a *= 1.0 - (1.0 - smoothstep(h.z * 0.7, h.z, d)) * h.w * 0.9;
	}
	float crest = (1.0 - smoothstep(0.08, 0.5, x)) * (0.55 + 0.45 * n2);
	ALBEDO = mix(fog_color.rgb, crest_color.rgb, crest);
	ALPHA = clamp(a * fade * 0.92, 0.0, 1.0);
}
