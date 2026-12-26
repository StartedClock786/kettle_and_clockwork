shader_type canvas_item;
// Mixes a sprite toward one colour (Slice 5 plan section 3 item 6). Used for
// the red wind-up: multiplying a dark sprite by red would hide the warning.

uniform vec4 flash_color : source_color = vec4(1.0, 0.1, 0.1, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash_amount);
}
