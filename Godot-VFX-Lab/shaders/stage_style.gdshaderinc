#include "res://shaders/stage_clouds.gdshaderinc"

uniform float elapsed = 0.0;
uniform float phase = 0.0;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.0;
uniform float wind_strength : hint_range(0.0, 2.0) = 1.0;
uniform vec3 player = vec3(0.0, -10000.0, 0.0);
uniform bool cloud_enabled = true;

float wind_clock() {
	return floor(elapsed * 12.0) * (wind_speed / 12.0);
}

vec2 bend(vec3 world, float weight) {
	float gust = sin(wind_clock() * 2.6 + phase + dot(world.xz, vec2(0.39, 0.28)));
	return vec2(0.072, 0.036) * weight * wind_strength * gust;
}

float sky(vec2 pos) {
	return cloud_enabled ? cloud_light(pos, elapsed, phase) : 1.0;
}


// Three distinct direct-light levels, retaining ambient fill and point lights.
float toon(float n_dot_l) {
	return 0.18 + 0.39 * step(0.11, n_dot_l) + 0.36 * step(0.54, n_dot_l);
}
