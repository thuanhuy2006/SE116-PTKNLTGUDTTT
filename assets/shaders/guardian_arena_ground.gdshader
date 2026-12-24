shader_type spatial;
// Đất ngoài Đấu trường Hộ Vệ + lòng sông phía Nam: cỏ / đất loang ở mặt bằng, đá ở vách, càng sâu càng tối.
// corruption 0..1: vết nứt tím của Vorath lan dần trên mặt đất. Phần loang tính ở ảnh nhiễu nhỏ, không đọc bộ đệm màn hình.
render_mode cull_back, specular_disabled;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 grass_tint : source_color = vec3(0.54, 0.47, 0.42);
uniform vec3 dirt_tint : source_color = vec3(0.52, 0.48, 0.44);
uniform vec3 rock_tint : source_color = vec3(0.50, 0.49, 0.50);
uniform vec3 crack_color : source_color = vec3(0.62, 0.22, 1.0);
uniform float depth_dark = 4.2;
uniform float corruption : hint_range(0.0, 1.0) = 0.0;

varying vec3 wpos;
varying float flat_k;

void vertex() {
	wpos = VERTEX;
	flat_k = smoothstep(0.55, 0.85, NORMAL.y);
}

void fragment() {
	vec2 n = texture(noise_tex, wpos.xz * 0.021).rg;
	float g = smoothstep(0.42, 0.60, n.r);
	vec3 top = mix(texture(dirt_tex, wpos.xz * 0.16).rgb * dirt_tint, texture(grass_tex, wpos.xz * 0.16).rgb * grass_tint, g);
	vec3 rock = texture(stone_tex, vec2(atan(wpos.x, wpos.z) * 6.0, wpos.y * 0.3)).rgb * rock_tint;
	vec3 col = mix(rock, top, flat_k);
	float depth = clamp(-wpos.y / depth_dark, 0.0, 1.0);
	col *= 1.0 - 0.93 * smoothstep(0.0, 1.0, depth);
	// vết nứt: đường đồng mức của nhiễu, rộng dần theo corruption, mạnh nhất quanh sân
	vec2 j = texture(noise_tex, wpos.xz * 0.075).rg;      // răng cưa + chỗ rộng chỗ hẹp / đứt đoạn
	float line = abs(n.g - 0.5 + (j.r - 0.5) * 0.10);
	float near_k = clamp(1.6 - length(wpos.xz) / 30.0, 0.0, 1.0);
	float w = corruption * near_k * flat_k * smoothstep(0.28, 0.50, j.g);
	float crack = (1.0 - smoothstep(0.012 * w, 0.026 * w + 0.0001, line)) * step(0.001, w);
	float halo = (1.0 - smoothstep(0.0, 0.16, line)) * w;
	col = mix(col, vec3(0.03, 0.01, 0.05), crack * 0.6);
	col = mix(col, col * vec3(0.62, 0.50, 0.78), 0.55 * w + 0.45 * halo);
	ALBEDO = col;
	EMISSION = crack_color * (crack * 0.9 + halo * 0.10);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
