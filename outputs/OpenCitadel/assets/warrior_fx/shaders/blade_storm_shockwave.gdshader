shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
// BLASTLUX Lite ring lifetime and pressure falloff applied to a sculpted ridge.
// No screen texture. The center and floor remain visible.
uniform sampler2D fracture:filter_nearest,repeat_enable;
uniform float progress=0.;
uniform float gain=1.;
uniform float warm=1.;
uniform float seed=0.;
void vertex(){
	float a=UV.x*6.2831853;
	float push=1.-pow(1.-progress,2.65);
	float r=length(VERTEX.xz);
	float tear=(sin(a*9.+seed)+sin(a*23.-seed))*.5;
	VERTEX.xz=normalize(VERTEX.xz)*(.38+(r-.38+tear*.18*progress)*push+.46*progress*(1.-UV.y));
	VERTEX.y=VERTEX.y*push*(1.73-progress)+.04+.25*sin(progress*3.14159);
}
void fragment(){
	float v=UV.y;
	float n=texture(fracture,vec2(UV.x*4.,v*.34-progress*.45+seed)).r;
	float arc=smoothstep(.05,.14,n+.26*v-progress*.97);
	float pressure=smoothstep(.04,.84,v)*(1.-smoothstep(.93,1.,v));
	vec3 edge=mix(vec3(.79,.78,.72),vec3(1.,.47,.12),warm);
	ALBEDO=mix(edge,vec3(1.,.973,.837),smoothstep(.67,.81,v));
	ALPHA=gain*pressure*arc*(1.-smoothstep(.45,1.,progress));
}
