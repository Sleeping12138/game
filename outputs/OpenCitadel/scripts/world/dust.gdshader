shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
varying vec3 lightColor;
void vertex(){
	vec3 pos=(MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 o=(VIEW_MATRIX*vec4(pos,1.)).xyz;
	o.xy+=(UV*2.-1.)*NORMAL.x;
	POSITION=PROJECTION_MATRIX*vec4(o,1.);
	lightColor=COLOR.rgb*(1.-smoothstep(63.,78.,-o.z));
}
void fragment(){
	float d=length(UV*2.-1.);
	float k=pow(max(0.,1.-d),2.);
	ALBEDO=lightColor*(.28*k+.65*pow(k,3.)+.89*(1.-smoothstep(.065,.13,d)));
	ALPHA=1.;
}
