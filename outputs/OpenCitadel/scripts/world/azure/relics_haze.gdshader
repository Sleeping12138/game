shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float elapsed;
varying float effect;
void vertex(){
	effect=UV2.x;
	if(effect>.5){
		vec3 pos=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		pos.xy+=UV*UV2.y;
		POSITION=PROJECTION_MATRIX*vec4(pos,1.);
	}else{
		POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	}
}
void fragment(){
	float d=length(UV);
	float strength=1.-smoothstep(.0,1.,d);
	if(effect>.5){
		strength*=strength;
		strength*=.74+.22*sin(elapsed*(effect<1.5?6.3:2.16));
	}
	ALBEDO=OUTPUT_IS_SRGB?COLOR.rgb:pow(COLOR.rgb,vec3(2.2));
	ALPHA=COLOR.a*strength;
}
