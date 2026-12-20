shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform float fade=1.;
void fragment(){
	vec2 q = (UV-.5)*2.;
	ALBEDO=vec3(.016,.012,.032);
	ALPHA=(1.-smoothstep(.35,1.,dot(q,q)))*.53*fade;
}
