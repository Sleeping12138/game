shader_type spatial;
render_mode unshaded, fog_disabled;

uniform float elapsed;
uniform float phase;
uniform vec3 wake = vec3(0.,0.,-2.);
uniform vec3 trail = vec3(0.,0.,-2.);
varying vec2 water_xz;
varying vec4 edge;

float rand_cell(vec2 q) {
	vec3 p = fract(q.xyx * vec3(.1099, .1031, .1313));
	p += dot(p, p.yzx + 19.31);
	return fract((p.x + p.y) * p.z);
}

float noise2(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f*f*(3.0-2.0*f);
	return mix(mix(rand_cell(i), rand_cell(i+vec2(1.,0.)), f.x),
	           mix(rand_cell(i+vec2(0.,1.)), rand_cell(i+vec2(1.)), f.x),f.y);
}

float ring(vec2 at, vec3 step_at, float ripple) {
	float age = clamp((elapsed-step_at.z)*1.85,0.,1.);
	float radius = .26 + age*(1.08-.26*age);
	float d = distance(at,step_at.xy) - radius + .06*(ripple-.5);
	return (1.-smoothstep(.016,.084,abs(d)))*(1.-age);
}

void vertex() {
	water_xz = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
	edge = COLOR;
}

void fragment() {
	// Quantise the reflected sky in axes aligned with the isometric camera.
	vec2 p = vec2(water_xz.x+water_xz.y,water_xz.x-water_xz.y)*.70710678;
	p = floor(p*vec2(13.,9.))/vec2(13.,9.);
	float t = elapsed;
	float swell = noise2(p*vec2(.39,.87)+vec2(-t*.16,phase+t*.10));
	float ripple = noise2(p*vec2(1.16,5.9)+vec2(t*.41,phase-t*.33)+swell*.94);
	float deep = smoothstep(.04,.67,UV.x+.14*(swell-.5));
	vec3 water = mix(vec3(.27,.673,.672),vec3(.162,.396,.598),deep);
	water = mix(water,vec3(.25,.555,.717),4.0*deep*(1.0-deep)*.70);
	water += vec3(.055,.079,.097)*floor((swell+.5*ripple-.67)*6.)/3.;
	// Broken strips of reflected light drift over the darker troughs.
	water += vec3(.083,.105,.12)*step(.683,ripple);
	water = mix(water,vec3(.83,.973,1.0),smoothstep(.815,.94,ripple)*.82);
	vec2 q = fract(water_xz);
	vec4 dist = vec4(q.x,1.-q.x,q.y,1.-q.y)+(1.-edge);
	float bank = min(min(dist.x,dist.y),min(dist.z,dist.w));
	if (bank < .4) {
		float undulation = ripple*.11+swell*.09;
		water *= .64+.36*smoothstep(.0,.22+undulation,bank);
		float line = 1.-smoothstep(.015,.068,abs(bank-undulation+.04));
		water = mix(water,vec3(.77,.956,.955),line*smoothstep(.26,.68,ripple));
	}
	if (elapsed-wake.z < .55) {
		vec2 at = floor(water_xz*18.)/18.;
		float rings = max(ring(at,wake,ripple),ring(at,trail,ripple));
		water = mix(water,vec3(.80,.966,1.),rings*(.37+.36*ripple));
	}
	ALBEDO = water;
}
