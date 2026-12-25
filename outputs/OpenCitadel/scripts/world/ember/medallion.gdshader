shader_type spatial;
render_mode unshaded, cull_disabled;

// All light and grain are in forge coordinates. The relief stays painted
// when the player orbits the camera, even without any realtime spotlights.
uniform bool detailed = true;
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
	if (detailed) {
		texture_gain += .077*(fleck(floor(grid*19.0)) - .5);
	}
	vec3 ink = COLOR.rgb * texture_gain;
	float raised=smoothstep(.044,.076,local.y);
	vec3 relief=abs(normalize(cross(dFdx(local),dFdy(local))));
	float edge_light=(1.-relief.y)*.91+.13*sin(2.4*p.x+1.4*p.y)+.13;
	ink+=vec3(.54,.245,.068)*edge_light*raised*clamp(.5+ink.r-ink.b,0.,1.);
	ink*=mix(vec3(1.,.94,.97),vec3(1.06,.97,.89),raised);
	// Only the southwest flank is open to the magma. Soot in the grooves
	// stays dark, even where the lip of the basin is glowing red hot.
	float exposure = smoothstep(-1.55,1.85,p.x) * (1.0 - smoothstep(3.65,5.5,abs(p.y)));
	float edge = smoothstep(2.3,5.02,radius);
	float floor_heat = exposure * edge * edge;
	float side_heat = exposure * smoothstep(.06,.83,-local.y);
	ink += vec3(.49,.117,.02) * floor_heat * (.1+ink.r);
	ink += vec3(.97,.31,.025) * side_heat * (.48+ink.r);
	ink += vec3(.078,.036,.012) * (1.-smoothstep(.12,2.65,radius));
	ink *= 1.0-.42*smoothstep(7.,16.,-p.y);
	ALBEDO = OUTPUT_IS_SRGB ? ink : pow(ink,vec3(2.2));
}
