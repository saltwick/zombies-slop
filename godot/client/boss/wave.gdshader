shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The ring that runs over the floor: a knee-high wave in the colour that means jump. Mesh: BossShapes.wave().
instance uniform float gain = 1.0;
instance uniform float reach = 1.0;        // radius now
instance uniform float left = 1.0;         // 1 .. 0 fades at the end of its way
varying vec2 u;
varying float around;
const float DEEP = 1.5;                    // metres from foot to foot
void vertex() {
	u = UV;
	vec2 way = VERTEX.xz;
	around = UV.x * 6.2831853 * reach;
	float bump = 0.82 + 0.18 * sin(around * 1.7 + TIME * 9.0) + 0.1 * sin(around * 4.1 - TIME * 13.0);
	float r = max(0.05, reach + (0.5 - UV.y) * DEEP + VERTEX.y * 0.22);
	VERTEX = vec3(way.x * r, VERTEX.y * 0.62 * bump * left, way.y * r);
}
void fragment() {
	float up = 1.0 - abs(u.y - 0.5) * 2.0;
	float froth = step(0.72 + 0.12 * sin(around * 3.0 + TIME * 7.0), up);
	float slats = step(0.5, fract(around * 0.45));
	vec3 c = mix(vec3(0.95, 0.42, 0.01), vec3(1.0, 0.7, 0.03), slats);
	ALBEDO = mix(c * (0.55 + up), vec3(1.5, 1.35, 0.9), froth) * mix(0.42, 1.0, gain);
	ALPHA = clamp(left * 3.0, 0.0, 1.0) * mix(0.8, 1.0, up);
}
