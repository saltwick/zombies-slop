shader_type spatial;
render_mode unshaded, cull_back;
// Blocks of the Ice Wall. INSTANCE_CUSTOM = born, damage 0..1, random, 1 = the version that bites. UV = random of the piece, 0 foot .. 1 tip; UV2.x = share of
// health at which this piece breaks off. The light behind the ice comes through where it is thin.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
#include "ground.gdshaderinc"
varying vec3 v_w;
varying vec3 v_n;
varying float v_t;
varying flat vec4 v_d;
void vertex() {
	v_d = INSTANCE_CUSTOM;
	float age = clock - INSTANCE_CUSTOM.x - UV.x * 0.10;
	float k = clamp(age / 0.17, 0.0, 1.0) - 1.0;
	float up = 1.0 + 2.2 * k * k * k + 1.2 * k * k;                      // a bit too far, then back
	float gone = UV2.x > 0.0 && 1.0 - INSTANCE_CUSTOM.y < UV2.x ? 0.0 : 1.0;
	vec3 p = VERTEX;
	p.y = mix(-0.35, p.y, clamp(up, 0.0, 1.2));
	p.xz *= mix(0.75, 1.0, clamp(up, 0.0, 1.0));
	p.x += sin(clock * 70.0 + UV.x * 9.0) * 0.012 * exp(-max(age, 0.0) * 9.0);
	VERTEX = p * gone * step(0.0, age);
	v_t = UV.y;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_n = normalize(mat3(MODEL_MATRIX) * (NORMAL / (s * s)));
}
void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_w);
	vec3 n = normalize(v_n);
	float face = clamp(dot(n, v), 0.0, 1.0);
	vec3 an = abs(n);
	vec2 uv = an.y > max(an.x, an.z) ? v_w.xz : (an.x > an.z ? v_w.zy : v_w.xy);
	vec3 t_in = v - n * dot(v, n);
	vec2 look = an.y > max(an.x, an.z) ? t_in.xz : (an.x > an.z ? t_in.zy : t_in.xy);
	vec4 a = grain((uv - look * 0.30) * 0.23 + v_d.z);                   // clouds deep inside
	vec4 b = grain((uv - look * 0.10) * 0.5 + v_d.z * 3.0);
	vec4 f = grain(uv * 1.3);
	vec3 lit = cold_light(world_light(v_w, n), 0.72);
	vec3 thru = world_light(v_w - v * 1.3, -v);
	vec3 deep = mix(vec3(0.02, 0.15, 0.50), vec3(0.12, 0.48, 0.92), smoothstep(0.15, 0.85, a.g));
	vec3 c = deep;
	c = mix(c, vec3(0.72, 0.93, 1.0), smoothstep(0.78, 0.98, b.a) * 0.55);              // bubbles and veins
	float snow = smoothstep(0.35, 0.75, n.y + (f.g - 0.5) * 0.5) + smoothstep(0.22, 0.0, v_t + (f.g - 0.5) * 0.18) * 0.8;
	c = mix(c, vec3(0.86, 0.95, 1.0), clamp(snow, 0.0, 1.0));
	float dmg = v_d.y;
	if (dmg > 0.01) {                                                     // cracks: a net that spreads with the damage
		vec2 bent = uv + (b.rg - 0.5) * 0.35;
		float big = cells(bent * 0.9 + v_d.z * 9.0, 0.0).y, small = cells(bent * 2.3 + v_d.z * 5.0, 0.0).y;
		float grown = smoothstep(dmg * 1.5, dmg * 1.5 - 0.35, a.r);                      // they run on from where they began
		float net = max((1.0 - smoothstep(0.015, 0.03 + 0.05 * dmg, big)) * grown, (1.0 - smoothstep(0.02, 0.09, small)) * grown * step(0.4, dmg));
		c = mix(c, vec3(0.95, 1.0, 1.03), net);
		c = mix(c, vec3(0.80, 0.92, 1.0), dmg * 0.35);
	}
	float thin = pow(1.0 - face, 1.6) * 0.7 + smoothstep(0.55, 1.0, v_t) * 0.35;
	vec3 o = c * (lit * (0.62 + 0.38 * clamp(n.y * 0.5 + 0.5, 0.0, 1.0)) + 0.17);
	o += vec3(0.16, 0.55, 0.80) * thru * (0.32 + thin * 0.75);
	o += vec3(0.35, 0.65, 0.85) * pow(1.0 - face, 3.0) * 0.40;
	o += vec3(0.85, 0.95, 1.0) * pow(max(0.0, dot(reflect(-v, n), normalize(vec3(0.3, 0.85, 0.35)))), 30.0) * (0.3 + lit) * 1.2;
	if (v_d.w > 0.5) o += vec3(0.25, 0.75, 1.0) * smoothstep(0.86, 0.99, grain(uv * 0.33).a) * (0.45 + 0.25 * sin(clock * 3.0 + v_w.x * 4.0));
	ALBEDO = o;
}
