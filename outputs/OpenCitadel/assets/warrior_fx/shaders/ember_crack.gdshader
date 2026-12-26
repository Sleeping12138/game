shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform float elapsed=0.;
uniform float amplitude=1.;
void fragment(){
	float h=elapsed-.195*UV.x;
	float v=abs(2.*UV.y-1.);
	float show=smoothstep(.0,.025,h)*(1.-smoothstep(.16,.61,h));
	float pulse=(1.-smoothstep(.05,.35,h));
	float core=1.-smoothstep(.12,.26+pulse*.3,v);
	vec3 c=mix(vec3(.91,.078,.008),vec3(1.,.51,.035),pulse);
	c=mix(c,vec3(1.,.969,.57),core*pulse);
	c=mix(c,vec3(.235,.052,.019),smoothstep(.47,.81,v));
	ALBEDO=c;
	ALPHA=clamp(show*(1.-smoothstep(.78,1.,v))*amplitude,0.,1.);
}
