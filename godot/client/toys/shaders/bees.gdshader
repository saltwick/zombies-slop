shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
// A cloud of bees in one mesh. CUSTOM0 = four random numbers per bee. busy = 1: they sting, the cloud pulls tight.
instance uniform float size = 1.4;
instance uniform float busy = 0.0;
instance uniform float alive = 1.0;
varying float v_far;
void vertex() {
	vec4 r = CUSTOM0;
	float t = TIME * (2.4 + 2.2 * r.x) * (1.0 + 0.5 * busy) + r.y * 40.0;
	vec3 c = vec3(sin(t + r.z * 6.0), 0.75 * sin(t * 1.31 + r.w * 6.0), cos(t * 0.83 + r.x * 6.0));
	vec3 v = vec3(cos(t + r.z * 6.0), 0.98 * cos(t * 1.31 + r.w * 6.0), -0.83 * sin(t * 0.83 + r.x * 6.0));
	float reach = size * (0.35 + 0.65 * r.y) * (1.0 - 0.3 * busy);
	c *= reach;
	c.y = c.y * 0.8 + 0.12 * sin(t * 3.7);
	vec3 f = normalize(v + vec3(0.001));
	vec3 s = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	vec3 u = cross(f, s);
	vec3 p = VERTEX * alive;
	if (COLOR.a < 0.5) p.y += abs(p.x) * 1.3 * sin(TIME * 95.0 + r.x * 9.0);      // wings
	VERTEX = c + s * p.x + u * p.y + f * p.z;
	NORMAL = s * NORMAL.x + u * NORMAL.y + f * NORMAL.z;
	v_far = 0.8 + 0.35 * NORMAL.y;
}
void fragment() {
	ALBEDO = COLOR.rgb * v_far * 1.35; // they glow a little: gold against the night
}
