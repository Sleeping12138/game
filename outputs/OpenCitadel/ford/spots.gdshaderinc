// Shadows from layers of needles. All receivers share a world-space light field.
float lit_canopy(vec3 p) {
	vec2 u=p.xz+p.y*vec2(.18,.72);
	vec2 step_uv=floor(u*8.)*.125;
	float big=cloud_field(step_uv*.378+vec2(-3.27,12.4));
	float spot=cloud_field(step_uv*.736+1.47);
	float grain=cloud_hash(floor(u*6.3));
	float stroke=.11*(grain-.5)+.56*big+.33*spot;
	return smoothstep(.3,.707,stroke);
}
