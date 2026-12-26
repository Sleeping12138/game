shader_type spatial;
render_mode unshaded;
#include "res://forest_skills/skin.gdshaderinc"
void vertex() {
	if (palette_enabled) {
		apply_pose(CUSTOM0, VERTEX, NORMAL, TANGENT, BINORMAL);
	}
}
void fragment() {
	vec3 red = vec3(1.0, 0.15686, 0.07843);
	ALBEDO = OUTPUT_IS_SRGB ? red : pow(red, vec3(2.2));
}
