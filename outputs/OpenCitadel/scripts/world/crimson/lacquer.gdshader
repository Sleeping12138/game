shader_type spatial;
render_mode cull_disabled;
uniform vec3 player;
uniform sampler2D trim : source_color,filter_linear_mipmap,repeat_disable;
uniform float elapsed;
uniform float purity;
uniform float urgency;
uniform bool tied_to_tree=false;
uniform bool relic=false;
varying vec3 sight;
varying vec3 grain_at;
varying float distance_dim;
varying float hanging;
varying float kind;

float hash3(vec3 p) {
	p=fract(p*vec3(.103,.113,.129));
	p+=dot(p,p.yzx+23.37);
	return fract((p.x+p.y)*p.z);
}

void vertex() {
	kind=UV.x;
	grain_at=VERTEX;
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float gust=sin(elapsed*1.97+world.x+1.48*world.z);
	if(kind>2.5 && kind<3.5) {
		VERTEX.x+=.081*gust*UV.y;
		VERTEX.z+=.126*gust*UV.y;
	} else if(kind>4.5 && kind<5.5) {
		VERTEX.x+=.058*gust*UV.y;
		VERTEX.y+=.072*sin(9.*elapsed+world.z*12.)*UV.y;
	}
	sight=mat3(VIEW_MATRIX)*(world-player-vec3(0.,.91,0.));
	distance_dim=1.-.5*smoothstep(10.,26.,length(world.xz-player.xz));
	hanging=smoothstep(2.25,3.25,VERTEX.y);
	if(tied_to_tree) {
		vec3 root=(MODEL_MATRIX[3].xyz-player)*vec3(1.,0.,1.);
		float front_mask=smoothstep(-.15,1.5,(mat3(VIEW_MATRIX)*root).z);
		distance_dim*=.79-.43*front_mask;
	}
}

void fragment(){
	if(sight.z>.18) {
		// Only open the silhouette in front of the player, even when the
		// player walks around a gate and turns the camera back towards it.
		float r=length(sight.xy*vec2(1.,.85));
		float cut=(1.-smoothstep(.82,1.74+hanging*.86,r))*smoothstep(.15,.5,sight.z);
		if(relic)cut=(1.-smoothstep(.39,.93,r))*smoothstep(.12,.45,sight.z);
		if(cut>fract(dot(floor(FRAGCOORD.xy),vec2(.75487767,.56984029)))) discard;
	}
	vec3 q=floor(grain_at*15.);
	float speck=hash3(q);
	float chip=hash3(floor(q*.34));
	vec3 ink=COLOR.rgb;
	float toe=.54+.46*smoothstep(-.04,.68,grain_at.y);
	ink*=.84+.17*speck+.15*chip;
	if (kind<.5) {
		ink*=toe;
	} else if(kind<1.5){
		float split=hash3(floor(q*vec3(1.,.12,1.)));
		ink*=toe*(.81+.34*split);
	} else if(kind<2.5){
		ink*=toe*(.85+.18*step(.42,chip));
		ink+=ink*vec3(.3,.36,.43)*smoothstep(.69,.98,speck)*step(.46,chip);
	} else if(kind<3.5) {
		float fold=sin(grain_at.x*27.+grain_at.y*2.);
		float vine=.5+.5*sin(grain_at.x*19.+sin(UV.y*32.));
		float braid=smoothstep(.915,.98,vine)*(1.-smoothstep(.015,.053,abs(UV.y-.71)));
		ink*=.813+.122*fold;
		ink+=vec3(.51,.321,.166)*braid;
	} else {
		ink*=1.05+.055*sin(elapsed*5.+grain_at.z)+.06*speck;
	}
	if(kind>5.5) {
		float d=length(grain_at.xy-vec2(0.,4.491));
		vec2 disk=grain_at.xy-vec2(0.,4.491);
		float phase=atan(disk.y,disk.x);
		vec2 haze=vec2(disk.x*.82+.13*elapsed,disk.y*3.31);
		float shadow=sin(haze.x+1.62*sin(haze.y*.58)+.74*sin(haze.x*2.-haze.y));
		float plume=.42*sin(haze.y*1.336+.81*sin(haze.x))+shadow*.29+.17*chip;
		float closing=1.-smoothstep(1.52,2.88,d+.22*plume);
		float crescent=1.-smoothstep(.025,.063,abs(d-2.836));
		float border=smoothstep(.88,.99,cos(32.*phase))*smoothstep(2.59,2.82,d);
		float flower=1.-smoothstep(.01,.041,abs(d-2.226-.351*cos(8.*phase)));
		ink*=.846+.156*plume+.195*smoothstep(1.16,3.07,d);
		ink=mix(ink,vec3(.212,.032,.108)+ink*.125,closing*.747);
		ink+=vec3(.674,.284,.143)*(crescent*.586+.599*border+.374*flower);
		ink+=vec3(.086,.034,.017)*smoothstep(1.89,3.18,d);
		ink*=.855+.11*urgency+.065*sin(elapsed*1.43+urgency);
		ink=mix(ink,vec3(.66,.88,.95)*ink.r+ink.g*.15,purity);
	}
	if(kind>.5 && kind<3.5) {
		vec2 tc=fract(vec2(grain_at.x+grain_at.z*.73,grain_at.y)*vec2(.39,.28));
		vec2 offset=kind<1.5 ? vec2(.5,.5) : (kind<2.5 ? vec2(.5,.75) : vec2(.5,.25));
		vec3 lay=texture(trim,offset+vec2(.02)+tc*.21).rgb;
		ink*=vec3(.78)+lay*.49;
	}
	ink*=distance_dim;
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB ? ink : pow(max(ink,vec3(0.)),vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=.68;
	METALLIC=0.;
	AO=1.;
	SPECULAR=.26;
}
