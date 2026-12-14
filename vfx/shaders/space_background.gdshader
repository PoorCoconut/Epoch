shader_type canvas_item;
render_mode unshaded;

// --- Pixel Grid Snap (Set to 360.0 to match your 640x360 viewport!) ---
uniform float pixel_scale : hint_range(60.0, 720.0, 1.0) = 360.0;

// --- Star and Time Configuration ---
uniform bool stars_on = true;
uniform bool stars_flicker = true;
uniform float timeScaleFactor = 0.04;

// --- Noise Texture for Clouds and Flow ---
uniform sampler2D noise_texture : repeat_enable, filter_linear;

// --- Color Control ---
uniform vec4 colour_muiltiplier : source_color = vec4(1.0);
uniform vec4 colour_muiltiplier2 : source_color = vec4(1.0);

// --- Visual Tuning Parameters ---
uniform float brightness : hint_range(0.0, 3.0) = 1.2;
uniform float clouds_resolution : hint_range(0.0, 20.0) = 10.0;
uniform float clouds_intesity : hint_range(-0.06, 0.5) = 0.0;
uniform float waveyness : hint_range(0.0, 10.0) = 0.5;
uniform float fragmentation : hint_range(0.0, 100.0) = 7.0;
uniform float distortion : hint_range(0.0, 10.0) = 1.5;
uniform float clouds_alpha : hint_range(0.4, 0.6) = 0.5;
uniform float movement : hint_range(0.7, 2.0) = 1.3;
uniform float blur : hint_range(0.0, 10.0) = 1.4;
uniform float blur2 : hint_range(0.0, 0.01) = 0.01;

// --- Parallax Speeds for Depth Layers ---
uniform float bg_speed = 0.1;
uniform float mid_speed = 0.5;
uniform float fg_speed = 1.0;

float localTime() {
	return TIME * timeScaleFactor;
}

mat2 makem2(float theta) {
	float c = cos(theta);
	float s = sin(theta);
	return mat2(vec2(c, -s), vec2(s, c));
}

// Fast 2-sample gradient instead of 4-sample central difference
vec2 gradn(vec2 p, float center_val) {
	float ep = 0.09;
	vec2 uv_base = p * blur2;
	float gradx = texture(noise_texture, uv_base + vec2(ep * blur2, 0.0)).x - center_val;
	float grady = texture(noise_texture, uv_base + vec2(0.0, ep * blur2)).y - center_val;
	return vec2(gradx, grady) * 2.0;
}

// Optimized 3-iteration flow (cuts GPU work by 75% per call)
float flow(vec2 p) {
	float z = 2.0;
	float rz = clouds_intesity;
	vec2 bp = p;
	float t = localTime();

	for (int i = 1; i <= 3; ++i) {
		float fi = float(i);
		p += t * 0.6;
		bp += t * 5.9;
		
		vec2 sample_pos = fi * p * 0.34 + t;
		float center_n = texture(noise_texture, sample_pos * blur2).x;
		vec2 gr = gradn(sample_pos, center_n);
		
		gr *= makem2(t * 6.0 - (0.05 * p.x + 0.03 * p.y) * 90.0);
		p += gr * waveyness;
		
		float n_val = texture(noise_texture, p * blur2).x;
		rz += (sin(n_val * fragmentation) * distortion + clouds_alpha) / z;
		
		p = mix(bp, p, movement);
		z *= blur;
		p *= 2.0;
		bp *= 1.9;
	}
	return rz;
}

float rand(vec2 st) {
	return fract(sin(dot(st.xy, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// Snap to your 640x360 pixel grid so stars and nebula stay crisp!
	vec2 aspect = vec2(16.0 / 9.0, 1.0);
	vec2 grid_uv = floor(UV * pixel_scale * aspect) / (pixel_scale * aspect);

	vec2 p = grid_uv * clouds_resolution * clouds_resolution;

	// Base nebula color
	float red = 0.2 * sin(TIME * 0.1);
	vec3 base_col = vec3(red, 0.1, 0.1);

	// Run flow ONCE for the main mid/fg nebula, and reuse a cheap shifted lookup for bg depth
	float main_rz = max(abs(flow(p * mid_speed)), 0.05);
	float bg_n = texture(noise_texture, (p * bg_speed + localTime()) * blur2).x;
	float bg_rz = max(bg_n * 1.5 + clouds_alpha, 0.1);

	vec3 col_bg = pow(base_col / bg_rz, vec3(brightness));
	vec3 col_fg = pow((base_col * 1.6) / main_rz, vec3(brightness));

	vec3 final_col = col_bg + col_fg;

	// Crisp pixel-locked star field
	if (stars_on) {
		vec2 star_uv = grid_uv * vec2(160.0, 90.0) + vec2(localTime() * bg_speed * 20.0, 0.0);
		vec2 grid_pos = floor(star_uv);
		vec2 local_pos = fract(star_uv);

		float rand_val = rand(grid_pos);
		if (rand_val > 0.965) {
			float dist = distance(local_pos, vec2(0.5));
			float intensity = step(dist, 0.18); // Crisp 1-2 pixel stars instead of blurry circles!
			float flicker = stars_flicker ? (0.5 + 0.5 * sin(TIME * (rand_val * 3.0) + rand_val * 100.0)) : 1.0;
			final_col += vec3(intensity * flicker * rand_val);
		}
	}

	COLOR = vec4(final_col * colour_muiltiplier.rgb, 1.0) * colour_muiltiplier2;
}