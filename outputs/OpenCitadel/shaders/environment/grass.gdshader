// Derived from Dylearn's Grass.gdshader (MIT, Copyright (c) 2026 Dylearn).
// A tuft is opaque geometry. The roots stay anchored as the tips follow
// two diverging wind fields, a local sway, and the trail of the player's feet.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://shaders/environment/grass_clouds.gdshaderinc"
#include "res://shaders/environment/relief_window.gdshaderinc"

uniform float height : hint_range(0.08, 0.70) = 0.41;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 moss : source_color = vec4(0.39,0.75,0.43,1.0);
uniform vec4 heath : source_color = vec4(0.75,0.72,0.32,1.0);
uniform vec4 ash : source_color = vec4(0.68,0.41,0.24,1.0);
uniform vec4 ruin : source_color = vec4(0.32,0.67,0.46,1.0);

uniform float wind_speed : hint_range(0.0, 3.0) = 1.0;
uniform float wind_strength : hint_range(0.0, 1.0) = 0.55;
uniform float foot_radius : hint_range(0.25, 2.0) = 1.12;
uniform bool quantised = true;
uniform float framerate = 12.0;
uniform bool simple_wind = false;
uniform int debug_mode : hint_range(0,3) = 0;
uniform float elapsed;
uniform float phase;
uniform vec3 foot = vec3(0.0, -1000.0, 0.0);
uniform vec3 trail = vec3(0.0, -1000.0, 0.0);

varying vec3 pigment;
varying vec3 inspection;
varying vec4 foreground;

float foot_mask(vec3 diff) {
	// Ignore a player jumping overhead or walking on the bridge.
	diff.y *= 1.6;
	float distance_ratio = length(diff) / max(foot_radius, 0.01);
	return 1.0 - smoothstep(0.05, 1.0, distance_ratio);
}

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

	vec3 delta = origin - foot;
	vec3 wake = origin - trail;
	float push = foot_mask(delta);
	float echo = 0.74 * foot_mask(wake);
	float crush = max(push, echo);
	vec2 away = delta.xz * push + wake.xz * echo;
	away *= inversesqrt(max(dot(away,away), 0.002));

	float wet = INSTANCE_CUSTOM.g;
	float h = height * mix(0.64, 1.38, INSTANCE_CUSTOM.a) * (1.0 + 0.21 * wet);
	float fraction = VERTEX.y;
	VERTEX.xz *= mix(0.74, 1.09, seed);
	VERTEX.xz += h * fraction * (wind_strength * wind * fraction + away * crush * 0.84);
	VERTEX.y = h * fraction * (1.0 - 0.84 * crush);

	// Clip only grass growing on an intervening shelf. Use the root height
	// to keep blades on the hero's own floor intact, including when bent.
	vec3 point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	foreground=vec4(mat3(VIEW_MATRIX)*(point-foot-vec3(0.,.91,0.)),origin.y-foot.y);
	float habitat = INSTANCE_CUSTOM.b;
	vec3 leaf = mix(moss.rgb, heath.rgb, step(0.16, habitat));
	leaf = mix(leaf, ash.rgb, step(0.50, habitat));
	leaf = mix(leaf, ruin.rgb, step(0.83, habitat));
	leaf = mix(leaf, moss.rgb, wet * 0.61);
	float light_level = cloud_light(origin.xz, elapsed, phase);
	pigment = leaf * tint.rgb * mix(0.83, 1.1, seed) * light_level;
	pigment *= mix(vec3(.67,.78,.96),vec3(1.11,1.05,.85),smoothstep(.12,.92,UV.y+seed*.17));
	pigment*=vec3(.69,.739,.82);
	pigment *= .85 + .22 * UV.x;
	pigment *= mix(.77,1.16,smoothstep(.4,.74,cloud_field(floor(origin.xz*5.)*.074)));
	inspection = vec3(gust, crush, light_level);
	NORMAL = vec3(0.0,1.0,0.0);
}

void fragment() {
	if (foreground.w>.22 && relief_window(foreground.xyz,foreground.w,abs(VIEW_MATRIX[1].y),FRAGCOORD.xy)) { discard; }
	// Quantise root, blade and fresh tip without a lighting pass per torch.
	float step_light = 0.58 + 0.41 * step(0.26, UV.y) + 0.18 * step(0.79, UV.y);
	ALBEDO = pigment * step_light + vec3(0.075,0.036,0.0) * step(0.79, UV.y);
	EMISSION=vec3(.001,.029,.054)+ALBEDO*vec3(.09,.125,.101)*smoothstep(.0,.75,UV.y);
	ROUGHNESS = 1.0;
	if (debug_mode > 0) {
		ALBEDO = vec3(0.0);
		if (debug_mode == 1) {
			EMISSION = mix(vec3(0.10, 0.25, 0.58), vec3(1.0, 0.86, 0.19), inspection.x);
		} else if (debug_mode == 2) {
			EMISSION = mix(vec3(0.17, 0.44, 0.4), vec3(1.0, 0.10, 0.04), inspection.y);
		} else {
			EMISSION = vec3((inspection.z - 0.76) / 0.24);
		}
	}
}
