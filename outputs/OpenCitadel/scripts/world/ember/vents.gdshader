shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never,world_vertex_coords;
uniform float clock;
uniform vec3 hero;
uniform vec2 arena;
uniform float focus;
uniform sampler2D noise_tex:filter_linear_mipmap,repeat_enable;
varying float fade;
varying vec2 centered;
varying float phase;
float h(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
void vertex(){
	fade=(1.-smoothstep(14.,23.,length(VERTEX.xz-hero.xz)))*(1.-.77*focus);
	vec3 ray=normalize(INV_VIEW_MATRIX[2].xyz);
	vec3 gap=VERTEX-hero-vec3(0.,.94,0.);
	float fore=dot(gap,ray);
	if(fore>.3)fade*=smoothstep(1.33,2.03,length(gap-fore*ray));
	if(distance(VERTEX.xz,arena)<21. && VERTEX.y>hero.y+.6){
		if(distance(hero.xz,arena)>24. && dot(arena-hero.xz,normalize(ray.xz))>9.)fade=0.;
		if(focus>.12 && dot(VERTEX.xz-arena,normalize(ray.xz))>1.89)fade=0.;
	}
	float k=dot(VERTEX.xz,vec2(3.18,4.73))+VERTEX.y;
	phase=fract(clock*(.31+.08*fract(k))+k*.223);
	float size=(.28+phase*1.42)*length(UV)*step(.001,fade);
	VERTEX+=vec3(phase*(.5+.62*sin(k+phase*3.)),phase*size*2.64,phase*cos(k*2.)*.37);
	VERTEX+=size*(INV_VIEW_MATRIX[0].xyz*sign(UV.x)+INV_VIEW_MATRIX[1].xyz*sign(UV.y));
	centered=sign(UV);
}
void fragment(){
	vec2 g=floor(centered*24.)/24.;
	float n=h(g+floor(phase*6.)*.008);
	float soot=h(floor(g*5.-vec2(0.,phase*2.)));
	vec2 swirl=texture(noise_tex,.194*g+vec2(.084*phase,.183*phase)).rg;
	float a=1.-smoothstep(.12,.89,length(g)+.081*n+.101*soot+.34*(swirl.g-.49));
	vec3 color=mix(vec3(.97,.52,.25),vec3(.105,.081,.145)+.12*soot,smoothstep(.0,.45,phase));
	ALBEDO=OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));
	ALPHA=a*(.124+.28*swirl.r)*sin(phase*3.14159)*fade;
}
