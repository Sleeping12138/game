shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float erosion : hint_range(0,1) = 0.;
uniform int style = 1;
uniform int quality = 1;
uniform float flash : hint_range(0,1) = 0.;
uniform mat4 world_to_actor;
varying vec3 p;
float hash(vec3 a) {
	a = fract(a*vec3(.1031,.0973,.1017));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float noise(vec3 a) {
	vec3 i = floor(a);
	vec3 w = fract(a);
	w = w*w*(3.-2.*w);
	vec2 x = vec2(1.,0.);
	return mix(
		mix(mix(hash(i),hash(i+x.xyy),w.x),mix(hash(i+x.yxy),hash(i+x.xxy),w.x),w.y),
		mix(mix(hash(i+x.yyx),hash(i+x.xyx),w.x),mix(hash(i+x.yxx),hash(i+x.xxx),w.x),w.y),
		w.z);
}
void vertex() {
	p = (world_to_actor * MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment() {
	// The vertex pigments of the source GLB were painted for Compatibility.
	vec3 pigment = OUTPUT_IS_SRGB ? COLOR.rgb : pow(max(COLOR.rgb,vec3(0.0)),vec3(1.75));
	vec3 hot = vec3(0.);
	if (erosion > .0001) {
		float field = p.y*.53;
		float width = .042;
		if (style == 0) {
			// One clean upward burn with stepped chisel edges.
			field += hash(floor(p*12.))*.062;
		} else {
			float n = quality==0 ? hash(floor(p*10.)) : noise(p*6.5);
			if(quality==2) { n = .76*n + .24*noise(p*17.); }
			if(style == 1) {
				// Ragged diagonal fissures advancing from neck to boots.
				field = .62-.38*p.y+.16*p.x + .39*n;
				width = .074;
			} else {
				// Split from the breast, carving concentric facets in each arm.
				vec3 d = p - vec3(0.,.88,0.);
				float facets = abs(fract(p.y*2.6+dot(p.xz,vec2(1.7,-1.2)))-.5);
				field = .66*length(d)+n*.27+facets*.21;
				width = .105;
			}
		}
		float margin = field-mix(-.22,1.27,erosion);
		if (margin < 0.) { discard; }
		float seam = 1.-smoothstep(0.,width,margin);
		float charred = 1.-smoothstep(.01,width*2.8,margin);
		pigment = mix(pigment,vec3(.048,.009,.086),charred);
		hot = mix(vec3(.38,.024,.91),vec3(1.,.61,1.),smoothstep(.55,.96,seam))*seam*1.42;
	}
	ALBEDO = pigment;
	EMISSION = pigment*.22 + hot + vec3(1.,.59,.22)*flash*(OUTPUT_IS_SRGB ? 1. : .34);
	ROUGHNESS = .83;
}
