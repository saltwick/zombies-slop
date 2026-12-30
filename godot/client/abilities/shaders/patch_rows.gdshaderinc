// The table of patches that client/surfaces.gd keeps: one column per patch. Everything about growing and running out is worked out from it here,
// so a patch costs the script nothing while it lies there.
uniform sampler2D rows : filter_nearest, repeat_disable;
#define HAS_CLOCK
uniform float clock = 0.0;
const int ICE = 0, WATER = 1, LIVE = 2, FIRE = 3, HOLY = 4, HOLY_FIRE = 5, HOLE = 6, STEAM = 7, GAS = 8, BUBBLE = 9, TESLA = 10, FLAME = 11;

float pop_in(float k) {
	k = clamp(k, 0.0, 1.0) - 1.0;
	return 1.0 + 2.2 * k * k * k + 1.2 * k * k;
}
float size_of(float age, float left) {            // share of the full radius
	return pop_in(age / 0.32) * smoothstep(0.0, 0.3, left);
}
float left_of(float end) {
	return end < 0.0 ? 99.0 : end - clock;
}
