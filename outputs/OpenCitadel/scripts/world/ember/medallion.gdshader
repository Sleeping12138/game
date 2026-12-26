shader_type spatial;
render_mode cull_disabled;

// All light and grain are in forge coordinates. The relief stays painted
// when the player orbits the camera, even without any realtime spotlights.
uniform bool fine=true;
uniform float clock;
uniform vec3 hero;
uniform sampler2D mineral:filter_linear_mipmap,repeat_enable;
varying vec3 local;

float fleck(vec2 p) {
	vec3 a = fract(p.xyx * vec3(.1031,.1030,.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x+a.y)*a.z);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = local.xz;
	float radius = length(p);
	vec2 grid = vec2(p.x + p.y*.32, p.y - .36*p.x) + local.y*vec2(.46,1.15);
	float facet = fleck(floor(grid*4.0));
	float texture_gain = .947 + .106*facet;
	if (fine) {
		texture_gain += .077*(fleck(floor(grid*19.0)) - .5);
	}
	vec4 patina=texture(mineral,grid*.166);
	vec4 pore=fine?texture(mineral,p*.625):patina;
	vec3 ink=COLOR.rgb*texture_gain*(.64+.43*patina.r+.23*pore.g+.19*patina.a);
	ink*=1.-.36*patina.b-.18*pore.b;
	float flicker=.945+.063*sin(clock*3.13+grid.y)+.058*cos(clock*5.25+grid.x);
	if(local.y<.027){
		// Copper dust in sculpted joints. Fine incisions do not cross a tread.
		float groove=abs(fract(radius*1.71+.035*(patina.g-.5))-.5);
		ink*=1.-.22*(1.-smoothstep(.005,.035,groove))*smoothstep(.44,.77,pore.g);
		ink*=1.-.35*smoothstep(3.4,4.35,radius);
	}
	float raised=smoothstep(.044,.076,local.y);
	vec3 relief=abs(normalize(cross(dFdx(local),dFdy(local))));
	float edge_light=(1.-relief.y)*.91+.13*sin(2.4*p.x+1.4*p.y)+.13;
	ink+=vec3(.36,.184,.067)*edge_light*raised*clamp(.5+ink.r-ink.b,0.,1.);
	ink+=vec3(.32,.215,.096)*raised*smoothstep(.615,.776,patina.g)*flicker;
	ink*=mix(vec3(1.,.94,.97),vec3(1.06,.97,.89),raised);
	// Only the southwest flank is open to the magma. Soot in the grooves
	// stays dark, even where the lip of the basin is glowing red hot.
	float exposure = smoothstep(-1.55,1.85,p.x) * (1.0 - smoothstep(3.65,5.5,abs(p.y)));
	float edge = smoothstep(2.3,5.02,radius);
	float floor_heat = exposure * edge * edge;
	float side_heat = exposure * smoothstep(.06,.83,-local.y);
	ink += vec3(.49,.117,.02) * floor_heat * (.1+ink.r);
	ink+=vec3(.97,.31,.025)*side_heat*(.29+ink.r+.28*patina.r)*flicker;
	ink+=vec3(.58,.166,.024)*floor_heat*(.21+.19*patina.a)*flicker;
	ink*=1.-.47*smoothstep(6.,15.,length(hero.xz-p));
	ink += vec3(.078,.036,.012) * (1.-smoothstep(.12,2.65,radius));
	ink *= 1.0-.42*smoothstep(7.,16.,-p.y);
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB ? ink : pow(ink,vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=.68;
	METALLIC=.39;
	AO=1.;
	SPECULAR=.26;
}
