shader_type canvas_item;
render_mode unshaded;

uniform float pixel_scale = 180.0; // Match your ColorRect size!
uniform vec4 gear_color : source_color = vec4(0.62, 0.52, 0.36, 0.35);
uniform vec4 inner_rim_color : source_color = vec4(0.42, 0.34, 0.22, 0.35);

uniform float hub_radius_px = 18.0;     // Inner central hole
uniform float body_radius_px = 42.0;    // Main solid gear disc radius
uniform float tooth_height_px = 6.0;    // Length of the gear teeth
uniform float tooth_count = 16.0;
uniform float hole_count = 6.0;         // Circular cutouts inside the gear body
uniform float hole_radius_px = 5.5;
uniform float rotation_speed = 0.2;

void fragment() {
	vec2 pixel_coord = floor(UV * pixel_scale);
	vec2 centered = pixel_coord - vec2(pixel_scale * 0.5) + vec2(0.5);
	float dist = length(centered);
	float angle = atan(centered.y, centered.x) - (TIME * rotation_speed);

	// 1. Tapered Trapezoidal Gear Teeth
	float sector = 6.283185 / tooth_count;
	float local_a = abs(mod(angle + sector * 0.5, sector) - sector * 0.5);
	// Taper the tooth width as it extends outward
	float tooth_mask = smoothstep(sector * 0.32, sector * 0.18, local_a);
	float max_r = body_radius_px + (tooth_mask * tooth_height_px);

	// Discard outside teeth or inside center axle hole
	if (dist > max_r || dist < hub_radius_px) {
		discard;
	}

	// 2. Circular Watchmaker Cutout Holes around the middle ring
	float mid_r = (hub_radius_px + body_radius_px) * 0.52;
	if (hole_count > 0.0) {
		float h_sector = 6.283185 / hole_count;
		float h_angle = mod(angle + h_sector * 0.5, h_sector) - h_sector * 0.5;
		vec2 hole_center = vec2(cos(h_angle), sin(h_angle)) * mid_r;
		vec2 local_pos = vec2(cos(h_angle), sin(h_angle)) * dist;
		if (length(local_pos - hole_center) < hole_radius_px) {
			discard;
		}
	}

	// 3. Subtle stepped bevel shading near edges
	bool is_edge = (dist < hub_radius_px + 2.0) || (dist > body_radius_px - 1.5 && dist <= body_radius_px);
	COLOR = is_edge ? inner_rim_color : gear_color;
}