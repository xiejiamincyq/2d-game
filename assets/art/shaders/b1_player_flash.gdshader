shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Preserve ink borders against bright effects.
	float ink = step(0.20, max(COLOR.r, max(COLOR.b, COLOR.g)));
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.97, 0.89), flash * ink);
}
