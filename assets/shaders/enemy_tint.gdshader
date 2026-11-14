// Lớp phủ màu cho quái dùng model (.glb) – ForestEnemy gắn vào material_overlay của mọi mesh:
// nháy trắng khi trúng đòn, nháy đỏ khi báo đòn, sáng trắng khi thanh tẩy. tint.a = độ mạnh (0 = tắt).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);

void fragment() {
	ALBEDO = tint.rgb * tint.a;
}
