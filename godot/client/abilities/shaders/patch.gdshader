shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_front, shadows_disabled;
// All patches on the floor in one draw call. A patch knows its neighbours of the same kind: their shapes melt into one, and every bit of floor
// is painted by exactly one of them (the nearest), so nothing shows twice however many overlap.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "ground.gdshaderinc"
#include "patch_rows.gdshaderinc"
#include "vfx.gdshaderinc"
uniform float water_level = 0.0;                   // 1 = these lie on a pool: a flat plane instead of whatever is solid
uniform vec3 owners[8] : source_color;
varying flat int slot;

void vertex() {
	slot = int(INSTANCE_CUSTOM.x + 0.5);
}

float body(vec2 q, vec2 half_) {
	float l = dot(half_, half_);
	return length(q - half_ * (l > 0.0001 ? clamp(dot(q, half_) / l, -1.0, 1.0) : 0.0));
}
float melt(float a, float b) {
	float h = clamp(0.5 + 0.5 * (b - a) / 0.35, 0.0, 1.0);
	return mix(b, a, h) - 0.35 * h * (1.0 - h);
}

vec4 ice(vec2 p, float d, float age, float left, vec3 v, vec3 lit) {
	lit = cold_light(lit, 0.72);
	vec2 look_in = v.xz / max(v.y, 0.3);
	vec4 a = grain((p - look_in * 0.22) * 0.13);                          // clouds far down
	vec4 b = grain((p - look_in * 0.07) * 0.30 + 0.4);
	vec4 f = grain(p * 0.95);
	vec3 c = mix(vec3(0.015, 0.16, 0.46), vec3(0.10, 0.48, 0.80), smoothstep(0.15, 0.9, a.g));
	c = mix(c, vec3(0.45, 0.82, 1.0), smoothstep(0.86, 0.99, b.a) * 0.65);                     // veins of trapped air
	float big = cells(p * 0.62 + (b.rg - 0.5) * 0.9, 0.0).y;
	float worn = 1.0 - smoothstep(0.3, 2.8, left);
	float small = cells(p * 2.1 + (f.rg - 0.5) * 0.3, 0.0).y;
	float crack = (1.0 - smoothstep(0.004, 0.030, big)) * smoothstep(0.35, 0.65, a.r) * 0.8;
	crack = max(crack, (1.0 - smoothstep(0.02, 0.10, small)) * worn);
	c = mix(c, vec3(0.88, 0.98, 1.05), crack);
	float rime = smoothstep(-0.95, -0.05, d + (b.g - 0.5) * 0.75 + (f.g - 0.5) * 0.30);        // frost grows in from the edge
	float drift = smoothstep(0.62, 0.92, b.g) * 0.45;
	c = mix(c, vec3(0.84, 0.95, 1.02) * (0.86 + 0.24 * f.g), max(rime, drift));
	vec3 half_ = normalize(v + normalize(vec3(0.35, 0.8, 0.45)));
	float shine = pow(max(half_.y - abs(f.r - 0.5) * 0.05, 0.0), 90.0) * (1.0 - rime);
	c = c * (lit * 0.78 + 0.24) + vec3(0.8, 0.95, 1.05) * shine * 0.55 + vec3(0.30, 0.58, 0.78) * pow(1.0 - v.y, 3.0) * 0.45 * (1.0 - rime);
	float glint = step(0.985, hash2(floor(p * 22.0))) * step(0.7, sin(clock * 2.0 + hash2(floor(p * 22.0) + 3.0) * 40.0 + look_in.x * 9.0));
	return vec4(c + glint * 0.5, 0.95);
}

