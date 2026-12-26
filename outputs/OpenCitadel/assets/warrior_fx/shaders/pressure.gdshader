shader_type spatial;
render_mode blend_mix,unshaded,depth_test_disabled,depth_draw_never,cull_disabled,shadows_disabled,fog_disabled;
// Darken the backdrop, behind the blades. No screen copy, HDR, white-out or camera motion.
uniform float weight;
uniform float surge;
uniform float clock;
uniform float ratio;
void vertex(){
	POSITION=vec4(VERTEX.xy,0.,1.);
}
float rand(float p){return fract(sin(p*137.63+67.7)*2134.789);}
void fragment(){
	vec2 p=(UV-vec2(.5))*vec2(ratio,1.);
	float r=length(p)*2.;
	float edge=smoothstep(.21,1.18,r);
	float striae=0.;
	if(surge>.025 && r>.81){
		float a=atan(p.y,p.x)*22.91;
		float h=rand(floor(a));
		float ray=1.-smoothstep(.0,.016+.15*max(r-1.,0.),abs(fract(a)-.5));
		striae=ray*step(.57,h)*smoothstep(.84+.86*(1.-h),1.64,r)*surge;
	}
	ALBEDO=mix(vec3(.036,.015,.049),vec3(1.,.52,.08),striae);
	ALPHA=clamp((.116+.305*edge)*weight+striae*.42,0.,.66);
}
