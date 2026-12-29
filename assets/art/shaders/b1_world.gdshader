shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 camera_offset;

// Register the world grid to camera motion. The HUD is drawn afterwards.
void fragment() {
	vec2 cell = vec2(2.0);
	vec2 grid = (floor((FRAGCOORD.xy - camera_offset) / cell) * cell + camera_offset + 0.5) * SCREEN_PIXEL_SIZE;
	COLOR = textureLod(scene, grid, 0.0);
}
