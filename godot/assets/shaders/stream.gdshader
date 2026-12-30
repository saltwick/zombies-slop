shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled;
// Moving foam on a lazy river. A ribbon just above the water: UV = (across 0..1, metres down the stream). ice[] = 1 where that metre is frozen.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform float speed = 1.3;
uniform float ice[128];
varying vec3 v_pos;
varying float v_run;
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_run = 1.0 - ice[int(clamp(UV2.x, 0.0, 127.0))];
	VERTEX.y += (sin(v_pos.x * 1.7 + TIME * 1.3) + sin(v_pos.z * 1.3 - TIME)) * 0.018;     // same swell as water.gdshader
}
void fragment() {
	float s = UV.y - TIME * speed;
	float mid = 1.0 - abs(UV.x - 0.5) * 2.0;
	float wob = (texture(grime, vec2(UV.x * 0.3, s * 0.05)).r - 0.5) * 0.22;
	float a = texture(grime, vec2((UV.x + wob) * 1.3, s * 0.045)).g;
	float b = texture(grime, vec2((UV.x - wob) * 2.6 + 0.31, s * 0.085)).r;
	float line = smoothstep(0.50, 0.60, a * 0.6 + b * 0.5);                   // long streaks
	float lane = abs(fract(UV.x * 3.0 + wob * 2.0) - 0.5);
	float dash = smoothstep(0.09, 0.03, lane) * smoothstep(0.35, 0.6, sin(s * 1.3 + floor(UV.x * 3.0) * 2.1) * 0.5 + 0.5); // and short ones that point the way
	float foam = clamp(line * 0.55 + dash * 0.85, 0.0, 1.0) * smoothstep(0.0, 0.25, mid) * v_run;
	float amount = 0.25 + min(dot(world_light(v_pos, vec3(0.0, 1.0, 0.0)), vec3(0.3, 0.59, 0.11)), 1.5);
	ALBEDO = vec3(0.86, 0.97, 0.95);
	EMISSION = vec3(0.86, 0.97, 0.95) * amount * 0.75;
	ALPHA = foam * 0.75;
	ROUGHNESS = 0.4;
}
