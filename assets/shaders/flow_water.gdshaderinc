// Phần chung của flow_water.gdshader (bản đầy đủ) và flow_water_lite.gdshader (bản nhẹ – điện thoại, định nghĩa WATER_LITE).
// Ghi chú về shader: xem đầu flow_water.gdshader.
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

uniform float width = 6.0;                    // m (FlowWater ghi)
uniform float length_m = 30.0;                // m (FlowWater ghi)
uniform float flow_speed = 1.4;               // m/s ở giữa dòng
// ≥ 0: quãng nước đã trôi (m) do script cộng dồn – dùng khi tốc độ chảy đổi liên tục (bè Đầm lầy tăng / giảm tốc);
// < 0: tự tính TIME × flow_speed (đổi flow_speed giữa chừng thì vệt nước nhảy – chỉ hợp với dòng tốc độ cố định)
uniform float flow_clock = -1.0;
uniform float bank_slowdown : hint_range(0.0, 1.0) = 0.45;
uniform float pixel_size = 0.0;
uniform bool is_lake = false;
uniform bool reverse_flow = false;
uniform float flow_start : hint_range(0.0, 1.0) = 0.0;
uniform float flow_end : hint_range(0.0, 1.0) = 1.0;
uniform float flow_front_foam : hint_range(0.0, 1.0) = 0.0;

uniform vec4 color_shallow : source_color = vec4(0.42, 0.74, 0.78, 1.0);
uniform vec4 color_mid : source_color = vec4(0.27, 0.56, 0.74, 1.0);
uniform vec4 color_deep : source_color = vec4(0.16, 0.38, 0.6, 1.0);
uniform vec4 color_light : source_color = vec4(0.72, 0.9, 0.96, 1.0);
uniform vec4 color_foam : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform vec4 color_sky : source_color = vec4(0.75, 0.88, 0.95, 1.0);

// Độ sâu (m) để từ màu cạn chuyển sang màu sâu; số bậc màu (cel) và độ mềm giữa các bậc
uniform float depth_scale = 1.6;
uniform float color_steps = 3.0;
uniform float step_softness = 0.25;
// Bọt bờ: độ dày nước (m) dưới mức này thì trắng
uniform float foam_depth = 0.22;
// Bọt đầu / cuối dải (m) – chỗ thác đổ xuống / nước sắp đổ qua thác
uniform float start_foam = 0.0;
uniform float end_foam = 0.0;
// Hòa tan mượt đầu / cuối dải vào mặt hồ (m). 0 = không làm mờ
uniform float start_fade = 0.0;
uniform float end_fade = 0.0;
// Vệt sáng trôi theo dòng
uniform float streak_across = 0.35;           // chu kỳ / m ngang dòng
uniform float streak_along = 0.06;            // chu kỳ / m dọc dòng (nhỏ = vệt dài)
uniform float streak_amount = 0.42;           // tỉ lệ diện tích vệt sáng
uniform float meander = 0.6;
// Độ trong sát bờ (0 = đục) và phản chiếu trời khi nhìn xiên
uniform float clarity = 0.35;
uniform float fresnel = 0.35;
uniform float ripple_height = 0.035;
uniform float emission_strength = 0.06;

// Bọt theo texture ảnh bọt nước (mặt nạ trắng = bọt) – 0 = tắt (mặc định; map Rừng không dùng).
// foam_tex_shore: dải bọt sát bờ rộng gấp `foam_tex_band` lần foam_depth hiện theo hoa văn texture;
// foam_tex_open: mảng bọt thưa giữa mặt nước (nước lũ cuộn); foam_tex_scale: chu kỳ / m
uniform sampler2D foam_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float foam_tex_shore = 0.0;
uniform float foam_tex_open = 0.0;
uniform float foam_tex_band = 4.0;
uniform float foam_tex_scale = 0.22;
uniform sampler2D noise_sampler : hint_default_black, filter_linear_mipmap, repeat_enable;
#ifndef WATER_LITE
uniform sampler2D depth_texture : hint_depth_texture;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
#endif
// Bản nhẹ (WATER_LITE – flow_water_lite.gdshader, điện thoại): độ sâu ước theo khoảng cách tới bờ (m) × độ dốc lòng
// sông; sát bờ trong dần bằng độ trong suốt (thấy đáy) thay cho ảnh màn hình
uniform float lite_bank_slope = 0.55;
uniform float lite_shore_alpha = 0.72;
// FlowWater ghi độ sâu thật (mặt nước − địa hình) vào màu đỉnh: COLOR.r = (độ sâu + 2) / 8
uniform bool lite_vertex_depth = false;
// Lòng suối / sông dốc đứng → dải nông thật chỉ vài cm; bản đầy đủ đo độ dày dọc tia nhìn (sát vách mỏng) nên bọt bờ
// và màu cạn rộng hơn – nén độ sâu ghi sẵn theo hệ số này cho giống
uniform float lite_depth_k = 0.3;
// bản không trong suốt (WATER_OPAQUE): màu đáy pha vào sát bờ
uniform vec4 lite_bed_color : source_color = vec4(0.32, 0.31, 0.22, 1.0);

