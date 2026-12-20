// Adapted from Taillight Games' 64-water-intense.gdshader and the original
// DuskKeep river. MIT, Copyright (c) 2024 BlueHouseSkip. See THIRD_PARTY_NOTICES.md.
shader_type spatial;
render_mode unshaded, world_vertex_coords;

#include "res://shaders/environment/grass_clouds.gdshaderinc"

uniform int water_debug : hint_enum("Final","Height","Foam") = 0;
uniform sampler2D vertex_noise_big : repeat_enable, filter_linear;
uniform sampler2D vertex_noise_big2 : repeat_enable, filter_linear;
uniform float sync_time;
uniform float scroll;
uniform float phase;
uniform int quality = 1;
uniform vec3 wake = vec3(0.,0.,-2.);
uniform vec3 trail = vec3(0.,0.,-2.);
uniform vec3 shallow_color : source_color;
uniform vec3 deep_color : source_color;
uniform vec3 foam_color : source_color;
uniform float opacity : hint_range(0.0,1.0) = 0.93;
uniform float wave_speed : hint_range(0.0,0.3) = 0.071;
uniform float height_scale : hint_range(0.0,0.1) = 0.088;
uniform float v_noise_tile : hint_range(1.0,50.0) = 12.0;
uniform float foam_width : hint_range(0.0,0.4) = 0.18;
varying vec2 water_xz;
varying vec4 edge;
varying float crest;

// The same UV velocities, second-map offset and amplitude weights as water_waves.gd.
vec2 g_v(vec2 p, bool flipped) {
	vec2 uv = p / max(v_noise_tile, 1.0);
	if (flipped) { uv.y -= scroll; } else { uv.x += scroll; }
	return uv;
}

float wave(vec2 p) {
	vec2 uv1 = g_v(p, false);
	vec2 uv2 = g_v(p + vec2(0.3, 0.476), true);
	float s = 1.5 * textureLod(vertex_noise_big, uv1, 0.0).r;
	s += 0.5 * textureLod(vertex_noise_big2, uv2, 0.0).r;
	return (s - 1.0) * clamp(height_scale, 0.0, 0.1);
}

void vertex() {
	water_xz = VERTEX.xz;
	edge = COLOR;
	crest = wave(water_xz);
	VERTEX.y += crest;
}

float ring(vec2 at, vec3 step_at, float ripple) {
	float age = clamp((sync_time-step_at.z)*1.85,0.,1.);
	float radius = .26 + age*(1.08-.26*age);
	float d = distance(at,step_at.xy) - radius + .06*(ripple-.5);
	return (1.-smoothstep(.016,.084,abs(d)))*(1.-age);
}

void fragment() {
	// Snap ripples in the axes of the isometric camera. The shared depth apron
	// replaces the upstream screen/depth reads and the second foam viewport.
	vec2 axes = vec2(water_xz.x+water_xz.y,water_xz.x-water_xz.y)*.70710678;
	vec2 grid = quality == 0 ? vec2(8.,6.) : vec2(13.,9.);
	vec2 p = floor(axes*grid)/grid;
	vec2 flow = vec2(scroll, -scroll);
	float swell = texture(vertex_noise_big,p*vec2(.055,.105)+flow+phase).r;
	float ripple = texture(vertex_noise_big2,p*vec2(.19,.71)-flow*2.+swell*.05).r;
	if (quality == 2) {
		ripple = mix(ripple, texture(vertex_noise_big,p*vec2(.27,1.08)+flow*3.).r,.22);
	}
	float deep = smoothstep(.02,.68, UV.x + .085*(swell-.5));
	vec3 water = mix(shallow_color, deep_color, deep);
	water += vec3(.040,.067,.093) * (4.*deep*(1.-deep));
	water += vec3(.047,.068,.085) * floor((swell+.58*ripple+crest*2.6-.70)*5.)/2.;
	water += vec3(.093,.105,.124)*step(.66,ripple);
	water = mix(water,foam_color,smoothstep(.755,.89,ripple)*.73);
	float foam = 0.;
	// RGBA marks dry neighbours on the west, east, north and south sides.
	vec4 dist = vec4(UV2.x,1.-UV2.x,UV2.y,1.-UV2.y) + (1.-edge);
	float bank = min(min(dist.x,dist.y),min(dist.z,dist.w));
	if (bank < .55 && foam_width > 0.) {
		float undulation = foam_width * (.20 + ripple*.44+swell*.5);
		water *= .62 + .38*smoothstep(0.,.18+undulation,bank);
		float line = 1.-smoothstep(.011,.075,abs(bank-undulation));
		foam = line*smoothstep(.20,.58,ripple+.18*swell);
		water = mix(water,foam_color,foam);
	}
	if (UV.y>1.5) {
		float drop=floor((UV.y-2.)*10.)*.1;
		float streak=texture(vertex_noise_big2,vec2((water_xz.x+water_xz.y)*.17,drop*.091-scroll*6.)).r;
		foam=.31*step(.69,streak)+.52*(1.-smoothstep(.0,.56,drop));
		water=mix(shallow_color,deep_color,smoothstep(.5,5.,drop)*.82);
		water=mix(water*(.71+.41*streak),foam_color,foam);
	} else if (UV.y>.5) {
		foam=.21+.58*step(.56,ripple);
		water=mix(water,foam_color,foam);
	} else if (UV.y<-.5) {
		water=mix(shallow_color,deep_color,.31);
	} else if (quality!=0 && bank>.2) {
		// Short bright glints sit on wind-swept peaks only.
		float glint=smoothstep(.67,.78,ripple*.66+swell*.34+crest*.62);
		water=mix(water,foam_color,glint*.49);
	}
	if (sync_time-wake.z < .55) {
		vec2 at = floor(water_xz*18.)/18.;
		float rings = max(ring(at,wake,ripple),ring(at,trail,ripple));
		water = mix(water,foam_color,rings*(.45+.36*ripple));
	}
	water *= cloud_light(water_xz, sync_time, phase);
	if (water_debug == 1) { water = vec3(crest * 5.0 + .5); }
	if (water_debug == 2) { water = vec3(foam); }
	ALBEDO = water;
	ALPHA = water_debug == 0 ? opacity : 1.;
}
