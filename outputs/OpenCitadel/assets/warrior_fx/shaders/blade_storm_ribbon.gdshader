shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix,fog_disabled;
uniform sampler2D grain:filter_linear,repeat_enable;
void fragment(){
	float age=UV.x;
	float edge=smoothstep(.75,.89,UV.y);
	float n=texture(grain,vec2(age*.65,UV.y)).g;
	ALBEDO=mix(vec3(1.,.43,.081),vec3(1.,.972,.823),max(edge,.63*(1.-age)));
	ALPHA=(1.-age)*smoothstep(.0,.46,UV.y)*smoothstep(-.04,.18,n-age*.57)*.91;
}
