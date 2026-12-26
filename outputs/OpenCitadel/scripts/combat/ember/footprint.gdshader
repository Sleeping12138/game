shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying vec4 boundary;
varying vec2 site;
uniform vec4 refuges;
uniform vec2 shelters[8];
uniform int shelter_count = 0;
uniform float protected_radius;
void vertex(){
	boundary=CUSTOM0;
	site=VERTEX.xz;
}
void fragment(){
	// UV is (right,forward) in world metres. Ink is clipped INSIDE the boundary.
	float r=length(UV);
	float clearance;
	float cross_axis=abs(UV.x);
	if(boundary.x<.5){
		clearance=min(boundary.z-cross_axis,min(UV.y-boundary.w,boundary.y-UV.y));
	} else if(boundary.x<1.5 || boundary.x>3.5){
		clearance=boundary.y-r;
		if(boundary.z>0.) clearance=min(clearance,r-boundary.z);
		if(boundary.w>-.99999 && (r>.2 || boundary.x>3.5)){
			float side=UV.y*sqrt(max(0.,1.-boundary.w*boundary.w))-cross_axis*boundary.w;
			clearance=min(clearance,side);
		}
	} else if(boundary.x<2.5){
		clearance=boundary.z-length(vec2(UV.x,UV.y-clamp(UV.y,0.,boundary.y)));
	} else {
		clearance=min(boundary.y-r,min(distance(site,refuges.xy),distance(site,refuges.zw))-boundary.z);
	}
	if(clearance<0.)discard;
	for(int i=0;i<shelter_count;i++){
		if(distance(site,shelters[i])<=protected_radius)discard;
	}
	float k=UV2.y;
	bool refuge=UV2.x>3.5;
	bool inferno=boundary.x>2.5 && boundary.x<3.5;
	float rim=1.-smoothstep(.068,.128,clearance);
	float keyline=1.-smoothstep(.006,.019,clearance);
	// A moving interior hatch is a timer, never a second danger boundary.
	float hatch=step(.80,fract((UV.y+cross_axis)*1.7-2.*k));
	float pulse=smoothstep(.71,1.,k);
	// Reserve warm yellow for environmental light. Distinct dark outlines
	// plus a moving interior hatch are still legible without colour contrast.
	vec3 ink=UV2.x<.5?vec3(1.,.43,.59):UV2.x<1.5?vec3(1.,.109,.294):
		UV2.x<2.5?vec3(1.,.226,.417):UV2.x<3.5?vec3(.723,.46,1.):vec3(.16,1.,.882);
	float inside=1.-smoothstep(.114,.162,clearance);
	vec3 fill=mix(ink*vec3(.71,.4,.68),ink,.16+.46*k);
	float opacity=.22+.12*k+.09*pulse+.14*hatch;
	if(inferno){
		fill=mix(vec3(.325,.027,.113),ink,.146+.161*k);
		opacity=.29+.112*hatch+.09*pulse;
	}
	if(refuge){
		// No hatch in a safe disc. Keep all highlights inside its true radius.
		fill=mix(vec3(.015,.34,.35),vec3(.095,.926,.746),.41+.24*k);
		opacity=.61+.12*pulse;
	}
	vec3 outline=refuge?vec3(.814,1.,.971):mix(ink,vec3(1.,.84,.897),.34+.56*pulse);
	vec3 tone=mix(fill,vec3(.058,.017,.057),inside);
	tone=mix(tone,ink,rim);
	tone=mix(tone,outline,1.-smoothstep(.024,.077,clearance));
	tone=mix(tone,vec3(.052,.021,.047),keyline*.81);
	ALBEDO=OUTPUT_IS_SRGB?tone:pow(tone,vec3(2.2));
	ALPHA=mix(opacity,.982,inside);
}
