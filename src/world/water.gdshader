shader_type canvas_item;
// Moving glints on painted water (Slice 5 chunk 4). They are laid out by the
// place in the world, so they run on over the edges of the tiles.

uniform vec4 glint : source_color = vec4(0.72, 0.86, 0.88, 1.0);
uniform float strength = 0.2;
uniform float speed = 14.0;  // world px per second, eastward

varying vec2 place;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Wide, low ripples: two layers that slide over each other.
	float a = noise((place - vec2(TIME * speed, 0.0)) / vec2(70.0, 12.0));
	float b = noise((place + vec2(-TIME * speed * 0.55, TIME * 3.0)) / vec2(52.0, 9.0) + 40.0);
	float line = smoothstep(0.075, 0.0, abs(a - b)) * smoothstep(0.5, 0.8, a);
	COLOR.rgb = mix(COLOR.rgb, glint.rgb, line * strength);
}
