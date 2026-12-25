shader_type spatial;
render_mode cull_disabled,unshaded,blend_add,depth_draw_never,shadows_disabled,fog_disabled;
uniform bool motes=false;
uniform float clock=0.;
varying float seed;
void vertex(){
	vec3 at=MODEL_MATRIX[3].xyz;
	seed=dot(at.xz,vec2(3.93,5.107));
	vec2 extent=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	if(motes){
		at+=vec3(.26*sin(clock*.65+seed),.24*sin(clock*.94+seed*3.27),.29*cos(clock*.38+seed));
		POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(at,1.)+vec4(VERTEX.xy*extent,0.,0.));
	}else{
		float h=(VERTEX.y+.5)*extent.y;
		at+=vec3(-.39,1.,-.48)*h;
		at+=vec3(-.43837,0.,-.89879)*(VERTEX.x*extent.x+.12*sin(clock*.31+seed));
		POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(at,1.);
	}
}
void fragment(){
	float sl=sin(clock*1.54+seed);
	if(motes){
		float d=2.*length(UV-.5);
		float pulse=.08+.92*pow(.5+.5*sl,2.);
		ALBEDO=mix(vec3(.62,.96,.83),vec3(1.,.72,.17),step(.32,fract(seed)));
		ALPHA=pulse*(1.-smoothstep(.04,.27,d)+.19*(1.-smoothstep(.27,.93,d)));
	}else{
		float a=UV.x;
		float pen=smoothstep(0.,.19,a)*(1.-smoothstep(.67,1.,a));
		float threads=1.-smoothstep(.021,.06,abs(a-.21));
		float b=1.-UV.y;
		ALBEDO=vec3(.31,.79,1.);
		ALPHA=(.111*pen+.059*threads)*(.94+.06*sl)*smoothstep(.0,.36,b)*(1.-smoothstep(.68,1.,b));
	}
}
