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
	float rim=1.-smoothstep(.058,.113,clearance);
	float keyline=1.-smoothstep(.006,.019,clearance);
	// A moving interior hatch is a timer, never a second danger boundary.
	float hatch=step(.80,fract((UV.y+cross_axis)*1.7-2.*k));
	float pulse=smoothstep(.71,1.,k);
	vec3 ink=UV2.x<.5?vec3(1.,.777,.177):UV2.x<1.5?vec3(1.,.184,.168):
		UV2.x<2.5?vec3(1.,.405,.078):UV2.x<3.5?vec3(.786,.427,1.):vec3(.165,1.,.777);
	float path=UV2.x>3.5?0.:hatch;
	vec3 fill=ink*mix(.67,.92,k);
	vec3 tone=mix(fill,ink+vec3(.19,.17,.12)*pulse,rim);
	tone=mix(tone,vec3(.08,.035,.085),keyline*.74);
	float opacity=.14+.11*k+.11*pulse+.07*path;
	if(boundary.x>2.5 && boundary.x<3.5)opacity*=.65;
	if(UV2.x>3.5)opacity=.4;
	ALBEDO=OUTPUT_IS_SRGB?tone:pow(tone,vec3(2.2));
	ALPHA=mix(opacity,.96,rim);
}
