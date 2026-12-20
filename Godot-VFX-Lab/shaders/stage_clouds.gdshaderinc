// Adapted from Dylearn's clouds.gdshaderinc, MIT, Copyright (c) 2026 Dylearn.
// Orthographic XZ projection, texture-free value noise and a paused game clock.
// Shared by all receivers: no project shader globals or material-local offsets.
float cloud_hash(vec2 cell) {
	vec3 v = fract(cell.xyx * vec3(0.1031, 0.11369, 0.13787));
	v += dot(v, v.yzx + 19.19);
	return fract((v.x + v.y) * v.z);
}

float cloud_field(vec2 p) {
	vec2 i = floor(p);
	vec2 s = fract(p);
	s = s * s * (3.0 - 2.0 * s);
	return mix(mix(cloud_hash(i), cloud_hash(i + vec2(1.0, 0.0)), s.x),
	           mix(cloud_hash(i + vec2(0.0, 1.0)), cloud_hash(i + 1.0), s.x), s.y);
}

float cloud_light(vec2 world_xz, float elapsed, float phase) {
	// Two diverging noise scrolls, like the demo, with a slower second layer.
	float t = floor(elapsed * 8.0) * 0.125;
	vec2 hit_pos = world_xz * 0.125 + vec2(phase, -phase);
	float cloud_sample1 = cloud_field(hit_pos - t * vec2(0.092, 0.043));
	float cloud_sample2 = cloud_field(hit_pos * 0.8 - t * vec2(0.094, -0.012));
	float cloud_sample = cloud_sample1 * cloud_sample2;
	return mix(0.76, 1.0, smoothstep(0.07, 0.37, cloud_sample));
}
