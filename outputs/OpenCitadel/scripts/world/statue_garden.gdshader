shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_lambert, specular_disabled;

// A small conforming wash on the dry tops, in metres from the carving.
// Each patch is rendered only with its own streaming parcel.
#include "res://shaders/environment/grass_clouds.gdshaderinc"
#include "res://ford/spots.gdshaderinc"
varying vec3 site;
void vertex(){site=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
uniform bool spring = false;
uniform bool lantern = false;
uniform bool autumn = false;
uniform float width = 1.0;
float grain(vec2 v) {
	vec3 s=fract(v.xyx*vec3(.1211,.1021,.1191));
	s+=dot(s,s.yzx+33.33);
	return fract((s.x+s.y)*s.z);
}
void fragment(){
	vec2 p=floor(UV*12.)/12.;
	float chip=grain(p);
	float variation=grain(floor(p*2.5))*.48+chip*.36+grain(floor(p*5.))*.16;
	float radius=length(p*vec2(.95,1.03));
	float patch=radius+variation*.72+.18*sin(2.6*p.x+1.9*p.y);
	float trail=(1.-smoothstep(.36,1.08,abs(p.x-.26*sin(p.y*2.))+variation*.38))*smoothstep(.65,1.72,p.y);
	float cover=1.-smoothstep(1.62,3.48,patch-.69*trail);
	float moss=smoothstep(.9,1.76,patch)*(1.-smoothstep(2.45,3.55,patch))*(1.-.8*trail);
	vec3 green=autumn ? vec3(.47,.372,.151) : vec3(.262,.455,.193);
	vec3 soil=mix(vec3(.156,.20,.21),vec3(.326,.317,.263),variation);
	vec3 ink=mix(soil,green,moss*.92);
	ink=mix(ink,vec3(.47,.417,.326),trail*.86);
	ink*=.79+variation*.43+step(.90,chip)*.14;
	vec2 plinth=abs(p)/vec2(width,.84*width);
	float contact=smoothstep(.85,1.53,max(plinth.x,plinth.y)+variation*.18);
	ink*=.44+.56*contact;
	float glow=0.;
	if (spring) {
		vec2 q=UV-vec2(.0,1.31);
		float d=length(q*vec2(.8,1.15));
		float pool=1.-smoothstep(.91,1.11,d+variation*.32);
		vec3 water=mix(vec3(.076,.29,.335),vec3(.14,.58,.59),variation*.52+.45*smoothstep(.38,.91,d));
		float rip=abs(fract(d*3.9+.076*chip)-.5);
		float glint=(1.-smoothstep(.034,.077,rip))*smoothstep(.44,.78,variation);
		water+=vec3(.46,.60,.53)*glint;
		ink=mix(ink,water,pool);
		glow=pool*(.18+.28*glint);
		cover=max(cover,pool);
	}
	ALBEDO=ink*mix(vec3(.53,.65,.81),vec3(1.07,1.12,.99),lit_canopy(site));
	EMISSION=ink*(.07+glow);
	if (lantern) {
		float near_lamp=min(distance(p,vec2(-1.65,.33)),distance(p,vec2(1.52,-1.06)));
		near_lamp=min(near_lamp,1.38*distance(p,vec2(-1.36,1.95)));
		EMISSION+=vec3(.35,.164,.047)*(1.-smoothstep(.1,1.07,near_lamp))*(.76+.24*chip);
	}
	ALPHA=cover*(.82+.16*(1.-contact));
	ROUGHNESS=1.;
}
