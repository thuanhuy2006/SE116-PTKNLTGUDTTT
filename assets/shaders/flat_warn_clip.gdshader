shader_type spatial;
// Vùng báo đòn phẳng, chỉ vẽ trong vòng tròn `clip_radius` quanh gốc tọa độ (sân tròn của Đấu trường Vô Tận).
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform vec4 albedo_color : source_color = vec4(1.0, 0.15, 0.1, 0.32);
uniform float clip_radius = 18.0;
varying vec2 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	ALBEDO = albedo_color.rgb;
	ALPHA = albedo_color.a * step(length(wp), clip_radius);
}
