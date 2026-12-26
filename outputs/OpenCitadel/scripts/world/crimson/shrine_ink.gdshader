shader_type spatial;
render_mode cull_disabled;

// Local-space flecks are anchored to the carving while the camera orbits.
varying vec3 point;
uniform float purity = 0.0;
uniform bool tower = false;
uniform float swing = 0.0;
uniform float elapsed=0.;
uniform float urgency=0.;
varying vec2 eye_uv;
varying float release;
varying float heartbeat;
uniform bool gate = false;
uniform vec3 player = vec3(-200., 0., -200.);
varying vec3 sight;
varying float canopy_cut;

float fleck(vec3 cell) {
	vec3 q = fract(cell*vec3(.1031,.1030,.0973));
	q += dot(q,q.yxz+33.33);
	return fract((q.x+q.y)*q.z);
}

void vertex() {
	point = VERTEX;
	heartbeat=.5+.5*sin(elapsed*1.85);
	release=fract(elapsed*.486);
	eye_uv=vec2(0.);
	int finish=int(COLOR.a*8.+.5);
	if (!gate && finish==2) {
		float weight=(1.-smoothstep(1.06,2.53,point.y))*smoothstep(1.31,2.6,length(point.xz));
		float ripple=sin(elapsed*1.85-length(point.xz)*1.72+point.x)*weight*(1.-purity);
		VERTEX.y+=.068*ripple;
		VERTEX.xz*=1.+.016*ripple;
	} else if (!gate && finish==7) {
		vec3 local=point-vec3(1.04,4.08,.80);
		eye_uv=(vec2(abs(dot(local,vec3(.43837,0.,-.89879))),dot(local,vec3(-.46292,.85717,-.22578)))-vec2(.586,.389))/vec2(.346,.136);
	} else if (!gate && finish==8) {
		float fall=smoothstep(.1,.86,release);
		VERTEX.y-=1.866*fall*fall;
		VERTEX.z+=.11*fall;
	}
	if (tower && int(COLOR.a*8.+.5)==4 && abs(point.x)<1.05 && point.y>2.0) {
		vec2 v=VERTEX.xy-vec2(0.,3.45);
		VERTEX.xy=vec2(0.,3.45)+mat2(vec2(cos(swing),sin(swing)),vec2(-sin(swing),cos(swing)))*v;
	}
	vec3 world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	sight = mat3(VIEW_MATRIX) * (world - player - vec3(0.,.92,0.));
	// Use the base of the whole landmark for a stable cut when turning.
	vec3 centre = mat3(VIEW_MATRIX) * ((MODEL_MATRIX[3].xyz - player) * vec3(1.,0.,1.));
	float front = smoothstep(.1,1.55,centre.z);
	float top = gate ? smoothstep(2.65,3.55,point.y) : smoothstep(1.25,3.45,point.y);
	float edge = gate ? 4.2 : 7.3;
	canopy_cut = front * top * (1. - smoothstep(edge-1.5,edge,abs(centre.x)));
}

