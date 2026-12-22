shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Đuôi lửa thiên thạch: nón cộng sáng, đậm ở phía viên đá (UV.y lớn), tan dần về đuôi. Trục +Y của mỗi bản = hướng rơi ngược lên trời;
// shader tự trượt dọc trục đó theo `t`, khớp với meteor_rock.gdshader.
uniform float t = -10.0;
uniform float warn = 1.2;
uniform float fall = 0.7;
uniform float dist = 39.5;
uniform float half_len = 4.5;

void vertex() {
	float q = (t - INSTANCE_CUSTOM.x - warn + fall) / fall;
	if (q < 0.0 || q >= 1.0) {
		VERTEX = vec3(0.0, -8.0, 0.0);
	} else {
		VERTEX.y += dist * (1.0 - q) + half_len;
	}
}

void fragment() {
	float f = clamp(UV.y * 2.0, 0.0, 1.0);
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = mix(vec3(0.8, 0.12, 0.02), vec3(1.4, 0.8, 0.3), f * f) * f * f * rim;
}
