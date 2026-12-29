shader_type canvas_item;
// The Wharf's rivers (Slice 5 chunk 4), drawn in one piece by the place in the
// world: the channel from the great falls, the shallow river and the deep east
// river. Looks only; what can be walked on is the region's Ground.
// All lengths are world px.

uniform sampler2D bed : source_color, repeat_enable, filter_linear;
uniform sampler2D deep : source_color, repeat_enable, filter_linear;
// The painted bank, 2 picture px to a world px, rim at the top.
uniform sampler2D bank : source_color, repeat_enable, filter_linear;
uniform vec2 bank_size = vec2(236.0, 48.0);
uniform float rim = 7.5;                    // where its rim lies, from its top
uniform vec2 bend = vec2(3200.0, 6756.0);   // where the channel turns east
uniform vec2 east = vec2(10816.0, 11520.0); // the east river's two banks
uniform float quay_end = 6440.0;            // the pool passes into the channel from here
uniform vec4 pool = vec4(3200.0, 6470.0, 185.0, 66.0); // under the falls: middle, half axes
uniform float pool_top = 6388.0;            // it ends here, under the rock
uniform float falls_flow = 1.0;             // how much falls into it: 1 running, 0 dry
uniform vec2 arms = vec2(138.0, 30.0);      // the two arms that always run: from the middle, half width
uniform vec4 bridge = vec4(5600.0, 6688.0, 5920.0, 6816.0); // the Stair Bridge: x0 y0 x1 y1
uniform float half_width = 50.0;
// The rings of whoever wades (RiverWakes): x, y, age from 0 to 1, strength.
uniform int ring_count = 0;
uniform vec4 rings[32];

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

float join(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (a - b) / k, 0.0, 1.0);
	return mix(b, a, h) + k * h * (1.0 - h);
}

// How far [p] is from the pool's edge: more than 0 in the pool.
float pooled(vec2 p) {
	vec2 v = p - pool.xy;
	v.y *= v.y < 0.0 ? 0.5 : 1.0;  // it reaches in under the rock
	float k = length(v / pool.zw);
	float far = k > 0.01 ? k * (1.0 - k) / max(length(v / (pool.zw * pool.zw)), 0.0001) : min(pool.z, pool.w);
	return min(far, p.y - pool_top);
}

// (RiverCourse holds the same sums for the code: change both together.)
// How far [p] is from the bank: more than 0 in the water.
float inside(vec2 p) {
	float wild = smoothstep(quay_end - 4.0, quay_end + 70.0, p.y);
	float calm = smoothstep(150.0, 330.0, abs(p.x - 0.5 * (bridge.x + bridge.z)));
	float rough = (noise(p / 62.0) - 0.5) * 30.0 + (noise(p / 23.0 + 9.0) - 0.5) * 5.0;
	float channel = mix(32.0, half_width - 4.0, wild) - abs(p.x - bend.x - wild * 10.0 * sin(p.y / 47.0));
	channel = min(channel, bend.y - p.y) + rough * wild;
	channel = join(channel, pooled(p) + rough * 0.7, 40.0);
	// The shallow river winds, but meets the bridge straight.
	float middle = bend.y + calm * smoothstep(bend.x, bend.x + 300.0, p.x)
		* (17.0 * sin(p.x / 173.0) + 11.0 * sin(p.x / 71.0 + 1.0));
	middle -= (1.0 - calm) * 8.0;
	float river = mix(31.0, half_width, calm) + calm * 9.0 * sin(p.x / 231.0 + 2.0) - length(vec2(min(p.x - bend.x, 0.0), p.y - middle));
	river += rough * (0.35 + 0.65 * calm);
	float sea = min(p.x - east.x - 10.0, east.y - 12.0 - p.x) + rough * 0.8;
	return join(join(channel, river, 34.0), sea, 60.0);
}

// Water seen along one direction of flow: x light lines, y dark lines.
vec2 current(vec2 p, vec2 dir, float t) {
	vec2 q = vec2(dot(p, dir), dot(p, vec2(-dir.y, dir.x)));
	q.y += 5.0 * sin(q.x / 63.0) + 7.0 * noise(q / 80.0);
	float a = noise(vec2(q.x / 74.0 - t * 0.62, q.y / 8.5));
	float b = noise(vec2(q.x / 47.0 - t * 0.9 + 31.0, q.y / 6.0 + 7.0));
	float gate = smoothstep(0.42, 0.66, noise(vec2(q.x / 120.0 - t * 0.35, q.y / 30.0 + 70.0)));
	float light = smoothstep(0.055, 0.015, abs(a - 0.55)) * gate;
	float dark = smoothstep(0.62, 0.74, b) * 0.8;
	return vec2(light, dark);
}

// A painted texture carried along by the water, without stretching.
vec3 carried(sampler2D tex, vec2 p, vec2 dir, float t, float size) {
	float a = fract(t);
	float b = fract(t + 0.5);
	vec3 one = texture(tex, (p - dir * a * 46.0) / size).rgb;
	vec3 two = texture(tex, (p - dir * b * 46.0) / size + 0.37).rgb;
	return mix(one, two, abs(a - 0.5) * 2.0);
}

