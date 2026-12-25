shader_type spatial;
render_mode unshaded, cull_back, world_vertex_coords;

uniform float elapsed;
uniform vec3 player;
// Training pillars also clear the camera ray to visible hostiles. The cut
// affects only tall rock in the foreground. Colliders and sight checks
// continue to use the uncut plan. xyz = foot, w = horizontal clearance.
uniform vec4 fighter_a = vec4(0.0);
uniform vec4 fighter_b = vec4(0.0);
uniform vec4 fighter_c = vec4(0.0);
uniform int quality=2;
varying vec3 rock;
varying vec3 face;
varying vec2 occ;

float hash(vec2 p){
	vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787));
	v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
float fleck(vec2 p) {
	vec2 x=floor(p), t=fract(p);
	t=t*t*(3.-2.*t);
	return mix(mix(hash(x),hash(x+vec2(1.,0.)),t.x),
		mix(hash(x+vec2(0.,1.)),hash(x+1.),t.x),t.y);
}

float lower_foreground(vec3 point, vec2 eye, vec4 focus) {
	if (focus.w <= 0.0) return point.y;
	vec2 delta = point.xz - focus.xz;
	float front = dot(delta, eye);
	float side = abs(dot(delta, vec2(-eye.y, eye.x)));
	float cut = smoothstep(-0.62, .38, front) * (1.0 - smoothstep(focus.w, focus.w+1.15, side));
	float floor_limit = max(1.08, focus.y + .37 + max(0.0,front)*.32);
	return mix(point.y,min(point.y,floor_limit),cut);
}

void vertex(){
	rock=VERTEX;
	face=NORMAL;
	occ=COLOR.ba;
	// Cut only the high basalt mantle between lens and hero. The shelf,
	// actual collision and free-standing props stay at their original height.
	if(VERTEX.y>5.6){
		vec2 eye=normalize(INV_VIEW_MATRIX[2].xz);
		float front=dot(VERTEX.xz-player.xz,eye);
		float crossfade=smoothstep(-.94,.21,front);
		float ceiling=max(0.,front*.31)+player.y+.3;
		VERTEX.y=mix(VERTEX.y,min(VERTEX.y,max(ceiling,1.15)),crossfade);
		VERTEX.y = lower_foreground(VERTEX, eye, fighter_a);
		VERTEX.y = lower_foreground(VERTEX, eye, fighter_b);
		VERTEX.y = lower_foreground(VERTEX, eye, fighter_c);
	}
}

void fragment(){
	vec2 p=rock.xz;
	vec2 cell=floor(p-face.xz*.02);
	vec2 grid=floor(p*7.)/7.;
	float grain=hash(grid+floor(rock.y*7.)*.19);
	float zone=fleck(grid*.37);
	float tile=hash(cell);
	float well=1.-smoothstep(0.,6.,length(p-player.xz));
	float stream=sin(p.x*.37+sin(p.y*.59))*.32+.68;
	float falloff=1.-smoothstep(16.,34.,length(p-player.xz));
	float light=(.58+well*.44+.24*stream)*(.47+falloff*.53);
	vec3 col;
	if(face.y>.9){
		float grit=.41*zone+.3*tile+.15*grain+.14*fleck(grid*1.2);
		vec3 basalt=mix(vec3(.037,.104,.187),vec3(.139,.319,.449),grit);
		float shore=1.-smoothstep(.13,2.6,rock.y);
		vec3 jade=mix(vec3(.045,.165,.28),vec3(.149,.413,.517),grit);
		col=mix(basalt,jade,shore*.86);
		float shadow=occ.x*.47+occ.y*.48;
		col*=1.-min(.79,shadow);
		// Small broken caustic bands over polished slate, running on the game clock.
		float t=elapsed*.48;
		vec2 flow=grid*2.5;
		float vein=abs(sin(flow.x+sin(flow.y+t))+.61*cos(flow.y*1.23+t)+.69*sin(flow.x*.67+flow.y-t));
		float sparkle=(1.-smoothstep(.04,.24,vein))*smoothstep(.31,.81,zone)*shore;
		if(quality>0)col+=sparkle*vec3(.064,.187,.185);
		col+=vec3(.021,.13,.132)*well;
		col*=mix(1.,.27,smoothstep(4.,7.,rock.y));
		if(rock.y<0.) col*=max(.06,1.+rock.y*.7);
	}else{
		float pillar=hash(cell+17.);
		vec2 strata=vec2(dot(floor(p*5.),vec2(.12,.12)),floor(rock.y*4.)*.051);
		float marbling=fleck(strata);
		float side=.58+.25*face.x-.11*face.z;
		col=mix(vec3(.012,.047,.105),vec3(.155,.405,.659),.52*pillar+.31*marbling+.17*grain)*side;
		col*=.7+.29*smoothstep(0.,.4,UV.y)+.11*grain;
		col+=vec3(.014,.063,.096)*(1.-smoothstep(.0,.072,UV.y));
		col*=1.-.32*occ.y;
		col*=1.-smoothstep(4.,11.,rock.y)*.81;
		if(rock.y<.175)col+=vec3(.023,.098,.122)*(1.-smoothstep(.14,.175,rock.y));
	}
	col*=light;
	ALBEDO=OUTPUT_IS_SRGB?col:pow(col,vec3(2.2));
}
