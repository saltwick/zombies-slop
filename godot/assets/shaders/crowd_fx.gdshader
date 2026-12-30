shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;

// The pool writes only on spawn. Color alpha stores lifetime in seconds.
// Shapes: goo, scraps, streak, ring, scorch, smoke, blast.
uniform int shape;
uniform float clock;
uniform float flashes;
varying flat float age;
varying float facet;

void vertex() {
	float seconds = max(clock - INSTANCE_CUSTOM.w,0.0);
	age = seconds/max(COLOR.a,0.001);
	vec3 d = VERTEX - MODEL_MATRIX[3].xyz;
	vec3 v = INSTANCE_CUSTOM.xyz;
	float s = clamp(1.0-age,0.0,1.0);
	if (shape == 0 || shape == 1) {
		v.y -= seconds * (shape == 0 ? 5.6 : 4.1);
		d *= 1.0-age*age;
		if (shape == 1) {
			float a = seconds * 13.0;
			d.xy = mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a))) * d.xy;
			d.xz = mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a))) * d.xz;
		}
	} else if (shape == 2) {
		d *= sqrt(s);
	} else if (shape == 3) {
		d.xz *= 1.0-0.9*s*s;
		d.y *= s;
	} else if (shape == 4) {
		d *= min(1.0,s*3.0);
	} else if (shape == 5) {
		d *= (0.25+age)*min(1.0,s*2.5);
	} else {
		d *= min(1.0,0.3+age*5.0)*sqrt(s);
	}
	VERTEX = age >= 1.0 ? MODEL_MATRIX[3].xyz : MODEL_MATRIX[3].xyz + d + v * seconds;
	facet = 0.76 + NORMAL.y*0.24;
}

void fragment() {
	float s = max(0.0,1.0-age);
	float power = (shape == 2 || shape == 3 || shape == 6) ? 1.0 + 2.3*s*s*flashes : facet;
	ALBEDO = COLOR.rgb * power;
	ALPHA = min(1.0,s*2.0);
	if (shape == 5) {
		// Smoke has no edge, and a puff in front of my nose does not hide the room.
		float rim = abs(dot(normalize(NORMAL),normalize(VIEW)));
		ALPHA *= 0.55 * smoothstep(0.08,0.95,rim) * smoothstep(0.3,2.4,-VERTEX.z);
	} else if (shape != 2 && shape != 4) {
		// Goo, scraps, rings and blasts at my nose do not cover what is biting me.
		ALPHA *= smoothstep(0.35,1.5,-VERTEX.z);
	}
}
