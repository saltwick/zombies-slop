// Things painted on the floor. They are boxes, and the picture is laid on whatever solid floor the depth buffer shows inside: steps, ramps,
// rugs and rubble need no special care. Include in a shader with render_mode depth_test_disabled, cull_front.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

vec3 ground_at(vec2 uv, mat4 inv_projection, mat4 inv_view) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_projection * vec4(uv * 2.0 - 1.0, d, 1.0);
	return (inv_view * vec4(v.xyz / v.w, 1.0)).xyz;
}

// Whole numbers on purpose: with floats the same corner gives two different values when the compiler joins the sums differently, and the picture gets seams.
float hash2(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p * 8.0 + 0.5)));
	uint n = (q.x * 1597334673u) ^ (q.y * 3812015801u);
	n = (n ^ (n >> 15u)) * 2246822519u;
	n ^= n >> 13u;
	return float(n & 0xffffffu) / 16777215.0;
}

float noise2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Distance to the nearest point of a wandering net, and to the border between two.
vec2 cells(vec2 p, float move) {
	vec2 g = floor(p), f = fract(p);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = vec2(hash2(g + o), hash2(g + o + 17.3));
			h = 0.5 + 0.4 * sin(move + 6.2831 * h);
			float l = length(o + h - f);
			if (l < a) { b = a; a = l; } else if (l < b) { b = l; }
		}
	}
	return vec2(a, b - a);
}
