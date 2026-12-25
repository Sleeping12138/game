shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float elapsed;
uniform int style;
float spark(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yxz+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	vec2 uv=UV;
	float t=elapsed;
	vec3 color=vec3(.38,.91,1.);
	float a=0.;
	if(style==0){
		float x=(uv.x-.5)/(1.+.19*uv.y*uv.y)+.5+.012*sin(uv.y*12.-t*3.6);
		float side=abs(x-.5);
		float wave=spark(vec2(floor(x*17.),floor((uv.y-t*.85)*5.)));
		float thread=spark(vec2(floor(x*15.),1.));
		float white=thread*.6+.35*wave+.25*(1.-uv.y)+.29*smoothstep(.7,1.,uv.y);
		float ring=1.-smoothstep(.005,.045,abs(side-.31));
		color=mix(vec3(.08,.42,.55),vec3(.7,1.,1.),white+.31*ring);
		a=(1.-smoothstep(.32,.47,side))*(.68+.3*thread+.14*ring)*smoothstep(.0,.022,uv.y);
		float streak=sin(x*94.+sin(uv.y*9.-t*3.8)*.83);
		color+=vec3(.18,.21,.24)*smoothstep(.87,.99,streak)*(.32+.67*wave);
		color*=.88+.12*thread;
		a*=.82+.14*thread+.13*wave;
		if(uv.y>.93)a+=.14;
	}else if(style==1){
		vec2 p=uv*2.-1.;
		float r=length(p);
		float foam=spark(floor(uv*26.)+floor(t*7.));
		float period=fract(r*2.1-t*1.5+.19*foam);
		float ripples=1.-smoothstep(.06,.22,period);
		a=(.63+ripples*.95+foam*.3)*(1.-smoothstep(.15,1.,r));
		color=mix(vec3(.22,.72,.81),vec3(.84,1.,1.),min(1.,ripples+.38*foam));
	}else if(style==2){
		float ray=sin(uv.x*32.-t*.17+sin(t*.33));
		float core=1.-smoothstep(0.,.49,abs(uv.x-.5));
		a=.301*core*core*(.85+.15*ray)*smoothstep(.0,.26,uv.y)*(1.-smoothstep(.74,1.,uv.y));
	}else{
		a=(1.-smoothstep(.13,.5,length(uv-.5)))*.74;
		color=vec3(.65,.96,1.);
	}
	ALBEDO=OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));
	ALPHA=clamp(a,0.,1.);
}
