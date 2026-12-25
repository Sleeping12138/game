shader_type spatial;
// GLB has three separate copper quills per face. Use object-space Z and
// height, so neither the wing guard nor the cutting edge gets recoloured.
uniform int plumes = 0;
uniform bool white_flame = false;
varying float quill;
void vertex(){
	float index = floor((VERTEX.y - 0.365) / 0.247);
	float center = 0.043 - index * 0.003;
	bool inlay = abs(abs(abs(VERTEX.z) - center) - 0.007) < 0.00065;
	quill = inlay && index >= 0.0 && index < 3.0 && VERTEX.y < 1.11 ? index + 1.0 : 0.0;
}
void fragment(){
	vec3 surface = COLOR.rgb;
	if (OUTPUT_IS_SRGB) { surface = pow(surface,vec3(1.0/2.2)); }
	ALBEDO = surface;
	ROUGHNESS = 0.61;
	if (quill > 0.99) {
		bool lit = quill < float(plumes) + 0.1;
		vec3 color = white_flame ? vec3(0.58,0.89,1.0) : vec3(1.0,0.50,0.075);
		ALBEDO = color;
		EMISSION = lit ? color * 1.7 + vec3(.35,.35,.25) : color * .12;
	}
}