void fragment() {
	// Same screen-space cut as the surrounding maple grove. Never mask
	// geometry behind the player, including the far half of the gate.
	if (sight.z > .16) {
		float extent = length(sight.xy * vec2(1.,.8));
		float cut = (1.-smoothstep(.78,2.15,extent)) * smoothstep(.16,.6,sight.z);
		if (max(cut, canopy_cut) > fract(dot(floor(FRAGCOORD.xy),vec2(.75487767,.56984029)))) {
			discard;
		}
	}
	// Vertex alpha is a per-triangle code from Shrines.Finish.
	int finish = int(COLOR.a*8.+.5);
	if (!gate && (finish==3 || finish==8) && purity>.35) discard;
	if (!gate && finish==8 && release>.86) discard;
	vec3 grain = floor(point*13.);
	float patina = fleck(floor(grain*.24));
	float chip = fleck(grain);
	vec3 ink = COLOR.rgb * (.84 + .17*patina + .14*chip);
	if (gate) {
		if (finish == 4) {
			// Tarnish at the rim, then a narrow highlight on the raised lip.
			ink *= (.81+.23*smoothstep(2.24,2.36,point.y))*(1.-.45*smoothstep(2.93,3.26,point.y));
			ink += vec3(.25,.149,.056)*(1.-smoothstep(.01,.039,abs(point.y-2.31)));
		} else if (finish == 5) {
			// Warm edge light on the curled tiles and worn ends.
			float edge = smoothstep(.93,1.39,abs(point.z));
			ink *= vec3(.68,.76,.87)+edge*.31;
			ink += vec3(.143,.092,.064)*edge*smoothstep(.57,.83,chip);
		} else if (finish == 6) {
			float corners = smoothstep(.187,.23,min(abs(abs(point.x)-2.4),abs(point.z)));
			float wear = max(corners,(1.-smoothstep(.8,2.26,point.y))*.82);
			ink *= .51+.46*(1.-smoothstep(1.75,3.12,point.y));
			ink += vec3(.33,.24,.135)*wear*smoothstep(.5,.76,.55*patina+.45*chip);
		} else if(point.y>2.91) {
			ink *= .59+.26*smoothstep(3.65,4.31,point.y);
		}
		float wick = length(vec3(abs(point.x)-2.6,point.y-1.08,point.z-1.45));
		ink *= mix(.63,1.,smoothstep(.04,.63,point.y));
		ink += vec3(.42,.182,.02)*(1.-smoothstep(.21,.81,wick));
		ink += vec3(.19,.082,.012)*(1.-smoothstep(.16,1.93,wick));
	} else {
		if (finish==7) {
			float open_eye=(.78+.16*urgency)*smoothstep(.16,.88,sin(elapsed*.835)+.27+urgency*.24)*(1.-purity);
			float rim=1.-eye_uv.x*eye_uv.x;
			if (eye_uv.y<-.42*rim || eye_uv.y>(open_eye*1.43-.42)*rim || open_eye<.025) discard;
			float pupil=length(eye_uv*vec2(3.91,1.29));
			ink=mix(vec3(1.,.72,.34),vec3(.91,.029,.055),smoothstep(.18,1.2,pupil));
			ink*=.34+.66*smoothstep(.07,.24,abs(eye_uv.x)*3.4);
		} else if (finish == 1) {
			// Canopy shadow and reflected blood light soften the carved cheeks.
			float turn = smoothstep(.37,2.62,point.x);
			float brow = smoothstep(4.79,5.95,point.y);
			ink *= (.69+.31*turn)*(1.-.45*brow);
			ink += vec3(.134,.023,.019)*(1.-smoothstep(.08,.65,length(point.xz-vec2(1.98,1.91))));
			ink += vec3(.086,.043,.008)*turn*smoothstep(.59,.87,patina);
		} else if (finish == 2) {
			// The cuts run up the trunk and spread out along the roots.
			vec3 p = floor(point*26.)/26.;
			float curl = sin(p.y*3.7+p.z*1.4)*.84 + sin(p.y*1.6-p.x*.7);
			float furrow = sin((p.x*.9+p.z*.67)*17.+curl*2.+patina);
			float slope = smoothstep(.82,3.15,length(point.xz));
			ink *= (.55+.44*slope) * (.76+.26*smoothstep(-.92,.06,furrow));
			ink += vec3(.083,.059,.053)*smoothstep(.62,.94,furrow)*slope*chip;
			ink *= .44+.56*smoothstep(.0,.85,point.y);
		} else if (finish == 3) {
			float droplet=1.-smoothstep(.008,.198,abs(point.y-4.93+3.64*fract(elapsed*.486+.36)));
			ink+=vec3(.17,.026,.023)*heartbeat+vec3(.32,.37,.21)*droplet;
		} else if (finish==8) {
			ink=vec3(1.,.29,.13)+heartbeat*vec3(.01,.27,.2);
		}
		float bed = (1.-smoothstep(.02,1.1,point.y))*(smoothstep(.5,2.6,point.z));
		ink += vec3(.09,.012,.026)*bed;
		ink += vec3(.24,.021,.026)*(1.-smoothstep(.28,1.29,distance(point,vec3(1.7,1.42,2.44))));
	}
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB ? ink : pow(ink,vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=.68;
	METALLIC=0.;
	AO=1.;
	SPECULAR=.26;
}