// The rings at [p]: xy how the water leans there, z how high it stands.
vec3 wake(vec2 p) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < ring_count; i++) {
		vec2 v = p - rings[i].xy;
		v.y *= 1.45;
		float far = length(v);
		float age = rings[i].z;
		float away = far - (5.0 + 33.0 * sqrt(age));
		if (abs(away) > 11.0) {
			continue;
		}
		// A crest with a smaller one behind it, not perfectly round.
		away += 2.4 * (noise(rings[i].xy / 9.0 + v / 14.0) - 0.5);
		float high = exp(-away * away / 3.4) + 0.55 * exp(-(away + 6.5) * (away + 6.5) / 3.0);
		high *= rings[i].w * (1.0 - age) * (1.0 - age * 0.4);
		sum += vec3(v / max(far, 1.0), 1.0) * high;
	}
	return sum;
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// The painted bank, [d] px in from the rim, laid along the shore: along x where
// the shore runs across the screen, along y where it runs up it.
vec4 painted_bank(vec2 p, float d, float across) {
	float v = (d + rim) / bank_size.y;
	// The rim lies still; the foam and what floats sway a little.
	float loose = smoothstep(9.0, 15.0, d);
	v += loose * (1.3 * sin(TIME * 0.9 + p.x / 37.0 + p.y / 29.0)) / bank_size.y;
	v = clamp(v, 0.01, 0.985);
	float sway = loose * 1.2 * sin(TIME * 0.7 + p.x / 23.0 - p.y / 31.0);
	vec4 level = textureLod(bank, vec2((p.x + sway) / bank_size.x, v), 0.0);
	vec4 upright = textureLod(bank, vec2((p.y + sway) / bank_size.x + 0.31, v), 0.0);
	return mix(upright, level, across);
}

