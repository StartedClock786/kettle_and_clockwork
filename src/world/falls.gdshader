shader_type canvas_item;
// The Great Falls' water (Slice 5 chunk 5): the painted curtain, running, with
// ragged sides, and its foam (FallsCurtain). Looks only. TEXTURE is the sheet
// that repeats from top to bottom, or the foam. Lengths are world px from the
// picture's upper left corner.

uniform sampler2D lip : source_color, filter_linear;    // the edge it comes over
uniform bool foam = false;
uniform vec2 size = vec2(224.0, 222.0);
uniform vec2 sheet = vec2(224.0, 87.5);
uniform float lip_height = 58.5;
uniform float left = 0.0;       // dry up to here: the ledge
uniform float flow = 1.0;       // 1 running, 0 dry
uniform float speed = 125.0;
// One arm of the river beside the cell: -1 the left, 1 the right, 0 all of it.
uniform float arm = 0.0;
uniform float push = 25.0;      // how far the rock over the cell pushes an arm aside
uniform float share = 1.0;      // how much of the foam's picture it shows
uniform float above = 1.0;      // how much shows of the part over [brim]
uniform float brim = 0.0;
// Someone behind the water, seen as a dark shape: his picture, and where it is.
uniform sampler2D someone : filter_linear;
uniform vec4 someone_at = vec4(0.0, 0.0, 1.0, 1.0);
uniform float someone_dark = 0.0;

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

// Less water: the curtain parts into strands, then they go one by one.
float strands(float x) {
	float n = 0.62 * noise(vec2(x / 17.0, 3.0)) + 0.38 * noise(vec2(x / 6.0, 40.0));
	float soft = foam ? 0.2 : 0.07;
	return smoothstep(n - soft, n + soft, flow * (1.0 + 4.0 * soft) - 2.0 * soft);
}

void fragment() {
	vec2 p = UV * size;
	float t = TIME;
	float side = min(p.x - left, size.x - p.x);
	// Where this part lies in the whole painted sheet.
	float from = arm > 0.0 ? sheet.x - size.x : 0.0;
	if (arm != 0.0 && !foam) {
		// Together at the brink, the rock over the cell pushes it aside.
		float inner = arm > 0.0 ? p.x : size.x - p.x;
		side = min(side, inner - push * smoothstep(16.0, 74.0, p.y + 7.0 * noise(vec2(p.y / 12.0, arm * 9.0))));
	}
	vec4 c;
	if (foam) {
		// It boils: every part of the painting stirs on its own, more in the billows.
		vec2 stir = vec2(noise(vec2(p.x / 13.0, p.y / 13.0 - t * 1.7)),
			noise(vec2(p.x / 13.0 + 50.0, p.y / 13.0 - t * 2.1))) - 0.5;
		float swell = sin(t * 3.1 + 6.0 * noise(vec2(p.x / 26.0, 9.0)));
		vec2 q = p + stir * 6.0 + vec2(0.0, swell * 1.6);
		vec2 uv = clamp(q / size, 0.004, 0.996);
		uv.x = arm == 0.0 ? uv.x : (arm > 0.0 ? 1.0 - share : 0.0) + uv.x * share;
		c = texture(TEXTURE, uv);
		// Its falling part is the curtain's; its lower edge runs out into the basin.
		c.a *= smoothstep(2.0, 18.0, p.y);
		c.a *= smoothstep(0.0, 9.0, size.y - p.y - 7.0 * noise(vec2(p.x / 11.0, t * 0.8)));
		c.a *= smoothstep(0.0, 5.0, side - 5.0 * noise(vec2(p.y / 6.0, t * 1.3)));
		if (arm != 0.0) {
			// An arm's foam runs out toward the pool's middle.
			float in_side = arm > 0.0 ? p.x : size.x - p.x;
			c.a *= smoothstep(4.0, 22.0, in_side + 16.0 * (noise(vec2(p.y / 5.0, t * 0.9)) - 0.5));
		}
	} else {
		// Two runs of the same water at different speeds, so no pattern is seen
		// coming round again.
		float v = p.y + 4.0 * noise(vec2(p.x / 21.0, p.y / 60.0 - t));
		vec3 one = texture(TEXTURE, vec2((p.x + from) / sheet.x, fract((v - t * speed) / sheet.y))).rgb;
		vec3 two = texture(TEXTURE, vec2(fract(1.37 - (p.x + from) / sheet.x), fract((v - t * speed * 1.27) / sheet.y))).rgb;
		vec3 rgb = mix(one, max(one, two), 0.55);
		// Over the edge the painting stays, and only shivers.
		vec2 q = vec2(p.x + from + 1.2 * (noise(vec2(p.x / 7.0, p.y / 16.0 - t * 4.0)) - 0.5),
			p.y + 2.4 * (noise(vec2(p.x / 9.0, p.y / 22.0 - t * 3.0)) - 0.5));
		vec4 edge = texture(lip, clamp(q / vec2(sheet.x, lip_height), 0.003, 0.997));
		edge.rgb += 0.10 * smoothstep(0.62, 0.8, noise(vec2(p.x / 3.5, p.y / 24.0 - t * 3.6)));
		float over = smoothstep(lip_height * 0.62, lip_height * 0.98, p.y);
		float light = dot(rgb, vec3(0.3, 0.6, 0.1));
		c = mix(edge, vec4(rgb, mix(0.84, 0.98, smoothstep(0.15, 0.45, light))), over);
		vec2 s = (p + 3.0 * (vec2(noise(p / 9.0 - vec2(0.0, t * 5.0)), 0.0) - 0.5) - someone_at.xy) / someone_at.zw;
		if (someone_dark > 0.0 && s.x > 0.0 && s.x < 1.0 && s.y > 0.0 && s.y < 1.0) {
			c.rgb *= 1.0 - someone_dark * texture(someone, s).a;
		}
		c.a *= smoothstep(-0.5, 1.5, side - 5.5 * noise(vec2(p.y / 13.0 - t * 5.0, step(size.x * 0.5, p.x) * 20.0)));
	}
	c.a *= strands(p.x) * mix(above, 1.0, smoothstep(brim - 8.0, brim + 4.0, p.y));
	if (!foam) {
		c.a *= smoothstep(0.0, 11.0, p.y + 4.0 * noise(vec2(p.x / 9.0, t)) - 2.0);
	}
	COLOR = c * tint;
}
