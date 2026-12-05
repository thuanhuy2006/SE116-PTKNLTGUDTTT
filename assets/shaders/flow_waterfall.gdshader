// Thác nước bản mịn cho map rừng (cùng bảng màu với flow_water.gdshader): sao từ waterfall.gdshader,
// lọc nhiễu tuyến tính, không chia ô pixel, các bậc màu chuyển mềm. Hình dạng thác giữ nguyên (waterfall.gd).
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

// Falling sheet of water, same pixel-art look and palette as sea_water.gdshader.
//
// Shape (built entirely in vertex(), the mesh is just a subdivided strip; UV.y runs along it):
//   1. approach: a flat run of `lip_length` m flowing toward the edge (+Z, at y = 0)
//   2. bend:     a quarter circle of radius `bend_radius` where the water curls over the lip
//   3. fall:     a straight vertical drop down to y = -height
// The node origin is the edge of the lip (end of the approach, start of the bend).
//
// Look:
//   - streaks: noise stretched ALONG the flow, sampled on a world-size pixel grid and posterized
//     into a few flat colour bands
//   - real speed profile: constant `flow_speed` on the approach, then free fall
//     v = sqrt(v0^2 + 2 g d). The texture is scrolled by the travel TIME to each point, so the
//     streaks speed up AND stretch out as they fall, exactly like a real sheet
//   - a smooth, glassy tongue on the bend that breaks up into white streaks, more aeration
//     lower down, churning foam at the base, edges that fray more the further the water falls
//   - everything is measured in WORLD metres (node scale included), so scaling the node or
//     changing the size keeps the same pixel grid and detail density instead of stretching it

uniform float width = 3.0;                    // local units (kept in sync by waterfall.gd)
uniform float height = 6.0;
uniform float lip_length = 1.0;
uniform float bend_radius = 0.4;

uniform float pixel_size = 0.0;             // same grid as sea_water
uniform vec4 color_deep : source_color = vec4(0.16, 0.38, 0.6, 1.0);
uniform vec4 color_mid : source_color = vec4(0.27, 0.56, 0.74, 1.0);
uniform vec4 color_light : source_color = vec4(0.72, 0.9, 0.96, 1.0);
uniform vec4 color_foam : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform float emission_strength = 0.15;
// A vertical sheet is lit very differently from the flat sea; bending the normal toward
// world-up keeps the colours consistent with the rest of the water.
uniform float up_normal_blend : hint_range(0.0, 1.0) = 0.7;

uniform float flow_speed = 1.5;               // m/s on the approach (match the river above)
uniform float gravity = 3.5;                  // stylised g, smaller = slower, shorter streaks
uniform float streak_across = 0.3;            // noise cycles per metre across the sheet
uniform float streak_along = 0.22;            // noise cycles per second of travel (smaller = longer)
uniform float band_mid = 0.42;
uniform float band_light = 0.55;
uniform float band_foam = 0.64;
uniform float aeration = 0.13;                // how much whiter the water gets toward the base

uniform float lip_highlight = 0.35;           // width (m) of the glassy highlight on the bend
uniform float base_foam = 0.9;                // m, grows slowly with the height of the fall
uniform float edge_ragged = 0.12;             // m, grows with the distance fallen
uniform float lip_fade = 0.0;                 // m, smooth alpha fade-in along top approach (0 = off)

uniform sampler2D noise_sampler : hint_default_black, filter_linear_mipmap, repeat_enable;

vec2 pixellate(vec2 v) {
	if (pixel_size > 0.0) {
		v = floor(v / pixel_size) * pixel_size;
	}
	return v;
}

float radius() {
	return clamp(bend_radius, 0.01, max(height, 0.02));
}

float total_length() {
	float r = radius();
	return lip_length + PI * 0.5 * r + max(height - r, 0.0);
}

void vertex() {
	float r = radius();
	float arc = PI * 0.5 * r;
	float s = UV.y * total_length();
	float x = (UV.x - 0.5) * width;

	vec3 pos;
	vec3 n;
	if (s < lip_length) {
		// tiny lift so the approach never z-fights a river that overlaps it
		pos = vec3(x, 0.01, s - lip_length);
		n = vec3(0.0, 1.0, 0.0);
	} else if (s < lip_length + arc) {
		float a = (s - lip_length) / r;
		pos = vec3(x, 0.01 - r + r * cos(a), r * sin(a));
		n = vec3(0.0, cos(a), sin(a));
	} else {
		pos = vec3(x, -r - (s - lip_length - arc), r);
		n = vec3(0.0, 0.0, 1.0);
	}
	VERTEX = pos;
	NORMAL = n;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = normalize(cross(n, TANGENT));
}

