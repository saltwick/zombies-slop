shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://assets/shaders/world_light.gdshaderinc"

// One column per affine row. Linear sampling in Y interpolates subframes.
uniform sampler2D palette : filter_linear, repeat_disable;
uniform sampler2D atlas : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D glow_map : source_color, hint_default_black, filter_linear_mipmap;
uniform bool painted = false;
uniform sampler2D looks : filter_nearest, repeat_disable;
uniform int variants = 0;
uniform vec2 texel;
uniform float clock = 0.0;
uniform float flashes = 1.0;
uniform float height = 1.8;
uniform bool accessories = true;
uniform bool flat_clip = false;
uniform bool lit = false;           // the painted light of the map, see WorldView.bind_light
// The darker look. Rest pose: eyes = middle between them (y, z), half their distance, size of the head. 0 = no face to change.
uniform vec4 eyes = vec4(0.0);
varying flat vec3 effects;
varying float skin;
varying flat int flags;
varying vec3 position_ms;
varying float bright;
varying vec3 room;

mat4 sample_pose(float bone, float y) {
	float x = (3.0 * bone + 0.5) * texel.x;
	return mat4(textureLod(palette, vec2(x,y), 0.0),
		textureLod(palette, vec2(x+texel.x,y), 0.0),
		textureLod(palette, vec2(x+2.0*texel.x,y), 0.0), vec4(0.0,0.0,0.0,1.0));
}

mat4 pose(float y, vec4 joints, vec4 weights) {
	mat4 p = sample_pose(joints.x, y) * weights.x;
	if (weights.y > 0.0) {p += sample_pose(joints.y, y) * weights.y;}
	if (weights.z > 0.0) {p += sample_pose(joints.z, y) * weights.z;}
	if (weights.w > 0.0) {p += sample_pose(joints.w, y) * weights.w;}
	return p;
}

void vertex() {
	float advance = min(0.06, mod(clock - fract(COLOR.w)*2.0 + 0.0005, 2.0));
	vec2 frames = INSTANCE_CUSTOM.xy;
	frames.x += advance*floor(COLOR.w)*0.125;
	if (frames.y < 0.0) {
		float start = floor(-frames.y/2048.0);
		frames.x = start + mod(frames.x-start,mod(-frames.y,2048.0));
	}
	frames = (frames + 0.5) * texel.y;
	int action = abs(int(INSTANCE_CUSTOM.z));
	int style = int(INSTANCE_CUSTOM.w);
	flags = style & 65535;
	int seed = style >> 16;
	int variant = seed % max(1, variants);
	float blend = float(action & 255) / 255.0;
	float flash = float((action >> 8) & 255) / 255.0;
	float fade = float((action >> 16) & 255) / 255.0 * sign(INSTANCE_CUSTOM.z);
	effects = vec3(flash * flashes, fade, float(seed));
	position_ms = VERTEX;
	bool hidden = false;
	skin = 0.0;
	int part = int(UV2.x+0.5);
	bright = UV2.y;
	if (painted) {
		int group = int(UV2.x * 16.0 + 0.5);
		bright = 0.0;
		int mask = variants > 0 ? int(texelFetch(looks,ivec2(0,variant),0).r) : 8192;
		if (UV2.y > 0.5 && ((mask >> group) & 1) == 0) {
			hidden = true;
		}
	} else if (accessories && ((part == 1 && (seed & 3) == 1)
			|| (part == 2 && seed % 19 == 3) || (part == 3 && seed % 23 == 7))) {
		hidden = true;
	}
	if (hidden) {
		VERTEX = vec3(0.0);
	} else {
		vec4 joints = floor(CUSTOM0);
		vec4 weights = fract(CUSTOM0) * 2.0;
		mat4 transform = pose(frames.x, joints, weights);
		if (blend > 0.0) {
			transform = transform * (1.0-blend) + pose(frames.y, joints, weights) * blend;
		}
		VERTEX = (vec4(VERTEX, 1.0) * transform).xyz;
		NORMAL = normalize((vec4(NORMAL, 0.0) * transform).xyz);
	}
	if (!flat_clip && (flags & 64) != 0) {
		VERTEX.z = VERTEX.z * 0.045 + VERTEX.y * 0.07 * sin(TIME*4.0 + VERTEX.y*2.4 + float(seed));
	}
	if (dark > 0.0 && eyes.w > 0.0 && !hidden) {
		// One shoulder leads and the head hangs to that side. A few centimetres: the sim still aims at the straight body.
		float side = (seed & 1) == 0 ? 1.0 : -1.0;
		float up_ = smoothstep(0.45, 0.80, position_ms.y / eyes.x);
		VERTEX.y -= dark * up_ * (0.10 * VERTEX.x * side + 0.012) * eyes.w;
		VERTEX.x += dark * smoothstep(0.80, 1.05, position_ms.y / eyes.x) * 0.035 * side * eyes.w;
	}
	float hue = (float(seed % 13) / 12.0 - 0.5) * (part == 4 ? 1.5 : 0.35);
	if (painted) {
		float slot = CUSTOM1.a;
		hue = (float(seed % 17) / 16.0 - 0.5) *
			(slot > 0.83 ? 2.3 : (slot > 0.5 ? -1.5 : (slot > 0.16 ? 0.32 : 0.0)));
	}
	vec3 k = vec3(0.57735);
	// Root velocity in world metres / second. Basis is uniformly scaled.
	VERTEX += COLOR.xyz * mat3(MODEL_MATRIX) * (advance / dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz));
	vec3 col = CUSTOM1.rgb;
	if (variants > 0) {
		int slot = int(CUSTOM1.a*3.0+0.5);
		if (slot > 0) {
			vec4 tint = texelFetch(looks,ivec2(slot,variant),0);
			col = mix(col,tint.rgb,tint.a);
			skin = slot == 1 ? 1.0 : 0.0;
		}
		hue *= 0.15;
	}
	COLOR.rgb = max(vec3(0.0), col*cos(hue)+cross(k,col)*sin(hue)+k*dot(k,col)*(1.0-cos(hue)));
	COLOR.rgb *= mix(0.66,1.12,clamp(position_ms.y/height,0.0,1.0));
	// Per vertex is enough: the volume is a metre wide per voxel.
	room = vec3(0.0);
	if (lit && !hidden) {
		room = world_light((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz,normalize(mat3(MODEL_MATRIX)*NORMAL));
	}
}

