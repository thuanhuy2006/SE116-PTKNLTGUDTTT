shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Flowing stretch of river, same pixel-art look and palette as sea_water.gdshader:
//   - streaks: noise stretched ALONG the flow (local +Z), scrolling downstream, posterized into
//     flat colour bands; a slow sideways meander and a very slow large-scale layer keep them from
//     looking like straight rails or a visibly tiling pattern on wide / long rivers
//   - the current is fastest in the middle and slower near the banks, like a real river
//   - foam: ragged white banks, churning foam at the start (where a waterfall lands) and,
//     optionally, at the end (where the water tips over the next waterfall)
//   - small travelling ripples on the vertices, pinned to zero at both ends so pieces join cleanly
//   - everything is measured in WORLD metres (node scale included), so scaling the node or
//     changing the size keeps the same pixel grid and detail density instead of stretching it
//
// The mesh is a PlaneMesh whose upstream edge sits at the node origin (UV.y = 0 upstream).

uniform vec2 size = vec2(3.0, 8.0);           // local width, length (kept in sync by river_water.gd)
uniform float pixel_size = 0.125;
uniform vec4 color_deep : source_color = vec4(0.333, 0.537, 0.827, 1.0);
uniform vec4 color_mid : source_color = vec4(0.384, 0.604, 0.835, 1.0);
uniform vec4 color_light : source_color = vec4(0.62, 0.8, 0.95, 1.0);
uniform vec4 color_foam : source_color = vec4(0.976, 0.996, 1.0, 1.0);
uniform float emission_strength = 0.1;

uniform float flow_speed = 1.5;               // m/s in the middle of the river
uniform float bank_slowdown : hint_range(0.0, 1.0) = 0.35;
uniform float streak_across = 0.3;            // noise cycles per metre across
uniform float streak_along = 0.04;            // noise cycles per metre along (smaller = longer)
uniform float band_mid = 0.45;
uniform float band_light = 0.58;
uniform float band_foam = 0.67;
uniform float meander = 0.5;

uniform float bank_foam = 0.15;               // m
uniform float start_foam = 1.2;               // m
uniform float end_foam = 0.0;                 // m
uniform float ripple_height = 0.03;           // m

uniform sampler2D noise_sampler : hint_default_black, filter_nearest, repeat_enable;

vec2 pixellate(vec2 v) {
	if (pixel_size > 0.0) {
		v = floor(v / pixel_size) * pixel_size;
	}
	return v;
}

void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	float along = UV.y * size.y * sz;
	float len_w = size.y * sz;
	float pin = smoothstep(0.0, 0.5, along) * smoothstep(0.0, 0.5, len_w - along);
	VERTEX.y += sin(along * 3.0 - TIME * flow_speed * 3.0 + sin(UV.x * size.x * sx * 2.0))
			* ripple_height * pin / max(sy, 0.001);
}

// Churning foam band of the given length, measured from an edge (dist = 0 at that edge).
vec3 foam_band(vec3 col, float dist, float len, float x, float t) {
	if (len <= 0.0) {
		return col;
	}
	float c1 = texture(noise_sampler, vec2(x * 0.18 + 0.11, (dist - t * 0.6) * 0.12)).r;
	float c2 = texture(noise_sampler, vec2(x * 0.3 + 0.5, (dist - t * 0.9) * 0.2)).r;
	float churn = (c1 + c2) * 0.5;
	if (dist < len * (0.3 + churn * 1.4)) {
		return color_foam.rgb;
	} else if (dist < len * (0.7 + churn * 1.8)) {
		return color_light.rgb;
	}
	// a few loose foam patches drifting away from the churn
	float drift = texture(noise_sampler, vec2(x * 0.25 + 0.83, (dist - t) * 0.15)).r;
	if (dist < len * 3.0 && drift > 0.62 + 0.1 * dist / (len * 3.0)) {
		return color_light.rgb;
	}
	return col;
}

void fragment() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	vec2 size_w = size * vec2(sx, sz);
	vec2 p = pixellate(UV * size_w);          // x across, y downstream (m)
	float t = TIME * flow_speed;

	// slower current near the banks
	float centre = 1.0 - abs(p.x / size_w.x * 2.0 - 1.0);
	float bank_t = t * (1.0 - bank_slowdown * (1.0 - smoothstep(0.0, 0.6, centre)));

	float wob = texture(noise_sampler, vec2(0.31, (p.y - t) * 0.02)).r - 0.5;
	float x = p.x + wob * meander * 2.0;

	float n1 = texture(noise_sampler, vec2(x * streak_across, (p.y - bank_t) * streak_along)).r;
	float n2 = texture(noise_sampler, vec2(x * streak_across * 1.6 + 0.37,
			(p.y - bank_t * 1.25) * streak_along * 1.5 + 0.19)).r;
	float big = texture(noise_sampler, vec2(p.x * 0.02 + 0.71, (p.y - t * 0.5) * 0.01)).r - 0.5;
	float n = (n1 + n2) * 0.5 + big * 0.08;

	vec3 col = color_deep.rgb;
	col = mix(col, color_mid.rgb, step(band_mid, n));
	col = mix(col, color_light.rgb, step(band_light, n));
	col = mix(col, color_foam.rgb, step(band_foam, n));

	col = foam_band(col, p.y, start_foam, p.x, t);
	col = foam_band(col, size_w.y - p.y, end_foam, p.x, -t);

	// Banks: ragged edge with a white foam line that drifts slowly downstream.
	float edge = min(p.x, size_w.x - p.x);
	float side = step(size_w.x * 0.5, p.x);
	float en = texture(noise_sampler, vec2(side * 0.5 + 0.13, (p.y - t * 0.5) * 0.05)).r;
	float rag = bank_foam * (0.4 + en * 1.2);
	if (edge < rag * 0.5) {
		discard;
	}
	if (edge < rag) {
		col = color_foam.rgb;
	} else if (edge < rag + pixel_size * 1.5) {
		col = color_light.rgb;
	}

	ROUGHNESS = 1.0;
	ALBEDO = col;
	EMISSION = col * emission_strength;
}
