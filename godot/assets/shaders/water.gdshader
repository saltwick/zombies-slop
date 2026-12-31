shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
// Cartoon water: two scrolling cell patterns, foam where it meets something, a sky and lamp shine. live = electrified, frozen = ice sheet.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 shallow : source_color = vec3(0.25, 0.75, 0.78);
uniform vec3 deep : source_color = vec3(0.03, 0.17, 0.30);
uniform vec3 foam : source_color = vec3(0.86, 0.97, 0.95);
uniform float speed = 1.0;
uniform float clear = 0.55;         // 1 = you see the bottom
uniform vec2 flow = vec2(0.0);
uniform float swirl = 0.0;          // whirlpool round the origin of the mesh
instance uniform float live = 0.0;
instance uniform float wash = 0.0;
instance uniform float frozen = 0.0;
varying vec3 v_pos;
varying vec3 v_loc;
vec2 cell(vec2 p) {                  // distance to the nearest and second point
	vec2 g = floor(p);
	vec2 f = fract(p);
	vec2 d = vec2(8.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = fract(sin(vec2(dot(g + o, vec2(127.1, 311.7)), dot(g + o, vec2(269.5, 183.3)))) * 43758.5);
			h = 0.5 + 0.42 * sin(TIME * speed * (1.0 - frozen) + h * 6.28);
			float l = length(o + h - f);
			if (l < d.x) { d = vec2(l, d.x); } else if (l < d.y) { d.y = l; }
		}
	}
	return d;
}
void vertex() {
	if (wash > 0.0) {
		vec2 edge = min(UV, 1.0 - UV);
		float rim = min(edge.x, edge.y);
		float wave = sin(VERTEX.x * 2.3 + VERTEX.z * 2.0) + 0.6 * cos(VERTEX.z * 4.8 - VERTEX.x * 3.1);
		VERTEX.y -= 0.11 * (1.0 - smoothstep(0.0, 0.12 + wave * 0.05, rim));
	}
	v_loc = VERTEX;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(v_pos.x * 1.7 + TIME * 1.3) + sin(v_pos.z * 1.3 - TIME)) * 0.018 * (1.0 - frozen);
}
void fragment() {
	vec2 p = v_pos.xz + flow * TIME;
	float arm = -1.0;
	if (swirl > 0.0) {
		float r = length(v_loc.xz);
		float a = TIME * 0.35 + 9.0 / (r + 2.0);                  // turned round the middle, tighter inside: no seam
		p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v_loc.xz * 0.55;
		arm = sin(atan(v_loc.z, v_loc.x) * 5.0 - log(r + 0.5) * 9.0 - TIME * 1.6 + (texture(grime, p * 0.05).r - 0.5) * 5.0);
	}
	vec2 c = cell(p * 0.8 + texture(grime, p * 0.06).rg * 1.6);
	float line = 1.0 - smoothstep(0.03, 0.15, c.y - c.x);
	float spark = smoothstep(0.62, 0.8, texture(grime, p * 0.11 + TIME * 0.02 * speed).a);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float gap = VERTEX.z - q.z / q.w;
	float edge = 1.0 - smoothstep(0.0, 0.42 + 0.12 * sin(TIME * 1.6 + p.x * 3.0), gap);
	vec3 col = mix(shallow, deep, smoothstep(0.1, 1.6, gap));
	col = mix(col, shallow * 1.25, line * 0.35);
	col = mix(col, shallow * 1.5, smoothstep(0.0, 0.7, arm) * 0.6);
	float f = max(step(0.55, edge + line * 0.25) * step(0.02, edge), spark * line * 0.8);
	f = max(f, step(0.86, arm + line * 0.12));
	vec3 ice = mix(vec3(0.55, 0.86, 0.95), vec3(0.93, 0.99, 1.0), line + spark * 0.3);
	col = mix(mix(col, foam, f * 0.85), ice, frozen);
	vec3 lit = world_light(v_pos, vec3(0.0, 1.0, 0.0));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec2 rip = (texture(grime, p * 0.17 + TIME * 0.03).rg - 0.5) * 0.35 * (1.0 - frozen * 0.7);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(rip.x, 0.0, rip.y, 0.0)).xyz);
	float arc = step(0.86, sin(c.x * 26.0 - TIME * 23.0) * 0.5 + 0.5 - (c.y - c.x)) * live;
	ALBEDO = col;
	EMISSION = col * lit * 0.9 + (vec3(0.45, 0.85, 1.0) * (0.35 + 2.6 * arc) * line + vec3(0.1, 0.3, 0.5)) * live;
	ROUGHNESS = mix(0.06, 0.16, frozen);
	SPECULAR = 0.6;
	ALPHA = swirl > 0.0 ? 1.0 : clamp(mix(1.0 - clear, 1.0, smoothstep(0.0, 1.4, gap)) + f * 0.5 + fres * 0.4 + frozen * 0.6 + live * 0.3, 0.0, 1.0);
}
