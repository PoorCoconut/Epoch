shader_type canvas_item;
uniform float pixel_size = 240.0; // Lower = chunkier pixels
void fragment() {
    vec2 grid_uv = floor(UV * pixel_size) / pixel_size;
    COLOR = texture(TEXTURE, grid_uv) * COLOR;
}