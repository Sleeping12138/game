shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
uniform bool detailed = true;
varying vec3 stone;

float grain(vec3 p) {
	p = fract(p * vec3(.1031,.1030,.0973));
	p += dot(p,p.zxy + 33.33);
	return fract((p.x+p.y)*p.z);
}
void vertex() {
	stone = VERTEX;
}
void fragment() {
	vec3 ink = COLOR.rgb;
	if (detailed) {
		vec3 chip = stone*vec3(11.,6.,10.);
		ink *= .88+.14*grain(floor(chip))+.10*grain(floor(chip*.46));
	}
	ALBEDO = OUTPUT_IS_SRGB ? ink : pow(ink,vec3(2.2));
}
