shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never,world_vertex_coords;
uniform float clock;
varying vec2 centered;
varying float phase;
float h(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
void vertex(){
	float k=dot(VERTEX.xz,vec2(3.18,4.73))+VERTEX.y;
	phase=fract(clock*(.31+.08*fract(k))+k*.223);
	float size=(.28+phase*1.17)*length(UV);
	VERTEX+=vec3(phase*(.5+.62*sin(k+phase*3.)),phase*size*2.64,phase*cos(k*2.)*.37);
	VERTEX+=size*(INV_VIEW_MATRIX[0].xyz*sign(UV.x)+INV_VIEW_MATRIX[1].xyz*sign(UV.y));
	centered=sign(UV);
}
void fragment(){
	vec2 g=floor(centered*24.)/24.;
	float n=h(g+floor(phase*6.)*.008);
	float soot=h(floor(g*5.-vec2(0.,phase*2.)));
	float a=1.-smoothstep(.28,.86,length(g)+.11*n+.14*soot);
	vec3 color=mix(vec3(.97,.52,.25),vec3(.105,.081,.145)+.12*soot,smoothstep(.0,.45,phase));
	ALBEDO=OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));
	ALPHA=a*.32*sin(phase*3.14159);
}
