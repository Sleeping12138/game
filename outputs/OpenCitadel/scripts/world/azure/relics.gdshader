shader_type spatial;
render_mode cull_disabled;

uniform vec3 player;
uniform float elapsed;

varying vec3 local;
varying vec3 eye_pos;
varying vec3 hero;
varying float pulse;
varying float mode;

float chips(vec3 p){
	p=fract(p*vec3(.1031,.103,.0973));
	p+=dot(p,p.zxy+33.33);
	return fract((p.x+p.y)*p.z);
}
void vertex(){
	mode=UV.x;
	local=VERTEX;
	float beat=elapsed*2.16;
	pulse=pow(max(0.,cos(beat)),4.)+.42*pow(max(0.,cos(beat-1.04)),15.);
	if(mode>4.5 && mode<6.5){
		if(mode<5.5){
			float angle=elapsed*.34;
			vec2 p=VERTEX.xz+vec2(0.,4.6);
			VERTEX.xz=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*p-vec2(0.,4.6);
			VERTEX.y+=.097*sin(elapsed*1.7);
		}else{
			VERTEX.y+=.135*sin(elapsed*1.29+UV.y);
		}
	}
	hero=(VIEW_MATRIX*vec4(player+vec3(0.,.94,0.),1.)).xyz;
	eye_pos=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	// A small stippled cutout follows the player when orbiting behind a post.
	if(eye_pos.z>hero.z+.14){
		vec2 delta=eye_pos.xy/eye_pos.z*hero.z-hero.xy;
		float dist=length(delta*vec2(1.03,.71));
		if(dist<1.03 && smoothstep(.54,1.04,dist)<chips(floor(vec3(FRAGCOORD.xy,.98)*.65))) discard;
	}
	vec3 ink=COLOR.rgb;
	float grit=chips(floor(local*vec3(13.,12.,13.)));
	float blot=chips(floor(local*vec3(4.,4.,4.)));
	if(mode<1.5){
		float fleck=.82+.12*grit+.14*blot;
		if(mode>.5){
			vec3 fibers=local.yzx*vec3(1.25,15.,14.);
			fleck*=.82+.36*chips(floor(fibers));
		}
		ink*=fleck;
	}else if(mode<2.5){
		ink*=.90+.12*grit+.07*blot;
		ink+=vec3(.043,.057,.095)*pulse;
	}else if(mode<3.5){
		ink*=.87+.35*pulse;
	}else if(mode<4.5){
		float f=fract(elapsed*.344-UV.y*.067);
		ink*=.64+.7*smoothstep(.7,.99,f);
	}else if(mode<6.5){
		float scan=fract((local.y+grit*.23)*.26-elapsed*.34);
		ink*=.92+.1*grit;
		ink+=vec3(.15,.25,.3)*(.76*pulse+smoothstep(.87,.99,scan));
	}else{
		ink*=.95+.10*sin(elapsed*7.+UV.y)+.055*sin(19.*elapsed+local.z*3.);
	}
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB?ink:pow(ink,vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=.68;
	METALLIC=0.;
	AO=1.;
	SPECULAR=.26;
}
