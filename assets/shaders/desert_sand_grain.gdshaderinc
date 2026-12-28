// Hạt cát mịn chạy theo dòng, dùng chung cho cột cát và lốc: làm mảng màu bớt phẳng, mép tan thành hạt. Trả về -0,5..0,5
float _grain_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// `cells` cột hạt quanh một vòng (số nguyên cho liền mép) · `along` quãng đường theo dòng (m)
float sand_grain(float turn, float along, float cells) {
	vec2 a = vec2(mod(turn, 1.0) * cells, along * 8.0);
	vec2 b = vec2(mod(turn, 1.0) * cells * 2.0, along * 17.0);
	return (_grain_hash(floor(a)) * 0.45 + _grain_hash(floor(b) + 7.0) * 0.55) - 0.5;
}
