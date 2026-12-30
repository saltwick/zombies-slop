shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled;
// Ice Slide: one piece of the ribbon between two places the rider passed. The instance matrix is not a matrix but both ends:
// column 0 = a.xyz, column 1 = b.xyz, column 2 = yaw a, yaw b, bank a, column 3 = bank b, width a, width b. INSTANCE_CUSTOM = born a, born b, number along the way + 100 x tenths of a second it stays longer, metres above the floor.
// VERTEX = x across, y up, z 0..1 along. UV.x = part: 0 ribbon, 1 crystal on the rim, 2 icicle below, 3 pillar. UV.y = distance from the rim 0..1.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
#include "ground.gdshaderinc"
uniform float life = 6.0;
uniform float half_wide = 0.85;
varying float v_part;
varying vec2 v_at;
varying float v_age;
varying float v_tip;
varying vec3 v_n;
varying vec3 v_w;
varying flat float v_life;
float hh(float n) { return fract(sin(n * 91.7) * 43758.5453); }
void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 c2 = MODEL_MATRIX[2].xyz;
	vec3 c3 = MODEL_MATRIX[3].xyz;
	float t = VERTEX.z;
	float age = clock - mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, t);
	float seed = mod(INSTANCE_CUSTOM.z, 100.0);
	float stay = life + floor(INSTANCE_CUSTOM.z / 100.0) * 0.1;
	v_life = stay;
	float yaw = mix(c2.x, c2.y, t);
	float bank = mix(c2.z, c3.x, t);
	float wide = mix(c3.y, c3.z, t) * half_wide;
	vec3 at = mix(a, b, t);
	vec3 side = vec3(cos(yaw), 0.0, -sin(yaw));
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 s = side * cos(bank) + up * sin(bank);
	vec3 u = up * cos(bank) - side * sin(bank);
	float x = VERTEX.x;
	float y = VERTEX.y;
	float grow = smoothstep(0.0, 0.16, age);
	if (UV.x < 0.5) {
		float lip = smoothstep(0.7, 1.0, abs(x)) * step(0.0, y);
		y += lip * 0.10 * sin(t * 6.2831 + sign(x) * 1.3) * grow;
	} else if (UV.x < 1.5) {
		float r = hh(seed * 1.3 + UV.y * 7.0 + sign(x) * 3.0);
		float pop = clamp((age - r * 0.12) / 0.2, 0.0, 1.0);
		pop = pop * (1.0 + 1.6 * (1.0 - pop) * pop);                      // a bit too far, then back
		v_tip = step(0.2, VERTEX.y);
		y = 0.10 + (y - 0.10) * pop * mix(0.35, 1.45, r * r);
	} else if (UV.x < 2.5) {
		y = -0.2 + (y + 0.2) * grow * step(0.35, INSTANCE_CUSTOM.w) * min(1.0, INSTANCE_CUSTOM.w * 0.8);
	} else {
		float need = step(0.75, INSTANCE_CUSTOM.w) * step(0.76, hh(seed * 3.7)); // one piece in four stands on a leg
		y = y < -0.5 ? -INSTANCE_CUSTOM.w - 0.1 : -0.2;
		x *= need * (y < -0.5 ? 1.7 : 1.0);
		t = 0.5 + (t - 0.5) * need;
	}
	vec3 p = at + s * x * wide + u * y;
	if (UV.x > 2.5) p = at + side * x * wide + up * y + vec3(-side.z, 0.0, side.x) * (t - 0.5) * 0.35;
	// its time is up: every piece drops, tips over and gets small
	float f = max(0.0, age - stay);
	vec3 mid = (a + b) * 0.5;
	p = mix(p, mid, smoothstep(0.15, 0.7, f));
	float w = f * (hh(seed) - 0.5) * 7.0;
	vec3 q = p - mid;
	p = mid + q * cos(w) + cross(side, q) * sin(w);
	p.y -= f * f * 7.0;
	if (age < -0.5 || age > stay + 0.75) p = vec3(0.0, -900.0, 0.0);
	vec3 n = s * NORMAL.x + u * NORMAL.y + vec3(-side.z, 0.0, side.x) * NORMAL.z;
	v_n = n;
	v_part = UV.x;
	v_at = vec2(VERTEX.x * wide, (VERTEX.z + seed) * 0.6);
	v_age = age;
	v_w = p;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_w);
	vec3 n = normalize(v_n);
	if (dot(n, v) < 0.0) n = -n;
	float face = clamp(dot(n, v), 0.0, 1.0);
	vec3 lit = cold_light(world_light(v_w, n), 0.72);
	vec3 thru = world_light(v_w - v * 0.8, -v);
	float far = abs(v_at.x) / half_wide;
	vec4 a = grain(v_at * vec2(0.42, 0.16));                              // drawn out along the way: it flowed here
	vec4 b = grain(v_at * vec2(1.1, 0.34) + 0.3);
	vec4 f = grain(v_at * 0.9);
	vec3 c;
	float snow = 0.0;
	if (v_part < 0.5) {
		c = mix(vec3(0.02, 0.15, 0.50), vec3(0.12, 0.50, 0.94), smoothstep(0.15, 0.85, a.g));
		c = mix(c, vec3(0.45, 0.80, 1.0), smoothstep(0.62, 0.95, b.g) * 0.55);
		float under = step(n.y, -0.2);
		snow = smoothstep(0.62, 0.92, far + (f.g - 0.5) * 0.45) * (1.0 - under);
		float line = smoothstep(0.05, 0.02, abs(abs(v_at.x + (f.r - 0.5) * 0.03) - 0.17)) * (1.0 - under);   // what the shoes cut
		snow = max(snow, line * 0.75);
		float late = smoothstep(v_life - 2.0, v_life - 0.1, v_age);        // cracks run through it before it goes
		if (late > 0.0) {
			float net = 1.0 - smoothstep(0.02, 0.03 + 0.09 * late, cells(v_at * vec2(2.0, 2.0) + (b.rg - 0.5) * 0.4, 0.0).y);
			c = mix(c, vec3(0.95, 1.0, 1.03), net * smoothstep(late * 1.5, late * 1.5 - 0.35, a.r));
			c = mix(c, vec3(0.8, 0.92, 1.0), late * 0.3);
		}
	} else {
		c = v_part < 1.5 ? mix(vec3(0.10, 0.45, 0.85), vec3(0.80, 0.96, 1.04), v_tip) : vec3(0.22, 0.60, 0.92);
	}
	c = mix(c, vec3(0.86, 0.95, 1.0), clamp(snow, 0.0, 1.0));
	vec3 o = c * (lit * (0.62 + 0.38 * clamp(n.y * 0.5 + 0.5, 0.0, 1.0)) + 0.18);
	o += vec3(0.16, 0.55, 0.80) * thru * (0.25 + 0.5 * pow(1.0 - face, 1.6)) * (1.0 - snow * 0.6);
	o += vec3(0.35, 0.65, 0.85) * pow(1.0 - face, 3.0) * 0.35;
	o += vec3(0.85, 0.95, 1.0) * pow(max(0.0, dot(reflect(-v, n), normalize(vec3(0.3, 0.85, 0.35)))), 30.0) * (0.3 + lit) * 0.9;
	o += vec3(0.30, 0.75, 1.0) * exp(-max(v_age, 0.0) * 4.0) * 0.5 * step(-0.2, v_age);   // fresh from the hand it still glows
	ALBEDO = o;
}
