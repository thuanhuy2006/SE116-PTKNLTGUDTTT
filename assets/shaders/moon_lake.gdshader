// Mặt Hồ Trăng bừng sáng khi Cây Trăng nở hoa: vầng trăng soi trong nước + gợn sáng loang từ gốc cây ra (cộng sáng, một tấm phẳng sát mặt nước)
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float glow = 0.0;      // 0..1
uniform float front = 0.0;     // vòng sáng đã loang tới bán kính này (m)
uniform vec2 centre = vec2(0.0);
uniform vec3 col : source_color = vec3(0.62, 0.72, 1.0);
uniform vec3 warm : source_color = vec3(1.0, 0.93, 0.76);
varying vec2 v_p;

void vertex() {
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - centre;
}

void fragment() {
	float d = length(v_p);
	float reach = 1.0 - smoothstep(front - 3.0, front, d);
	float ring = exp(-pow((d - front) * 0.7, 2.0)) * step(0.01, front) * (1.0 - smoothstep(18.0, 26.0, front));
	float rip = sin(v_p.x * 2.3 + sin(v_p.y * 1.7 + TIME * 0.7) * 1.3) * sin(v_p.y * 3.1 - TIME * 0.9 + sin(v_p.x * 1.3) * 1.1);
	float glint = smoothstep(0.86, 1.0, rip);
	float base = 0.13 + 0.05 * sin(d * 1.4 - TIME * 1.2) + 0.4 * exp(-pow(max(d - 6.0, 0.0) * 0.22, 2.0));
	vec2 edge = smoothstep(vec2(0.0), vec2(0.12), UV) * smoothstep(vec2(0.0), vec2(0.12), 1.0 - UV);
	float a = (base + glint * 0.55) * reach * glow + ring * 0.7;
	ALBEDO = mix(col, warm, clamp(glint + ring, 0.0, 1.0));
	ALPHA = a * edge.x * edge.y;
}
