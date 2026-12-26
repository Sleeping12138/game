shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://shaders/environment/grass_clouds.gdshaderinc"
#include "res://ford/spots.gdshaderinc"
uniform float phase;
uniform vec2 shrine=vec2(-999.);
uniform float shrine_scale=1.;
uniform vec2 ford=vec2(-999.);
uniform bool reduced=false;
float tine(vec2 p,vec2 a,vec2 b){
	vec2 ab=b-a;
	return 1.-smoothstep(.025,.061,length(p-a-ab*clamp(dot(p-a,ab)/dot(ab,ab),0.,1.)));
}
// The nine parcels share one continuous inlay beneath attack cues.
vec3 antlers(vec2 q,vec3 turf,float mottling,float erosion){
	float r=length(q);
	float turn=atan(q.y,q.x+.00001);
	float k=floor(r/.85);
	float arc=fract(turn*.15915494*max(8.,4.*k)+k*.43);
	float joint=(1.-smoothstep(.0,.034,min(arc,1.-arc)))+.88*(1.-smoothstep(.0,.061,abs(fract(r/.85+.5)-.5)));
	float falloff=1.-smoothstep(7.3,9.04,r+mottling*.9);
	vec3 slate=mix(vec3(.19,.31,.307),vec3(.365,.428,.441),erosion)+.095*mottling;
	slate*=1.-.22*joint;
	vec3 base=mix(turf,slate,falloff*(.36+.45*erosion));
	float line=min(abs(r-6.82),min(abs(r-6.53),abs(r-3.41)));
	float gild=1.-smoothstep(.018,.061,line);
	float a=mod(turn+.3926991,.7853982)-.3926991;
	vec2 h=vec2(abs(sin(a)),cos(a))*r;
	gild+=1.-smoothstep(.031,.077,abs(h.x+.56*abs(h.y-6.72)-.212));
	float sigil=tine(h,vec2(.04,3.62),vec2(.92,4.61))+tine(h,vec2(.92,4.61),vec2(.83,5.66));
	sigil+=tine(h,vec2(.89,4.86),vec2(1.4,5.41))+tine(h,vec2(.49,4.13),vec2(.39,4.88));
	float alloy=clamp(gild*.76+sigil*.57,0.,1.)*smoothstep(.05,.55,erosion);
	return mix(base,vec3(.82,.694,.38)+mottling*.11,alloy);
}
uniform float elapsed;
uniform int quality = 1;
uniform vec3 distant_shallow : source_color = vec3(.2863,.5608,.5137);
uniform vec3 distant_middle : source_color = vec3(.1529,.4196,.4078);
uniform vec3 distant_deep : source_color = vec3(.0706,.2471,.2824);
uniform vec3 player = vec3(0.,-1000.,0.);
#include "res://shaders/environment/relief_window.gdshaderinc"
varying vec3 player_delta;
uniform bool clouds_enabled = false;
uniform bool cloud_debug = false;
varying float cloud;
varying vec2 land;
varying float elevation;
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
// Stone beds span many cells and use true metre coordinates on both wall axes.
// Their lines drift slowly, with finer vertical joints and a sunlit bevel.
vec3 bedrock(vec2 side, float wall_y, float grain, float age) {
	float fold = wash(side*.20 + vec2(wall_y*.083,-wall_y*.13) + phase);
	float strata = (wall_y + (fold-.5)*.95) * 1.04;
	float course = floor(strata);
	float along = (side.x + side.y) * .41 + course*.37;
	float joint = hash2(vec2(floor(along),course));
	float coarse = quality==0 ? fold : wash(vec2(along*.73,wall_y*.51)+phase);
	float foot = fract(strata);
	float breakline = step(foot, .032+.063*joint) * smoothstep(.08,.42,coarse);
	float seam = step(fract(along+.11*coarse), .022) * step(.28, joint);
	vec3 stone = mix(vec3(.253,.283,.346), vec3(.512,.493,.47), .38*joint + .62*coarse);
	stone += vec3(.039,.037,.029)*(floor(fold*5.)-2.) + .059*(grain-.5);
	stone *= 1.-.30*breakline-.18*seam;
	stone += step(.88,foot)*.063*joint;
	// A pale mineral wash on exposed ridges and lichens in damp fissures.
	float altitude=smoothstep(20.,56.,wall_y);
	stone += vec3(.065,.091,.101) * altitude;
	stone += vec3(.087,.073,.047) * step(.88,grain) * step(.56,coarse);
	float moss = smoothstep(.59,.78,fold*.47 + .53*coarse + (grain-.5)*.24);
	return mix(stone, vec3(.258,.397,.301), moss*(1.-.32*age)*(1.-altitude*.85));
}

