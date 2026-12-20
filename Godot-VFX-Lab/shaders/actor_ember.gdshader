shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Rest coordinates of the rigid axe mesh are in the warrior's bind space.
uniform float power : hint_range(0.0,1.0);
uniform vec4 steel : source_color = vec4(1.,.135,.012,1.);
varying float edge;
void vertex() {
	vec3 q = VERTEX - vec3(-.461421,.468274,.025127);
	edge = smoothstep(.085,.165,q.z) * smoothstep(.102,.194,abs(q.y));
	VERTEX += NORMAL * (.003 + .005*edge);
}
void fragment() {
	float rim = pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),2.);
	ALBEDO = steel.rgb * (1.1+.55*rim);
	ALPHA = power * edge * (.86+.14*rim);
}
