shader_type spatial;
render_mode blend_add,unshaded,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform float life=0.;
uniform float heat=.34;
uniform sampler2D flow:filter_linear,repeat_enable;
uniform float clock=0.;
uniform float width=1.;
void vertex(){
	float s=sin(UV.x*3.14159);
	VERTEX.xz+=normalize(VERTEX.xz)*((UV.y-.64)*(1.3+s*.66)*width+.13);
}
void fragment(){
	float v=UV.y;
	float u=UV.x;
	float field=texture(flow,vec2(u*.93-clock*.73,v*.76)).r;
	float r=abs(v-.72-.03*field);
	float a=(1.-smoothstep(.0,.36,r))*(1.-smoothstep(.78,.985,u));
	float end=1.-pow(1.-min(1.,life*3.2),3.);
	float body=smoothstep(.05,.47,u-life*.28)*smoothstep(.0,.11,end-u);
	ALBEDO=vec3(1.,.35,.049);
	ALPHA=heat*body*a*a*(1.-smoothstep(.42,.94,life))*(.46+field);
}
