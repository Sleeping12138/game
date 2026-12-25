shader_type canvas_item;
uniform vec2 hub;
uniform vec2 canvas_size;
void fragment(){
	vec2 p=UV*canvas_size;
	float r=length(p-hub);
	float a=.62*smoothstep(106.,228.,r)-.30*smoothstep(230.,460.,r);
	float b=.63*(1.-smoothstep(0.,124.,p.y))+.72*(1.-smoothstep(0.,130.,canvas_size.y-p.y));
	COLOR=vec4(.022,.077,.077,1.-(1.-a)*(1.-b));
}
