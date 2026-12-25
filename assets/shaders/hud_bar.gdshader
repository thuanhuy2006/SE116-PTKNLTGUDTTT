// Thanh HUD (HudBar): khung vàng cắt góc, ruột có bóng, vệt máu vừa mất, phần Giáp Ảo, vạch chia – MỘT lần vẽ.
shader_type canvas_item;

uniform vec2 px = vec2(300.0, 24.0);
uniform vec4 color_hi : source_color = vec4(1.0, 0.42, 0.32, 1.0);
uniform vec4 color_lo : source_color = vec4(0.70, 0.08, 0.10, 1.0);
uniform vec4 frame : source_color = vec4(0.86, 0.66, 0.32, 1.0);
uniform float start = 0.0;               // px đầu thanh nằm dưới chân dung – không tính vào phần đầy
uniform float value = 1.0;
uniform float trail = 1.0;
uniform float shield = 0.0;
uniform float ticks = 0.0;               // số vạch chia
uniform float danger = 0.0;
uniform float flash = 0.0;               // nháy xanh lúc hồi

float box(vec2 p, vec2 h, float c) {
	vec2 a = abs(p) - h;
	return max(max(a.x, a.y), (a.x + a.y + c) * 0.7071);
}

// màu của node (COLOR trong fragment đã nhân ảnh – ảnh trong suốt ở mép sẽ xóa mất khung)
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = UV * px;
	float d = box(p - px * 0.5, px * 0.5 - 1.0, px.y * 0.28);
	float aa = max(fwidth(d), 0.01);
	float k = (p.x - start) / max(px.x - start - 5.0, 1.0);
	float v = clamp((p.y - 4.0) / max(px.y - 8.0, 1.0), 0.0, 1.0);
	float pulse = danger * (0.5 + 0.5 * sin(TIME * 8.0));
	vec3 c = mix(vec3(0.16, 0.10, 0.08), vec3(0.07, 0.04, 0.035), v);
	c = mix(c, vec3(1.0, 0.86, 0.55), step(k, trail) * step(value, k));
	vec3 body = mix(color_hi.rgb, color_lo.rgb, smoothstep(0.05, 1.0, v));
	body += vec3(0.16) * (1.0 - smoothstep(0.06, 0.12, abs(v - 0.2)));
	body += vec3(0.35, 0.30, 0.2) * (1.0 - smoothstep(0.0, 3.0, abs(p.x - start - value * (px.x - start - 5.0))));
	body = mix(body, vec3(0.45, 1.0, 0.5), flash * 0.6) + pulse * 0.28;
	c = mix(c, body, step(k, value));
	float sh = step(k, min(value + shield, 1.0)) * step(max(min(value, 1.0 - shield), 0.0), k) * step(0.001, shield);
	c = mix(c, mix(vec3(0.95, 0.98, 1.0), vec3(0.55, 0.78, 0.95), v), sh * 0.9);
	if (ticks > 1.0 && k > 0.0) {
		float g = abs(fract(k * ticks + 0.5) - 0.5) * (px.x - start) / ticks;
		c *= 1.0 - 0.55 * (1.0 - smoothstep(0.5, 1.3, g)) * step(0.02, k) * step(k, 0.98);
	}
	vec3 metal = mix(mix(frame.rgb, vec3(1.0), 0.4), frame.rgb * 0.5, UV.y);
	metal = mix(metal, vec3(1.0, 0.35, 0.25), pulse * 0.7);
	c = mix(c, vec3(0.09, 0.05, 0.03), 1.0 - smoothstep(1.7 - aa, 1.7 + aa, abs(d + 1.7)));
	c = mix(c, metal, 1.0 - smoothstep(0.8 - aa, 0.8 + aa, abs(d + 1.6)));
	COLOR = vec4(c, (1.0 - smoothstep(-aa, aa, d)) * tint.a);
}
