shader_type spatial;
render_mode cull_disabled, specular_disabled;

// The GLB stores linear vertex colours. The Compatibility renderer shades
// in sRGB. Keep some indirect light under the brim in either renderer.
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 dye = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(1.0 / 2.2)) : COLOR.rgb;
	ALBEDO = dye * .78;
	ROUGHNESS = .9;
	EMISSION = dye * (OUTPUT_IS_SRGB ? .42 : .16);
}
