# Run against an imported GLB in an isolated Godot 4 project.
extends SceneTree

func _initialize() -> void:
    call_deferred("inspect_asset")

func pose_signature(rigs: Array) -> Array:
    var state := []
    for rig in rigs:
        for index in range(rig.get_bone_count()):
            state.append(rig.get_bone_pose(index))
    return state

func inspect_asset() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() < 2 or args[1] not in ["static", "rig", "rigid"]:
        printerr("Expected res://asset.glb static|rig|rigid [clip names...]")
        quit(2)
        return
    var packed := load(args[0]) as PackedScene
    if packed == null:
        printerr("Asset not imported")
        quit(2)
        return
    var asset := packed.instantiate()
    root.add_child(asset)
    var nodes := [asset] + asset.find_children("*", "", true, false)
    var rigs := []
    var players := []
    var materials := {}
    var bounds := AABB()
    var first := true
    var triangles := 0
    var bones := 0
    var skinned := 0
    var attached := 0
    var clips := []
    var problems := []
    for node in nodes:
        if node is Skeleton3D:
            rigs.append(node)
            bones += node.get_bone_count()
        if node is BoneAttachment3D:
            attached += 1
        if node is AnimationPlayer:
            players.append(node)
            for clip in node.get_animation_list():
                clips.append(clip)
        if not node is MeshInstance3D or node.mesh == null:
            continue
        var box: AABB = node.global_transform * node.get_aabb()
        bounds = box if first else bounds.merge(box)
        first = false
        var has_weights := false
        for i in range(node.mesh.get_surface_count()):
            var mat = node.get_active_material(i)
            if mat != null:
                materials[mat.get_instance_id()] = true
            var arrays = node.mesh.surface_get_arrays(i)
            if arrays[Mesh.ARRAY_WEIGHTS] != null and arrays[Mesh.ARRAY_WEIGHTS].size() > 0:
                has_weights = true
        triangles += int(node.mesh.get_faces().size() / 3.0)
        if has_weights and node.skin != null and node.skin.get_bind_count() > 0 and node.get_node_or_null(node.skeleton) is Skeleton3D:
            skinned += 1
    if triangles == 0:
        problems.append("no mesh triangles")
    if args[1] != "static":
        if bones == 0:
            problems.append("no bones")
        if args[1] == "rig" and skinned == 0:
            problems.append("no linked skin with weights")
        if args[1] == "rigid" and attached == 0 and skinned == 0:
            problems.append("no bone attachment or skin")
        var required := args.slice(2) if args.size() > 2 else PackedStringArray(["idle", "walk", "attack"])
        for clip in required:
            var moved := false
            for player in players:
                if not player.has_animation(clip):
                    continue
                var anim: Animation = player.get_animation(clip)
                if anim.length <= 0 or anim.get_track_count() == 0:
                    continue
                player.play(clip, 0.0)
                player.seek(0.0, true)
                var initial := pose_signature(rigs)
                for step in range(1, 13):
                    player.seek(anim.length * step / 12.0, true)
                    if pose_signature(rigs) != initial:
                        moved = true
                player.stop()
            if not moved:
                problems.append("missing clip or no sampled bone motion: " + clip)
    print(JSON.stringify({"file":args[0], "triangles_instances":triangles,
        "bounds_xyz_m": [bounds.size.x,bounds.size.y,bounds.size.z], "materials":materials.size(),
        "bones":bones,"skinned_meshes":skinned,"bone_attachments":attached,"clips":clips,"problems":problems}))
    asset.free()
    quit(0 if problems.is_empty() else 1)
