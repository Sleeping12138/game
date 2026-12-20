// Adapted from riverfjs/stylized-tree leaf_cards.gdshader (MIT, 2026 riverfjs)
// and Dylearn's pixel foliage wind (MIT, 2026 Dylearn).
shader_type spatial;
render_mode skip_vertex_transform, specular_disabled, cull_disabled;
#include "res://shaders/environment/tree_style.gdshaderinc"
uniform vec3 jade : source_color = vec3(0.45, 0.73, 0.49);
uniform vec3 honey : source_color = vec3(0.96, 0.73, 0.29);
uniform float sway_angle : hint_range(0.0, 45.0) = 23.0;
varying vec3 hero;
varying vec3 needle_tint;

void vertex() {
	vec3 world = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float seed = INSTANCE_CUSTOM.r;
	world.xz += bend(world, INSTANCE_CUSTOM.b);
	vec3 origin = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	float swing = sin(wind_clock() * 5.2 + phase + seed * TAU);
	float angle = (seed - 0.5) * 2.6 + swing * radians(sway_angle) * wind_strength;
	mat2 rotation = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	// Three opaque needle triangles with their attachment point at local zero.
	VERTEX = origin + vec3((rotation * VERTEX.xy) * size, 0.0);
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	hero = (VIEW_MATRIX * vec4(player + vec3(0.0, 0.88, 0.0), 1.0)).xyz;
	needle_tint = mix(jade, honey, INSTANCE_CUSTOM.g) * sky(world.xz);
}

void fragment() {
	if (silhouette(VERTEX, hero, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = needle_tint;
}

void light() {
	DIFFUSE_LIGHT += ALBEDO * (LIGHT_COLOR / PI) * toon(dot(NORMAL, LIGHT)) * ATTENUATION;
}
