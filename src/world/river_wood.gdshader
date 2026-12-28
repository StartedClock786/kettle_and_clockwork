shader_type canvas_item;
// Floating wood: hidden under the Stair Bridge and past the end of the river.

uniform vec4 bridge = vec4(5600.0, 6688.0, 5920.0, 6816.0); // as in river.gdshader
uniform float river_end = 8096.0;

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	if ((place.x > bridge.x && place.x < bridge.z && place.y > bridge.y && place.y < bridge.w)
			|| place.y > river_end) {
		discard;
	}
	// The bridge's shadow on its east side.
	if (place.y > bridge.y && place.y < bridge.w && place.x >= bridge.z) {
		COLOR.rgb *= mix(0.45, 1.0, smoothstep(6.0, 26.0, place.x - bridge.z));
	}
}
