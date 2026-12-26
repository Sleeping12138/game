shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform float life;
uniform float heat;
uniform sampler2D flow:filter_linear,repeat_enable;
uniform float clock;
uniform float width;
void vertex(){
	float x=sin(3.141593*UV.x);
	VERTEX.xz+=normalize(VERTEX.xz)*((UV.y-.64)*(1.46+1.19*x)*width+.12);
	VERTEX.y+=(UV.y-.57)*(.45+x*.42);
}
void fragment(){
	vec2 uv=UV;
	float head=1.-pow(1.-min(1.,life*3.4),3.);
	float cut=smoothstep(-.01,.078,head-uv.x)*smoothstep(.0,.38,uv.x-.4*life);
	float f=texture(flow,vec2(uv.x+clock*.96,uv.y*.7-uv.x*.74)).g-.5;
	float x=abs(uv.y-.683+.06*f);
	float halo=pow(1.-smoothstep(.0,.315,x),2.);
	float thread=1.-smoothstep(.005,.018,abs(uv.y-.887+.011*f));
	float flick=smoothstep(.01,.16,f+.059);
	ALBEDO=mix(vec3(1.,.165,.012),vec3(1.,.66,.18),thread);
	ALPHA=(halo*(1.+f)+thread*flick*.99)*heat*cut*(1.-smoothstep(.49,.982,life));
}
