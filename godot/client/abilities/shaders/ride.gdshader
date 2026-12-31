shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled;
// Ice Slide: one piece of the ribbon between two places the rider passed. The instance matrix is not a matrix but both ends:
// column 0 = a.xyz, column 1 = b.xyz, column 2 = yaw a, yaw b, bank a, column 3 = bank b, width a, width b. INSTANCE_CUSTOM = born a, born b, number along the way + 100 x tenths of a second it stays longer, metres above the floor.
// VERTEX = x across, y up, z 0..1 along. UV.x = 1 underneath. Icicles and columns: ride_bit.gdshader. After ../client/ice.js.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
#include "ground.gdshaderinc"
uniform float life = 6.0;
uniform float half_wide = 0.85;
varying float v_under;
varying vec2 v_at;
varying float v_age;
varying vec3 v_n;
varying vec3 v_w;
varying float v_melt;
const float MELT = 1.5;
float hh(float n) { return fract(sin(n * 91.7) * 43758.5453); }
float wave(float n) { float f = fract(n); return mix(hh(floor(n)), hh(floor(n) + 1.0), f * f * (3.0 - 2.0 * f)); }
void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 c2 = MODEL_MATRIX[2].xyz;
	vec3 c3 = MODEL_MATRIX[3].xyz;
	float t = VERTEX.z;
	float age = clock - mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, t);
	float seed = mod(INSTANCE_CUSTOM.z, 100.0);
	float stay = life + floor(INSTANCE_CUSTOM.z / 100.0) * 0.1;
	float melt = clamp((age - stay) / MELT, 0.0, 1.0);                    // its time is up: it melts, the oldest part first
	v_melt = clamp((age - stay + 0.3) / (MELT + 0.2), 0.0, 1.0);
	float yaw = mix(c2.x, c2.y, t);
	float bank = mix(c2.z, c3.x, t);
	float wide = mix(c3.y, c3.z, t) * half_wide * (1.0 - 0.3 * melt * melt);
	vec3 at = mix(a, b, t);
	vec3 side = vec3(cos(yaw), 0.0, -sin(yaw));
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 s = side * cos(bank) + up * sin(bank);
	vec3 u = up * cos(bank) - side * sin(bank);
	float x = VERTEX.x;
	float y = VERTEX.y;
	float row = (seed + t) * 0.9 + sign(x) * 31.7;                        // the lips are a frozen splash: higher here, lower there
	float lip = 0.45 + 1.5 * wave(row) * wave(row * 0.37 + 5.0) + abs(bank) * step(0.0, bank * x) * 1.6;
	y *= mix(1.0, lip, smoothstep(0.7, 1.0, abs(x)) * step(0.0, y)) * mix(0.4, 1.0, clamp(mix(c3.y, c3.z, t), 0.0, 1.0));
	y = y * (1.0 - 0.75 * melt) - melt * melt * x * x * 0.45;             // thinner, and the edges hang down
	vec3 p = at + s * x * wide + u * y;
	p.y -= melt * melt * 0.35;
	if (age < -0.5 || age > stay + MELT) p = vec3(0.0, -900.0, 0.0);
	vec3 n = s * NORMAL.x + u * NORMAL.y + vec3(-side.z, 0.0, side.x) * NORMAL.z;
	v_n = n;
	v_under = UV.x;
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
	vec4 a = grain(v_at * vec2(0.30, 0.13));                              // drawn out along the way: it flowed here
	vec4 b = grain(v_at * vec2(0.9, 0.30) + 0.3);
	vec4 f = grain(v_at * 0.8);
	float top = 1.0 - v_under;
	float wet = 0.0;
	if (v_melt > 0.0) {                                                   // holes open, first along the edges, and run together
		float left = grain(v_at * vec2(0.5, 0.34) + 0.7).g * 0.7 + f.g * 0.3 + 0.30 * (1.0 - far) - v_melt * 1.45 + 0.12;
		if (left < 0.0) discard;
		wet = smoothstep(0.0, 0.25, v_melt) * (1.0 + smoothstep(0.12, 0.0, left));
	}
	float flow = a.g * 0.65 + b.g * 0.35;
	float edge = smoothstep(0.52, 0.80, far + (f.g - 0.5) * 0.14) * top;
	float streak = smoothstep(0.72, 0.95, grain(vec2(v_at.x * 2.2 + flow * 0.3, v_at.y * 0.10)).g) * top;
	vec3 c = mix(vec3(0.015, 0.20, 0.42), vec3(0.16, 0.55, 0.82), smoothstep(0.25, 0.75, flow));
	c = mix(c, vec3(0.90, 0.98, 1.0), clamp(edge * 0.96 + streak * 0.4, 0.0, 1.0) * (1.0 - min(wet, 1.0) * 0.6));
	c = mix(c, mix(vec3(0.03, 0.20, 0.40), vec3(0.30, 0.70, 0.92), flow * flow), v_under);
	c = mix(c, vec3(1.0), smoothstep(0.035, 0.0, abs(abs(v_at.x) - 0.15)) * top * smoothstep(0.03, 0.2, v_age) * 0.75 * (1.0 - min(wet, 1.0)));   // what the shoes cut
	vec3 o = c * (lit * (0.62 + 0.38 * clamp(n.y * 0.5 + 0.5, 0.0, 1.0)) + 0.18 + 0.22 * edge);
	o += vec3(0.16, 0.55, 0.80) * thru * (0.2 + 0.4 * pow(1.0 - face, 1.6)) * (1.0 - edge * 0.6);
	o += vec3(0.20, 0.60, 0.90) * pow(1.0 - face, 2.5) * 0.4;
	o += vec3(0.85, 0.95, 1.0) * pow(max(0.0, dot(reflect(-v, normalize(n + (b.rgb - 0.5) * 0.12)), normalize(vec3(0.3, 0.85, 0.35)))), 40.0) * (0.3 + lit) * 1.1;
	vec2 cell = floor(v_at * vec2(34.0, 38.0));
	o += vec3(0.9, 1.0, 1.0) * step(0.988, hh(cell.x * 0.137 + cell.y * 1.713)) * step(0.55, fract(v_age * 0.7 + v_at.x * 9.0)) * 0.55 * top;   // glitter
	o += vec3(0.30, 0.75, 1.0) * exp(-max(v_age, 0.0) * 4.0) * 0.5 * step(-0.2, v_age);   // fresh from the hand it still glows
	o += vec3(0.55, 0.85, 1.0) * wet * pow(max(0.0, dot(reflect(-v, normalize(n + (vec3(b.g, f.g, b.r) - 0.5) * 0.7)), normalize(vec3(0.2, 0.9, 0.3)))), 14.0) * (0.35 + lit);   // water runs over it
	ALBEDO = o;
}
