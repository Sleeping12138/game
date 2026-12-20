shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float gain;
uniform float clock;
uniform vec4 edge_color : source_color = vec4(0.81,1.0,0.22,1.0);
uniform vec4 field_color : source_color = vec4(0.12,0.48,0.11,1.0);
void fragment() {
	vec2 p = (UV*2.0-1.0)*1.04;
	float d = length(p);
	float a = atan(p.y,p.x);
	float pulse = 0.5+0.5*cos(5.0*a-clock*2.35);
	float haze = 0.17+0.24*smoothstep(0.25,1.0,d);
	float rim = smoothstep(0.974,0.986,d)*(1.0-smoothstep(0.996,1.004,d));
	float wave = 0.88+0.034*sin(9.0*a+clock*2.0)+0.018*sin(17.0*a-clock);
	float vine = (1.0-smoothstep(0.005,0.012,abs(d-wave)))*smoothstep(-0.4,0.7,sin(7.0*a+clock*1.3));
	float petal = abs(fract(a*1.9098593+0.5)-0.5)*0.45+abs(d-0.95);
	float bud = 1.0-smoothstep(0.036,0.044,petal);
	float line = max(max(rim,bud),vine*0.73);
	ALBEDO=mix(field_color.rgb,edge_color.rgb,line*(0.77+0.23*pulse));
	ALPHA=gain*max(haze*(1.0-smoothstep(0.97,1.0,d)),line);
}