void fragment() {
	// World-space scale of the node, so sizes below are real metres.
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	float s_scale = 0.5 * (sy + sz);

	float r = radius();
	float lip_w = lip_length * sz;
	float arc_w = PI * 0.5 * r * s_scale;
	float total_w = total_length() * s_scale;
	float fall_w = max(height * sy - r * s_scale, 0.01);
	float width_w = width * sx;

	vec2 p = pixellate(vec2(UV.x * width_w, UV.y * total_w));   // x across, y along the flow (m)
	float d = max(p.y - lip_w, 0.0);                               // distance past the edge (m)

	// Travel time from the top of the strip to this point: constant speed, then free fall.
	float v0 = max(flow_speed, 0.05);
	float travel = min(p.y, lip_w) / v0 + (sqrt(v0 * v0 + 2.0 * gravity * d) - v0) / gravity;
	float flow = travel - TIME;

	// Slight sideways wobble so the streaks are not ruler-straight.
	float wob = texture(noise_sampler, vec2(p.x * 0.03 + 0.5, flow * 0.04)).r - 0.5;
	float x = p.x + wob * 0.5;

	// Two layers at incommensurate scales / speeds so the pattern never visibly repeats,
	// plus a very slow large-scale layer that breaks up uniformity on big waterfalls.
	float n1 = texture(noise_sampler, vec2(x * streak_across, flow * streak_along)).r;
	float n2 = texture(noise_sampler, vec2(x * streak_across * 1.7 + 0.37,
			(travel - TIME * 1.3) * streak_along * 1.4 + 0.19)).r;
	float big = texture(noise_sampler, vec2(p.x * 0.02 + 0.71, flow * 0.015)).r - 0.5;
	float n = (n1 + n2) * 0.5 + big * 0.08;

	// Zone weights: 0 on the approach, rises over the bend, then aeration grows down the fall.
	float on_bend = smoothstep(lip_w - 0.2, lip_w + arc_w, p.y);
	float fall_t = clamp((p.y - lip_w - arc_w) / fall_w, 0.0, 1.0);
	float shift = aeration * (0.4 * on_bend + smoothstep(0.15, 1.0, fall_t));

	vec3 col = color_deep.rgb;
	col = mix(col, color_mid.rgb, smoothstep((band_mid - shift) - 0.025, (band_mid - shift) + 0.025, n));
	col = mix(col, color_light.rgb, smoothstep((band_light - shift) - 0.025, (band_light - shift) + 0.025, n));
	col = mix(col, color_foam.rgb, smoothstep((band_foam - shift + 0.04 * (1.0 - on_bend)) - 0.025, (band_foam - shift + 0.04 * (1.0 - on_bend)) + 0.025, n));

	// The glassy tongue: right over the edge the sheet is smooth, with one bright highlight
	// band that wobbles a little; just below it the water starts to break into streaks.
	float tongue = lip_w + arc_w * 0.45;
	float hl_n = texture(noise_sampler, vec2(p.x * 0.25 + TIME * 0.02, 0.73)).r;
	float hl = lip_highlight * (0.6 + hl_n);
	float td = abs(p.y - tongue);
	if (p.y > lip_w && p.y < tongue + hl * 3.0) {
		col = mix(color_mid.rgb, color_light.rgb, smoothstep(band_light - 0.05, band_light + 0.05, n));
	}
	col = mix(col, color_light.rgb, 1.0 - smoothstep(hl * 0.8, hl * 1.05, td));
	col = mix(col, color_foam.rgb, 1.0 - smoothstep(hl * 0.25, hl * 0.45, td));

	// Base: churning white water where the sheet plunges into the pool.
	float dist = total_w - p.y;
	float bf = base_foam * clamp(sqrt(fall_w / 6.0), 0.6, 2.0);
	float c1 = texture(noise_sampler, vec2(p.x * 0.18 + 0.11, dist * 0.12 - TIME * 0.35)).r;
	float c2 = texture(noise_sampler, vec2(p.x * 0.3 + 0.5, dist * 0.2 - TIME * 0.55)).r;
	float churn = (c1 + c2) * 0.5;
	col = mix(col, color_light.rgb, 1.0 - smoothstep(bf * (0.5 + churn * 1.8), bf * (0.7 + churn * 1.8), dist));
	col = mix(col, color_foam.rgb, 1.0 - smoothstep(bf * (0.2 + churn * 1.4), bf * (0.4 + churn * 1.4), dist));

	// Ragged side edges, flickering with the flow and fraying more the further the water falls.
	float edge = min(p.x, width_w - p.x);
	float side = step(width_w * 0.5, p.x);
	float en = texture(noise_sampler, vec2(side * 0.5 + 0.13, flow * 0.12)).r;
	float rag = edge_ragged * (0.3 + en * 1.4) * (0.5 + 1.5 * fall_t);
	if (edge < rag) {
		discard;
	}
	if (edge < rag + pixel_size * 1.5) {
		col = color_light.rgb;
	}

	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up, up_normal_blend));
	ROUGHNESS = 1.0;
	ALBEDO = col;
	EMISSION = col * emission_strength;
	float top_alpha = lip_fade > 0.01 ? smoothstep(0.0, lip_fade, p.y) : 1.0;
	ALPHA = fade_alpha * top_alpha;
}
