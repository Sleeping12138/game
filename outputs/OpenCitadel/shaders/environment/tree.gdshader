shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/environment/tree_style.gdshaderinc"
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 hero;
varying vec3 face_tint;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float leaves = step(COLOR.r, COLOR.g);
	float weight = smoothstep(0.2, 4.5, VERTEX.y) * leaves;
	world.xz += bend(world, weight);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	hero = (VIEW_MATRIX * vec4(player + vec3(0.0, 0.88, 0.0), 1.0)).xyz;
	vec3 base = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		base = sqrt(base);
	}
	// Shared geometry, slightly cooler or warmer needles per planting angle.
	float warmth = normalize(MODEL_MATRIX[0].xyz).x;
	base *= vec3(1.0) + leaves * warmth * vec3(0.18, 0.015, -0.12);
	face_tint = base * tint * sky(world.xz);
}

void fragment() {
	if (silhouette(VERTEX, hero, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = face_tint;
}

void light() {
	DIFFUSE_LIGHT += ALBEDO * (LIGHT_COLOR / PI) * toon(dot(NORMAL, LIGHT)) * ATTENUATION;
}
