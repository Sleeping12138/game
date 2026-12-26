shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	vec2 d=UV*2.0-1.0;
	float r=dot(d,d);
	ALBEDO=vec3(.022,.009,.03);
	ALPHA=.32*(1.-smoothstep(.05,1.,r))+.24*(1.-smoothstep(.0,.26,r));
}
