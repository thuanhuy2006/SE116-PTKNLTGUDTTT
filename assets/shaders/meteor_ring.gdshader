shader_type spatial;
// Vòng báo thiên thạch của Rồng Đỏ (MultiMesh, 1 lần vẽ cả đợt): viền sáng + ruột đầy dần tới lúc rơi, rơi trúng thì lóe rồi tắt.
// INSTANCE_CUSTOM.r = giây trễ của viên đó.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float t = 0.0;
uniform float warn = 1.2;
varying float k;

void vertex() {
	k = (t - INSTANCE_CUSTOM.r) / warn;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float edge = smoothstep(0.90, 0.94, r) * (1.0 - smoothstep(0.985, 1.0, r));
	float fill = (1.0 - smoothstep(k - 0.02, k, r)) * step(r, 1.0);
	float boom = clamp((k - 1.0) * warn / 0.35, 0.0, 1.0);
	vec3 c = mix(vec3(1.0, 0.22, 0.04), vec3(1.6, 0.85, 0.25), max(edge, step(1.0, k)));
	float a = step(r, 1.0) * 0.16 + fill * 0.26 + edge * 0.85;
	if (k > 1.0) {
		a = (1.0 - boom) * (1.0 - smoothstep(0.4, 1.0, r)) * 0.95;
	}
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0) * smoothstep(0.0, 0.08, k);
}
