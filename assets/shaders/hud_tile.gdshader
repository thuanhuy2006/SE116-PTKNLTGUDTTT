// Ô hình trên HUD (HudTile): tranh + khung kim loại + tối khi chưa dùng được + mực đầy dần + quét hồi chiêu + nhịp sáng,
// tất cả trong MỘT lần vẽ. `round_shape` = tranh tròn (Echo, chân dung) – khung nằm sẵn trong tranh, `ring` = vòng tiến độ.
shader_type canvas_item;

uniform float px = 54.0;                 // cạnh ô (px canvas)
uniform bool round_shape = false;
uniform vec4 frame : source_color = vec4(0.79, 0.60, 0.28, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.84, 0.42, 1.0);
uniform float dim = 0.0;                 // 1 = chưa dùng được
uniform float fill = -1.0;               // 0..1: phần tranh sáng từ dưới lên (Nộ của chiêu R); < 0 = không dùng
uniform float cooldown = 0.0;            // 0..1: phần còn phải hồi, quét theo kim đồng hồ
uniform float glow = 0.0;                // 1 = nhịp sáng quanh khung
uniform float ring = -1.0;               // 0..1: vòng vàng quanh tranh tròn; < 0 = không vẽ

const float PAD = 5.0;                   // chỗ chừa quanh khung cho quầng sáng / vòng

vec4 over(vec4 d, vec3 c, float a) {
	return vec4(c * a + d.rgb * (1.0 - a), a + d.a * (1.0 - a));
}

// màu của node (COLOR trong fragment đã nhân ảnh – ảnh trong suốt ở mép sẽ xóa mất khung)
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = (UV - 0.5) * px;
	float half_in = px * 0.5 - PAD;
	vec2 q = abs(p) - vec2(half_in - 5.0);
	float d = round_shape ? length(p) - half_in : length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 5.0;   // < 0: trong ô
	float aa = max(fwidth(d), 0.01);
	float ang = atan(p.x, -p.y) / TAU;
	ang = ang < 0.0 ? ang + 1.0 : ang;
	float pulse = 0.5 + 0.5 * sin(TIME * 5.0);
	vec4 col = vec4(0.0);
	col = over(col, vec3(0.0), 0.35 * (1.0 - smoothstep(-1.0, 4.0, d - p.y * 0.05)));
	col = over(col, glow_color.rgb, glow * (0.45 + 0.45 * pulse) * (1.0 - smoothstep(0.0, PAD, d)));
	vec2 uv = p / (half_in * 2.0) + 0.5;
	vec4 t = texture(TEXTURE, clamp(uv, 0.0, 1.0));
	float grey = dot(t.rgb, vec3(0.3, 0.59, 0.11));
	vec3 off = mix(vec3(grey), t.rgb, 0.35) * 0.42;
	float dark = dim;
	if (fill >= 0.0) {
		dark = step(uv.y, 1.0 - fill);
		t.rgb += vec3(1.0, 0.85, 0.4) * 0.7 * (1.0 - smoothstep(0.0, 0.03, abs(uv.y - 1.0 + fill))) * step(0.01, fill) * step(fill, 0.99);
	}
	vec3 art = mix(t.rgb, off, dark);
	float cd = step(ang, cooldown) * step(0.001, cooldown);
	art = mix(art, off * 0.75, cd);
	art += glow * 0.10 * pulse;
	col = over(col, art, t.a * (1.0 - smoothstep(-aa, aa, d)));
	if (round_shape) {
		if (ring >= 0.0) {
			float band = 1.0 - smoothstep(1.7 - aa, 1.7 + aa, abs(d - 2.3));
			col = over(col, vec3(0.10, 0.06, 0.03), 0.85 * (1.0 - smoothstep(2.4 - aa, 2.4 + aa, abs(d - 2.3))));
			col = over(col, mix(vec3(1.0, 0.62, 0.12), vec3(1.0, 0.95, 0.6), glow * pulse), band * step(ang, ring) * step(0.001, ring));
		}
	} else {
		float lit = clamp(0.62 - (p.x + p.y * 1.7) / px * 0.55, 0.0, 1.0);
		vec3 metal = mix(frame.rgb * 0.45, mix(frame.rgb, vec3(1.0), 0.45), lit) * mix(1.0, 0.6, dim * (1.0 - glow));
		col = over(col, vec3(0.09, 0.05, 0.03), 1.0 - smoothstep(2.2 - aa, 2.2 + aa, abs(d + 1.6)));
		col = over(col, metal, 1.0 - smoothstep(1.15 - aa, 1.15 + aa, abs(d + 1.5)));
	}
	COLOR = vec4(col.a > 0.001 ? col.rgb / col.a * tint.rgb : vec3(0.0), col.a * tint.a);
}
