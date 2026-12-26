// Adapted from MadManBroz shaders.gd WATER and sim.gd swell.
// Copyright (c) 2026 MadManBroz, MIT, see ../third_party/LICENSE.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_opaque, shadows_disabled, world_vertex_coords;
#include "res://shaders/environment/grass_clouds.gdshaderinc"

uniform bool moonwood=false;
uniform vec3 collars[18];
uniform int stones;
uniform vec2 ford=vec2(-999.);
uniform bool reduced=false;

uniform vec3 shallow_color : source_color;
uniform vec3 middle_color : source_color;
uniform vec3 deep_color : source_color;
uniform vec3 abyss_color : source_color;
uniform vec3 foam_color : source_color;
uniform float opacity;
uniform float wave_amplitude;
uniform float wave_frequency;
uniform float wave_speed;
uniform vec2 flow_direction;
uniform float flow_speed;
uniform float foam_width;
uniform float foam_density;
uniform float reflection_strength;

uniform float clock;
uniform float phase;
uniform int quality;
uniform bool foam_on;
uniform bool reflection_on;
uniform bool sim_on;
uniform vec2 focus;
uniform vec2 sim_origin;
uniform sampler2D dep : filter_linear, repeat_disable;
uniform sampler2D refl_tex : filter_nearest, repeat_disable;
uniform mat4 refl_mat;
uniform vec4 rings[8]; // XZ, start time, power
uniform float ring_y[8];
uniform int ring_limit;

varying vec3 wp;
varying float level;
varying vec2 current;
varying float crest;
varying vec2 wind_slope;
const vec3 LDIR = vec3(-0.62, 0.74, -0.26);

float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(h21(i), h21(i + vec2(1.0,0.0)), f.x),
		mix(h21(i + vec2(0.0,1.0)), h21(i + 1.0), f.x), f.y);
}

float eta(vec4 d) {
	return (d.r*255.0-128.0+(d.g*255.0-128.0)/255.0)*(0.125/127.0);
}

float window_mask(vec2 uv) {
	vec2 margin = abs(uv-.5);
	return 1.0-smoothstep(.37,.49,max(margin.x,margin.y));
}

void vertex() {
	level = VERTEX.y;
	vec2 p = VERTEX.xz;
	current = UV2;
	if (length(flow_direction) > .001 && dot(flow_direction,UV2) > 0.0 && COLOR.g < .01) {
		current = normalize(flow_direction)*length(UV2);
	}
	current *= flow_speed;
	// Crossing wave trains in sets, scaled down for a sheltered forest.
	float t = clock*wave_speed;
	float env = .78 + .22*sin(t*.19) + .10*sin(t*.71+1.0);
	vec2 k1 = vec2(1.31,.83)*wave_frequency;
	vec2 k2 = vec2(-1.69,2.46)*wave_frequency;
	vec2 k3 = vec2(.77,-4.24)*wave_frequency;
	float a = dot(p,k1)-t*6.2832/4.2+phase;
	float b = dot(p,k2)-t*6.2832/2.9+1.3;
	float c = dot(p,k3)-t*3.47+phase*.3;
	float power = wave_amplitude*env*(.83+.46*length(current));
	float swell = power*(sin(a)+.4*sin(b)+.22*sin(c));
	wind_slope = -power*(k1*cos(a)+.4*k2*cos(b)+.22*k3*cos(c));
	vec2 uv = (p-sim_origin)/16.0;
	float mask = window_mask(uv);
	if (sim_on && mask > 0.) {
		swell += eta(textureLod(dep,uv,0.0))*mask;
	}
	crest = clamp(swell,-.12,.12)*COLOR.b;
	VERTEX.y += crest;
	wp = VERTEX;
}

