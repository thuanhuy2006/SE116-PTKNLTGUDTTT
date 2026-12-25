shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Rễ tím nối đèn → khóa gai trên Cổng gai cổ (AncientGate). UV.x = quãng đường (m) tính từ ĐÈN, UV.y = quanh thân.
// `dead` = quãng đã héo: chỗ đó xám lại rồi lún xuống đất; đầu héo lóe vàng. Nhịp sáng tím chảy từ đèn về cổng.
uniform float dead = -4.0;
uniform vec3 low : source_color = vec3(0.2, 0.1, 0.3);
uniform vec3 high : source_color = vec3(0.5, 0.27, 0.74);
uniform vec3 glow : source_color = vec3(0.62, 0.24, 1.0);
uniform float level = 1.0;
uniform vec3 burn : source_color = vec3(1.0, 0.78, 0.34);

void vertex() {
	VERTEX.y -= 0.75 * smoothstep(0.8, 3.2, dead - UV.x);
}

void fragment() {
	float side = 0.5 + 0.5 * sin(UV.y * 18.85 + UV.x * 1.7);
	float gone = smoothstep(0.0, 1.2, dead - UV.x);
	float pulse = pow(0.5 + 0.5 * sin(UV.x * 0.75 - TIME * 2.6), 6.0);
	float front = exp(-pow((dead - UV.x) * 1.4, 2.0));
	vec3 c = mix(low, high, side);
	ALBEDO = mix(c, vec3(0.2, 0.19, 0.18), gone);
	EMISSION = glow * level * (0.75 + 0.7 * pulse) * (0.6 + 0.4 * side) * (1.0 - gone) + burn * front * 1.6;
	ROUGHNESS = 0.95;
}
