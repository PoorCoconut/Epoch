shader_type canvas_item;
render_mode blend_add;

uniform float telegraph : hint_range(0.0, 1.0) = 0.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

uniform float flare_angle : hint_range(-3.14159, 3.14159) = 0.0;
uniform float cone_half_angle : hint_range(0.05, 1.57) = 0.38;
uniform float curve_amount : hint_range(-0.6, 0.6) = 0.10;

uniform int lobe_count : hint_range(1, 10) = 4;
uniform float lobe_irregularity : hint_range(0.0, 1.0) = 0.55;
uniform float lobe_blend : hint_range(0.01, 0.25) = 0.10;

uniform float pixel_scale : hint_range(16.0, 640.0) = 256.0;
uniform float seed : hint_range(0.0, 100.0) = 14.0;

uniform float sway_speed : hint_range(0.1, 5.0) = 2.4;
uniform float sway_strength : hint_range(0.0, 0.08) = 0.025;
uniform float wave_noise_scale : hint_range(1.0, 20.0) = 7.5;
uniform float time_offset : hint_range(0.0, 100.0) = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash11(float p) {
	return fract(sin(p * 127.1 + seed * 31.7) * 43758.5453) * 2.0 - 1.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * noise(p);
		p *= 2.05;
		amp *= 0.5;
	}
	return v;
}

float ridge_fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.58;
	for (int i = 0; i < 3; i++) {
		float n = 1.0 - abs(noise(p) * 2.0 - 1.0);
		v += amp * (n * n);
		p *= 2.15;
		amp *= 0.5;
	}
	return v;
}

