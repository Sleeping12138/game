shader_type spatial;
render_mode world_vertex_coords,cull_disabled;
varying vec3 point;
void vertex(){point=VERTEX;}
void fragment(){
	vec3 p=floor(point*7.);
	float n=fract(dot(fract(p*vec3(.132,.318,.763)),vec3(.761,.821,1.62)));
	float band=fract(.83*point.y+.14*point.x-.076*point.z+.1*n);
	float shade=.76+.28*NORMAL.y+.16*NORMAL.x+.33*n-.28*(1.-smoothstep(.025,.12,band));
	vec3 color=COLOR.rgb*shade;
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=.68;
	METALLIC=0.;
	AO=1.;
	SPECULAR=.26;
}
