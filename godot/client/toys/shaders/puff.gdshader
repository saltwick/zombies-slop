shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
// A stream of lumps, see client/toys/puff_mesh.gd. CUSTOM0 = (place in the queue, three random numbers).
// from = nozzle, way = to the end of the stream now, late = the same a moment ago: the far part follows late, so a stream bends when it turns.
// born / cut = when the tap opened and closed, now = the same clock. A lump lives `life` seconds.
// shape = radius at the nozzle, radius at the end, seconds of life, how much it rises (below 0: falls)
uniform vec3 low : source_color;
uniform vec3 high : source_color;
uniform vec4 smoky : source_color = vec4(0.0);   // colour of the last third, a = how much
uniform float strength = 0.6;
uniform float glow = 0.0;                        // fire: the lit side burns through to white near the nozzle
instance uniform vec3 from;
instance uniform vec3 way;
instance uniform vec3 late;
instance uniform vec4 shape = vec4(0.05, 0.5, 0.4, 0.5);
instance uniform float born = -1.0;
instance uniform float cut = -1.0;
instance uniform float now = 0.0;
instance uniform float spread = 1.0;
varying vec2 sheet;
varying float v_k;
varying float v_rnd;
void vertex() {
	bool skin = CUSTOM0.y < 0.0;
	float life = shape.z * (skin ? 1.0 : 0.85 + 0.3 * CUSTOM0.y);
	float k = skin ? CUSTOM0.x : fract(now / life + CUSTOM0.x);
	if (skin) {
		float head = clamp((now - born) / life, 0.0, 1.0);
		k = mix(clamp((now - cut) / life, 0.0, head), head, k);
	}
	float left_at = now - k * life;              // when this lump came out of the nozzle
	float alive = step(born, left_at) * step(left_at, cut);
	vec3 dir = mix(way, late, k * k);
	float far = length(dir);
	vec3 d = dir / max(far, 0.001);
	vec3 s = normalize(cross(d, vec3(0.01, 1.0, 0.02)));
	vec3 u = cross(s, d);
	float a = CUSTOM0.z * 6.2831 + k * 5.0;
	float r = mix(shape.x, shape.y, pow(k, 0.8));
	vec3 at = from + dir * (1.0 - (1.0 - k) * (1.0 - k * 0.35)) + (s * cos(a) + u * sin(a)) * r * sqrt(CUSTOM0.w) * 0.8 * spread + vec3(0.0, shape.w * k * k, 0.0);
	float size = r * (0.45 + 0.4 * CUSTOM0.y) * smoothstep(0.0, 0.08, k) * smoothstep(1.0, 0.6, k) * alive;
	sheet = vec2(0.0);
	v_k = k;
	v_rnd = CUSTOM0.y;
	vec3 lump = VERTEX * (1.0 + 0.2 * sin(VERTEX.yzx * 4.0 + now * 9.0 + CUSTOM0.w * 20.0));
	if (skin) {
		float flow = k * 27.0 - now * 13.0;
		float wave = sin(flow + 3.0 * CUSTOM0.z) * 0.08 + sin(flow * 0.68) * 0.1;
		lump = s * VERTEX.x + u * VERTEX.y;
		// The hose stays full all the way to the splash, even when seen end on.
		if (glow > 0.0) {
			size = r * (0.76 + wave) * (1.0 - smoothstep(0.71, 1.0, k));
		} else {
			size = r * (0.86 + wave * 0.4) * (1.0 - smoothstep(0.92, 1.0, k));
		}
		v_rnd = -1.0 + wave;
	} else if (glow > 0.0) {
		// A soft fringe around the flame with a longer streak along its path.
		sheet = VERTEX.xy;
		vec3 side = cross(INV_VIEW_MATRIX[2].xyz, d);
		vec3 across = length(side) < 0.001 ? INV_VIEW_MATRIX[0].xyz : normalize(side);
		lump = across * sheet.x + cross(INV_VIEW_MATRIX[2].xyz, across) * sheet.y + d * sheet.y;
		size *= 1.9;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + lump * size, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * lump);
}
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float core = smoothstep(0.35, 0.75, face - v_k * 0.55 + v_rnd * 0.2);   // two flat tones, painted, not foggy
	vec3 c = mix(low, high, core);
	c = mix(c, smoky.rgb, smoky.a * smoothstep(0.55, 0.9, v_k));
	bool skin = v_rnd < 0.0;
	if (skin) {
		core = smoothstep(0.06, 0.72, face + 0.3 - v_k * 0.68 + v_rnd + 1.0);
		c = mix(low, high, core);
		c += glow * vec3(0.55, 0.39, 0.34) * core * (1.0 - smoothstep(0.02, 0.3, v_k));
	} else if (glow > 0.0) {
		float mist = max(0.0, 1.0 - dot(sheet, sheet));
		face = mist * mist;
		core = face * (1.0 - v_k);
		c = mix(low, high, core);
	}
	ALBEDO = c * (1.15 - 0.3 * v_k) * (1.0 + glow * (0.35 + core) * (1.0 - v_k * 0.8));
	float opacity = skin ? 0.96 * smoothstep(0.0, 0.46 + 0.28 * glow, face) : strength * smoothstep(0.0, 0.3 + glow * 0.7, face);
	opacity *= 1.0 - 0.75 * smoothstep(0.55, 1.0, v_k);
	if (skin && glow == 0.0) {
		opacity = 0.94;
	}
	ALPHA = opacity * smoothstep(0.35, 1.1, length(VERTEX));
}
