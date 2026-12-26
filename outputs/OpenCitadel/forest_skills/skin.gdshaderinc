// Three affine rows per bone. Offsets and the original two weights are packed
// in CUSTOM0 on import. The Boss and its shadow keep their native V3 rig.
uniform bool palette_enabled = false;
uniform highp vec4 joint_rows[96];

void apply_pose(vec4 skin_data, inout vec3 p, inout vec3 n, inout vec3 t, inout vec3 b) {
	int a = int(skin_data.x);
	int c = int(skin_data.y);
	vec4 x = joint_rows[a] * skin_data.z + joint_rows[c] * skin_data.w;
	vec4 y = joint_rows[a+1] * skin_data.z + joint_rows[c+1] * skin_data.w;
	vec4 z = joint_rows[a+2] * skin_data.z + joint_rows[c+2] * skin_data.w;
	mat3 basis = transpose(mat3(x.xyz, y.xyz, z.xyz));
	p = basis * p + vec3(x.w, y.w, z.w);
	n = normalize(basis * n);
	t = normalize(basis * t);
	b = normalize(basis * b);
}
