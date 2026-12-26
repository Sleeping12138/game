// World-space visual recoil only. The rig's pins feed physical hit tests.
// Keep feet planted and never offset hit volumes, shadows on the floor or bars.
uniform vec3 blade_push = vec3(0.0);
vec3 strike_pose(vec3 vertex, mat4 model, mat3 normal_matrix) {
    if (blade_push.y == 0.0) { return vertex; }
    float height = (mat3(model) * vertex).y;
    return vertex + (transpose(normal_matrix) * blade_push) * smoothstep(0.0, 1.16, height);
}
