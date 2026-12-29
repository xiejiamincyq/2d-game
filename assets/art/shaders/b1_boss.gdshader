shader_type canvas_item;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
instance uniform float part_angle = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	if (part_angle != 0.0) {
		// Sample a single texel for each 4x4 block, including rotated limbs.
		vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE) + vec2(0.5) - 0.5 / TEXTURE_PIXEL_SIZE;
		float c = cos(part_angle);
		float s = sin(part_angle);
		vec2 source = mat2(vec2(c, -s), vec2(s, c)) * cell;
		COLOR = texture(TEXTURE, source * TEXTURE_PIXEL_SIZE + vec2(0.5)) * tint;
	}
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash_amount * COLOR.a);
}
