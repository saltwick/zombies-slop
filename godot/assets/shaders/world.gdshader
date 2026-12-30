shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// The one material of the static world. Vertex data (see tools/blender/kit_lib.py):
// COLOR rgb tint (gamma) a = painted shadow · UV metres · UV2.x texture layer · UV2.y glow code: 1 always lit, 2 with power, 3 neon with power, fraction = strength
#include "res://assets/shaders/world_light.gdshaderinc"

const int LAYERS = 24;
uniform sampler2DArray tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_normal : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform vec4 layer_info[24];        // metres per tile, wetness, moss, normal strength
uniform float wet_all = 0.0;        // house rules and floods can raise it
uniform vec4 dark_paint[24];        // darker look: colour and share per layer
uniform float dark_wet[24];
uniform float detail = 1.0;         // 0 on low: no normal map, no moss texture

varying flat int v_layer;
varying flat float v_glow;
varying vec3 v_pos;
varying vec3 v_nrm;

void vertex() {
	v_layer = int(UV2.x + 0.5);
	v_glow = UV2.y;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec4 info = layer_info[v_layer];
	vec2 uv = UV / info.x;
	vec4 tex = texture(tex_albedo, vec3(uv, float(v_layer)));
	tex.rgb = mix(vec3(0.27), tex.rgb, 0.74);      // joints and grain stay soft, so that figures in front of a wall win
	vec3 tint = pow(COLOR.rgb * 2.0, vec3(2.2));
	float shade = COLOR.a;
	bool up = v_nrm.y > 0.6;
	vec2 wuv = up || v_nrm.y < -0.6 ? v_pos.xz : vec2(v_pos.x + v_pos.z, v_pos.y);
	vec4 dirt = texture(grime, wuv * 0.043);
	vec4 dirt2 = texture(grime, wuv * 0.21 + 0.37);
	// large clouds of warmer and colder paint hide the tiling
	vec3 col = tex.rgb * tint * mix(vec3(0.80, 0.84, 0.98), vec3(1.16, 1.08, 0.98), smoothstep(0.25, 0.75, dirt.r));
	float rough = 0.8;
	float bare = 0.0;                              // 1 where the paper has come off
	bool wall = abs(v_nrm.y) < 0.5;
	bool lamp = v_glow > 0.99;
	if (dark > 0.0 && !lamp) {
		vec4 dp = dark_paint[v_layer];
		float own = dot(tex.rgb, vec3(0.3, 0.59, 0.11)) / 0.27;
		col = mix(col, dp.rgb * own * mix(0.82, 1.15, dirt.r), dp.a * dark);
		if (v_layer == 19 || v_layer == 20 || v_layer == 7) {
			// paper and plaster peel in flakes with a pale torn edge
			float peel = dirt.g * 0.62 + dirt2.r * 0.30 + texture(grime, wuv * 0.9).g * 0.14;
			bare = smoothstep(0.585, 0.60, peel) * dark;
			float torn = smoothstep(0.560, 0.585, peel) * (1.0 - bare) * dark;
			col = mix(col, col * 1.55 + 0.012, torn * 0.8);
			col = mix(col, vec3(0.050, 0.040, 0.052) * mix(0.7, 1.5, dirt2.g), bare * 0.88);
		}
		if (wall) {
			// salt and verdigris run down from every joint, and the water once stood knee high
			float run = texture(grime, vec2(wuv.x * 0.55, wuv.y * 0.035)).r * 0.6 + texture(grime, vec2(wuv.x * 1.7 + 0.3, wuv.y * 0.06)).g * 0.4;
			col = mix(col, vec3(0.055, 0.17, 0.145), smoothstep(0.52, 0.68, run) * 0.55 * dark);
			float tide = v_pos.y - 0.85 - (dirt2.r - 0.5) * 0.22;
			float below = (1.0 - smoothstep(-0.02, 0.03, tide)) * step(-0.3, v_pos.y);
			col *= mix(1.0, 0.52, below * dark);
			col = mix(col, vec3(0.16, 0.20, 0.17), smoothstep(0.05, 0.0, abs(tide)) * 0.45 * dark * step(-0.3, v_pos.y));
		} else if (!up) {
			col *= mix(1.0, 0.62, dark);           // ceilings go up into the dark
			col = mix(col, vec3(0.045, 0.13, 0.115), smoothstep(0.60, 0.80, dirt2.b * 0.6 + dirt.b * 0.4) * 0.35 * dark);
		}
	}
	float cav = 1.0;
	float mirror = 0.0;
	vec3 n = NORMAL;
	if (detail > 0.5) {
		vec4 nm = texture(tex_normal, vec3(uv, float(v_layer)));
		vec2 nxy = (nm.ag * 2.0 - 1.0) * info.w;
		rough = nm.r;
		cav = nm.b;
		vec3 dp1 = dFdx(VERTEX);
		vec3 dp2 = dFdy(VERTEX);
		vec2 du1 = dFdx(UV);
		vec2 du2 = dFdy(UV);
		vec3 p2 = cross(dp2, NORMAL);
		vec3 p1 = cross(NORMAL, dp1);
		vec3 t = p2 * du1.x + p1 * du2.x;
		vec3 b = p2 * du1.y + p1 * du2.y;
		float inv = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-12));
		n = normalize(NORMAL * sqrt(max(1.0 - dot(nxy, nxy), 0.05)) + (t * nxy.x - b * nxy.y) * inv);
	}
	// grime creeps out of the painted shadows
	float soot = smoothstep(0.95, 0.35, shade + (dirt2.g - 0.5) * 0.55) * 0.5;
	col = mix(col, col * vec3(0.42, 0.36, 0.40), soot);
	if (info.z > 0.0) {
		float m = smoothstep(0.62, 0.74, dirt.g * 0.75 + dirt2.r * 0.35 + (up ? 0.06 : -0.06) - shade * 0.10 + (1.0 - tex.a) * 0.12) * info.z;
		vec3 moss = detail > 0.5 ? texture(tex_albedo, vec3(wuv * 0.55, 17.0)).rgb : vec3(0.10, 0.14, 0.05);
		col = mix(col, moss * 0.8, m * 0.85);
		rough = mix(rough, 0.95, m);
	}
	float wet = up ? max(max(info.y, wet_all), dark_wet[v_layer] * dark) : 0.0;
	if (wet > 0.0) {
		float pud = smoothstep(0.47, 0.60, dirt.b * 0.72 + dirt2.b * 0.28 + (wet - 0.5) * 0.35 - tex.a * 0.10);
		col *= mix(1.0, 0.55, pud);
		rough = mix(rough, 0.07, pud);
		n = normalize(mix(n, NORMAL, pud * 0.92));
		if (dark > 0.0) {
			// also between the puddles the floor is damp and shines a little
			rough = mix(rough, min(rough, mix(0.30, 0.03, pud)), dark);
			col *= mix(1.0, mix(0.62, 0.30, pud), dark);
			mirror = mix(0.30, 1.0, pud) * dark;
		}
	}
	vec3 mirrored = vec3(0.0);
	float shine = 0.0;
	float glow_kind = floor(v_glow);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 lit = world_light(v_pos, normalize(mix(v_nrm, wn, 0.8)));
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.5) * (up ? 0.12 : 0.35);
	if (mirror > 0.0) {
		// Wet floors throw the light of the room back: a walk through the baked light along the mirrored view. Cheap, works on every quality level.
		vec3 eye = CAMERA_POSITION_WORLD;
		vec3 away = reflect(normalize(v_pos - eye), normalize(mix(v_nrm, wn, 0.5) + vec3(dirt2.r - 0.5, 0.0, dirt2.g - 0.5) * 0.05));
		vec3 back = vec3(0.0);
		for (int i = 0; i < 5; i++) {
			back += world_light(v_pos + away * (1.2 + float(i) * 1.5), vec3(0.0)) * (0.34 - float(i) * 0.05);
		}
		float fres = 0.06 + 0.94 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		mirrored = back * fres * mirror * 0.30;
		shine = mirror;
	}
	ALBEDO = mix(col, vec3(0.30, 0.31, 0.36), shine * 0.55);
	METALLIC = shine * 0.85;
	EMISSION = col * lit * shade * cav + lit * rim * 0.22 * shade + mirrored * shade;
	AO = shade * cav;
	AO_LIGHT_AFFECT = 0.35;
	if (glow_kind > 0.5) {
		float on = glow_kind < 1.5 ? 1.0 : power;
		float s = fract(v_glow) * 4.0;
		if (glow_kind > 2.5) {
			float buzz = fract(sin(floor(TIME * 14.0) + floor(v_pos.x * 0.25) * 7.0 + floor(v_pos.z * 0.25) * 3.0) * 43758.5);
			on *= buzz > 0.985 ? 0.45 : 1.0;
		}
		vec3 g = pow(COLOR.rgb, vec3(2.2));
		on *= mix(1.0, 0.42, dark);                // tired tubes
		ALBEDO = mix(g * 0.35, vec3(0.0), on);
		EMISSION = mix(g * (0.05 + lit * 0.25), g * (0.9 + s), on);
		rough = 0.3;
		AO = 1.0;
	}
	NORMAL = n;
	ROUGHNESS = rough;
	SPECULAR = mix(0.42, 1.0, mirror);
}

void light() {
	float d = toy_ramp(dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float g = mix(260.0, 10.0, sqrt(ROUGHNESS));
	SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), g) * mix(1.6, 0.05, sqrt(ROUGHNESS)) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT * step(0.0, dot(NORMAL, LIGHT));
}
