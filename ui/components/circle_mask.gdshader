// Mặt nạ tròn (nội tiếp ô ảnh) cho TextureRect – thay `clip_children` của CircularFrameWidget trên điện thoại:
// cắt con bằng clip_children buộc renderer Compatibility vẽ qua bộ đệm phụ mỗi khung (~4 ms / khung trên máy thử, 12/2026).
shader_type canvas_item;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float d = length(UV - 0.5) * 2.0;
	float aa = max(fwidth(d), 1e-4);
	c.a *= 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d);
	COLOR = c;
}
