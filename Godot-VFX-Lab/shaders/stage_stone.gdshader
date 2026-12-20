// World-space 1/6 m pigment field from OpenCitadel soil.gdshader.
shader_type spatial;
render_mode unshaded, cull_back;
uniform int stage_mode = 1;
uniform sampler2D contact_map : filter_linear, repeat_disable;
varying vec2 land;
void vertex(){
	land=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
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
float pool(vec2 pos, vec2 lamp) {
	vec2 d=pos-lamp;
	return 1.-smoothstep(.0,2.6,dot(d,d));
}
void fragment() {
	vec3 base;
	if(stage_mode==1){
		vec2 p=floor(land*6.)/6.;
		float coarse=wash(p*.31+3.0);
		float fleck=wash(p*1.27);
		float g=hash2(p);
		float variation=(coarse-.5)*.69+(fleck-.5)*.29+(g-.5)*.088;
		// Broken paving at the heart of the glade. Rounded, chamfered edges
		// and staggered seams follow the world's metre grid, not the camera.
		vec2 tile=land*vec2(1.28,1.58);
		tile.x+=.5*mod(floor(tile.y),2.);
		vec2 edge=abs(fract(tile)-.5);
		float border=max(max(edge.x,edge.y),(edge.x+edge.y)*.545);
		float stone=hash2(floor(tile));
		float radius=length(land);
		float coverage=radius+variation*2.8+.53*(stone-.5);
		float bed=smoothstep(2.1,3.7,coverage);
		float crack=smoothstep(.467,.50,border);
		vec3 slate=mix(vec3(.174,.210,.256),vec3(.202,.263,.314),stone);
		slate+=vec3(.012,.021,.016)*step(.442,border)*step(.0,tile.y-floor(tile.y)-.4);
		slate*=1.-.21*crack;
		vec3 turf=mix(vec3(.085,.160,.162),vec3(.166,.294,.237),coarse);
		base=mix(slate,turf,bed);
		base+=.012*floor(variation*6.)+(g-.5)*.024;
		base+=vec3(.02,.043,.022)*step(.922,g)*step(.50,coarse);
		float canopy=smoothstep(3.0,6.8,radius+variation*3.3);
		base*=1.-.30*canopy;
		vec2 board=vec2(dot(land,vec2(-.70710678)),dot(land,vec2(-.70710678,.70710678)));
		float lamps=pool(board,vec2(-3.53,1.55))+pool(board,vec2(3.84,1.12));
		base+=vec3(.32,.136,.032)*lamps;
		float occlusion=texture(contact_map,land/48.+.5).r;
		base*=1.-occlusion*.64;
	} else {
		vec2 q=abs(fract(land)-.5);
		float grid=smoothstep(.490,.495,max(q.x,q.y));
		float spot=1.-smoothstep(1.,10.,length(land));
		base=stage_mode==0 ? vec3(.119,.135,.159)+.054*spot+.023*grid : vec3(.805,.829,.856)+.055*spot-.04*grid;
	}
	base=max(base,vec3(.012));
	ALBEDO=OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
}