void vertex(){
	// PlaneMesh spans U=0..1. Reserve U=1 for vertical legacy soil faces
	// before interpolation so the last 8 cm of every flat parcel stays turf.
	if (NORMAL.y > .99 && UV.x > 0. && UV.x <= 1.) UV.x = 0.;
	player_delta= (MODELVIEW_MATRIX*vec4(VERTEX,1.)-VIEW_MATRIX*vec4(player+vec3(0.,.91,0.),1.)).xyz;
	elevation=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
	land=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
	// Interpolate clouds on budget devices. Larger merged rectangles use
	// precise world-space shading at normal and high quality.
	cloud=clouds_enabled && quality==0 ? cloud_light(land,elapsed,phase) : 1.0;
}
void fragment(){
	vec2 p=floor(land*6.)/6.;
	float a=phase;
	float coarse=wash(p*.31+a);
	float fleck=quality==0 ? coarse : wash(p*1.27);
	float g=hash2(p);
	float variation=(coarse-.5)*.69+(fleck-.5)*.29+(g-.5)*.088;
	float v=sin(.058*p.x+a)+cos(.071*p.y-a)+.38*sin(.094*(p.x+p.y)+a)+variation;
	float w=sin(.063*p.y+a*.72)+cos(.048*p.x+.061*p.y-a)+variation;
	vec3 base=vec3(.226,.485,.340);
	base=mix(base,vec3(.445,.333,.282),smoothstep(.6,.89,-v));
	base=mix(base,vec3(.49,.55,.283),smoothstep(.83,1.1,v));
	base=mix(base,vec3(.208,.446,.386),smoothstep(.94,1.23,w));
	// Discontinuous worn traces, never used as a collision or navigation mask.
	float road=abs(p.x-.51*p.y-4.2*sin(.167*p.y+a)+4.2*sin(a));
	float track=abs(p.y+.79*p.x+4.6*sin(.145*p.x+.53*a)-4.6*sin(.53*a));
	float worn=min(road,track)+(coarse-.5)*2.+.72*fleck;
	float foldIn = 1.-smoothstep(11.,22.,length(p-ford)+coarse*4.);
	base=mix(base,vec3(.255,.459,.354),foldIn*.83);
	float mud=(1.-smoothstep(.83,2.,worn))*(.35+.6*wash(p*.093+a));
	base=mix(base,vec3(.53,.44,.329),mud*(UV.x< -1.5 ? .36 : 1.));
	base=mix(base,vec3(.377,.419,.516),1.-smoothstep(2.4,4.5,length(p)+variation));
	base+=.036*floor(variation*6.)+(g-.5)*.036;
	base+=vec3(.06,.07,.032)*step(.945,g)*step(.52,coarse);
	base=mix(base,vec3(.30,.535,.365)+.096*variation,.14*smoothstep(.4,2.7,elevation));
	base+=.014*floor(clamp(elevation,-2.,4.6)*1.55);
	if (UV.x >= -1.) base=mix(base,vec3(.51,.417,.289)+.10*variation,clamp(-UV.x,0.,1.)*.8);
	if (UV.x < -1.5 || UV.x > 2.9) {
		if (relief_window(player_delta,elevation-player.y,abs(VIEW_MATRIX[1].y),FRAGCOORD.xy)) { discard; }
		float aspect = smoothstep(4.,34.,elevation);
		float bare = smoothstep(.24,.88,COLOR.r+variation*.53);
		float path = smoothstep(.15,.92,COLOR.g+variation*.44);
		vec3 granite = mix(vec3(.435,.433,.424),vec3(.49,.543,.574),aspect);
		granite += floor(variation*8.)*.026 + (g-.5)*.082;
		granite += vec3(.093,.097,.109)*smoothstep(36.,57.,elevation+variation*10.);
		granite *= .88+.12*step(.15,fleck);
		vec3 earth = mix(vec3(.425,.309,.253),vec3(.621,.518,.37),coarse);
		earth += floor((g-.5)*5.)*.019;
		vec3 turf = mix(base,granite,bare);
		if (UV.x<0.) {
			float bank = clamp(-UV.x-2.,0.,1.);
			vec3 pebbles = mix(earth*.70, vec3(.602,.507,.371)+variation*.08,smoothstep(.26,.76,coarse));
			pebbles = mix(pebbles,granite*.86,smoothstep(.77,.93,g));
			float bracken=wash(p*.118+vec2(45.))-0.5;
			float velvet=smoothstep(.12,.35,bracken+.47*variation);
			vec3 mossHue=mix(vec3(.43,.60,.24),vec3(.69,.36,.135),smoothstep(.57,1.,-v)*(1.-foldIn));
			turf=mix(turf,mossHue,.47*velvet*(1.-bare));
			turf*=1.+bracken*.31;
			base = mix(mix(turf,earth,min(1.,path*1.3)),pebbles,bank*.76);
			base *= 1.-.13*bank;
			float causeway=1.-smoothstep(.66,1.37,abs(p.x-ford.x+clamp(p.y-ford.y-5.,0.,4.)*.25)+variation*.62);
			float strip=smoothstep(-6.7,-5.7,p.y-ford.y)*(1.-smoothstep(8.8,10.2,p.y-ford.y));
			base=mix(base,earth,causeway*strip*.81);
		} else {
			vec2 side = floor(land*8.)/8.;
			float h = floor(elevation*8.)/8.;
			float grit = hash2(vec2(side.x+side.y,h));
			float depth = UV.y;
			float lip = .052+.124*coarse+.064*(g-.5);
			float age = smoothstep(0.,3.,depth);
			vec3 stone = bedrock(side,h,grit,age);
			float overburden = mix(.71+coarse*.85,.18,bare);
			vec3 soil = vec3(.386,.296,.294) + .16*variation + .08*(grit-.5);
			soil *= .86 + .085*floor(2.*fract(h*2.))+ .042*step(.88,grit);
			float boundary = smoothstep(overburden-.12, overburden+.14, depth+.17*(grit-.5));
			base = mix(soil, stone, boundary);
			base = mix(turf*.81,base,smoothstep(lip-.035,lip+.02,depth));
			base *= 1. - .21*(1.-smoothstep(.0,.19,abs(depth-lip-.055)));
			base *= 1.-.14*age;
			float edge = 1.-smoothstep(.035,.26+variation*.14,depth);
			base = mix(base,turf*.91,edge*.75);
		}
		// Precomputed relief shadow and vertex contact occlusion. No shadowmap.
		float contact = smoothstep(.06,.86,COLOR.a);
		base *= vec3(1.) - vec3(.22,.201,.153)*COLOR.b;
		base *= 1.-contact*(quality==0 ? .15 : .24);
		if (UV.x< -3.5) {
			// A far valley has no wave mesh. Retain its depth palette and
			// shoreline in the terrain draw until full detail is streamed.
			float deep=smoothstep(.03,.68,COLOR.g+.067*variation);
			base=mix(distant_shallow,distant_middle,smoothstep(.0,.55,deep));
			base=mix(base,distant_deep,smoothstep(.54,1.,deep));
			base+=vec3(.065,.074,.077)*step(.78,g);
		}
	} else if (UV.x>1.5) {
		float tip=UV.y;
		vec3 green=mix(base*vec3(.96,1.2,.81),vec3(.26,.53,.29),.31);
		base=mix(green*.53,green*1.29+vec3(.14,.075,.031),tip)+.06*variation;
	} else if (UV.x>.99) {
		float band=floor(UV.y*15.)*.026;
		vec3 clay=vec3(.415,.327,.27)+.125*variation-band;
		base=mix(clay,base*.93,1.-smoothstep(.058,.105,UV.y+variation*.055));
	}
	float light_factor = clouds_enabled && quality!=0 ? cloud_light(land,elapsed,phase) : cloud;
	float dap = wash(p*.207+11.6)+wash(p*.71)*.33+.11*fleck;
	float lit=smoothstep(.74,1.17,dap);
	vec3 night = mix(vec3(.76,.88,.95),vec3(1.23,1.22,1.05),lit);
	float glade=smoothstep(.48,.81,wash(floor(p*5.)*.031+vec2(3.2,1.4)));
	vec3 pine=mix(vec3(.77,.93,1.11),vec3(1.08,1.12,.98),glade);
	base*=pine;
	float glint=reduced ? lit : lit_canopy(vec3(land.x,elevation,land.y));
	vec2 court=(land-shrine)/shrine_scale;
	if(dot(court,court)<89.)base=antlers(court,base,variation,clamp(.57*fleck+.25*coarse+.18*g,0.,1.));
	base=mix(base,vec3(.131,.362,.344)+.08*variation,.21);
	base*=mix(vec3(.48,.63,.80),vec3(1.17,1.24,1.08),glint);
	ALBEDO=base*light_factor*night;
	EMISSION = base * (.062 + .13*lit)*vec3(.69,1.,1.08)+vec3(.002,.023,.067);
	if (cloud_debug) {
		ALBEDO=vec3(0.);
		EMISSION=vec3((light_factor-0.76)/0.24);
	}
	ROUGHNESS=1.;
}
