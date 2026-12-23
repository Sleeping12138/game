shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/environment/relief_window.gdshaderinc"

uniform vec3 hero = vec3(0.0, -10000.0, 0.0);
uniform vec3 flash_color : source_color;
uniform float roughness;
uniform float flash = 0.0;
varying vec4 foreground;

void vertex() {
	vec3 delta = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - hero;
	// Center the window on the torso, but test depth from the feet so the
	// inside of a large mesh cannot cover the lower half of the hero.
	vec3 relative = mat3(VIEW_MATRIX) * delta;
	relative.y -= 0.91 * VIEW_MATRIX[1].y;
	foreground = vec4(relative, delta.y);
}

void fragment() {
	// Use the terrain's dither only where the mesh is in front of the hero.
	if (relief_window(foreground.xyz, foreground.w, abs(VIEW_MATRIX[1].y), FRAGCOORD.xy)) {
		discard;
	}
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness;
	EMISSION = flash_color * flash;
}
