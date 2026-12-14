shader_type canvas_item;
render_mode unshaded;

// Match this to the ColorRect's pixel dimensions (e.g., 340.0 for a 340x340 rect)
uniform float pixel_scale = 340.0;
// Radius in pixels! (e.g., 112.0 for PlayerPlanet, 156.0 for OuterShield)
uniform float ring_radius_px = 112.0;
uniform float line_thickness_px = 1.0;
uniform vec4 ring_color : source_color = vec4(0.75, 0.85, 0.95, 0.25);

uniform bool dashed = true;
uniform float dash_count = 48.0;

// Positive = clockwise, Negative = counter-clockwise, 0.0 = static
uniform float rotation_speed : hint_range(-10.0, 10.0) = 0.5;
// Optional manual offset if you want GDScript to drive the exact angle directly
uniform float angle_offset = 0.0;

void fragment() {
	vec2 pixel_coord = floor(UV * pixel_scale);
	vec2 centered_px = pixel_coord - vec2(pixel_scale * 0.5) + vec2(0.5);
	float dist_px = length(centered_px);

	// Draw a crisp 1-pixel ring at exact pixel radius
	float half_thick = line_thickness_px * 0.5;
	if (abs(dist_px - ring_radius_px) > half_thick) {
		discard;
	}

	if (dashed) {
		// Subtracting (TIME * rotation_speed + angle_offset) spins the dashes smoothly
		float angle = atan(centered_px.y, centered_px.x) - (TIME * rotation_speed) - angle_offset;
		if (sin(angle * dash_count) < 0.0) {
			discard;
		}
	}

	COLOR = ring_color;
}