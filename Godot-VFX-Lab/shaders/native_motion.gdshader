shader_type particles;
render_mode disable_force, disable_velocity;
// All tracks use the playhead. Pausing, changing speed and reusing a pool
// slot cannot leave old particles accumulated in the next shot.
uniform int layer;
uniform float clock;
float hash(float x) {
	vec3 a = fract(vec3(x) * vec3(0.1031,0.11369,0.13787));
	a += dot(a,a.yzx + 19.19);
	return fract((a.x+a.y)*a.z);
}
void start() {
	float i = float(INDEX) + float(layer * 401 + 31);
	CUSTOM = vec4(hash(i),hash(i+85.0),hash(i+213.0),hash(i+397.1));
}
void process() {
	float a = CUSTOM.x;
	float b = CUSTOM.y;
	float c = CUSTOM.z;
	float d = CUSTOM.w;
	float u = fract(d + clock * (0.15 + 0.16*b));
	float phase = TAU*a;
	float sway = clock*(0.76+b)+TAU*d;
	float light = 0.5+0.5*sin(sway + 3.0*cos(sway*0.7));
	vec3 pos;
	float size = 1.0;
	float fade = smoothstep(0.0,0.18,u)*(1.0-smoothstep(0.72,1.0,u));
	if(layer <= 1) {
		// Spore sacs and heavier wisps release in rings of rising air.
		float ang = phase+0.35*sin(sway)+0.6*u;
		float rad = 0.44 + 1.15*sqrt(c) + 0.18*cos(3.0*phase+sway);
		pos = vec3(cos(ang)*rad,0.1+u*(0.95+1.15*b)+0.08*sin(3.2*sway),sin(ang)*rad);
		size = (0.10 + 0.32*pow(b,3.0))*mix(0.5,1.0,fade);
		if(layer==1) {
			size = (0.92+0.52*b)*(0.72+0.48*u);
			pos.y = 0.20 + u*(0.56+0.44*c);
			pos.xz *= 0.83;
		}
	} else {
		pos = vec3(8.6*a-4.3,0.2+2.45*c,8.6*b-4.3);
		if(layer==2) {
			// Fireflies have long, nonrepeating zig-zags and low pulses.
			pos += vec3(0.53*cos(sway*1.3)+0.15*sin(1.9*sway),0.25*sin(1.14*sway),0.73*cos(sway*0.85));
			pos.y = max(0.18,pos.y);
			fade = 0.58+0.42*light;
			size = (0.24+0.36*c)*(0.78+0.45*light);
		} else if(layer==3) {
			pos.xz += vec2(cos(sway),sin(sway))*0.42;
			pos.y = 0.12+2.85*u;
			size = 0.064+0.155*c;
		} else if(layer==4) {
			u = fract(d+clock*(0.15+0.09*c));
			fade = smoothstep(0.0,0.12,u)*(1.0-smoothstep(0.87,1.0,u));
			pos.xz += vec2(cos(sway*2.3),sin(sway))*0.63+vec2(u-0.5)*1.6;
			pos.y = 3.75*(1.0-u);
			size = (0.20+0.22*b)*fade;
		} else {
			pos.y = 0.12+0.14*c;
			pos.xz += vec2(sin(sway*0.41),cos(sway*0.27));
			size = 2.9+1.15*d;
			fade = 0.68+0.28*sin(sway);
		}
	}
	TRANSFORM = mat4(1.0);
	if(layer==4) {
		float yaw = phase+clock*1.92;
		float roll = 0.6+1.28*sin(sway*2.62);
		vec3 x = vec3(cos(yaw),0.0,sin(yaw));
		vec3 z = vec3(-sin(yaw)*cos(roll),sin(roll),cos(yaw)*cos(roll));
		TRANSFORM[0].xyz = x*size;
		TRANSFORM[1].xyz = cross(z,x)*size;
		TRANSFORM[2].xyz = z*size;
	} else {
		TRANSFORM[0].x = size;
		TRANSFORM[1].y = size;
		TRANSFORM[2].z = size;
	}
	TRANSFORM[3].xyz = pos;
	COLOR = vec4(c,light,b,fade);
}