vec4 water(vec2 p, float d, float left, vec3 v, vec3 lit, float live) {
	lit = cold_light(lit, 0.75);
	vec2 bend = grain(p * 0.11 + clock * 0.02).rg - 0.5;
	vec2 e = cells(p * 0.95 + vec2(0.0, clock * 0.05) + bend * 1.1, clock * 1.1);
	float line = (1.0 - smoothstep(0.02, 0.13, e.y)) * smoothstep(0.35, 0.75, grain(p * 0.21 - clock * 0.03).g);   // light that plays on the bottom, not a net
	float deep = smoothstep(0.0, -0.8, d);
	vec3 c = mix(vec3(0.05, 0.38, 0.62), vec3(0.015, 0.17, 0.42), deep * (0.5 + 0.5 * grain(p * 0.16 + clock * 0.015).g));
	c = mix(c, vec3(0.45, 0.88, 1.05), line * 0.6);
	float rim = smoothstep(-0.10, -0.04, d + bend.x * 0.06);
	c = mix(c, vec3(0.72, 0.95, 1.05), rim * 0.85);
	float sky = pow(1.0 - v.y, 3.0);
	c = mix(c, vec3(0.42, 0.72, 0.95), sky * 0.55);                       // the sky in it when you look along it
	float glint = smoothstep(0.80, 0.97, grain(p * vec2(0.42, 0.30) + bend * 0.5 + vec2(clock * 0.05, -clock * 0.04)).g);
	c += vec3(0.75, 0.9, 1.0) * glint * (0.25 + 0.75 * sky);
	float a = 0.46 + 0.22 * deep + 0.3 * max(max(line * 0.7, rim), glint);
	if (live > 0.0) {
		float t = clock * 1.6;
		float z1 = abs(noise2(p * 1.5 + vec2(t, -t * 0.6)) + 0.35 * noise2(p * 5.0 - t * 1.7) - 0.66);
		float z2 = abs(noise2(p.yx * 1.3 - vec2(t * 0.7, t) + 31.0) + 0.35 * noise2(p * 6.0 + t * 2.1) - 0.66);
		float bolt = 1.0 - smoothstep(0.012, 0.035, min(z1, z2));
		float halo_ = 1.0 - smoothstep(0.02, 0.16, min(z1, z2));
		c = mix(c, vec3(0.10, 0.20, 0.55), 0.35);
		c = mix(c, vec3(1.0, 0.80, 0.16), max(halo_ * 0.55, rim));
		c = mix(c, vec3(1.35, 1.3, 0.95), bolt);
		return vec4(c * mix(lit * 0.8 + 0.4, vec3(1.25), max(bolt, max(halo_, rim))), max(a, max(bolt, 0.75)));
	}
	return vec4(c * (lit * 0.85 + 0.34), a);
}

vec4 fire(vec2 p, float d, float left, vec3 lit, float good) {
	int tone = good > 0.5 ? 2 : 0;
	vec4 n = grain(p * 0.21 + vec2(clock * 0.011, 0.0));
	vec4 m = grain(p * 0.52 + n.rg * 0.14 - vec2(0.0, clock * 0.035));
	float in_ = smoothstep(0.05, -0.55, d + (n.g - 0.5) * 0.5);
	float vein = smoothstep(0.60, 0.95, m.a * 0.65 + n.a * 0.35);
	float heat = in_ * (0.10 + 0.30 * m.g) + vein * 0.42 * in_;
	vec3 c = mix(vec3(0.030, 0.014, 0.016) * (lit + 0.4), pal(tone, heat), smoothstep(0.12, 0.42, heat + vein * 0.2));
	return vec4(c, smoothstep(0.0, 0.35, in_) * 0.92);
}

