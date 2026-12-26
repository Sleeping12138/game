shader_type spatial;
render_mode cull_disabled,world_vertex_coords;
uniform vec3 player;
uniform int quality=2;
varying float depth;
varying vec3 ink;
varying vec3 location;
varying float fade;
void vertex(){
	depth=length(VERTEX.xz-player.xz);
	location=VERTEX;
	fade=1.;
	if(UV.y>.5){
		vec2 eye=normalize(INV_VIEW_MATRIX[2].xz);
		vec2 anchor=UV2+MODEL_MATRIX[3].xz;
		float front=dot(eye,anchor-player.xz);
		float cap=player.y+.43+max(.28*front,-.88*front);
		float k=mod(UV.y-1.,4.);
		vec2 normal=k<.5?vec2(0.,1.):k<1.5?vec2(-1.,0.):k<2.5?vec2(0.,-1.):vec2(1.,0.);
		float limit=UV.y>4.5?5.88:4.43;
		fade=smoothstep(limit-.12,limit+.42,cap-UV.x)*smoothstep(-.09,.17,dot(normal,eye));
		// All faces on a ledge share the same root and viewing angle.
		VERTEX.xz=mix(anchor-.06*normal,VERTEX.xz,fade);
	}
	ink=COLOR.rgb*(1.-.062*clamp(VERTEX.y-2.,0.,4.));
}
void fragment(){
	if(fade<.085 || depth>(quality>0?29.:13.))discard;
	vec3 pixel=floor(location*6.);
	float noise=fract(dot(fract(pixel*vec3(.207,.632,.461)),vec3(1.17,1.6,.76)));
	float line=fract(location.y*.84+dot(location.xz,vec2(.14,-.076))+.061*noise);
	vec3 col=ink*(.77+.29*noise+.06*line+.07*sin(location.y*5.))*(.54+.44*(1.-smoothstep(6.,25.,depth)));
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB?col:pow(col,vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=.68;
	METALLIC=0.;
	AO=1.;
	SPECULAR=.26;
}
