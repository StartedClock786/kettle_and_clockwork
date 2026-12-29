shader_type canvas_item;
// A thin painted waterfall that stands still as a picture but runs: light moves
// down it and its foot splashes ([WallFall], the Great Falls' trickles).

uniform vec2 size = vec2(32.0, 204.0);  // the whole picture, in world px
uniform float rush = 1.0;                // 1 falling, less for a flat stream
uniform float splash = 14.0;            // how high its foot is, in world px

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
	vec2 p = UV * size;
	float t = TIME;
	float foot = smoothstep(size.y - splash - 3.0, size.y - splash + 3.0, p.y);
	vec2 q = p;
	q.x += (1.0 - foot) * 1.3 * (noise(vec2(p.x / 60.0, p.y / 15.0 - t * 6.0)) - 0.5);
	q += foot * 4.5 * (vec2(noise(p / 3.5 + vec2(0.0, t * 6.0)), noise(p / 3.5 + vec2(40.0, t * 7.0))) - 0.5);
	vec4 c = texture(TEXTURE, clamp(q / size, 0.002, 0.998));
	// Flat water bends and shows few, long lights that drift with it.
	float bend = (1.0 - rush) * 9.0 * noise(vec2(p.x / 30.0, p.y / 26.0 - t * 0.7));
	float run = noise(vec2((p.x + bend) / mix(5.0, 2.2, rush), p.y / mix(34.0, 15.0, rush) - t * mix(1.1, 6.5, rush)));
	c.rgb += (1.0 - foot) * mix(0.42, 1.0, rush) * (0.22 * smoothstep(0.6, 0.85, run) - 0.07 * smoothstep(0.4, 0.15, run));
	COLOR = c * tint;
}
