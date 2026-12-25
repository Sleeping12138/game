shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
varying vec3 ink;
varying float lamp;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	ink = COLOR.rgb;
	lamp = UV.x;
}
void fragment(){
	vec3 n=normalize(NORMAL);
	if (!FRONT_FACING) n=-n;
	NORMAL=n;
	ALBEDO=ink;
	float shift=.68+.32*sin(world.x*.52+world.z*.76);
	EMISSION=ink*(.085+shift*.085+lamp*1.08);
	ROUGHNESS=1.;
}
