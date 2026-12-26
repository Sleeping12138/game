shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float elapsed;
uniform float focus;
uniform vec3 player;
varying float opacity;
varying vec3 hue;
varying float rim;
void vertex(){
	vec3 source=MODEL_MATRIX[3].xyz;
	float kind=INSTANCE_CUSTOM.r;
	float seed_phase=INSTANCE_CUSTOM.g;
	float weight=INSTANCE_CUSTOM.b;
	float k=seed_phase*91.79;
	vec3 axis_x=INV_VIEW_MATRIX[0].xyz;
	vec3 axis_y=INV_VIEW_MATRIX[1].xyz;
	vec2 span=VERTEX.xy;
	vec3 shift=vec3(0.);
	rim=0.;
	opacity=1.;
	if(kind>.85) {
		// World-anchored repeating volume. Panning moves the seam outside view.
		float age=fract(INSTANCE_CUSTOM.a+elapsed*(.084+.057*weight));
		vec2 xz=vec2(seed_phase,weight)*32.+elapsed*vec2(.28,.085)+.38*vec2(sin(age*5.+k),cos(age*4.+k));
		vec2 offset=mod(xz-player.xz+16.,32.)-16.;
		shift=vec3(player.x+offset.x,7.6-8.1*age,player.z+offset.y);
		float radius=length(offset);
		opacity=.69*sin(age*3.14159)*smoothstep(1.3,4.,radius)*(1.-smoothstep(12.,16.,radius));
		span*=vec2(.043,.072)*(.7+weight)*(.77+.41*abs(sin(k+age*16.)));
		axis_y=normalize(axis_y-axis_x*(.52+.49*cos(k+age*8.)));
		hue=mix(vec3(.48,.43,.47),vec3(1.,.79,.56),weight);
	} else if(kind<.16) {
		float age=fract(seed_phase+elapsed*(.18+.11*weight));
		float glow=sin(age*3.14159);
		shift=vec3(.31*sin(k+age*4.6)+age*.53,age*(2.3+2.65*weight),.24*sin(age*5.7+k*3.73));
		opacity=glow*(1.-smoothstep(12.,21.,distance(player,source)));
		span*=vec2(.078,.137)*(.81+.54*weight);
		axis_y=normalize(axis_y+axis_x*(.42*cos(4.6*age+k)+.13));
		span.y*=.58+.93*(1.-age);
		hue=vec3(1.,.35+.49*(1.-age),.055);
	} else {
		float age=fract(seed_phase+elapsed*(.27+.13*weight));
		float burst=clamp((age-.54)*2.18,0.,1.);
		opacity=1.-smoothstep(12.,20.,distance(player,source));
		if(kind<.5){
			// Hot skin around an expanding gas pocket.
			axis_x=vec3(1.,0.,0.);
			axis_y=vec3(0.,0.,1.);
			rim=.1+burst*.30;
			span*=(.45+.52*weight)*(.43+.86*burst);
			hue=vec3(1.,.84,.37);
			opacity*=sin(burst*3.14159);
		} else {
			float fall=clamp(burst*1.68,0.,1.);
			shift=vec3(.17*fall,(1.-fall)*fall*(1.72+1.85*weight),-.12*fall);
			opacity*=sin(fall*3.14159);
			span*=vec2(.12,.16);
			hue=vec3(1.,.91,.38);
		}
	}
	opacity*=1.-.84*focus;
	VERTEX=shift+(axis_x*span.x+axis_y*span.y)*min(1.,opacity*3.);
}
void fragment(){
	float d=length((UV-.5)*vec2(1.,1.+rim*.51));
	float mask=1.-smoothstep(.2,.51,d);
	if(rim>.0)mask=.63*(1.-smoothstep(.012,.064,abs(d-rim)))*smoothstep(-.37,.11,UV.x-.53);
	ALBEDO=OUTPUT_IS_SRGB?hue:pow(hue,vec3(2.2));
	ALPHA=opacity*mask;
}
