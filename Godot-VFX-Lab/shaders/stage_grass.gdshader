// Derived from Dylearn's Grass.gdshader (MIT, Copyright (c) 2026 Dylearn).
// Tufts use staggered wind clocks. Actor wake removed for the lab.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://shaders/stage_clouds.gdshaderinc"

uniform float height : hint_range(0.08, 0.70) = 0.41;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 moss : source_color = vec4(0.36,0.63,0.36,1.0);
uniform vec4 heath : source_color = vec4(0.64,0.63,0.30,1.0);
uniform vec4 ash : source_color = vec4(0.61,0.43,0.29,1.0);
uniform vec4 ruin : source_color = vec4(0.30,0.55,0.41,1.0);

uniform float wind_speed : hint_range(0.0, 3.0) = 1.0;
uniform float wind_strength : hint_range(0.0, 1.0) = 0.55;
uniform bool quantised = true;
uniform float framerate = 12.0;
uniform bool simple_wind = false;
uniform float elapsed;
uniform float phase;

varying vec3 pigment;
void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	// As in Dylearn's demo, each clump updates at its own sub-frame phase.
	float seed = INSTANCE_CUSTOM.r;
	float fps = max(framerate, 1.0);
	float t = quantised ? floor(elapsed * fps + seed) / fps : elapsed;
	t *= wind_speed;
	vec2 p = origin.xz * 0.37 + phase;
	float gust = cloud_field(p - vec2(0.68,0.25) * t);
	if (!simple_wind) {
		float gust2 = cloud_field(p * 0.8 - vec2(0.66,-0.10) * t);
		gust = min(1.0, gust * gust2 + 0.25);
	}
	float sway = 2.0 * gust - 1.0;
	float twitch = sin(t * 3.7 + seed * TAU);
	vec2 wind = vec2(0.94, 0.34) * (sway + 0.24) + vec2(0.14, 0.14) * twitch;

	float wet = INSTANCE_CUSTOM.g;
	float h = height * mix(0.68, 1.19, INSTANCE_CUSTOM.a) * (1.0 + 0.21 * wet);
	float fraction = VERTEX.y;
	VERTEX.xz *= mix(0.74, 1.09, seed);
	VERTEX.xz += h * fraction * (wind_strength * wind * fraction);
	VERTEX.y = h * fraction;

	float habitat = INSTANCE_CUSTOM.b;
	vec3 leaf = mix(moss.rgb, heath.rgb, step(0.16, habitat));
	leaf = mix(leaf, ash.rgb, step(0.50, habitat));
	leaf = mix(leaf, ruin.rgb, step(0.83, habitat));
	leaf = mix(leaf, moss.rgb, wet * 0.61);
	float light_level = cloud_light(origin.xz, elapsed, phase);
	pigment = leaf * tint.rgb * mix(0.83, 1.1, seed) * light_level;
	pigment *= 0.9 + 0.1 * UV.x;
	NORMAL = vec3(0.0,1.0,0.0);
}

void fragment() {
	// Quantise root, blade and fresh tip without a lighting pass per torch.
	float step_light = 0.58 + 0.41 * step(0.26, UV.y) + 0.18 * step(0.79, UV.y);
	ALBEDO = pigment * step_light + vec3(0.075,0.036,0.0) * step(0.79, UV.y);
	ROUGHNESS = 1.0;
}