void fragment() {
	vec2 p = place;
	float raw = inside(p);
	bool on_bridge = p.x > bridge.x && p.x < bridge.z && p.y > bridge.y && p.y < bridge.w;
	if (raw < -30.0 || on_bridge) {
		discard;
	}
	// The real distance to the shore, and which way it lies.
	vec2 slope = vec2(inside(p + vec2(2.0, 0.0)) - inside(p - vec2(2.0, 0.0)),
		inside(p + vec2(0.0, 2.0)) - inside(p - vec2(0.0, 2.0))) / 4.0;
	float steep = length(slope);
	float d = raw / clamp(steep, 0.75, 1.6);
	vec2 inward = slope / max(steep, 0.001);
	float t = TIME;
	// Everything on and under the water bends with the rings.
	vec3 stir = wake(p);
	p += clamp(stir.xy, -1.5, 1.5) * 5.0;
	float sea = smoothstep(east.x - 70.0, east.x + 110.0, p.x);
	float level = smoothstep(bend.x - 10.0, bend.x + 90.0, p.x) * smoothstep(bend.y - 110.0, bend.y - 40.0, p.y);
	level *= 1.0 - smoothstep(east.x - 30.0, east.x + 120.0, p.x);

	// Open water. The wide east river rolls slowly, its swells across the screen.
	vec2 swell = current(vec2(p.x, p.y * 1.1 - t * 9.0) * 0.72, vec2(1.0, 0.0), t * 0.12) * vec2(0.62, 0.55);
	vec2 cur = mix(current(p, vec2(0.0, 1.0), t), current(p, vec2(1.0, 0.0), t), level);
	cur = mix(cur, swell, sea);
	vec2 dir = normalize(mix(vec2(0.0, 1.0), vec2(1.0, 0.0), level) + 0.001);
	float depth = mix(smoothstep(10.0, 60.0, d) * 0.6, smoothstep(10.0, 130.0, d), sea);
	depth = clamp(depth + (noise(p / 46.0 + 20.0) - 0.5) * 0.22, 0.0, 1.0);
	vec2 shake = vec2(noise(p / 15.0 + t * 0.5), noise(p / 15.0 - t * 0.4 + 60.0)) - 0.5;
	vec3 ground = texture(bed, (p + shake * 5.0) / vec2(256.0, 128.0)).rgb * vec3(0.62, 0.86, 0.82);
	vec3 water = carried(deep, p + shake * 3.0, dir, t * 0.22, 128.0);
	water = mix(vec3(0.075, 0.165, 0.18), water * vec3(0.85, 1.05, 1.05), 0.6);
	// What has just come down the falls is clear, cold and full of air: the pool
	// has the falls' colour, and the river takes it over little by little.
	float in_pool = smoothstep(-6.0, 10.0, pooled(p));
	float fresh = (1.0 - smoothstep(bend.x + 60.0, bend.x + 620.0, p.x + 90.0 * (noise(p / 70.0) - 0.5)))
		* (1.0 - 0.45 * smoothstep(quay_end + 100.0, bend.y, p.y));
	float grey = dot(water, vec3(0.3, 0.6, 0.1));
	water = mix(water, vec3(0.11, 0.245, 0.25) * (0.45 + 3.6 * grey), fresh * 0.85);
	depth = max(depth, in_pool * smoothstep(4.0, 26.0, pooled(p)));
	ground = mix(ground, ground * vec3(0.72, 1.12, 1.18), fresh * 0.6);
	vec3 c = mix(ground, water, 0.38 + 0.6 * depth);
	cur *= 1.0 - 0.8 * in_pool;  // still water
	c = mix(c, c * 0.72, cur.y * (0.25 + 0.5 * depth));
	c = mix(c, vec3(0.48, 0.66, 0.66), cur.x * (0.30 + 0.16 * depth));
	if (in_pool > 0.0) {
		// Foam drifts away from the foot of the falls and thins out; without the
		// middle only the two arms stir the pool.
		vec2 from_falls = vec2(max(abs(p.x - pool.x) - 104.0, 0.0), max(p.y - 6452.0, 0.0) * 1.5);
		vec2 from_arms = vec2(max(abs(abs(p.x - pool.x) - arms.x) - arms.y, 0.0), max(p.y - 6452.0, 0.0) * 1.5);
		float near_falls = exp(-length(from_falls) / 30.0) * falls_flow;
		float near_spring = exp(-length(from_arms) / 24.0);
		float near = clamp(near_falls + near_spring, 0.0, 1.0);
		vec2 q = vec2(p.x + 4.0 * sin(p.y / 11.0 + t * 0.6), (p.y - t * 11.0) * 1.7);
		float web = abs(noise(q / 15.0) + 0.5 * noise(q / 7.0 + 30.0) - 0.75);
		float foam = smoothstep(0.05 + 0.34 * near, 0.0, web) * smoothstep(0.12, 0.6, near);
		// Farther out only flecks of it.
		float fleck = smoothstep(0.66, 0.86, noise(vec2(p.x / 6.0 + 2.0 * sin(p.y / 9.0), (p.y - t * 7.0) / 2.2)));
		foam = max(foam, 0.5 * falls_flow * fleck * smoothstep(0.45, 0.65, noise((p - vec2(0.0, t * 7.0)) / 26.0)));
		c = mix(c, vec3(0.60, 0.73, 0.69), foam * in_pool * 0.8);
		// Slow ripples from both.
		float r = length(from_arms);
		float ripple = sin(r / 3.2 - t * 3.0) * exp(-r / 34.0);
		c += vec3(0.06, 0.085, 0.08) * ripple * in_pool;
	}
	// The rings catch the light from the upper left; their far side is dark.
	float lit = dot(stir.xy, vec2(-0.6, -0.8));
	c = mix(c, vec3(0.62, 0.78, 0.76), clamp(stir.z * 0.44 + lit * 0.26, 0.0, 0.7));
	c *= 1.0 - clamp(-lit * 0.3, 0.0, 0.38);
	if (p.y > bridge.y && p.y < bridge.w && p.x >= bridge.z) {
		c *= mix(0.45, 1.0, smoothstep(6.0, 26.0, p.x - bridge.z));
	}
	vec4 col = vec4(c, 1.0);

	{
		float across = smoothstep(0.42, 0.72, abs(inward.y));
		vec4 b = painted_bank(p, d, across);
		b.rgb = mix(b.rgb, vec3(0.62, 0.78, 0.76), clamp(stir.z * 0.3, 0.0, 0.45) * smoothstep(9.0, 14.0, d));
		// The earth edge takes the mud's colour; it is darker on the near bank,
		// which turns away from the light.
		float edge = 1.0 - smoothstep(8.0, 11.0, d);
		b.rgb = mix(b.rgb, b.rgb * vec3(1.12, 0.98, 0.86), edge);
		b.rgb *= mix(1.0, 0.74, edge * smoothstep(0.2, -0.6, inward.y));
		// It gives way to the open water.
		float gone = smoothstep(20.0, 33.0, d + (noise(p / 19.0 + 33.0) - 0.5) * 9.0);
		// Midway between two banks "along the shore" means nothing: no smears.
		gone = max(gone, smoothstep(0.85, 0.5, steep) * smoothstep(9.0, 16.0, d));
		gone = max(gone, smoothstep(19.0, 29.0, raw));
		gone = max(gone, (1.0 - abs(across * 2.0 - 1.0)) * smoothstep(13.0, 19.0, d));
		col = mix(vec4(b.rgb, 1.0), col, gone);
		if (d < 4.0) {
			// Outside the rim: the trodden, damp ground.
			float damp = smoothstep(-15.0 + 7.0 * noise(p / 13.0), 0.0, d) * 0.5;
			col = mix(vec4(0.10, 0.075, 0.055, damp), vec4(b.rgb, 1.0), b.a * step(-rim, d));
		}
	}
	COLOR = col;
}
