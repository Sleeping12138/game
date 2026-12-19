shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float phase;
varying vec2 land;
float hash2(vec2 x) {
	vec3 p=fract(vec3(x.xyx)*vec3(.1031,.11369,.13787));
	p+=dot(p,p.yzx+19.19);
	return fract((p.x+p.y)*p.z);
}
float wash(vec2 p) {
	vec2 i=floor(p),s=fract(p);
	s=s*s*(3.0-2.0*s);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),s.x),mix(hash2(i+vec2(0,1)),hash2(i+1.0),s.x),s.y);
}
void vertex(){
	land=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
void fragment(){
	vec2 p=floor(land*6.)/6.;
	float a=phase;
	float coarse=wash(p*.31+a);
	float fleck=wash(p*1.27);
	float g=hash2(p);
	float variation=(coarse-.5)*.69+(fleck-.5)*.29+(g-.5)*.078;
	float v=sin(.058*p.x+a)+cos(.071*p.y-a)+.38*sin(.094*(p.x+p.y)+a)+variation;
	float w=sin(.063*p.y+a*.72)+cos(.048*p.x+.061*p.y-a)+variation;
	vec3 base=vec3(.244,.422,.374);
	base=mix(base,vec3(.443,.331,.364),smoothstep(.6,.89,-v));
	base=mix(base,vec3(.58,.484,.287),smoothstep(.83,1.1,v));
	base=mix(base,vec3(.302,.375,.482),smoothstep(.94,1.23,w));
	// Discontinuous worn traces, never used as a collision or navigation mask.
	float road=abs(p.x-.51*p.y-4.2*sin(.167*p.y+a)+4.2*sin(a));
	float track=abs(p.y+.79*p.x+4.6*sin(.145*p.x+.53*a)-4.6*sin(.53*a));
	float worn=min(road,track)+(coarse-.5)*2.+.72*fleck;
	float mud=(1.-smoothstep(.83,2.,worn))*(.35+.6*wash(p*.093+a));
	base=mix(base,vec3(.53,.44,.329),mud);
	base=mix(base,vec3(.377,.419,.516),1.-smoothstep(2.4,4.5,length(p)+variation));
	base+=.036*floor(variation*6.)+(g-.5)*.036;
	base+=vec3(.06,.07,.032)*step(.945,g)*step(.52,coarse);
	ALBEDO=base;
	ROUGHNESS=1.;
}
