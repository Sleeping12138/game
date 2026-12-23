// Adapted from sim.gd, MIT, Copyright (c) 2026 MadManBroz. See ../third_party/LICENSE.
const float SPAN = 16.0;
uniform float L;  // metres per simulated cell
uniform float dt;
uniform vec2 offset_uv = vec2(0.0);
uniform sampler2D bed : filter_nearest, repeat_disable; // still depth, water level
uniform sampler2D D : filter_nearest, repeat_disable;
uniform sampler2D F : filter_nearest, repeat_disable;

bool inside(vec2 uv) {
	return min(uv.x, uv.y) > 0.0 && max(uv.x, uv.y) < 1.0;
}

vec2 basin(vec2 uv) {
	return inside(uv) ? textureLod(bed, uv, 0.0).rg : vec2(0.0);
}

float connected(vec2 water, float level) {
	return float(water.x > 0.0 && abs(water.y - level) < 0.001);
}

// Compatibility render targets can be RGBA8. Split displacement into two
// centred bytes so zero is exactly representable. Never quantize the bed.
float height_at(vec2 uv) {
	vec2 p = uv + offset_uv;
	if (!inside(p)) { return 0.0; }
	vec2 bytes = round(textureLod(D, p, 0.0).rg * 255.0) - 128.0;
	return (bytes.x + bytes.y / 255.0) * (0.125 / 127.0);
}

// Square-root encoding retains small flows in the four 8-bit pipe channels.
// Scale the representable range with the time step to keep the smallest
// resolvable transfer small even on coarse grids at a high update rate.
float flow_scale() {
	return min(0.125, 0.55 * dt / L) * L * L / dt;
}

vec4 flx(vec2 uv) {
	if (!inside(uv)) { return vec4(0.0); }
	vec4 f = textureLod(F, uv, 0.0);
	return f * f * flow_scale();
}

float sponge(vec2 uv) {
	vec2 edge = min(uv, 1.0 - uv) * SPAN;
	return 1.0 - smoothstep(0.0, 1.5, min(edge.x, edge.y));
}
