shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/stage_style.gdshaderinc"
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 face_tint;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float leaves = step(COLOR.r, COLOR.g);
	float weight = smoothstep(0.2, 4.5, VERTEX.y) * leaves;
	world.xz += bend(world, weight);
	// Sink foreground rows below the stage when orbiting past their crowns.
	// No alpha pass, no screen or depth texture and no actor information.
	vec3 root = mat3(VIEW_MATRIX) * MODEL_MATRIX[3].xyz;
	float clear = smoothstep(3.45,6.4,abs(root.x));
	float limit = max(0.,-root.y - 2.36);
	float cut = max(0.,4.65*length(MODEL_MATRIX[1].xyz) - limit);
	world.y -= cut * (1.-clear) * smoothstep(-.28,1.25,root.z);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	vec3 base = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		base = sqrt(base);
	}
	// Shared geometry, slightly cooler or warmer needles per planting angle.
	float warmth = normalize(MODEL_MATRIX[0].xyz).x;
	base *= vec3(1.0) + leaves * warmth * vec3(0.18, 0.015, -0.12);
	face_tint = base * tint * sky(world.xz);
	// Vary the value and hue of adjacent copses and subdue the far forest.
	float distance_fade = smoothstep(6.,19.,length(world.xz));
	face_tint *= 1. - .37*distance_fade;
	face_tint *= .78+.20*sin(MODEL_MATRIX[3].x*2.43+MODEL_MATRIX[3].z+.35);
	face_tint += (OUTPUT_IS_SRGB ? vec3(.012,.052,.092) : vec3(.001,.007,.013)) * (.4 + .68*distance_fade);
}

void fragment() {
	ALBEDO = face_tint;
}

void light() {
	DIFFUSE_LIGHT += ALBEDO * (LIGHT_COLOR / PI) * toon(dot(NORMAL, LIGHT)) * ATTENUATION;
}
