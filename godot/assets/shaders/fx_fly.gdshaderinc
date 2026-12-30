// Where something thrown is after t seconds: gravity, a little drag, one or two hops on the floor. Same for the chunk and the streak behind it.
vec3 fly(vec3 from, vec3 v, float t, float g, float ground) {
	float slow = (1.0 - exp(-0.9 * t)) / 0.9;
	vec3 p = from + v * slow;
	p.y = from.y + v.y * t - 0.5 * g * t * t;
	float t1 = (v.y + sqrt(max(0.0, v.y * v.y + 2.0 * g * max(0.0, from.y - ground)))) / g;
	if (t > t1) {
		float up = 0.42 * (g * t1 - v.y), t2 = t - t1, hop = 2.0 * up / g;
		if (t2 > hop) {
			t2 -= hop;
			up *= 0.35;
			hop = 2.0 * up / g;
			t2 = min(t2, hop);
		}
		p.y = ground + max(0.0, up * t2 - 0.5 * g * t2 * t2);
		p.xz = from.xz + v.xz * mix(slow, (1.0 - exp(-0.9 * t1)) / 0.9, 0.55);
	}
	return p;
}