void fragment() {
	vec3 c = COLOR.rgb * texture(atlas, UV).rgb;
	float rim = pow(1.0-max(dot(normalize(NORMAL),VIEW),0.0), 2.7);
	vec3 stare = vec3(0.0);
	float shut = 0.0;                              // how much of the painted eye is gone
	if (dark > 0.0) {
		float g = dot(c, vec3(0.3,0.59,0.11));
		// red skin is the runner's mark on every map: it stays raw instead of going grey
		float raw = smoothstep(0.25, 0.55, (c.r-max(c.g,c.b)) / (c.r+0.02));
		vec3 dead = mix(vec3(g), c, mix(0.30,0.85,raw)) * mix(vec3(0.66,0.74,0.56), vec3(0.80,0.62,0.58), raw);
		vec3 rags = mix(vec3(g), c, 0.72) * 0.66;
		// damp climbs up the clothes, stains anywhere
		float stain = sin(position_ms.x*31.0+effects.z)*sin(position_ms.y*23.0+effects.z*1.7)*sin(position_ms.z*29.0);
		rags *= mix(0.45,1.0,smoothstep(0.05,0.62,position_ms.y/height + stain*0.12)) * (1.0-smoothstep(0.22,0.5,stain)*0.5);
		c = mix(c, mix(rags,dead,skin), dark);
		if (eyes.w > 0.0) {
			vec2 e = vec2(abs(position_ms.x)-eyes.z, position_ms.y-eyes.x) / eyes.w;
			float front = smoothstep(eyes.y-0.10*eyes.w, eyes.y-0.03*eyes.w, position_ms.z);
			float hollow = (1.0-smoothstep(0.038,0.078,length(e*vec2(0.9,1.05)))) * front;
			c *= 1.0-hollow*0.93*dark;
			shut = smoothstep(0.10,0.05,length(e)) * front * dark;
			stare = vec3(1.0,0.36,0.04) * (1.0-smoothstep(0.006,0.016,length(e))) * front * 3.2 * dark;
			// cheeks fall in, the mouth is a hole
			float cheek = (1.0-smoothstep(0.02,0.05,length(vec2(abs(position_ms.x)-0.085*eyes.w, position_ms.y-eyes.x+0.10*eyes.w)/eyes.w*vec2(1.0,0.6)))) * front;
			c *= 1.0-cheek*0.4*dark;
		}
	}
	// The outline borrows the colour it runs around: at 20 m the runner stays red and dark trousers do not turn into pale bones.
	vec3 own = mix(vec3(1.0), 1.3 * c / (max(c.r,max(c.g,c.b)) + 0.04), 0.7);
	vec3 glow = c * ((lit ? 0.1 : 0.19) + bright*2.0 + room) + figure_light(c, dot(normalize(NORMAL),VIEW), length(VERTEX)) * own;
	if (painted) {glow += texture(glow_map, UV).rgb * 2.2 * (1.0-shut);}
	glow += stare;
	float gloss = 0.82;
	if (effects.y > 0.0) {
		float n = fract(dot(floor(position_ms*30.0),vec3(0.173,0.073,0.417)));
		if (n < effects.y) {discard;}
		glow += max(0.0,1.0-22.0*(n-effects.y)) * vec3(1.0,0.51,0.08);
	}
	if ((flags & 1) != 0) {
		float fire = sin(position_ms.y*15.0 - TIME*9.0 + effects.z + position_ms.x*9.0);
		vec3 q = position_ms*vec3(19.0,23.0,19.0);
		q += 1.7*sin(q.yzx*1.31+effects.z) + 0.8*sin(q.zxy*2.7);
		float vein = 1.0-smoothstep(0.02,0.16,abs(sin(q.x+q.z*0.6)*0.6+sin(q.y)*0.4));
		// sooty cloth with glowing cracks and a burning edge: it stays the same zombie, also in a dark room
		c *= vec3(0.60,0.47,0.42);
		glow *= vec3(0.80,0.62,0.55);
		bool violet = (flags & 32768) != 0;
		vec3 edge = violet ? vec3(0.72,0.05,2.0) : vec3(1.65,0.22,0.018);
		vec3 cracks = violet ? vec3(1.55,0.26,2.5) : vec3(1.8,0.50,0.05);
		glow += edge*(0.035 + rim*0.75 + 0.10*max(0.0,fire)) + cracks*vein*(0.22+0.38*max(0.0,fire));
	}
	if (effects.y < 0.0) {
		float cold = -effects.y;
		float seam = position_ms.y/height + 0.04*sin(position_ms.x*34.0+position_ms.z*21.0);
		float ice = 1.0-smoothstep(cold-0.12,cold+0.07,seam);
		c = mix(c,vec3(0.14,0.53,0.92),ice*0.55);
		glow += vec3(0.18,0.66,1.0)*(ice*(0.14+rim*0.63)+ice*(1.0-ice)*0.6);
		gloss = mix(gloss,0.27,ice);
	}
	if ((flags & 6) != 0) {
		float ice = (flags & 4) != 0 ? 1.0 : 0.4;
		c = mix(c,vec3(0.18,0.68,0.92),ice*0.66);
		glow += vec3(0.18,0.74,1.0)*ice*(rim+0.17);
		gloss = 0.21;
	}
	if ((flags & 8) != 0) {
		gloss = 0.1;
		c *= vec3(0.57,0.71,0.89);
		glow += rim*vec3(0.12,0.29,0.35);
	}
	if ((flags & 16) != 0) {
		float spark = smoothstep(0.8,0.98,sin(TIME*16.0+effects.z+position_ms.y*22.0));
		glow += vec3(0.61,0.39,1.3)*(rim + spark*flashes);
	}
	if ((flags & 32) != 0) {glow += vec3(1.9,1.25,0.16)*rim;}
	ALBEDO = c;
	ROUGHNESS = gloss;
	// A hit: the edge lights up and the colours jump, the body keeps its own look.
	EMISSION = glow + (c*0.7 + vec3(0.95,0.62,0.42)*rim)*effects.x;
}

void light() {
	float band = smoothstep(-0.09,0.18,dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT += (0.12+band*0.88) * LIGHT_COLOR * ATTENUATION / PI;
	if (ROUGHNESS < 0.4) {
		SPECULAR_LIGHT += smoothstep(0.94,0.98,dot(NORMAL, normalize(LIGHT+VIEW))) * ATTENUATION * LIGHT_COLOR * 0.24;
	}
}
