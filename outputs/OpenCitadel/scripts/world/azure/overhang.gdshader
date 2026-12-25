shader_type spatial;
render_mode unshaded,world_vertex_coords,cull_disabled;
varying vec3 point;
void vertex(){point=VERTEX;}
void fragment(){
	vec3 p=floor(point*7.);
	float n=fract(dot(fract(p*vec3(.132,.318,.763)),vec3(.761,.821,1.62)));
	float band=fract(.83*point.y+.14*point.x-.076*point.z+.1*n);
	float shade=.76+.28*NORMAL.y+.16*NORMAL.x+.33*n-.28*(1.-smoothstep(.025,.12,band));
	vec3 color=COLOR.rgb*shade;
	ALBEDO=OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));
}
