shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float fraction = 1.0;
uniform vec4 tint : source_color = vec4(.98, .27, .21, 1.);
uniform float ward = 0.0;
uniform float clearance = 0.0;
uniform float rear_extent = 0.0;

// A single camera-facing quad. The thin gold strip tracks an existing ward.
void vertex() {
	// Reserve space for a long tail only when it projects above the head.
	float rear_rise = max(0.0, -MODELVIEW_MATRIX[2].y) * rear_extent;
	MODELVIEW_MATRIX = mat4(vec4(1., 0., 0., 0.), vec4(0., 1., 0., 0.),
							vec4(0., 0., 1., 0.), MODELVIEW_MATRIX[3]);
	MODELVIEW_MATRIX[3].y += clearance * abs(VIEW_MATRIX[1].z) + rear_rise;
}
void fragment() {
	vec3 base = vec3(.096, .052, .1);
	if (UV.x > .024 && UV.x < .976 && UV.y > .18 && UV.y < .82) {
		float x = (UV.x - .024) / .952;
		base = x < fraction ? tint.rgb : vec3(.24, .125, .16);
		if (x < ward && UV.y < .47) base = vec3(1., .9, .51);
	}
	ALBEDO = base;
}
