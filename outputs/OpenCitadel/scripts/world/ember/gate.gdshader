shader_type spatial;
render_mode unshaded, cull_disabled;

// Vertex colour is the hand-picked midtone. Alpha 0..0.75 is polish,
// alpha 1 is the recessed furnace (molten metal under the cut-outs).
varying vec3 local;
varying vec3 facet;
varying vec3 eye;
uniform bool fine = true;

float grain(vec3 p) {
	vec3 a = fract(floor(p)*vec3(.1031,.103,.0973));
	a += dot(a,a.yxz+33.33);
	return fract((a.x+a.y)*a.z);
}

void vertex() {
	local = VERTEX;
	facet = NORMAL;
	eye = transpose(mat3(MODELVIEW_MATRIX)) * -(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 n = normalize(facet);
	float gloss = COLOR.a;
	vec3 light = COLOR.rgb;
	if (gloss < .95) {
		vec3 base = COLOR.rgb;
		float ax = abs(local.x);
		float low = 1.0-smoothstep(0.,4.3,local.y);
		// Backscatter from the lava and the two braziers beside the winch.
		float bank = smoothstep(.6,2.7,ax);
		float key = max(0., dot(n,vec3(.46,.73,-.506)));
		float bounce = max(0.,dot(n,vec3(.53,-.71,-.46)));
		float edge = pow(max(0.,1.-abs(dot(normalize(eye),n))),3.);
		float spec = pow(max(0.,dot(n,normalize(normalize(eye)+vec3(-.26,.88,-.39)))),21.);
		float chip = .08;
		if (fine) {
			vec3 brush = local+vec3(local.z*.23,local.x*.12,local.y*.13);
			chip = grain(brush*vec3(3.,5.,4.))*.16 + grain(local*22.)*.057;
			if (local.z>8.58 && ax<2.07 && local.y<4.2) {
				// Long, charred veins run vertically in the boarded leaves.
				chip += .19*(grain(local*vec3(31.,1.7,1.))-.5);
			}
		}
		light = base * (.31+.71*key+chip) + vec3(.31,.105,.023)*(bounce+.07)*(.27+.35*bank+.65*low);
		if (local.z>8.50 && ax<2.15) {
			// Recess shading under the eagle knocker and just inside the jambs.
			light *= .52+.48*smoothstep(.38,2.2,length(vec2(ax,local.y-3.62)));
			light *= 1.-.53*smoothstep(1.42,2.15,ax);
		}
		if (gloss>.60) light *= .64;
		light += vec3(1.,.72,.43)*(spec*.84 + edge*.53 + bounce*.18)*gloss;
		vec3 fire_dir = normalize(vec3(4.4-ax,2.2-local.y,8.-local.z));
		float fire = max(0.,dot(n*vec3(sign(local.x),1.,1.),fire_dir));
		light += vec3(.67,.21,.04)*fire*fire*max(0.,1.-abs(ax-3.5)*.3);
		if (local.y<.1 && ax<2.45 && local.z<8.6) {
			// Broken pools of bounced firelight and chain-link shadows.
			float slope = local.z-2.8;
			float link = abs(ax-(2.2-.08*slope));
			float oval = length(vec2(link*5.7,(fract(slope*1.83)-.5)*1.95));
			light *= .68+.32*smoothstep(.16,.69,abs(oval-.72));
		}
		// A pool of warm light on the cheeks above either furnace slot.
		float d = length(vec3(ax-2.81,local.y-1.49,local.z-8.22)*vec3(1.,.47,1.));
		light += vec3(.38,.115,.013)*(1.-smoothstep(.12,.72,d));
		// Soft shadow under the threshold and the anchor blocks.
		if (local.y < .10) {
			float lock = distance(vec2(ax,local.z),vec2(2.2,2.8));
			light *= .66+.34*smoothstep(.18,.92,lock);
			light *= 1.-.38*smoothstep(7.4,8.5,local.z);
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? light : pow(light,vec3(2.2));
}
