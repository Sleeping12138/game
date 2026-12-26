shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_add,fog_disabled;
uniform float clock=0.;
uniform float gain=0.;
uniform float reach=1.;
uniform sampler2D turbulence:filter_linear,repeat_enable;
varying float line;
void vertex(){
	line=VERTEX.y/reach;
	float swing=sin(line*7.-clock*23.);
	VERTEX.xz*=.78+.34*gain+.17*swing;
}
void fragment(){
	float flow=texture(turbulence,vec2(line-clock*1.39,.6)).r;
	float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
	float h=smoothstep(.12,.31,line);
	ALBEDO=mix(vec3(1.,.39,.055),vec3(1.,.96,.74),step(.54,flow+rim*.12));
	ALPHA=clamp(h*(.37+rim*.49+flow*.31)*gain,0.,1.);
}
