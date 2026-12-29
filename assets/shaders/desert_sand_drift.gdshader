// Cát vun quanh miệng giếng + cát tràn qua chỗ vành sụt rồi rót xuống lòng giếng (ancient_well_drift).
//   COLOR.r = chỗ cát đang chảy (0 = nằm yên như mặt đất)
shader_type spatial;
render_mode cull_disabled;

#include "desert_sand_ground.gdshaderinc"

uniform float flow_speed = 1.0;

varying vec3 wpos;
varying vec3 lpos;
varying float flow;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
	flow = COLOR.r;
}

void fragment() {
	float rr = length(lpos.xz);
	float ang = atan(lpos.z, lpos.x);
	float t = TIME * flow_speed;
	// tia cát chảy: vệt mảnh kéo dài theo dòng
	float down = (lpos.y < 0.0) ? 2.0 - lpos.y : 4.0 - rr;      // quãng đường cát đã trượt
	float s1 = texture(mask_noise, vec2(ang * 2.1, down * 0.10 - t * 0.22)).r;
	float s2 = texture(mask_noise, vec2(ang * 4.3 + 0.37, down * 0.16 - t * 0.38)).r;
	float streak = s1 * 0.6 + s2 * 0.4;
	float fall = smoothstep(0.0, 0.5, -lpos.y);
	if (fall > 0.0 && streak < mix(0.0, 0.52, fall * smoothstep(0.2, 2.2, -lpos.y))) {
		discard;                                        // càng rơi càng tơi
	}
	vec3 col = sand_at(wpos.xz + vec2(0.0, lpos.y)) * sand_region(wpos.xz);
	col *= mix(1.0, mix(mix(0.92, 0.78, fall), mix(1.05, 1.12, fall), smoothstep(0.35, 0.65, streak)), flow);
	col *= 1.0 - 0.72 * smoothstep(0.3, 2.4, -lpos.y);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
}
