shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform bool detailed = true;
uniform sampler2D heatmap:filter_linear_mipmap, repeat_disable;
uniform sampler2D mineral:filter_linear_mipmap,repeat_enable;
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
	vec3 facets=texture(mineral,vec2(stone.x+.416*stone.z,stone.z+.65*stone.y)*.31).rgb;
	vec2 hot=textureLod(heatmap,stone.xz/202.+.5,1.31).rg;
	ink*=.58+.46*facets.g-.19*facets.b;
	ink+=vec3(.221,.074,.021)*min(1.,hot.r*1.3+hot.g*3.1)*(.52+facets.r);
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
