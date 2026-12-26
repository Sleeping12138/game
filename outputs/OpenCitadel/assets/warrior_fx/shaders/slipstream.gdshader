shader_type spatial;
render_mode blend_mix,unshaded,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
varying flat vec4 params;
void vertex(){params=INSTANCE_CUSTOM;}
void fragment(){
	float kind=params.x;
	float u=UV.x;
	float v=UV.y*2.-1.;
	float seed=params.z;
	float f=sin(3.141593*u);
	float x=abs(v+params.w*.58*(1.-2.*f));
	float amt=0.;
	vec3 tint=vec3(0.);
	vec3 orange=vec3(1.,.25,.034);
	vec3 gold=vec3(1.,.75,.105);
	vec3 cream=vec3(1.,.99,.78);
	vec3 ink=vec3(.196,.019,.016);
	if(kind<.5){
		float k=clamp(min(u*1.35,(1.-u)*3.95),.001,1.);
		float g=abs(v)/k;
		tint=mix(orange,gold,step(.25,seed));
		tint=mix(tint,cream,(1.-smoothstep(.24,.52,g))*step(.2,u));
		amt=(1.-smoothstep(.32,.82,g))*smoothstep(.0,.33,u);
	}else if(kind<1.5){
		float w=abs(v+.19*step(.39,u)*f);
		float k=min(min(u*3.2,(1.-u)*2.41),.71);
		float d=w/max(k,.003);
		tint=mix(mix(ink,vec3(.76,.08,.012),step(.54,seed)),orange,smoothstep(.29,.64,d));
		tint=mix(tint,gold,step(.78,d));
		amt=1.-smoothstep(.87,.995,d);
	}else if(kind<2.5){
		float p=max(.003,pow(f,.7));
		float l=x/p;
		tint=mix(orange,cream,1.-smoothstep(.03,.208,l));
		amt=(1.-smoothstep(.05,.69,l))*(1.-smoothstep(.67,.98,u));
	}else{
		float p=max(.002,min(u*4.,1.-u));
		float streak=abs(v+params.w*.38*f)/p;
		float blade=1.-smoothstep(.55,.78,streak);
		float chip=1.-smoothstep(.014,.07,abs(streak-.46));
		tint=mix(orange,gold,1.-smoothstep(.21,.37,streak));
		tint=mix(tint,cream,max(chip,1.-smoothstep(.031,.145,streak)));
		amt=max(blade,chip)*smoothstep(.0,.17,u)*(1.-smoothstep(.72,1.,u));
	}
	ALBEDO=tint;
	ALPHA=amt*params.y;
}
