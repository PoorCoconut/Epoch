shader_type canvas_item;
render_mode unshaded;

// Match this to your ColorRect size (e.g., 360.0 for a 360x360 rect)
uniform float pixel_scale = 360.0;
uniform vec4 gear_color : source_color = vec4(0.55, 0.48, 0.38, 0.22); // Subtle antique brass!

// Ring & Gear Radii (in pixels from center)
uniform float inner_radius_px = 45.0;
uniform float outer_radius_px = 155.0;
uniform float border_thickness_px = 1.5; // Keep thin (1.0 - 2.0) so it doesn't clutter!

// Spokes & Teeth
uniform float spoke_count = 12.0;
uniform float spoke_width_px = 1.5;
uniform float tooth_count = 48.0;
uniform float tooth_height_px = 4.0;
uniform float rotation_speed = 0.05;

void fragment() {
	vec2 pixel_coord = floor(UV * pixel_scale);
	vec2 centered = pixel_coord - vec2(pixel_scale * 0.5) + vec2(0.5);
	float dist = length(centered);
	float angle = atan(centered.y, centered.x) - (TIME * rotation_speed);

	// 1. Gear teeth along the outer edge
	float tooth_wave = step(0.0, sin(angle * tooth_count));
	float current_outer = outer_radius_px + (tooth_wave * tooth_height_px);

	// 2. Thin outer & inner rim borders
	bool on_outer_rim = abs(dist - current_outer) <= (border_thickness_px * 0.5);
	bool on_inner_rim = abs(dist - inner_radius_px) <= (border_thickness_px * 0.5);

	// 3. Thin radial spokes between inner and outer rims
	float spoke_angle = mod(angle + (3.14159 / spoke_count), 6.28318 / spoke_count) - (3.14159 / spoke_count);
	float arc_dist_px = abs(spoke_angle) * dist;
	bool on_spoke = (dist > inner_radius_px && dist < outer_radius_px) && (arc_dist_px <= spoke_width_px * 0.5);

	if (!on_outer_rim && !on_inner_rim && !on_spoke) {
		discard;
	}

	COLOR = gear_color;
}