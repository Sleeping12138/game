shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float elapsed;
uniform int style;
uniform int quality=2;
uniform sampler2D optics : filter_linear_mipmap, repeat_enable;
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
		float fiber=texture(optics,vec2(uv.x*.53,uv.y*.44-t*.69)).b;
		float white=.39*fiber+.24*thread+.21*wave+.22*(1.-uv.y)+.32*smoothstep(.78,1.,uv.y);
		float ring=1.-smoothstep(.005,.045,abs(side-.31));
		color=mix(vec3(.08,.42,.55),vec3(.7,1.,1.),white+.31*ring);
		a=(1.-smoothstep(.32,.47,side))*(.68+.3*thread+.14*ring)*smoothstep(.0,.022,uv.y);
		float streak=sin(x*94.+sin(uv.y*9.-t*3.8)*.83);
		color+=vec3(.18,.19,.21)*smoothstep(.87,.99,streak)*(.15+.68*wave);
		color*=vec3(.85,.93,1.)*(.68+.44*fiber);
		color+=vec3(.16,.24,.23)*(1.-smoothstep(.0,.05,uv.y));
		color*=.88+.12*thread;
		a*=.82+.14*thread+.13*wave;
		if(uv.y>.93)a+=.09;
	}else if(style==1){
		vec2 p=uv*2.-1.;
		float r=length(p);
		float foam=spark(floor(uv*26.)+floor(t*7.));
		float period=fract(r*2.1-t*1.5+.19*foam);
		float ripples=1.-smoothstep(.06,.22,period);
		a=(.47+ripples*.86+foam*.22)*(1.-smoothstep(.15,1.,r));
		color=mix(vec3(.22,.72,.81),vec3(.84,1.,1.),min(1.,ripples+.38*foam));
	}else if(style==2){
		float ray=texture(optics,vec2(uv.x*.59+.007*sin(t*.36),uv.y*.13+t*.012)).b;
		float fine=texture(optics,vec2(uv.x+.008*cos(t*.32),.5+uv.y*.21)).b;
		color=vec3(.298,.769,1.);
		float core=1.-smoothstep(0.,.49,abs(uv.x-.5));
		float filament=smoothstep(.21,.78,ray*.76+fine*.24);
		a=(quality==0?.15:.303)*core*(.26+.78*filament*filament)*smoothstep(.0,.2,uv.y)*(1.-smoothstep(.71,1.,uv.y));
		a+=.049*core*core*smoothstep(.0,.28,uv.y)*(1.-smoothstep(.65,1.,uv.y));
	}else{
		a=(1.-smoothstep(.13,.5,length(uv-.5)))*.74;
		color=vec3(.65,.96,1.);
	}
	ALBEDO=OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));
	ALPHA=clamp(a,0.,1.);
}
