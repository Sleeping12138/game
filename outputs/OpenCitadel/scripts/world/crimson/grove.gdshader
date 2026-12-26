shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

// All foliage shares one clock. Vertex tint is authored in display space.
// UV.x distinguishes bark, small details, maple, litter, tissue and undergrowth.
uniform sampler2D districts : filter_linear, repeat_disable;
uniform vec3 player;
uniform float elapsed;
uniform float courtyard=0.;
varying vec3 sample_at;
varying vec3 pigment;
varying vec3 sight;
varying float canopy_cut;

float fleck(vec3 p) {
	p = fract(p * vec3(.1031,.1030,.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	sample_at = VERTEX;
	vec2 gap = VERTEX.xz - player.xz;
	float pulse = elapsed * 1.24 + dot(VERTEX.xz, vec2(.69,.35));
	vec3 tone = COLOR.rgb;
	if (UV.x > 3.5) {
		// Flowers and the tips of the grass blades bend gently.
		VERTEX.xz += vec2(.032,.012) * UV.y * sin(pulse * 1.4);
	} else if (UV.x > 2.5) {
		tone *= 1.0 + UV.y * (.13 + .19*sin(elapsed*1.74 + VERTEX.x + VERTEX.y));
	} else if (UV.x > .5 && UV.x < 1.5) {
		VERTEX.xz += (UV.y-2.) * vec2(.085,.034) * (sin(pulse)+.33*cos(pulse*2.46));
	}
	vec4 zone=textureLod(districts,VERTEX.xz/vec2(textureSize(districts,0))+.5,0.);
	if(UV.x>.5 && UV.x<2.5) {
		// Keep value variation in each crown as the leaves shift hue.
		tone=mix(tone,tone.r*vec3(.99,.51,.62)+tone.b*vec3(.14,.42,.63),zone.r);
		tone=mix(tone,tone.r*vec3(1.22,.51,.14),zone.g*.92);
		tone=mix(tone,tone.r*vec3(.23,.45,.68)+tone.b*vec3(.35,.28,.36),zone.b*.91);
		tone=mix(tone,tone.r*vec3(1.26,.354,.17),zone.a*.72);
	} else if (UV.x<.5) {
		tone*=vec3(1.)+zone.b*vec3(-.28,.27,.37)+zone.g*vec3(.15,.07,-.1)+zone.r*vec3(-.05,.13,.22);
	}
	float span = length(gap);
	float patches = sin(VERTEX.x*.84 + sin(VERTEX.z*1.3))*.08 + cos(VERTEX.z*.38)*.11;
	float shade = 1.0 - .43*smoothstep(10.,32.,span);
	pigment = tone * (shade + patches * .73);
	vec3 to_eye = VERTEX - player - vec3(0.,.92,0.);
	sight = mat3(VIEW_MATRIX) * to_eye;
	canopy_cut = 0.;
	if (UV.y >= 2.) {
		// In the near half of the grove, keep roots to show collision but
		// let the player see the path through the upper boughs.
		vec3 trunk = MODEL_MATRIX[3].xyz;
		vec3 local = mat3(VIEW_MATRIX) * vec3(trunk.x-player.x,0.,trunk.z-player.z);
		float front = smoothstep(.07,1.65,local.z);
		float height = smoothstep(1.05,2.45,VERTEX.y-trunk.y);
		// Retain the crowns on the outer edges as a dark frame. The
		// central corridor stays fully cut, independent of camera yaw.
		float width = mix(10.05,5.85,smoothstep(16.,30.,length(player.xz)))+3.96*courtyard;
		canopy_cut = front * height * (1. - smoothstep(width,width+2.45,abs(local.x)));
		pigment *= 1. - .49*front;
	}
}

void fragment() {
	// Clear a corridor when the camera orbits behind a foreground trunk.
	// Work in view metres so a tree behind the avatar is never cut.
	if (sight.z > .16 && (UV.y >= 2. || UV.x == 3. || UV.x <= 0.)) {
		float extent = length(sight.xy * vec2(1.,.8));
		float cut = (1.-smoothstep(.78,2.15,extent)) * smoothstep(.16,.6,sight.z);
		float courtyard_cut=courtyard*(1.-smoothstep(4.2,7.15,abs(sight.x)))*smoothstep(1.3,2.38,sample_at.y)*smoothstep(.6,2.9,sight.z);
		if (max(max(cut, canopy_cut),courtyard_cut) > fract(dot(floor(FRAGCOORD.xy),vec2(.75487767,.56984029)))) {
			discard;
		}
	}
	vec3 grain = sample_at * vec3(7.,6.,7.);
	if (UV.x < .5) grain *= vec3(1.32,.38,1.32);
	float salt = fleck(floor(grain));
	float brush = fleck(floor(grain*.53));
	vec3 ink = pigment * (.87 + .15*salt + .11*brush);
	if (UV.x < -.5) {
		// Wrapped striations travel along each branch, including horizontal roots.
		float angle = UV.y * 6.2831853;
		float knot = dot(sample_at,vec3(.86,1.9,.74));
		float channel = angle*9. + 1.26*sin(angle*3.+knot) + .58*sin(knot*2.+angle);
		float grain_mask = 1.-smoothstep(.64,2.45,fwidth(channel));
		float groove = sin(channel + (salt-.5)*.61);
		float ridge = smoothstep(.41,.97,groove) * smoothstep(.19,.82,brush);
		ink *= .92 - .27*smoothstep(.51,.96,-groove)*grain_mask;
		ink += pigment * vec3(.47,.36,.29)*ridge*grain_mask;
	} else if (UV.x > .5 && UV.x < 1.5) {
		// Cool shadow under each bough and scarlet tips in pools of canopy light.
		float sun = sin(dot(sample_at,vec3(1.42,1.75,.61))) + .52*brush;
		float light = smoothstep(.33,1.28,sun) * smoothstep(2.42,3.,UV.y);
		ink *= mix(vec3(.74,.65,.84),vec3(1.26,1.49,1.13),light);
	}
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB ? ink : pow(max(ink,vec3(0.)),vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=.68;
	METALLIC=0.;
	AO=1.;
	SPECULAR=.26;
}
