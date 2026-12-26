shader_type spatial;
render_mode cull_disabled;

uniform float elapsed = 0.;
uniform vec3 hero = vec3(0., -1000., 0.);
varying vec3 rock;
varying vec3 dye;
varying vec3 from_hero;

float noise3(vec3 cell) {
	vec3 p = fract(cell * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x+p.y)*p.z);
}

float bayer2(vec2 p) {
	return p.x*2.+p.y*3.-4.*p.x*p.y;
}

void vertex() {
	rock = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dye = COLOR.rgb;
	from_hero = mat3(VIEW_MATRIX) * (rock - hero - vec3(0.,.89,0.));
}

void fragment() {
	// Only foreground fragments inside the projected warrior silhouette
	// are stippled. Opaque facets keep sorting stable under camera orbits.
	if (from_hero.z > 0. && from_hero.z < 14.) {
		vec2 d = from_hero.xy * vec2(1.08,.76);
		float mask = 1.-smoothstep(.73,1.28,length(d));
		vec2 pixel = mod(floor(FRAGCOORD.xy),4.);
		float threshold = (4.*bayer2(mod(pixel,2.))+bayer2(floor(pixel*.5))+.5)/16.;
		if (threshold < mask*.88) {discard;}
	}
	vec3 grain = floor(rock * vec3(12., 9., 12.));
	float salt = noise3(grain);
	vec3 tint = dye * (.88 + .13*salt);
	if (UV.x >= 2. && UV.x < 3.1) {
		// Scattered spots grow in the cap's own coordinates.
		vec2 cell = floor(fract(UV)*72.)/6.;
		float seed = noise3(vec3(floor(cell),floor(UV.y)));
		vec2 delta = fract(cell)-vec2(.32+.34*seed,.5);
		float spot = step(.57,seed) * (1.-smoothstep(.22,.32,length(delta)));
		tint += vec3(.74,.49,.32)*spot*(.85+.15*sin(elapsed*1.36+seed*8.));
	} else if (UV.y >= 0.) {
		bool violet = UV.x>=3.9;
		float x = UV.x - (violet ? 4. : 0.);
		float rim = 1.-smoothstep(.008,.055,min(x,1.-x));
		float shoulder = smoothstep(.975,1.,UV.y);
		float vein = smoothstep(.78,1.,salt)*smoothstep(.3,1.,UV.y);
		float band = abs(fract(floor((UV.y+.2*x)*42.)/42.+.08*sin(elapsed*.7))-.72);
		float flare = 1.-smoothstep(.02,.1,band);
		vec3 sheen = violet ? vec3(.75,.37,.73) : vec3(.43,.6,.83);
		tint += sheen * (.49*rim+.28*shoulder+.15*vein+.13*flare);
		tint += (violet ? vec3(.43,.11,.46) : vec3(.16,.27,.55)) * (1.-smoothstep(.0,.55,UV.y));
	}
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=.68;
	METALLIC=0.;
	AO=1.;
	SPECULAR=.26;
}
