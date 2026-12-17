shader_type canvas_item;
render_mode blend_add;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float pixel_scale : hint_range(16.0, 640.0) = 128.0;
uniform float seed : hint_range(0.0, 100.0) = 14.0;

// --- Flame / Plasma Wave Uniforms ---
uniform float sway_speed : hint_range(0.1, 5.0) = 1.8;
uniform float sway_strength : hint_range(0.0, 0.08) = 0.025;
uniform float wave_noise_scale : hint_range(1.0, 20.0) = 7.0;
uniform float time_offset : hint_range(0.0, 100.0) = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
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

// 3 octaves instead of 4 cuts fragment cost significantly with minimal visual change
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

void fragment() {
	// 1. Immediate early-out when inactive or finished (fixes lag at progress = 0.0)
	if (progress <= 0.001 || progress >= 0.999) {
		discard;
	}

	// 2. Snap UV to pixel grid and check bounding radius BEFORE running any noise
	vec2 uv = (floor(UV * pixel_scale) + 0.5) / pixel_scale;
	vec2 centered = (uv - 0.5) * 2.0;
	float dist = length(centered);

	float blast_radius = mix(0.08, 0.92, pow(progress, 0.65));
	// Skip all empty corner/outer pixels outside the current shockwave + distortion margin
	if (dist > blast_radius + 0.28) {
		discard;
	}

	float instance_time = TIME + time_offset;
	float angle = atan(centered.y, centered.x);

	// 3. Harmonic wave ripple
	float wave_mask = smoothstep(0.05, 0.45, dist);
	vec2 wave_disp = plasma_wave(uv * wave_noise_scale, instance_time) * sway_strength * wave_mask;
	vec2 wavy_centered = centered + wave_disp;
	float wavy_dist = length(wavy_centered);

	// 4. Fast trigonometric asymmetric blast jets (replaces a 4-octave FBM call)
	float jet_warp = sin(angle * 3.0 + seed) * 0.3 + cos(angle * 5.0 - seed * 1.7) * 0.2;
	float distorted_dist = wavy_dist - jet_warp * 0.28 * progress;

	// 5. Domain-warped plasma veins (reuses warp.y for gas cloud to save another FBM pass)
	vec2 dir = wavy_dist > 0.0001 ? wavy_centered / wavy_dist : vec2(0.0);
	vec2 flow_uv = wavy_centered * 3.2 - dir * (progress * 2.5) + wave_disp * 4.0;
	vec2 warp = vec2(fbm(flow_uv + 1.7), fbm(flow_uv + 8.3));
	
	float veins = ridge_fbm(flow_uv + warp * 1.6);
	float cloud = warp.y;

	// 6. Outer shockwave shell + hollowing interior
	float outer_edge = smoothstep(blast_radius + 0.08, blast_radius - 0.14, distorted_dist);
	float inner_hollow = smoothstep(blast_radius * 0.15, blast_radius * 0.65, distorted_dist);
	float shell_mask = outer_edge * mix(0.45, 1.0, inner_hollow);

	// 7. Multi-spectral Cassiopeia A palette
	vec3 col_outer  = vec3(0.85, 0.12, 0.35);
	vec3 col_violet = vec3(0.32, 0.14, 0.85);
	vec3 col_cyan   = vec3(0.10, 0.78, 1.00);
	vec3 col_gold   = vec3(1.00, 0.85, 0.25);
	vec3 col_white  = vec3(1.00, 0.98, 1.00);

	float rim_factor = smoothstep(blast_radius * 0.55, blast_radius, distorted_dist);
	vec3 base_gas = mix(col_violet, col_outer, rim_factor) * cloud * 1.1;
	
	float knot_selector = smoothstep(0.35, 0.75, warp.x);
	vec3 filament_col = mix(col_cyan, col_gold, knot_selector);
	float sharp_veins = pow(clamp(veins, 0.0, 1.0), 2.6);

	vec3 final_col = (base_gas + filament_col * sharp_veins * 1.6) * shell_mask;
	final_col += col_white * pow(sharp_veins * shell_mask, 3.0) * 1.4;

	// 8. Pinpoint ignition -> peak flash -> clean fade-out
	float ignite = smoothstep(0.0, 0.08, progress);
	float core_tightness = mix(28.0, 5.5, smoothstep(0.0, 0.12, progress));
	float flash = exp(-dist * core_tightness) * ignite * (1.0 - smoothstep(0.10, 0.35, progress)) * 3.0;
	final_col = final_col * ignite + col_white * flash;

	float alpha = clamp(length(final_col), 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, progress));
	COLOR = vec4(final_col, alpha);
}