vec4 holy(vec2 p, vec2 q, float d, float left, float age, vec3 lit) {
	float r = length(q);
	vec4 n = grain(p * 0.11 + vec2(clock * 0.012, 0.0));
	vec4 m = grain(p * 0.30 - vec2(0.0, clock * 0.02) + n.rg * 0.10);
	float R = max(r - d, 0.1);                                                // metres to the edge from the middle
	float in_ = cross_in(q / R, 0.80, 0.80, 0.80);                            // the same cross as the beam's, all arms alike
	float leaf = smoothstep(-0.02, 0.02, in_) * mix(0.46, 0.92, smoothstep(0.07, 0.03, in_));
	float rim = smoothstep(-0.34 - 0.3 * n.g, -0.08, d) * (0.7 + 0.5 * m.g);
	float light = 0.14 + 0.30 * smoothstep(0.35, 0.95, n.g * 0.6 + m.g * 0.4);  // it moves like light through leaves
	float heat = max(light, max(rim, leaf * (0.7 + 0.5 * m.g)));
	vec3 c = pal(2, 0.22 + heat * 0.66);
	return vec4(c * vec3(1.10, 0.98, 0.80) * (0.80 + 0.30 * lit), clamp(heat * 0.70, 0.0, 0.80) * (0.5 + 0.5 * smoothstep(0.0, 1.5, left)));
}

vec4 hole(vec2 q, float R, vec3 v, float d, vec3 lit) {
	vec2 s = -v.xz / max(v.y, 0.06);
	float A = dot(s, s), B = dot(q, s), C = dot(q, q) - R * R;
	float h = A > 1e-5 ? (-B + sqrt(max(B * B - A * C, 0.0))) / A : 9.0;     // how deep the look goes before it meets the wall
	float band = step(0.5, fract(h * 1.1 - clock * 0.35));
	vec3 c = mix(vec3(0.62, 0.10, 0.44), vec3(0.95, 0.40, 0.72), band) * exp(-h * 0.85) * (0.75 + lit * 0.4);
	c += vec3(0.008, 0.0, 0.014);
	c = mix(c, vec3(0.015, 0.008, 0.03), smoothstep(-0.24, -0.2, d));
	c = mix(c, vec3(1.0, 0.55, 0.88), smoothstep(-0.14, -0.10, d));
	return vec4(c, 1.0);
}

vec4 ring(float d, vec3 c, float dash) {
	return vec4(c, max(smoothstep(-0.16, -0.1, d) * dash, 0.10));
}

vec4 look(int kind, vec2 p, vec2 q, float d, float R, float age, float left, vec3 v, vec3 lit) {
	if (kind == ICE) return ice(p, d, age, left, v, lit);
	if (kind == WATER) return water(p, d, left, v, lit, 0.0);
	if (kind == LIVE) return water(p, d, left, v, lit, 1.0);
	if (kind == FIRE) return fire(p, d, left, lit, 0.0);
	if (kind == HOLY) return holy(p, q, d, left, age, lit);
	if (kind == HOLY_FIRE) return fire(p, d, left, lit, 1.0) * vec4(1.0, 1.0, 1.0, 0.9);
	if (kind == HOLE) return hole(q, R, v, d, lit);
	float dash = step(0.3, fract(atan(q.y, q.x) * 10.0 / 6.2831 + clock * 0.1));
	if (kind == STEAM) return vec4(vec3(0.80, 0.90, 0.96), 0.20 * smoothstep(0.0, -0.6, d));
	if (kind == GAS) return vec4(vec3(0.62, 0.78, 0.16), 0.30 * smoothstep(0.0, -0.5, d) + 0.5 * smoothstep(-0.12, -0.08, d) * dash);
	if (kind == TESLA) return ring(d, vec3(1.3, 1.1, 0.3), 1.0);
	if (kind == FLAME) return ring(d, vec3(1.4, 0.5, 0.1), 1.0);
	return ring(d, vec3(0.45, 1.05, 0.80), dash);
}

