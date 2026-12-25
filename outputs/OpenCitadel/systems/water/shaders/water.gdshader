// Adapted from MadManBroz shaders.gd WATER and sim.gd swell.
// Copyright (c) 2026 MadManBroz, MIT, see ../third_party/LICENSE.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_opaque, shadows_disabled, world_vertex_coords;
#include "res://shaders/environment/grass_clouds.gdshaderinc"

uniform bool moonwood=false;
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
			vec2 cut=floor(p*vec2(6.,8.))/vec2(6.,8.);
			float vein=vn(cut*.42+current*t*.17);
			float silt=vn(cut*vec2(2.,4.)-wind*t*1.4);
			float fleck=smoothstep(.69,.91,silt*.68+ripple*.38);
			vec3 blue=mix(vec3(.11,.55,.61),vec3(.039,.21,.34),smoothstep(.19,1.98,d));
			float tiles=floor((.5*vein+.5*silt)*6.)/6.;
			vec3 water=blue*(.72+tiles*.65);
			color=mix(color*vec3(.72,1.03,1.14),water,.43);
			color+=vec3(.024,.19,.235)*smoothstep(.42,.86,vein)*(.44+tiles);
			if(near_detail){
				float lace=1.-smoothstep(.02,.094,abs(COLOR.r-(.093+.063*sin(t*2.3+wp.x*3.7+wp.z*2.43))));
				float spray=.44*lace*step(.23,ripple)+.49*fleck+.21*smoothstep(.47,.83,foam);
				color=mix(color,vec3(.55,.94,1.),clamp(spray,0.,.79));
				alpha=max(alpha,spray);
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
