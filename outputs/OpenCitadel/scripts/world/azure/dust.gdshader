shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float elapsed;
uniform vec3 player;
uniform int quality=2;
varying vec4 mote;
varying float mode;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	float seed=INSTANCE_CUSTOM.x;
	mode=INSTANCE_CUSTOM.y;
	float phase=elapsed*(.72+seed*.42)+seed*56.;
	float k=fract(phase*(mode==2.? .48:.16));
	float scale=INSTANCE_CUSTOM.z;
	float alpha=sin(3.14159*k);
	vec3 ink=vec3(.58,.89,1.);
	if(mode==6.){
		p+=vec3(.81*sin(phase*.31),.32+.43*sin(phase*.51),.71*cos(phase*.33));
		ink=vec3(.23,.58,.81);
		alpha=.043+.026*sin(phase*.59);
	}else if(mode==7.||mode==8.){
		ink=mode==7.?vec3(1.,.43,.14):vec3(.27,.52,1.);
		alpha=(mode==7.?.28:.21)*(.88+.12*sin(phase*1.6));
	}else if(mode==2.) {
		// A little rolling haze immediately above falling water.
		p+=vec3(.36*sin(phase*1.1),.97*k,.34*cos(phase*.93));
		alpha*=.157;
		scale*=.8+k*.92;
	} else if(mode==3. || mode==4.) {
		alpha=(.82+.16*sin(1.55*elapsed+seed*14.))*.235;
		ink=mode==3.?vec3(.19,.98,.78):vec3(.67,.4,1.);
	} else {
		p+=vec3(.44*sin(phase),2.63*k,.39*cos(phase*.78));
		if(mode==1.)ink=vec3(.55,1.,.72);
		if(mode==5.)ink=vec3(.94,.61,1.);
		alpha*=.76+.24*sin(phase*2.8);
	}
	float far=1.-smoothstep(17.,quality==2?30.:22.,distance(p,player));
	alpha*=far*step(.5,float(quality));
	if(mode==6.)VERTEX.y*=.32;
	vec3 corner=mat3(INV_VIEW_MATRIX)*vec3(VERTEX.xy*scale,0.);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p+corner,1.);
	mote=vec4(ink,alpha);
}
void fragment(){
	vec2 d=UV*2.-1.;
	float core=1.-smoothstep(.0,1.,length(d));
	float a=core*core;
	if(mode==6.)a*=.82+.18*cos(d.y*7.+d.x*9.);
	if(mode<1.5 || mode==5.) a=.36*core+.97*(1.-smoothstep(.12,.23,max(abs(d.x),abs(d.y))));
	ALBEDO=OUTPUT_IS_SRGB?mote.rgb:pow(mote.rgb,vec3(2.2));
	ALPHA=a*mote.a;
}
