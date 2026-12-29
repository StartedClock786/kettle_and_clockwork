shader_type canvas_item;
// The Great Falls' rock ([FallsArt]). While it hides a hero up on the next tier,
// only the part up there goes see-through, not the gaol below.

uniform float above = 1.0;      // how much of that part shows
uniform float brim = 0.316;     // where it ends, as a share of the picture

void fragment() {
	COLOR.a *= mix(above, 1.0, smoothstep(brim - 0.05, brim + 0.03, UV.y));
}
