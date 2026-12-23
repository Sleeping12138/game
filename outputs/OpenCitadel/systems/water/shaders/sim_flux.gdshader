shader_type canvas_item;
render_mode blend_disabled;
// FLUX_SHADER from sim.gd, MIT, Copyright (c) 2026 MadManBroz. See ../third_party/LICENSE.
#include "res://systems/water/shaders/sim_common.gdshaderinc"
const float G = 9.81;

void fragment() {
	vec2 uv = UV;
	vec2 water = basin(uv);
	vec4 f = vec4(0.0);
	if (water.x > 0.0) {
		vec2 ex = vec2(L / SPAN, 0.0);
		vec2 ez = ex.yx;
		vec2 l = basin(uv - ex);
		vec2 r = basin(uv + ex);
		vec2 t = basin(uv - ez);
		vec2 b = basin(uv + ez);
		float h0 = height_at(uv);
		float b0 = -water.x;
		float d0 = max(h0 - b0, 0.0);
		vec4 bn = -vec4(l.x, r.x, t.x, b.x);
		vec4 hn = vec4(height_at(uv - ex), height_at(uv + ex), height_at(uv - ez), height_at(uv + ez));
		// As upstream, the higher bed limits the pipe. Here h is measured
		// relative to the pool's still level. Cap sqrt(g*hf)*dt/L at 0.45.
		vec4 hf = max(vec4(0.0), max(vec4(h0), hn) - max(vec4(b0), bn));
		hf = min(hf, vec4(0.2025 * L * L / (G * dt * dt)));
		f = flx(uv + offset_uv);
		f *= max(0.0, 1.0 - dt * (1.35 + 2.0 / (1.0 + d0 * 25.0)));
		f += dt * G * hf * (vec4(h0) - hn);
		f = max(f, vec4(0.0)) * (1.0 - 0.55 * sponge(uv));
		f *= vec4(connected(l, water.y), connected(r, water.y), connected(t, water.y), connected(b, water.y));
		float tot = f.x + f.y + f.z + f.w;
		if (tot > 0.0) { f *= min(1.0, d0 * L * L / (tot * dt)); }
	}
	// Round down after damping. Rounding to nearest can pin weak
	// currents forever in an 8-bit texture.
	COLOR = max(vec4(0.0), sqrt(f / flow_scale()) - 0.5 / 255.0);
}
