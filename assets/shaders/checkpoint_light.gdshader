shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Các tấm sáng của checkpoint (một shader dùng chung để điện thoại chỉ phải biên dịch một lần), đều vẽ trên QuadMesh:
//   kind 0 = quầng sáng mềm hắt xuống đất (KHÔNG viền, không hoa văn – người dùng chốt bỏ vòng dưới chân) · 1 = quầng sáng
//   tròn quay về camera · 2 = cột sáng đứng, quay quanh trục Y về camera · 3 = vệt sáng linh hồn cáo kéo theo (dải dựng sẵn dọc
//   đường bay: UV.x = vị trí dọc đường, UV.y = ngang dải).
// Trộn thường (không cộng sáng) để còn thấy trên cát trắng. Không đọc bộ đệm độ sâu / ảnh màn hình.

uniform int kind = 0;
uniform vec3 glow_color : source_color = vec3(0.30, 0.74, 1.0);
uniform vec3 core_color : source_color = vec3(0.90, 0.98, 1.0);
/// Độ đậm chung
uniform float power = 1.0;
/// kind 3: đầu vệt đang ở đâu dọc đường bay (0..1; quá 1 thì vệt rút hết)
uniform float progress = 0.0;

void vertex() {
	if (kind == 1) {
		mat4 b = mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = VIEW_MATRIX * b;
	} else if (kind == 2) {
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
		mat4 b = mat4(vec4(side * length(MODEL_MATRIX[0].xyz), 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
				vec4(normalize(cross(side, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = VIEW_MATRIX * b;
	}
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float a = 0.0;
	float hot = 0.0;
	if (kind == 1) {
		float r = length(q);
		float k = clamp(1.0 - r, 0.0, 1.0);
		a = k * k * 0.75;
		hot = k * k * k;
	} else if (kind == 2) {
		float x = abs(q.x);
		float up = 1.0 - UV.y;                       // 0 = chân cột
		float k = clamp(1.0 - x / mix(0.75, 0.45, up), 0.0, 1.0);
		float flow = 0.80 + 0.20 * sin(up * 22.0 - TIME * 5.0 + q.x * 3.0);
		a = k * k * pow(1.0 - up, 1.4) * smoothstep(0.0, 0.05, up) * flow;
		hot = pow(k, 4.0) * (1.0 - up);
	} else if (kind == 3) {
		float tail = clamp((UV.x - progress + 0.55) / 0.55, 0.0, 1.0) * step(UV.x, progress);
		float k = clamp(1.0 - abs(q.y) / max(tail, 0.01), 0.0, 1.0);
		a = tail * k * 0.95;
		hot = k * tail;
	} else {
		float k = clamp(1.0 - length(q), 0.0, 1.0);
		a = k * k * (3.0 - 2.0 * k) * (0.92 + 0.08 * sin(TIME * 5.3) * sin(TIME * 3.1));
	}
	ALBEDO = mix(glow_color, core_color, clamp(hot, 0.0, 1.0)) * 1.15;
	ALPHA = clamp(a * power, 0.0, 1.0);
}
