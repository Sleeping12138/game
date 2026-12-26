shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/environment/relief_window.gdshaderinc"

#include "res://forest_skills/skin.gdshaderinc"

uniform vec3 hero = vec3(0.0, -10000.0, 0.0);
uniform vec3 flash_color : source_color;
uniform bool large = true;
uniform sampler2D pigment : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D orm_map : filter_linear_mipmap,repeat_disable;
uniform sampler2D light_map : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D normal_map : hint_normal,filter_linear_mipmap,repeat_disable;
uniform float gain = 1.0;
uniform float flash = 0.0;
varying vec4 foreground;

void vertex() {
	if (palette_enabled) {
		apply_pose(CUSTOM0, VERTEX, NORMAL, TANGENT, BINORMAL);
	}
	vec3 delta = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - hero;
	// Center the window on the torso, but test depth from the feet so the
	// inside of a large mesh cannot cover the lower half of the hero.
	vec3 relative = mat3(VIEW_MATRIX) * delta;
	relative.y -= 0.91 * VIEW_MATRIX[1].y;
	foreground = vec4(relative, delta.y);
}

void fragment() {
	// Use the terrain's dither only where the mesh is in front of the hero.
	if (large && relief_window(foreground.xyz, foreground.w, abs(VIEW_MATRIX[1].y), FRAGCOORD.xy)) {
		discard;
	}
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = texture(pigment, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	AO = orm.r;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_map,UV).xyz;
	NORMAL_MAP_DEPTH = .8;
	ROUGHNESS = max(orm.g,.22);
	EMISSION = texture(light_map,UV).rgb * gain + flash_color * flash;
}