varying vec3 w_normal;

vec2 px(vec2 v) {
	return pixel_size > 0.0 ? floor(v / pixel_size) * pixel_size : v;
}

float linearize_depth(mat4 inv_proj, vec2 uv, float depth) {
	vec3 ndc;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc = vec3(uv, depth) * 2.0 - 1.0;
#else
	ndc = vec3(uv * 2.0 - 1.0, depth);
#endif
	vec4 view = inv_proj * vec4(ndc, 1.0);
	view.xyz /= view.w;
	return -view.z;
}

float flow_dist() {
	return flow_clock >= 0.0 ? flow_clock : TIME * flow_speed;
}

// Tốc độ trôi tại điểm ngang dòng x (giữa nhanh, sát bờ chậm)
float speed_at(float x) {
	float centre = 1.0 - abs(x / max(width, 0.01) * 2.0 - 1.0);
	return flow_speed * (1.0 - bank_slowdown * (1.0 - smoothstep(0.0, 0.7, centre)));
}

void vertex() {
	float along = reverse_flow ? max(length_m - UV.y, 0.0) : UV.y;
	float pin = smoothstep(0.0, max(0.6, start_fade), along) * smoothstep(0.0, max(0.6, end_fade), length_m - along);
	if (is_lake) {
		float lw1 = sin(UV.x * 1.35 + TIME * 1.15) * cos(UV.y * 1.25 - TIME * 0.95);
		float lw2 = sin((UV.x + UV.y) * 0.95 - TIME * 1.05 + 1.4);
		VERTEX.y += (lw1 * 0.65 + lw2 * 0.35) * ripple_height * pin;
		float ldx = cos(UV.x * 1.35 + TIME * 1.15) * cos(UV.y * 1.25 - TIME * 0.95) * 1.35 * 0.65 + cos((UV.x + UV.y) * 0.95 - TIME * 1.05 + 1.4) * 0.95 * 0.35;
		float ldz = -sin(UV.x * 1.35 + TIME * 1.15) * sin(UV.y * 1.25 - TIME * 0.95) * 1.25 * 0.65 + cos((UV.x + UV.y) * 0.95 - TIME * 1.05 + 1.4) * 0.95 * 0.35;
		NORMAL = normalize(vec3(-ldx * ripple_height * 2.0, 1.0, -ldz * ripple_height * 2.0));
	} else {
		float t = flow_dist();   // quãng trôi cộng dồn (flow_clock) – đổi tốc độ không làm vệt nước nhảy
		float w1 = sin(along * 2.2 - t * 2.4 + UV.x * 0.9);
		float w2 = sin(along * 3.7 - t * 3.1 - UV.x * 1.3 + 1.7);
		VERTEX.y += (w1 * 0.6 + w2 * 0.4) * ripple_height * pin;
		// pháp tuyến gợn (xấp xỉ) cho ánh nắng lấp lánh
		float dx = cos(along * 2.2 - t * 2.4 + UV.x * 0.9) * 0.9 * 0.6 - cos(along * 3.7 - t * 3.1 - UV.x * 1.3 + 1.7) * 1.3 * 0.4;
		float dz = cos(along * 2.2 - t * 2.4 + UV.x * 0.9) * 2.2 * 0.6 + cos(along * 3.7 - t * 3.1 - UV.x * 1.3 + 1.7) * 3.7 * 0.4;
		NORMAL = normalize(vec3(-dx * ripple_height * 2.0, 1.0, -dz * ripple_height * 2.0));
	}
}