void fragment() {
	vec4 a = texelFetch(rows, ivec2(slot, 0), 0);          // middle, radius
	vec4 b = texelFetch(rows, ivec2(slot, 1), 0);          // half of its length x z, kind, born
	vec4 c = texelFetch(rows, ivec2(slot, 2), 0);          // end, slope x z, height it may differ
	vec4 e = texelFetch(rows, ivec2(slot, 3), 0);          // what it was before, when it changed, owner, -
	float left = left_of(c.x);
	if (left <= 0.0) discard;
	vec3 w = ground_at(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec3 cam = CAMERA_POSITION_WORLD;
	if (water_level > 0.5) {
		vec3 far = w - cam;
		float t = (a.y + 0.035 - cam.y) / far.y;
		if (t < 0.0 || t > 1.0) discard;
		w = cam + far * t;
	}
	vec3 flat_ = normalize(cross(dFdx(w), dFdy(w)));
	vec2 q = w.xz - a.xz;
	if (water_level < 0.5 && abs(w.y - a.y - dot(c.yz, q)) > c.w) discard;
	int kind = int(b.z + 0.5);
	float age = clock - b.w;
	float R = a.w * size_of(age, left);
	float own = body(q, b.xy) - R;
	float d = own;
	for (int i = 0; i < 8; i++) {
		float n = texelFetch(rows, ivec2(slot, 5 + i / 4), 0)[i % 4];
		if (n < 0.0) break;
		vec4 na = texelFetch(rows, ivec2(int(n), 0), 0);
		vec4 nb = texelFetch(rows, ivec2(int(n), 1), 0);
		float nl = left_of(texelFetch(rows, ivec2(int(n), 2), 0).x);
		if (nl <= 0.0) continue;
		float o = body(w.xz - na.xz, nb.xy) - na.w * size_of(clock - nb.w, nl);
		if (o < own || (o == own && int(n) < slot)) discard;
		d = melt(d, o);
	}
	if (kind == ICE && e.w > 0.0) {                         // a breath of frost: long needles, no clean edge, no round ends
		vec2 n1 = grain(w.xz * 0.24).rg - 0.5;
		vec2 along = normalize(b.xy + vec2(0.0001));
		float s = dot(w.xz, along);
		float tri = abs(fract(s * 0.85 + n1.x * 1.3) - 0.5) * 2.0, tri2 = abs(fract(s * 2.3 + n1.y * 1.9) - 0.5) * 2.0;
		d += (tri * tri - 0.35) * 0.62 + (tri2 - 0.5) * 0.22 + n1.x * 0.35;
	}
	if (kind < HOLE) d += (noise2(w.xz * 1.7) - 0.5) * 0.30 + (noise2(w.xz * 5.3) - 0.5) * 0.09;
	vec4 clip = texelFetch(rows, ivec2(slot, 4), 0);
	if (clip.z > clip.x) d = max(d, max(max(clip.x - w.x, w.x - clip.z), max(clip.y - w.z, w.z - clip.w)));
	if (d > 0.0) discard;
	if (kind != ICE && kind != HOLE && kind < BUBBLE && left < 2.2) {      // about to go: it wears through
		float gone = noise2(w.xz * 3.1 + 7.0);
		if (gone < (1.0 - left / 2.2) * 0.62) discard;
	}
	vec3 v = normalize(cam - w);
	vec3 lit = world_light(w, vec3(0.0, 1.0, 0.0));
	vec4 o = look(kind, w.xz, q, d, R, age, left, v, lit);
	float since = clock - e.y;
	if (e.y > 0.0 && since < 0.7) {                         // changing: the new one runs outward from the middle
		float front = since / 0.5 * (a.w + length(b.xy) + 0.4);
		float r = length(q);
		if (r > front) o = look(int(e.x + 0.5), w.xz, q, d, R, 9.0, 9.0, v, lit);
		o.rgb = mix(o.rgb, vec3(1.2), 1.0 - smoothstep(0.05, 0.22, abs(r - front)));
	}
	if (e.z >= 0.0 && kind != HOLE && kind != FIRE && kind != HOLY_FIRE) {                       // whose it is: a row of soft dots inside the edge
		vec2 k = fract(w.xz * 3.4) - 0.5;
		float on = smoothstep(0.24, 0.18, length(k)) * smoothstep(-0.44, -0.38, d) * smoothstep(-0.24, -0.28, d);
		o.rgb = mix(o.rgb, mix(owners[int(e.z)], vec3(1.0), 0.25) * (0.5 + lit * 0.5), on * 0.6);
	}
	ALBEDO = o.rgb;
	ALPHA = o.a;
}
