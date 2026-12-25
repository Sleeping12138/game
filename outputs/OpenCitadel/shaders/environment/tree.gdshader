shader_type spatial;
render_mode specular_disabled, cull_disabled;
#include "res://shaders/environment/tree_style.gdshaderinc"
uniform sampler2D atlas : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float gain : hint_range(0.0, 2.0) = 1.21;
uniform float sky_fill : hint_range(0.0, 0.5) = 0.17;
varying vec3 face_tint;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Three spruce sprays and one bark tile share the same 2x2 atlas.
	float leaves = 1.0 - step(0.5, UV.x) * step(0.5, UV.y);
	float weight = smoothstep(0.2, 4.5, VERTEX.y) * leaves;
	world.xz += bend(world, weight);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	float shade = OUTPUT_IS_SRGB ? sqrt(COLOR.r) : COLOR.r;
	float warmth = normalize(MODEL_MATRIX[0].xyz).x;
	vec3 variation = vec3(1.0) + leaves * warmth * vec3(0.102, 0.045, -0.095);
	face_tint = shade * tint * variation * sky(world.xz);
	face_tint *= mix(vec3(1.02,1.0,1.0),vec3(.87,1.02,.96),leaves);
	face_tint *= mix(.75,1.09,smoothstep(0.,3.,VERTEX.y));
}

void fragment() {
	vec4 texel = texture(atlas, UV);
	if (texel.a < 0.45) {
		discard;
	}
	ALBEDO = face_tint * texel.rgb * gain;
	// A soft sky contribution keeps shaded needles readable under the moonlight.
	EMISSION = ALBEDO * vec3(0.86, 1.0, 1.04) * sky_fill;
}

void light() {
	DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * toon(dot(NORMAL, LIGHT)) * ATTENUATION;
}
