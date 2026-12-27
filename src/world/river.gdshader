shader_type canvas_item;
// The Wharf's rivers (Slice 5 chunk 4), drawn in one piece by the place in the
// world: the channel from the great falls, the shallow river and the deep east
// river. Looks only; what can be walked on is the region's Ground.
// All lengths are world px.

uniform sampler2D bed : source_color, repeat_enable, filter_linear;
uniform sampler2D deep : source_color, repeat_enable, filter_linear;
uniform vec2 bend = vec2(3200.0, 6756.0);   // where the channel turns east
uniform vec2 east = vec2(10816.0, 11520.0); // the east river's two banks
uniform float quay_end = 6560.0;            // the channel is cut through the quay above this
uniform vec4 bridge = vec4(5600.0, 6688.0, 5920.0, 6816.0); // the Stair Bridge: x0 y0 x1 y1
uniform float half_width = 50.0;
uniform float lip = 13.0;                   // how high the bank stands over the water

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

// How far [p] is from the bank: more than 0 in the water.
float inside(vec2 p) {
	float wild = smoothstep(quay_end - 4.0, quay_end + 70.0, p.y);
	float calm = smoothstep(150.0, 330.0, abs(p.x - 0.5 * (bridge.x + bridge.z)));
	float rough = (noise(p / 58.0) - 0.5) * 30.0 + (noise(p / 17.0 + 9.0) - 0.5) * 9.0;
	// The channel: straight through the quay, then free.
	float channel = mix(32.0, half_width - 4.0, wild) - abs(p.x - bend.x - wild * 10.0 * sin(p.y / 47.0));
	channel = min(channel, bend.y - p.y) + rough * wild;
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

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = place;
	float in_quay = 1.0 - step(quay_end, p.y);
	bool on_quay = p.y < quay_end && p.x < east.x;
	float d = inside(p);
	vec4 col = vec4(0.0);
	bool on_bridge = p.x > bridge.x && p.x < bridge.z && p.y > bridge.y && p.y < bridge.w;
	if (d < -22.0 || on_bridge || (on_quay && d < 0.0)) {
		discard;
	}
	float grain = noise(p / 5.0);
	if (d <= 0.0) {
		// The wet, trodden shore.
		float wet = smoothstep(-22.0 + 9.0 * noise(p / 13.0), -2.0, d);
		col = vec4(vec3(0.105, 0.082, 0.062) * (0.85 + 0.3 * grain), wet * 0.72);
		// The lip catches the light where it faces up and left.
		float top = smoothstep(4.5, 1.0, -d) * step(0.0, inside(p + vec2(3.0, 6.0)));
		col = mix(col, vec4(0.44, 0.34, 0.24, 1.0), top * (0.35 + 0.35 * grain));
	} else {
		float above = inside(p - vec2(0.0, lip));
		if (above < 0.0) {
			// The far bank's face: earth, or the quay's timber.
			float down = clamp(d / lip, 0.0, 1.0);
			vec3 earth = mix(vec3(0.27, 0.195, 0.135), vec3(0.085, 0.065, 0.055), smoothstep(0.1, 0.95, down));
			earth *= 0.72 + 0.55 * noise(vec2(p.x / 7.0, p.y / 16.0));
			earth = mix(earth, vec3(0.30, 0.29, 0.26), smoothstep(0.74, 0.8, noise(p / 8.0 + 50.0)) * 0.7);
			col = vec4(earth, 1.0);
		} else {
			float t = TIME;
			float sea = smoothstep(east.x - 70.0, east.x + 110.0, p.x);
			float level = smoothstep(bend.x - 10.0, bend.x + 90.0, p.x) * smoothstep(bend.y - 110.0, bend.y - 40.0, p.y);
			level *= 1.0 - smoothstep(east.x - 30.0, east.x + 120.0, p.x);
			// The wide east river rolls slowly, its swells lying across the screen.
			vec2 swell = current(vec2(p.x, p.y * 1.1 - t * 9.0) * 0.72, vec2(1.0, 0.0), t * 0.12) * vec2(0.62, 0.55);
			vec2 cur = mix(current(p, vec2(0.0, 1.0), t), current(p, vec2(1.0, 0.0), t), level);
			cur = mix(cur, swell, sea);
			vec2 dir = normalize(mix(vec2(0.0, 1.0), vec2(1.0, 0.0), level) + 0.001);
			// Deeper toward the middle; the shallow river keeps its bed in sight.
			float shore = min(d, above);
			float depth = mix(smoothstep(0.0, 52.0, shore) * 0.5, smoothstep(0.0, 120.0, shore), sea);
			depth = clamp(depth + (noise(p / 46.0 + 20.0) - 0.5) * 0.22 * smoothstep(4.0, 30.0, shore), 0.0, 1.0);
			vec2 shake = vec2(noise(p / 15.0 + t * 0.5), noise(p / 15.0 - t * 0.4 + 60.0)) - 0.5;
			vec3 ground = texture(bed, (p + shake * 5.0) / vec2(256.0, 128.0)).rgb * vec3(0.82, 1.02, 0.98);
			vec3 water = carried(deep, p + shake * 3.0, dir, t * 0.22, 128.0);
			water = mix(vec3(0.085, 0.205, 0.225), water * vec3(0.95, 1.2, 1.2), 0.62);
			vec3 c = mix(ground, water, 0.24 + 0.72 * depth);
			c = mix(c, c * 0.72, cur.y * (0.25 + 0.5 * depth));
			c = mix(c, vec3(0.50, 0.67, 0.67), cur.x * (0.30 + 0.16 * depth));
			// The bank's shadow, and the bridge's, which falls to the right.
			c *= mix(0.52, 1.0, smoothstep(0.0, 13.0, above));
			if (p.y > bridge.y && p.y < bridge.w && p.x >= bridge.z) {
				c *= mix(0.45, 1.0, smoothstep(6.0, 26.0, p.x - bridge.z));
			}
			// Foam: a broken line that breathes, and torn flecks further out.
			float breath = 1.6 * sin(t * 0.9 + noise(p / 70.0) * 12.0);
			float edge = min(above, d * 1.05) + breath + (noise(p / 9.0) - 0.5) * 7.0;
			float torn = smoothstep(0.34, 0.58, noise(p / 27.0 + vec2(-t * 0.12, 3.0) * 1.0));
			float foam = smoothstep(5.2, 3.6, edge) * smoothstep(0.2, 1.2, edge) * torn;
			float far = edge - 11.0 - 6.0 * noise(p / 40.0);
			foam = max(foam, smoothstep(1.7, 0.6, abs(far)) * smoothstep(0.56, 0.72, noise(p / 22.0 + 15.0 - t * 0.1)) * 0.55);
			c = mix(c, vec3(0.74, 0.80, 0.76), foam * 0.74);
			col = vec4(c, 1.0);
		}
		if (on_quay && d < 5.0) {
			// Timber lining along the cut.
			col = vec4(vec3(0.17, 0.125, 0.09) * (0.7 + 0.5 * noise(vec2(p.x / 3.0, p.y / 40.0))) * mix(0.6, 1.0, step(2.5, d)), 1.0);
		}
	}
	COLOR = col;
}
