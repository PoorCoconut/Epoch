shader_type canvas_item;
render_mode unshaded;

// 1. PIXEL GRID & SIZE
// Match this to your ColorRect size! (e.g., 48.0 or 64.0)
uniform float pixel_scale : hint_range(8.0, 256.0, 1.0) = 48.0;
uniform float surface_radius : hint_range(0.0, 0.5) = 0.36;
uniform float atmosphere_radius : hint_range(0.0, 0.5) = 0.44;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

// 2. YOUR COLORS (Interchangeable directly in the Inspector!)
uniform vec4 ocean_color : source_color = vec4(0.18, 0.36, 0.48, 1.0);
uniform vec4 land_color : source_color = vec4(0.84, 0.72, 0.50, 1.0);
uniform vec4 cloud_color : source_color = vec4(0.95, 0.94, 0.90, 1.0);
uniform vec4 atmosphere_color : source_color = vec4(0.45, 0.72, 0.85, 0.45);
uniform vec4 shadow_tint : source_color = vec4(0.06, 0.08, 0.14, 1.0); // Color of the pitch-dark night side

// 3. TOP-DOWN CONTINENTS & CLOUDS (Looking down at North Pole)
uniform float continent_scale : hint_range(1.0, 10.0, 0.5) = 3.5;
uniform float land_amount : hint_range(0.0, 1.0, 0.01) = 0.48;
uniform float seed : hint_range(0.0, 100.0, 1.0) = 14.0;
uniform float planet_spin_speed : hint_range(-2.0, 2.0, 0.05) = 0.0; // Keep 0.0 for zero sidereal rotation!

uniform float cloud_cover : hint_range(0.0, 1.0, 0.01) = 0.35;
uniform float cloud_spin_speed : hint_range(-2.0, 2.0, 0.05) = 0.08; // Gentle drifting clouds even when planet doesn't spin!

// 4. 3D LIGHTING & QUANTIZED SHADING MODE
// Updated via GDScript: Vector3(dir_to_sun.x, dir_to_sun.y, 0.25)
uniform vec3 sun_direction = vec3(-1.0, 0.0, 0.25);
uniform int shade_steps : hint_range(2, 8, 1) = 4; // Number of quantized shadow bands (matches your screenshot!)
uniform float night_brightness : hint_range(0.0, 0.5, 0.02) = 0.08; // Keeps night side faintly readable
uniform bool is_sun = false;

// --- 3D Noise for Seamless Top-Down Sphere ---
float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3) + seed * 0.01);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3d(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i + vec3(0,0,0)), hash(i + vec3(1,0,0)), f.x),
		    mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x),
		    mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y),
		f.z
	);
}

float fbm3d(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise3d(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

mat2 rotate2d(float a) {
	return mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
}

void fragment() {
	if (opacity <= 0.001) {
		discard;
	}

	// 1. Lock to pixel grid
	vec2 pixel_coord = floor(UV * pixel_scale);
	vec2 grid_uv = (pixel_coord + 0.5) / pixel_scale;
	vec2 centered = grid_uv - vec2(0.5);
	float dist = length(centered);

	// Discard outside the outer atmosphere ring
	if (dist > atmosphere_radius) {
		discard;
	}

	// 2. Calculate 3D Sphere Normal (looking straight down at the North Pole)
	// Z points straight toward the camera (North Pole), X/Y are the equator plane
	float r_norm = min(dist / surface_radius, 1.0);
	float z = sqrt(max(0.0, 1.0 - r_norm * r_norm));
	vec3 sphere_normal = normalize(vec3(centered / surface_radius, z));

	// 3. Calculate Quantized 3D Lighting
	float light = 1.0;
	if (!is_sun) {
		// Use atmosphere normal if outside surface so the atmosphere rim also gets shaded!
		float atmo_r = min(dist / atmosphere_radius, 1.0);
		vec3 light_normal = normalize(vec3(centered / atmosphere_radius, sqrt(max(0.0, 1.0 - atmo_r * atmo_r))));
		
		float raw_ndotl = dot(light_normal, normalize(sun_direction));
		// Remap from [-1, 1] to [0, 1] with a sharp terminator transition
		float lit_factor = clamp((raw_ndotl + 0.25) / 1.15, 0.0, 1.0);
		
		// Quantise into crisp pixel bands (just like Shading Mode: Quantised in your screenshot!)
		light = floor(lit_factor * float(shade_steps)) / float(shade_steps - 1);
		light = max(light, night_brightness);
	}

	// 4. Render Atmosphere Halo (between surface_radius and atmosphere_radius)
	if (dist > surface_radius) {
		// Fade atmosphere slightly near the outer pixel edge
		float edge_fade = 1.0 - smoothstep(surface_radius, atmosphere_radius, dist);
		vec3 atmo_rgb = mix(shadow_tint.rgb, atmosphere_color.rgb, light);
		COLOR = vec4(atmo_rgb, atmosphere_color.a * (0.4 + 0.6 * edge_fade) * opacity);
	} else {
		// 5. Render 3D Planet Surface (Continents + Drifting Clouds)
		vec3 surf_pos = sphere_normal;
		surf_pos.xy = rotate2d(TIME * planet_spin_speed) * surf_pos.xy;
		
		float elevation = fbm3d(surf_pos * continent_scale);
		vec3 base_rgb = (elevation > (1.0 - land_amount)) ? land_color.rgb : ocean_color.rgb;

		// Drifting top-down clouds
		if (cloud_cover > 0.0) {
			vec3 cloud_pos = sphere_normal;
			cloud_pos.xy = rotate2d(TIME * cloud_spin_speed) * cloud_pos.xy;
			float cloud_noise = fbm3d(cloud_pos * (continent_scale * 1.3) + vec3(5.2));
			if (cloud_noise > (1.0 - cloud_cover)) {
				base_rgb = mix(base_rgb, cloud_color.rgb, 0.85);
			}
		}

		// Apply Quantized Day/Night Shading + Atmosphere Rim Tint
		vec3 shaded_rgb = mix(shadow_tint.rgb, base_rgb, light);
		
		// Subtle inner atmosphere rim highlight around the planet's edge
		float rim = smoothstep(0.65, 1.0, r_norm);
		shaded_rgb = mix(shaded_rgb, atmosphere_color.rgb * light, rim * atmosphere_color.a);

		COLOR = vec4(shaded_rgb, opacity);
	}
}