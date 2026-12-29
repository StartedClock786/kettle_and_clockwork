shader_type canvas_item;
// The boulder that parts the river over the Great Falls (FallsArt): its foot is
// under water, with white water along the line. Looks only.

uniform float under = 0.0;      // this share of its height is under water
uniform vec2 size = vec2(150.0, 100.0);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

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

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = UV * size;
	// The river comes from above and piles up at the sides: the line hangs.
	float bow = 1.0 - pow(abs(UV.x - 0.5) * 2.0, 2.0);
	float line = size.y * (1.0 - under) + (bow * 9.0 + 4.0 * noise(vec2(p.x / 8.0, TIME * 1.3))
		- 6.0) * smoothstep(0.0, 0.15, under);
	float below = p.y - line;
	float wet = smoothstep(-16.0, 0.0, below) * smoothstep(0.0, 0.1, under);
	c.rgb *= 1.0 - 0.45 * wet;
	float foam = smoothstep(3.5, 0.5, abs(below)) * smoothstep(0.2, 0.55, noise(vec2(p.x / 5.0, p.y / 4.0 - TIME * 1.8)))
		* smoothstep(0.0, 0.1, under);
	c.rgb = mix(c.rgb, vec3(0.62, 0.74, 0.70), 0.85 * foam);
	c.a *= mix(1.0, smoothstep(3.0, 0.0, below), step(0.001, under));
	COLOR = c * tint;
}
