shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled;
// The giant wave of a wave pool. VERTEX = (0..1 across, 0 foot / 1 surface, metres behind the front); the shape is SurgeZone.level(), so what you see is what hits.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform vec3 origin;                 // one end of the edge where it starts
uniform vec3 run;                    // unit vector it runs along
uniform vec3 across;                 // from origin to the other end of that edge
uniform float span = 30.0;            // metres from end to end
uniform float front = 0.0;           // metres it has come
uniform float speed = 8.0;
uniform float rise = 0.2;
uniform float fall = 0.6;
uniform float drain = 3.0;
uniform float crest = 3.6;
uniform float flood = 2.5;
varying vec3 v_pos;
varying float v_since;
varying float v_top;
varying float v_run;
float level(float since) {
	if (since <= 0.0) { return 0.0; }
	if (since < rise) { return crest * since / rise; }
	if (since < rise + fall) { return mix(crest, flood, (since - rise) / fall); }
	return flood * pow(max(0.0, 1.0 - (since - rise - fall) / drain), 1.5);
}
void vertex() {
	float u = clamp(front - VERTEX.z, 0.0, span);
	float since = (front - u) / speed;
	float h = level(since);
	float k = h / crest;
	float side = VERTEX.x * length(across);
	float lump = sin(side * 0.9 + front * 0.35) * 0.16 + sin(side * 2.3 - front * 0.6) * 0.09 + sin(u * 1.9 + side * 0.5) * 0.07;
	h += lump * smoothstep(0.02, 0.5, k);
	float lip = pow(clamp(k, 0.0, 1.0), 5.0) * (1.3 + lump * 2.0) * step(since, rise + fall * 0.5) * smoothstep(0.0, 2.0, span - u);
	vec3 p = origin + across * VERTEX.x + run * (u + lip);
	p.y += VERTEX.y > 0.5 ? h - 0.02 : -3.0;
	v_top = VERTEX.y > 0.5 ? k : 0.0;
	v_since = since;
	v_run = u;
	v_pos = p;
	VERTEX = p;
}
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = dot(n, VIEW) < 0.0 ? -n : n;
	NORMAL = n;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec2 q = v_pos.xz;
	float t = TIME * 2.6;
	float a = texture(grime, vec2(dot(q, normalize(across).xz) * 0.16, v_pos.y * 0.12 + t * 0.12)).r;
	float b = texture(grime, q * 0.13 - run.xz * t * 0.05).g;
	float face = step(v_since, rise + 0.03);
	float cap = smoothstep(0.80, 0.93, v_top + (a - 0.5) * 0.35);                         // white water at the lip
	float streak = smoothstep(0.50, 0.62, a * 0.55 + b * 0.5) * mix(0.55, 0.8, face);
	float foot = face * (1.0 - smoothstep(0.05, 0.55, abs(v_pos.y - origin.y - 0.12) + (a - 0.45) * 0.9)) * 0.95;
	float back = smoothstep(rise, rise + 0.3, v_since) * smoothstep(0.55, 0.62, b + 0.10 * (1.0 - smoothstep(rise + fall, rise + fall + 1.2, v_since))) * 0.7;
	float foam = clamp(max(max(cap, streak), max(foot, back)), 0.0, 1.0);
	foam = floor(foam * 3.0 + 0.5) / 3.0;                                                 // painted, not photographed
	vec3 col = mix(vec3(0.03, 0.30, 0.42), vec3(0.22, 0.78, 0.80), smoothstep(0.1, 1.0, v_top) * 0.85 + 0.1);
	col = mix(col, vec3(0.90, 0.99, 0.98), foam);
	vec3 lit = world_light(v_pos, wn);
	float amount = 0.34 + min(dot(lit, vec3(0.3, 0.59, 0.11)), 1.4) * 0.8;
	ALBEDO = col;
	EMISSION = col * amount * 0.7;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
	ALPHA = clamp(mix(0.86, 1.0, foam), 0.0, 1.0) * smoothstep(0.0, 0.05, v_top + face);
}
