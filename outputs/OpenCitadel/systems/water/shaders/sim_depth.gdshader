shader_type canvas_item;
render_mode blend_disabled;
// DEPTH_SHADER from sim.gd, MIT, Copyright (c) 2026 MadManBroz. See ../third_party/LICENSE.
#include "res://systems/water/shaders/sim_common.gdshaderinc"
uniform sampler2D stream : filter_nearest, repeat_disable;
uniform vec2 origin;
uniform vec4 hits[4];
uniform int hit_count = 0;
uniform float clock;

float froth(vec2 uv, float level) {
	vec2 p = uv + offset_uv;
	if (!inside(p) || connected(basin(uv), level) == 0.0) { return 0.0; }
	return textureLod(D, p, 0.0).b;
}

// Semi-Lagrangian bilinear foam transport, restricted to the same water level.
float foam_at(vec2 uv, float level) {
	float n = SPAN / L;
	vec2 p = uv * n - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	float a = froth((i + vec2(0.5, 0.5)) / n, level);
	float b = froth((i + vec2(1.5, 0.5)) / n, level);
	float c = froth((i + vec2(0.5, 1.5)) / n, level);
	float d = froth((i + vec2(1.5, 1.5)) / n, level);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 water = basin(uv);
	float h = 0.0;
	float foam = 0.0;
	if (water.x > 0.0) {
		vec2 ex = vec2(L / SPAN, 0.0);
		vec2 ez = ex.yx;
		float d0 = water.x + height_at(uv);
		vec4 fc = flx(uv);
		vec4 fl = flx(uv - ex);
		vec4 fr = flx(uv + ex);
		vec4 ft = flx(uv - ez);
		vec4 fb = flx(uv + ez);
		float fin = fl.y + fr.x + ft.w + fb.z;
		float fout = fc.x + fc.y + fc.z + fc.w;
		float d1 = d0 + dt * (fin - fout) / (L * L);
		float rise = (d1 - d0) / dt;
		float dm = max(0.5 * (d0 + d1), 0.002);
		vec2 v = vec2(fl.y - fc.x + fc.y - fr.x, ft.w - fc.z + fc.w - fb.z) * 0.5 / (L * dm);
		vec3 flow = textureLod(stream, uv, 0.0).rgb;
		v += flow.xy;
		float speed = length(v);
		float vmax = min(6.0, L / dt);
		if (speed > vmax) { v *= vmax / speed; }
		foam = foam_at(uv - v * dt / SPAN, water.y) * exp(-dt / 0.72);
		foam += dt * 18.0 * clamp((rise - 0.25 - 0.9 * d1) * 1.8, 0.0, 1.0) * step(d1, 0.7) * step(0.05, d0);
		// Drive the downstream pool without transporting water uphill or
		// making the upper water level fall.
		vec2 world_uv = uv + origin / SPAN;
		float pulse = sin(clock * 12.4 + world_uv.x * 74.0 + world_uv.y * 100.0);
		foam += dt * flow.z * (1.3 + 0.8 * pulse);
		h = (d1 - water.x) * exp(-dt * 0.85) + dt * flow.z * pulse * 0.22;
		for (int j = 0; j < hit_count; j++) {
			vec2 centre = (hits[j].xy - origin) / SPAN;
			vec2 q = (uv - centre) * SPAN / max(hits[j].z, L);
			float r2 = dot(q, q);
			if (r2 < 8.0 && connected(basin(centre), water.y) > 0.0) {
				// A depression with a raised rim, rather than a water source.
				float impulse = hits[j].w * exp(-r2);
				h += 0.105 * impulse * (r2 - 1.0);
				foam += 1.3 * impulse;
			}
		}
		float absorb = 1.0 - 0.55 * sponge(uv);
		h = clamp(h * absorb, -min(0.125, water.x * 0.85), 0.125);
		foam = clamp(foam * absorb - 0.5 / 255.0, 0.0, 1.0);
	}
	float value = sign(h) * max(abs(h) * (127.0 / 0.125) - 0.5 / 255.0, 0.0);
	float hi = round(value);
	COLOR = vec4((128.0 + vec2(hi, round((value - hi) * 255.0))) / 255.0, foam, 1.0);
}
