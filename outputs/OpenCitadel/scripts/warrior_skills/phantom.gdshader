shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform vec4 fire:source_color;
uniform float fade;
void fragment(){
	float edge=pow(1.-max(dot(normalize(NORMAL),VIEW),0.),2.);
	ALBEDO=fire.rgb+vec3(.2,.31,.18)*edge;
	ALPHA=fade*(.18+edge*.78);
}
