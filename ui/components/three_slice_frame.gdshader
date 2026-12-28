shader_type canvas_item;

// Shader khung 3 lát ngang (GL Compatibility): giữ nguyên tỷ lệ đầu trái và đuôi phải,
// chỉ kéo giãn đoạn viền thẳng ở giữa theo tỷ lệ kích thước hiện tại của node.
uniform float slice_left_uv : hint_range(0.0, 1.0) = 0.5597;
uniform float slice_right_uv : hint_range(0.0, 1.0) = 0.7152;
uniform float node_aspect = 10.1053;
uniform float tex_aspect = 5.3600;

void fragment() {
	float safe_node = max(node_aspect, 0.0001);
	float lw = slice_left_uv * tex_aspect / safe_node;
	float rw = (1.0 - slice_right_uv) * tex_aspect / safe_node;
	float cap_sum = lw + rw;
	if (cap_sum > 1.0) {
		float scale_k = 1.0 / max(cap_sum, 0.0001);
		lw *= scale_k;
		rw *= scale_k;
	}
	float u = 0.0;
	if (UV.x <= lw) {
		u = (UV.x / max(lw, 0.00001)) * slice_left_uv;
	} else if (UV.x >= 1.0 - rw) {
		u = slice_right_uv + ((UV.x - (1.0 - rw)) / max(rw, 0.00001)) * (1.0 - slice_right_uv);
	} else {
		u = mix(slice_left_uv, slice_right_uv, (UV.x - lw) / max(1.0 - lw - rw, 0.00001));
	}
	COLOR = texture(TEXTURE, vec2(u, UV.y)) * COLOR;
}
