shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;
uniform int layer;
uniform float gain;
uniform float clock;
uniform vec4 cool : source_color;
uniform vec4 warm : source_color;
uniform vec4 tip : source_color;
void vertex(){
	if(layer!=4) {
		float s = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
		VERTEX *= s;
		if(layer==5) VERTEX.y *= 0.21;
		if(layer==1 || layer==6) VERTEX.y *= 0.74;
	}
}
void fragment(){
	vec2 p = 2.0*UV-1.0;
	float d = length(p);
	float f = COLOR.a*gain;
	vec3 rgb = mix(cool.rgb,warm.rgb,COLOR.r);
	if(layer==4) {
		// Actual folded and tapered mesh, highlighted vein and shadow half.
		rgb = mix(cool.rgb,warm.rgb,step(0.56,COLOR.b))*(0.68+0.32*step(0.5,UV.x));
		rgb = mix(rgb,tip.rgb,0.5*(1.0-smoothstep(0.01,0.078,abs(UV.x-0.5))));
	} else if(layer==0 || (layer==3 && COLOR.b>0.73)) {
		// Thin luminous membrane, darker hollow centre and off-centre glint.
		float body = 1.0-smoothstep(0.33,0.40,d);
		float rim = smoothstep(0.19,0.32,d);
		float glint = 1.0-smoothstep(0.062,0.13,length(p+vec2(0.13,0.12)));
		f *= max(body,0.65*pow(max(0.0,1.0-d),2.0));
		rgb = mix(rgb*0.48,rgb,rim);
		rgb = mix(rgb,tip.rgb,glint);
	} else if(layer==2 || layer==3) {
		float core = 1.0-smoothstep(0.12,0.19,d);
		float halo = pow(max(0.0,1.0-d),2.4);
		float wing = 0.0;
		if(layer==2) {
			vec2 q = vec2(abs(p.x)-0.21,p.y+0.12+0.045*cos(clock*24.0+COLOR.b*6.0));
			wing = 0.75*(1.0-smoothstep(0.07,0.14,length(q*vec2(0.73,1.44))));
		}
		rgb = mix(rgb,tip.rgb,max(wing,core));
		f *= min(1.0,core+wing+halo*0.82);
	} else {
		// Clipped scalloped silhouette on small local cards. No scene texture.
		float k = clock*1.7+COLOR.r*12.0;
		float w = d+0.11*sin(p.x*8.0+k)*cos(p.y*6.0-k)+0.043*sin(p.x*15.0+p.y*9.0-k);
		float edge = 1.0-smoothstep(0.37,0.97,w);
		rgb = mix(cool.rgb,warm.rgb,clamp(0.25+0.35*w-0.38*p.y,0.0,1.0));
		f *= edge*(layer==5 ? 0.152 : 0.31);
	}
	ALBEDO=rgb;
	ALPHA=clamp(f,0.0,1.0);
}