// Two wrapped clocks crossfade to advect noise through bends without
// stretching UVs forever. A calm lake keeps only the wind component.
float drifting(vec2 p, vec2 velocity, float t) {
	float a = fract(t*.42);
	float b = fract(t*.42+.5);
	vec2 q = p*vec2(2.7,4.9);
	vec2 step_uv = velocity*vec2(2.7,4.9)/.42;
	return mix(vn(q-a*step_uv),vn(q-b*step_uv+5.1),abs(2.0*a-1.0));
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy);
	vec2 p = floor(wp.xz*22.0)/22.0;
	float t = clock;
	vec3 color;
	float alpha;
	if (UV.y > .5) {
		// A curved inter-level curtain. Vertical stripes accelerate down
		// the face and break into bright, short flecks at the plunge pool.
		float u = floor((wp.x+wp.z)*17.0)/17.0;
		float down = floor((UV.y-1.0)*18.0)/18.0;
		float speed = flow_speed*(2.95+.69*vn(vec2(u*4.0,.1)));
		float v = sqrt(.32+down)*2.0-t*speed;
		float streak = .68*vn(vec2(u*5.8,v*1.4))+.32*vn(vec2(u*13.0,v*2.7));
		float ends = 1.0-smoothstep(.01,.21,min(COLOR.a,1.0-COLOR.a));
		float froth = smoothstep(.51,.76,streak+ends*.23);
		color = mix(middle_color,shallow_color,.28+floor(streak*5.0)*.18);
		color *= .89+.58*streak;
		if (foam_on) {
			color = mix(color,foam_color,clamp((.16+froth*.67+ends*.18)*foam_density*COLOR.g,0.0,1.0));
		}
		alpha = mix(.92,.99,froth)*opacity;
	} else {
		bool near_detail = quality > 0 && distance(wp.xz,focus) < 18.0;
		float d = max(.005,UV.x+crest);
		float k = 1.0-exp(-d*1.7);
		color = mix(shallow_color,middle_color,smoothstep(.18,.54,k));
		color = mix(color,deep_color,smoothstep(.50,.77,k));
		color = mix(color,abyss_color,smoothstep(.74,.9,k));
		alpha = mix(.49,.99,smoothstep(.02,.82,k));
		vec2 uv = (wp.xz-sim_origin)/16.0;
		float mask = window_mask(uv);
		float foam = 0.0;
		vec2 slope = wind_slope;
		if (sim_on && mask > 0.0 && near_detail) {
			// Central differences of the free surface, relative to each
			// cell's own rest level (no phantom normals across waterfalls).
			vec2 e = vec2(1.0/float(textureSize(dep,0).x),0.0);
			float hl = eta(texture(dep,uv-e.xy)), hr = eta(texture(dep,uv+e.xy));
			float ht = eta(texture(dep,uv-e.yx)), hb = eta(texture(dep,uv+e.yx));
			slope += vec2(hl-hr,ht-hb)*mask/(32.0*e.x);
			foam = texture(dep,uv).b*mask*.61;
		}
		vec2 wind = vec2(.11,-.08)*wave_speed;
		float ripple = near_detail ? drifting(p,wind+current,t) : vn(p*2.4-t*wind);
		if (!near_detail && length(current) > .1) {
			ripple += .19*sin(dot(p,current)*7.-t*6.*length(current));
		}
		vec3 n = normalize(vec3(slope.x*2.8,1.0,slope.y*2.8));
		vec3 V = normalize(INV_VIEW_MATRIX[2].xyz);
		vec3 Ld = normalize(LDIR);
		color = mix(color,color*vec3(.78,.86,.90),clamp(-crest*4.2,0.,.4));
		color = mix(color,shallow_color,clamp(crest*3.2,0.,.28));
		color *= .77+.37*clamp(dot(n,Ld),0.,1.);
		color += vec3(.021,.034,.036)*floor((ripple-.42)*4.);
		// Break up the current with short, bright streaks in the river channel.
		if (near_detail && length(current)>.10) {
			float dash = smoothstep(.66,.82,ripple)*min(1.,length(current));
			color = mix(color,foam_color,dash*.36);
		}
		float sp = max(dot(reflect(-V,n),Ld),0.0);
		if (reflection_on) {
			float fres = pow(1.0-clamp(dot(n,V),0.,1.),4.0);
			float sky = clamp(.06+fres*1.45+.12*step(.78,ripple),0.,.6);
			color = mix(color,vec3(.46,.72,.76),sky*reflection_strength);
			color += vec3(.20,.26,.24)*pow(sp,18.)*reflection_strength;
			if (near_detail) {
				// One orthographic mirror, reprojected at each local waterline.
				vec3 q = wp;
				q.y -= 2.0*(wp.y-level);
				vec4 clip = refl_mat*vec4(q,1.0);
				vec2 lookup = clip.xy/clip.w*.5+.5;
				lookup.y = 1.0-lookup.y;
				float row = floor(px.y/2.);
				float sway = floor(sin(row*1.9+floor(t*2.5)*.9)*1.3+.5);
				lookup += vec2(sway+(ripple-.5)*4.,(ripple-.5)*2.)/VIEWPORT_SIZE + n.xz*.018;
				if (all(greaterThan(lookup,vec2(0.))) && all(lessThan(lookup,vec2(1.)))) {
					vec4 r = texture(refl_tex,lookup);
					if (r.a > .5) {
						float lum = dot(r.rgb,vec3(.3,.59,.11));
						vec3 rc = color*vec3(.45,.55,.58);
						if (lum<.22) rc = color*vec3(.26,.34,.37);
						else if (lum<.32) rc = color*vec3(.34,.44,.44);
						rc += r.rgb*vec3(.29,.36,.39);
						float kr = reflection_strength*smoothstep(.01,.25,d);
						color = mix(color,rc,kr);
						alpha = mix(alpha,.94,kr);
					}
				}
			}
		}
		float grain = h21(floor(wp.xz*22.0));
		float ring = 0.;
		for (int i=0; i<8; i++) {
			if (i>=ring_limit) break;
			float age = (clock-rings[i].z)/1.32;
			if (age<0. || age>=1. || abs(level-ring_y[i])>.15) continue;
			float r = distance(p,rings[i].xy+current*age*.47);
			float power = rings[i].w;
			float rr = .21 + age*(1.14+power*.95);
			float arc = 1.-smoothstep(.012,.048+.031*power,abs(r-rr+.037*(ripple-.5)));
			if (grain > age*.77) ring = max(ring,arc*(1.-age)*min(1.,power*1.28));
			foam += power*.32*(1.-smoothstep(.04,.48,r))*(1.-smoothstep(.0,.25,age));
		}
		if (foam_on && foam_density>0.) {
			float shore = 1.-smoothstep(.01,max(.02,foam_width*(.53+1.1*ripple)),COLOR.r);
			foam += shore*(.17+.48*ripple+.125*sin(t*2.77+p.x+p.y))*step(.001,foam_width);
			foam += COLOR.g*(.19+.61*ripple);
			float lace = ripple*.8+grain*.2;
			if (near_detail && foam>.05) {
				lace = vn(p*4.+vec2(0.,t*.10))*.55+vn(p*11.-vec2(t*.2,0.))*.30+grain*.15;
			}
			float fv = foam*foam_density*(1.12+.54*grain)-.62*lace;
			if (fv>.36) { color=foam_color*(.93+.07*clamp(dot(n,Ld)*1.3,0.,1.)); alpha=.99; }
			else if (fv>.20) { color=mix(color,foam_color,.81); alpha=max(alpha,.9); }
			else if (fv>.12) { color=mix(color,foam_color,.45); alpha=max(alpha,.65); }
		}
		if(moonwood){
			// Depth and mooring coordinates come from the running world, not from screen UVs.
			vec2 loc = wp.xz;
			vec2 delta_ford=loc-ford;
			float apron=1.-smoothstep(5.,12.,length(delta_ford));
			bool fine=near_detail && !reduced;
			if(!fine){
				// Mobile and far water retain the physical ripples and a moving caustic.
				vec2 beduv=loc*3.36+slope*.53+t*vec2(-.41,.12);
				vec2 rays=abs(sin(beduv+sin(beduv.yx*.72+t*.53)));
				float caustic=(1.-smoothstep(.01,.19,min(rays.x,rays.y)))*smoothstep(.17,.73,ripple);
				float glow=cloud_field(floor(loc*4.)*.084);
				float shade=(1.-smoothstep(1.39,1.95,abs(delta_ford.x)))*(1.-smoothstep(4.7,5.2,abs(delta_ford.y)));
				vec3 bed=mix(vec3(.014,.13,.226),vec3(.052,.39,.411),glow*(1.-smoothstep(.08,1.56,d)*.58));
				color=mix(color,bed+vec3(.143,.29,.34)*caustic*(glow+.11),.68)*(1.-.51*shade);
				alpha=max(alpha,.91);
			}else{
			vec2 skew = vec2(.86*loc.x-.52*loc.y,.52*loc.x+.86*loc.y);
			float weave = vn(skew*1.36+vec2(-t*.18,0.));
			vec2 wobble = vec2(weave-.5,ripple-.5);
			vec2 river = loc + wobble*.104 + slope*.32;
			vec2 tile = floor(river*vec2(2.43,2.97));
			float bed = h21(tile);
			float facets = .52*bed+.25*h21(floor(river*vec2(4.52,3.4)))+.23*h21(floor(river*vec2(2.5,6.7)));
			float seam = vn(river*.80+vec2(-.11,.044)*t);
			float fleck = floor((.5*weave+.5*ripple)*5.5)/5.5;
			float swash = .34*seam+.48*facets+.18*fleck-.47;
			float transparency = 1.-smoothstep(.17,1.35,d+.17*swash);
			float shaft = length((delta_ford-vec2(3.56,-1.57)+wobble*.34)*vec2(.516,.308));
			float cap = 1.-smoothstep(.09,1.37,shaft-swash*.96);
			float lightwell=vn(skew*.284+phase);
			cap=mix(smoothstep(.6,.91,lightwell+.36*swash),cap,apron);
			float curve=delta_ford.y-(-.64-.22*delta_ford.x+1.04*sin(.79*delta_ford.x+2.625)+.48*seam);
			curve=mix(4.26*sin(skew.y*.51+1.46*lightwell+.58*seam),curve,apron);
			float ribbon = 1.-smoothstep(.22,2.54,abs(curve)+swash*1.21);
			float rain = max(smoothstep(.28,.82,seam+.3*swash)*.22,cap);
			vec3 bottom=mix(vec3(.013,.145,.247),vec3(.031,.246,.314),transparency);
			bottom+=vec3(.006,.094,.156)*ribbon;
			bottom=mix(bottom,mix(vec3(.087,.533,.612),vec3(.218,.553,.483),smoothstep(.30,.81,facets+seam*.28)),rain);
			bottom+=swash*vec3(.099,.221,.258)*(1.+cap*.5);
			// Broken lines of caustic light with dark troughs between them.
			vec2 q=river+vec2(-.205,.032)*t;
			q+=.139*sin(q.yx*vec2(4.7,5.1)+t*.84)+.062*cos(q.yx*vec2(2.,6.)-t*.9);
			vec2 grid=floor(q*29.)/29.;
			vec2 w=grid*vec2(3.25,2.97);
			vec2 wave=abs(sin(w+1.63*sin(w.yx*vec2(.63,.55)+vec2(.62,.37)*t)));
			float gleam=(1.-smoothstep(.015,.219,min(wave.x,wave.y)))*(.4+.6*weave);
			float shard=(1.-smoothstep(.036,.544,wave.x+wave.y));
			float etched=gleam*.193+shard*.80;
			float glass=clamp(etched*(.042+.89*cap+.77*ribbon+.19*transparency)*smoothstep(.32,.72,seam+.53*swash+.13*fleck),0.,1.);
			bottom+=vec3(.42,.767,.91)*glass;
			float sheen=1.-smoothstep(.11,1.59,abs(curve+swash*1.36));
			bottom+=vec3(.022,.106,.142)*sheen*(.24+fleck);
			float flash=smoothstep(.275,.45,glass+shard*.09+.112*weave);
			bottom+=vec3(.53,.76,.875)*flash*(.28+.33*cap);
			float cool=smoothstep(4.6,9.2,-delta_ford.x)*(1.-smoothstep(1.2,4.6,abs(delta_ford.y-2.)))*apron;
			bottom+=vec3(.005,.116,.169)*cool*seam;
			float drift=vn(floor(skew*vec2(11.,16.))/vec2(11.,16.)*vec2(6.,2.3)+vec2(.5,-.05)*t);
			bottom+=vec3(.083,.158,.19)*smoothstep(.76,.929,drift)*smoothstep(.24,.77,weave);
			// Deck shadow. Banks, pillars and rocks interrupt the current.
			float shade=1.-smoothstep(1.39,2.06,abs(delta_ford.x+.04+.09*weave));
			shade*=1.-smoothstep(4.69,5.15,abs(delta_ford.y));
			float fringe=smoothstep(.012,.23,COLOR.r);
			bottom*=mix(.67,1.,fringe)*(1.-.66*shade);
			float lace=(1.-smoothstep(.014,.063,abs(COLOR.r-(.087+.054*sin(t*1.42+loc.x*3.7+loc.y*2.43)))))*smoothstep(.28,.61,weave);
			float creases=0.;
			if(near_detail) {
				for(int j=0;j<18;j++) {
					if(j>=stones) break;
					vec2 delta=loc-collars[j].xy;
					if(dot(delta,delta)>2.6)continue;
					float edge=length(delta+vec2(.042*weave,.033*ripple))*1.02-collars[j].z;
					bottom*=.70+.30*smoothstep(.005,.16,edge);
					float v1=1.-smoothstep(.01,.068,abs(edge-.061+.038*weave));
					float v2=1.-smoothstep(.014,.055,abs(edge-.17+.054*sin(t*2.+float(j))));
					float v3=1.-smoothstep(.01,.075,abs(edge-.32+.063*weave));
					creases=max(creases,(.63*v1+.26*v2+.123*v3)*(.14+weave*1.33));
				}
			}
			color=mix(color, bottom,.776+.065*apron);
			color=mix(color, vec3(.36,.806,.949),clamp(.53*lace+creases+.24*foam,0.,.79));
			alpha=max(alpha,.942);
			}
		}
		color = mix(color,foam_color,ring);
		alpha = max(alpha,ring);
		if (near_detail) {
			if (d>.35 && h21(px+floor(t*2.+h21(px)*4.)*17.1)>.99935) { color=foam_color; alpha=1.; }
			color *= mix(1.,cloud_light(wp.xz,clock,phase),.64);
		}
		alpha *= opacity;
	}
	ALBEDO = color;
	ALPHA = alpha;
}
