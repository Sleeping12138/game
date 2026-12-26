shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
varying flat float kind;
varying flat vec4 tint;
void vertex(){
	kind=INSTANCE_CUSTOM.x;
	tint=COLOR;
}
void fragment(){
	vec2 z=UV*2.-1.;
	vec2 v=abs(z);
	float r=dot(z,z);
	float a=0.;
	float w=0.;
	if(kind<.5){
		// A diamond point with a bifurcated tail along local -X.
		float shape=1.-abs(UV.x-.74)*mix(1.36,3.85,step(.74,UV.x));
		a=(1.-smoothstep(.54,1.,v.y/max(.01,shape)))*smoothstep(.0,.28,UV.x);
		w=(1.-smoothstep(.11,.48,v.y))*smoothstep(.14,.72,UV.x);
	}else if(kind<1.5){
		float g=exp(-5.6*r);
		float x=1.-smoothstep(.0,.045+.109*g,v.y);
		float y=1.-smoothstep(.0,.038+.128*g,v.x);
		a=((x+y)*.88+g*.76)*(1.-smoothstep(.03,.99,r));
		w=max(x,y)*.64+g;
	}else if(kind<2.5){
		a=pow(1.-smoothstep(.0,.98,r),3.);
	}else{
		// Fractured tapered splinter. Width has an abrupt step above the root.
		float k=UV.x;
		float s=abs(z.y+.16*sin(7.*k)-.14);
		float cut=(1.-k)*(.97-.37*step(.29,k));
		a=(1.-smoothstep(.7,.99,s/max(.001,cut)))*smoothstep(.0,.24,k);
		w=step(s,cut*.28)*(1.-smoothstep(.39,.82,k));
	}
	ALBEDO=mix(tint.rgb,vec3(1.,.979,.80),clamp(w,0.,1.));
	ALPHA=tint.a*min(1.,a);
}