void fragment() {
	vec2 uv_flow = vec2(UV.x, reverse_flow ? max(length_m - UV.y, 0.0) : UV.y);
	vec2 p = px(uv_flow);                     // x ngang dòng, y xuôi dòng (m)
	float t = TIME;
	float sp = speed_at(p.x);
	float ts = flow_dist() * sp / max(flow_speed, 0.001);   // quãng đã trôi ở vị trí ngang dòng này

	vec2 wob_uv = is_lake ? vec2(p.x * 0.12 + t * 0.02, p.y * 0.12 - t * 0.018) : vec2(p.x * 0.11, (p.y - ts) * 0.05);
	float wob_n = texture(noise_sampler, wob_uv).r - 0.5;
#ifdef WATER_LITE
	// --- độ sâu ước theo khoảng cách tới bờ (UV.x = mét ngang dòng, 0..width) – không đọc bộ đệm độ sâu ---
	float bank = min(p.x, width - p.x);
	float vd = COLOR.r * 8.0 - 2.0;
	float depth = lite_vertex_depth ? max(vd + wob_n * 0.15, 0.0) : max(bank * lite_bank_slope + wob_n * 0.18, 0.0);
	// bọt bờ + độ trong sát bờ dùng độ sâu nén (xem lite_depth_k)
	float depth_shore = lite_vertex_depth ? max(vd * lite_depth_k + wob_n * 0.1, 0.0) : depth;
#else
	// --- độ dày nước nhìn theo tia camera (depth buffer) ---
	float surface_depth = linearize_depth(INV_PROJECTION_MATRIX, SCREEN_UV, FRAGCOORD.z);
	vec2 ref_uv = SCREEN_UV + vec2(wob_n) * 0.012;
	float bed = linearize_depth(INV_PROJECTION_MATRIX, ref_uv, texture(depth_texture, ref_uv).r);
	if (bed < surface_depth) {
		ref_uv = SCREEN_UV;
		bed = linearize_depth(INV_PROJECTION_MATRIX, SCREEN_UV, texture(depth_texture, SCREEN_UV).r);
	}
	float thick = max(bed - surface_depth, 0.0);
	// đổi độ dày theo tia → độ sâu gần đúng (camera nhìn chéo ~45°)
	float depth = thick * 0.7;
	float depth_shore = depth;
#endif

	// --- màu theo độ sâu: vài bậc, chuyển mềm ---
	float d = clamp(depth / depth_scale, 0.0, 1.0);
	float steps = max(color_steps - 1.0, 1.0);
	float f = d * steps;
	float band = (floor(f) + smoothstep(0.5 - step_softness, 0.5 + step_softness, fract(f))) / steps;
	vec3 sh_col = is_lake ? vec3(0.36, 0.78, 0.76) : color_shallow.rgb;
	vec3 md_col = is_lake ? vec3(0.20, 0.58, 0.71) : color_mid.rgb;
	vec3 dp_col = is_lake ? vec3(0.11, 0.38, 0.56) : color_deep.rgb;
	vec3 col = band < 0.5 ? mix(sh_col, md_col, band * 2.0) : mix(md_col, dp_col, band * 2.0 - 1.0);

#ifndef WATER_LITE
	// trong sát bờ: thấy đáy (ảnh màn hình phía dưới), nhuộm màu nước
	vec3 under = texture(screen_texture, ref_uv).rgb;
	float see = clarity * (1.0 - smoothstep(0.0, 0.9, depth));
	col = mix(col, under * sh_col * 1.4, see);
#endif

	if (is_lake) {
		// Vân sóng đẳng hướng đa hướng chậm rãi & hoa nắng mặt hồ tĩnh lặng
		vec2 luv1 = p * 0.13 + vec2(t * 0.028, -t * 0.022);
		vec2 luv2 = p * 0.165 + vec2(-t * 0.024, t * 0.026) + vec2(0.37, 0.19);
		float ln1 = texture(noise_sampler, luv1).r;
		float ln2 = texture(noise_sampler, luv2).r;
		float ln = (ln1 + ln2) * 0.5;
		float caustic = smoothstep(0.56, 0.66, ln);
		float glint = smoothstep(0.73, 0.78, ln);
		col = mix(col, color_light.rgb, caustic * 0.32);
		col = mix(col, color_foam.rgb, glint * 0.40);
	} else {
		// --- vệt sáng trôi theo dòng (2 lớp lệch tốc độ + uốn ngang chậm) ---
		float mx = (texture(noise_sampler, vec2(0.31, (p.y - ts * 0.5) * 0.02)).r - 0.5) * meander * 2.0;
		float x = p.x + mx;
		float n1 = texture(noise_sampler, vec2(x * streak_across, (p.y - ts) * streak_along)).r;
		float n2 = texture(noise_sampler, vec2(x * streak_across * 1.7 + 0.37, (p.y - ts * 1.3) * streak_along * 1.6 + 0.19)).r;
		float n = (n1 + n2) * 0.5;
		float th = 1.0 - streak_amount;
		float streak = smoothstep(th - 0.03, th + 0.03, n);
		float sparkle = smoothstep(th + 0.12, th + 0.16, n);
		col = mix(col, color_light.rgb, streak * 0.6);
		col = mix(col, color_foam.rgb, sparkle * 0.7);
	}

	// --- bọt: sát bờ (nước mỏng), đầu / cuối dải ---
	float fn = texture(noise_sampler, vec2(p.x * 0.4 + 0.5, (p.y - ts * 0.6) * 0.25)).r;
	float foam_line = foam_depth * (0.6 + fn * 0.9);
	float foam = 1.0 - smoothstep(foam_line * 0.7, foam_line, depth_shore);
	if (flow_end <= 0.001 || flow_start >= 0.999 || flow_start >= flow_end) {
		discard;
	}
	float prog = p.y / max(length_m, 0.001);
	if (flow_end < 0.999) {
		float edge_wob = (fn - 0.5) * 0.055 * smoothstep(0.0, 0.05, flow_end) * smoothstep(1.0, 0.95, flow_end);
		float front_edge = flow_end + edge_wob;
		if (prog > front_edge) {
			discard;
		}
		if (flow_front_foam > 0.0) {
			float df = front_edge - prog;
			float f_band = max(0.08, flow_front_foam * 0.22);
			foam = max(foam, 1.0 - smoothstep(f_band * 0.35, f_band, df));
		}
	}
	if (flow_start > 0.001) {
		float tail_wob = (fn - 0.5) * 0.055 * smoothstep(0.0, 0.05, flow_start) * smoothstep(1.0, 0.95, flow_start);
		float tail_edge = flow_start + tail_wob;
		if (prog < tail_edge) {
			discard;
		}
	}
	if (start_foam > 0.0) {
		foam = max(foam, 1.0 - smoothstep(start_foam * (0.4 + fn), start_foam * (0.6 + fn * 1.2), p.y));
	}
	if (end_foam > 0.0) {
		float de = length_m - p.y;
		foam = max(foam, 1.0 - smoothstep(end_foam * (0.4 + fn), end_foam * (0.6 + fn * 1.2), de));
	}
	col = mix(col, color_foam.rgb, foam);
	if (foam_tex_shore > 0.0 || foam_tex_open > 0.0) {
		vec2 fp = vec2(p.x, p.y - ts * 0.8) * foam_tex_scale;
		float ft = texture(foam_tex, fp).r;
		float ft2 = texture(foam_tex, fp * 0.63 + vec2(0.37, ts * 0.01)).r;
		float fm = max(ft, ft2 * 0.85);
		float shore = 1.0 - smoothstep(foam_depth, foam_depth * foam_tex_band + 0.05, depth_shore);
		// mảng bọt giữa mặt nước: chỉ ở chỗ nhiễu lớn (thành từng mảng loang, không phủ đều)
		float patch = smoothstep(0.55, 0.75, texture(noise_sampler, vec2(p.x * 0.05 + 0.2, (p.y - ts * 0.4) * 0.05)).r);
		float a = smoothstep(0.35, 0.75, fm) * (shore * foam_tex_shore + foam_tex_open * patch);
		col = mix(col, color_foam.rgb, clamp(a, 0.0, 1.0));
	}

	// --- phản chiếu trời khi nhìn xiên ---
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * fresnel;
	col = mix(col, color_sky.rgb, fr);

	float alpha = 1.0;
	if (start_fade > 0.0) {
		alpha = min(alpha, smoothstep(0.0, start_fade, p.y));
	}
	if (end_fade > 0.0) {
		alpha = min(alpha, smoothstep(0.0, end_fade, length_m - p.y));
	}

#ifdef WATER_LITE
#ifdef WATER_OPAQUE
	// bản không trong suốt: sát bờ pha về màu đáy thay cho trong dần (đo 12/2026 – mặt hồ trong suốt trên điện thoại
	// tốn gấp đôi: lượt trong suốt + vẫn tô cả đáy hồ / cỏ dưới nước)
	col = mix(lite_bed_color.rgb, col, mix(lite_shore_alpha, 1.0, smoothstep(0.0, 0.9, depth_shore)));
#else
	alpha *= mix(lite_shore_alpha, 1.0, smoothstep(0.0, 0.9, depth_shore));   // sát bờ trong dần – thấy đáy
#endif
#endif
	ALBEDO = col;
#ifndef WATER_OPAQUE
	ALPHA = alpha * fade_alpha;
#endif
	ROUGHNESS = 0.25;
	SPECULAR = 0.35;
	EMISSION = col * emission_strength;
}
