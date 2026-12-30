shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_test_disabled, cull_front, shadows_disabled;
// Under and round burning lines, on floors and walls alike: a bed of embers while it burns, the light it throws, soot and dying veins after.
// Transform: x = along (half of it and more), y = away from the surface, z = across. INSTANCE_CUSTOM = born, end, radius, half length.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
#include "ground.gdshaderinc"
varying flat vec4 v_data;
varying flat float v_tone;
varying flat vec3 v_x;
varying flat vec3 v_y;
varying flat vec3 v_z;
varying flat vec3 v_o;
void vertex() {
	v_data = INSTANCE_CUSTOM;
	v_tone = COLOR.r;
	v_o = MODEL_MATRIX[3].xyz;
	v_x = MODEL_MATRIX[0].xyz;
	v_y = MODEL_MATRIX[1].xyz;
	v_z = MODEL_MATRIX[2].xyz;
}
void fragment() {
	float age = clock - v_data.x, left = v_data.y - clock;
	const float COOL = 7.0;                                            // seconds until the soot is gone
	if (left < -COOL || age < 0.0) discard;
	vec3 w = ground_at(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec3 d = w - v_o;
	float hx = length(v_x), hy = length(v_y), hz = length(v_z);
	vec3 l = vec3(dot(d, v_x) / hx, dot(d, v_y) / hy, dot(d, v_z) / hz);
	if (abs(l.x) > hx * 0.5 || abs(l.y) > hy * 0.5 || abs(l.z) > hz * 0.5) discard;
	float r = v_data.z;
	float far = length(vec2(l.x - clamp(l.x, -v_data.w, v_data.w), l.z));      // from the middle line
	vec2 uv = l.xz + v_o.xz * 0.7 + v_o.y + l.y * vec2(0.9, 1.3);             // with the height, or the sides of a beam get stripes
	float edge = smoothstep(1.0, 0.45, abs(l.y) * 2.0 / hy);                  // round a corner it runs out, it does not stop at the box
	vec4 n = grain(uv * 0.21);
	vec4 m = grain(uv * 0.55 + n.rg * 0.12);
	float grow = clamp(age / 0.3, 0.0, 1.0);
	float body = 1.0 - far / (r * 1.25 * grow + 0.01) + (n.g - 0.5) * 0.75 + (m.g - 0.5) * 0.3 - (1.0 - edge) * 1.1;
	float live = smoothstep(-0.5, 1.6, left);
	float cool = clamp(-left / COOL, 0.0, 1.0);
	float soot = smoothstep(0.05, 0.5, body) * smoothstep(1.0, 0.45, cool + (n.g - 0.5) * 0.3) * 0.86;
	float flow = m.a * 0.65 + grain(uv * 0.3 + vec2(clock * 0.02, -clock * 0.05)).a * 0.35;
	float vein = smoothstep(mix(0.86, 0.66, live), mix(1.0, 0.95, live), flow) * smoothstep(0.1, 0.5, body);
	float ember = vein * max(live, smoothstep(0.45, 0.0, cool) * 0.75);
	int tone = int(v_tone + 0.5);
	vec3 lit = world_light(w, normalize(v_y));
	float hot = smoothstep(0.35, 0.95, body) * live * (0.35 + 0.3 * sin(clock * 6.0 + n.r * 9.0) * 0.4);
	float halo = pow(max(0.0, 1.0 - far / (r + 1.35)), 2.0) * live * grow * (0.86 + 0.14 * sin(clock * 9.0 + v_o.x * 3.0)) * edge;
	vec3 c = vec3(0.028, 0.016, 0.018) * (lit + 0.25) * soot;
	c += pal(tone, 0.16 + ember * 0.40) * max(ember, hot * 0.45);
	c += PALS[tone * 4 + 2] * halo * 0.17;
	float a = max(soot, ember * 0.7);
	if (a + halo < 0.004) discard;
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0);
}