vec2 plasma_wave(vec2 p, float t) {
	float wx = sin(p.y * 3.0 + t * sway_speed) * 0.5
	         + sin(p.x * 5.0 - t * sway_speed * 1.4) * 0.3;
	float wy = cos(p.x * 3.0 + t * sway_speed * 1.1) * 0.5
	         + sin(p.y * 5.0 + t * sway_speed * 1.5) * 0.3;
	return vec2(wx, wy);
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

float angle_diff(float a, float b) {
	return abs(atan(sin(a - b), cos(a - b)));
}

void fragment() {
	if (telegraph <= 0.001 && (progress <= 0.001 || progress >= 0.999)) {
		discard;
	}

	vec2 uv = (floor(UV * pixel_scale) + 0.5) / pixel_scale;
	vec2 centered = (uv - 0.5) * 2.0;
	float dist = length(centered);

	if (dist > 1.02) {
		discard;
	}

	float instance_time = TIME + time_offset;

	// --- Solar CME Palette ---
	vec3 col_deep_red = vec3(0.85, 0.08, 0.03);
	vec3 col_orange   = vec3(1.00, 0.38, 0.04);
	vec3 col_yellow   = vec3(1.00, 0.85, 0.16);
	vec3 col_white    = vec3(1.00, 0.96, 0.82);

	// 1. Telegraph Phase: Clean, readable danger lane matching cone_half_angle
	if (telegraph > 0.001 && progress <= 0.001) {
		float ang = atan(centered.y, centered.x);
		float adiff = angle_diff(ang, flare_angle);

		if (adiff > cone_half_angle + 0.05 || dist < 0.08 || dist > 0.88) {
			discard;
		}

		// Two crisp edge lines showing the EXACT hitbox boundaries
		float edge_line = smoothstep(0.035, 0.005, abs(adiff - cone_half_angle));
		float inside_cone = smoothstep(cone_half_angle, cone_half_angle - 0.06, adiff);
		// Sweeping pulse moving outward so you feel the charge building up
		float sweep = smoothstep(0.0, 0.15, telegraph - (dist * 0.85));
		float flicker = 0.70 + 0.30 * sin(instance_time * mix(8.0, 26.0, telegraph));

		vec3 tele_col = mix(col_deep_red, col_orange, telegraph);
		tele_col = mix(tele_col, col_yellow, edge_line * 0.9);

		float radial_fade = 1.0 - smoothstep(0.55, 0.88, dist);
		float alpha = (inside_cone * 0.16 * sweep + edge_line * 0.55) * radial_fade * telegraph * flicker;
		COLOR = vec4(tele_col, alpha);
	} else {
		// 2. Burst Phase: Smaller, crisper circular plasma loops with smooth ignite ramp
		float c = cos(-flare_angle);
		float s = sin(-flare_angle);
		vec2 local = vec2(centered.x * c - centered.y * s, centered.x * s + centered.y * c);
		local.y -= curve_amount * local.x * local.x;

		float t_val = pow(progress, 0.72);
		float d_lobe = 10.0;
		float min_ring_dist = 10.0;
		float denom = max(float(lobe_count - 1), 1.0);

		for (int i = 0; i < 10; i++) {
			if (i >= lobe_count) {
				break;
			}
			float fi = float(i);
			float norm_pos = (lobe_count == 1) ? 0.0 : (fi / denom) * 2.0 - 1.0;

			float jitter_ang = hash11(fi * 3.1 + 1.0) * 0.22 * lobe_irregularity;
			float jitter_reach = hash11(fi * 7.3 + 2.0) * 0.28 * lobe_irregularity;
			float jitter_rad = hash11(fi * 11.7 + 4.0) * 0.25 * lobe_irregularity;

			float lobe_ang = norm_pos * cone_half_angle * 0.85 + jitter_ang;
			float center_bias = 1.0 - 0.35 * abs(norm_pos);
			// Reduced reach & radius so flares feel punchy instead of covering the whole screen
			// Was: mix(0.06, 0.54 * center_bias, t_val)
			float lobe_reach = mix(0.05, 0.36 * center_bias, t_val) * (1.0 + jitter_reach);
			// Was: mix(0.04, 0.20 * mix(0.8, 1.1, center_bias), t_val)
			float lobe_r = mix(0.03, 0.15 * mix(0.8, 1.1, center_bias), t_val) * (1.0 + jitter_rad);

			vec2 lobe_center = vec2(cos(lobe_ang), sin(lobe_ang)) * lobe_reach;
			float d_i = length(local - lobe_center) - lobe_r;

			d_lobe = (i == 0) ? d_i : smin(d_lobe, d_i, lobe_blend);
			min_ring_dist = min(min_ring_dist, abs(d_i + lobe_r * 0.22));
		}

		if (d_lobe > 0.16) {
			discard;
		}

		float wave_mask = smoothstep(0.02, 0.22, dist);
		vec2 wave_disp = plasma_wave(local * wave_noise_scale, instance_time) * sway_strength * wave_mask;
		vec2 flow_uv = (local + wave_disp) * 3.8 - vec2(progress * 2.6, 0.0);

		vec2 warp = vec2(fbm(flow_uv + 1.7), fbm(flow_uv + 8.3));
		float veins = ridge_fbm(flow_uv + warp * 1.6);
		float cloud = warp.y;

		float noisy_edge = d_lobe + (cloud - 0.5) * 0.12;
		float outer_mask = smoothstep(0.04, -0.06, noisy_edge);

		float loop_rings = 1.0 - smoothstep(0.02, 0.09, min_ring_dist);
		float sharp_veins = pow(clamp(veins, 0.0, 1.0), 2.2);

		// Dialed back brightness so it doesn't blow out into a solid white blob
		vec3 gas = mix(col_deep_red, col_orange, smoothstep(-0.18, 0.02, noisy_edge)) * cloud * 0.75;
		vec3 loop_glow = mix(col_orange, col_yellow, loop_rings) * loop_rings * 0.85;
		vec3 filaments = mix(col_orange, col_yellow, sharp_veins) * sharp_veins * 0.95;

		vec3 final_col = (gas + loop_glow + filaments) * outer_mask;
		final_col += col_white * pow(clamp((sharp_veins + loop_rings * 0.4) * outer_mask, 0.0, 1.0), 2.8) * 0.65;

		// Smooth ignite ramp (fixes the instant 0.001 -> 0.002 pop!)
		float ignite = smoothstep(0.0, 0.16, progress);
		float fade_out = 1.0 - smoothstep(0.70, 1.0, progress);
		float alpha = clamp(length(final_col), 0.0, 1.0) * ignite * fade_out;
		COLOR = vec4(final_col * ignite, alpha);
	}
}