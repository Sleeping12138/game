#!/usr/bin/env python3
"""Read-only GLB 2 comparison. Counts each mesh definition once, not runtime instances."""
import argparse
import json
import struct
import sys
from pathlib import Path


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def read_model(path):
    with path.open("rb") as fp:
        magic, version, size, length, kind = struct.unpack("<4sIII4s", fp.read(20))
        require((magic, version, kind) == (b"glTF", 2, b"JSON"), "需要 GLB 2.0 文件")
        require(size == path.stat().st_size and 0 < length <= size - 20, "GLB 长度异常")
        doc = json.loads(fp.read(length))
        require(doc["asset"]["version"] == "2.0", "不支持的 glTF 版本")
        buffers = doc.get("buffers", [])
        if buffers and "uri" not in buffers[0]:
            extent, block = struct.unpack("<I4s", fp.read(8))
            require(block == b"BIN\0" and buffers[0]["byteLength"] <= extent <= size - fp.tell(),
                    "内嵌缓冲区长度异常")
    return doc


def resource(doc, key, index):
    seq = doc.get(key, [])
    require(type(index) is int and 0 <= index < len(seq), f"{key} 引用无效 {index}")
    return seq[index]


def check_pbr(doc, prim):
    attrs = prim["attributes"]
    require("TANGENT" in attrs and "NORMAL" in attrs, "法线贴图需要最终网格的切线和法线")
    mat = resource(doc, "materials", prim.get("material"))
    pbr = mat.get("pbrMetallicRoughness", {})

    def image_for(obj, slot):
        info = obj.get(slot)
        require(info, f"缺少 {slot}")
        require(f"TEXCOORD_{info.get('texCoord', 0)}" in attrs, f"{slot} 缺少对应 UV")
        texture = resource(doc, "textures", info["index"])
        image = resource(doc, "images", texture.get("source"))
        if "bufferView" in image:
            view = resource(doc, "bufferViews", image["bufferView"])
            require(view["byteLength"] > 0, f"{slot} 纹理数据为空")
        else:
            require(image.get("uri"), f"{slot} 未指定纹理")
        return texture["source"]

    image_for(pbr, "baseColorTexture")
    image_for(mat, "normalTexture")
    require(image_for(pbr, "metallicRoughnessTexture") == image_for(mat, "occlusionTexture"),
            "ORM 的遮蔽和金属粗糙度未引用同一张图")


def skeleton(doc):
    nodes = doc["nodes"]
    parents = {child: i for i, node in enumerate(nodes) for child in node.get("children", [])}
    links = set()
    for node in nodes:
        if "skin" not in node or "mesh" not in node:
            continue
        skin = resource(doc, "skins", node["skin"])
        for prim in resource(doc, "meshes", node["mesh"])["primitives"]:
            require({"JOINTS_0", "WEIGHTS_0"} <= prim["attributes"].keys(), "蒙皮缺少骨骼或权重")
        for j in skin["joints"]:
            name = resource(doc, "nodes", j).get("name")
            require(name, "骨骼缺少可比对的名称")
            parent = parents.get(j)
            links.add((name, nodes[parent].get("name") if parent in skin["joints"] else None))
    require(links, "未找到绑定到网格的骨架")
    return links


def clips(doc):
    result = {}
    for action in doc.get("animations", []):
        times = [resource(doc, "accessors", s["input"]) for s in action["samplers"]]
        duration = max(t["max"][0] for t in times) - min(t["min"][0] for t in times)
        name = action.get("name")
        require(name and name not in result and duration > 0, "动作无名称、重名或时长异常")
        result[name] = duration
    return result


def inspect(path, rig, pbr):
    doc = read_model(path)
    mats = set()
    total = 0
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            mode = prim.get("mode", 4)
            idx = prim.get("indices", prim["attributes"]["POSITION"])
            count = resource(doc, "accessors", idx)["count"]
            require(mode in (4, 5, 6) and count >= 3, "只支持三角形、三角带或三角扇")
            require(mode != 4 or count % 3 == 0, "三角索引数量异常")
            total += count // 3 if mode == 4 else count - 2
            if "material" in prim:
                resource(doc, "materials", prim["material"])
            mats.add(prim.get("material"))
            if pbr:
                check_pbr(doc, prim)
    require(total > 0, "没有三角面")
    bones = skeleton(doc) if rig else set()
    actions = clips(doc) if rig else {}
    if rig:
        require({"idle", "walk", "attack"} <= actions.keys(), "战斗角色缺少 idle、walk 或 attack")
    return total, len(mats), len(doc.get("images", [])), bones, actions


def main():
    parser = argparse.ArgumentParser(description="按从近到远顺序检查独立 GLB 文件")
    parser.add_argument("--source", type=Path, help="可选的对照 GLB")
    parser.add_argument("--rig", action="store_true", help="比对战斗角色骨架、动作名和时长")
    parser.add_argument("--pbr", action="store_true", help="要求优化档有基础色、切线法线和合并 ORM")
    parser.add_argument("levels", type=Path, nargs="+")
    args = parser.parse_args()
    source_count = previous = baseline = None
    print("文件\t三角面\t较基准减少\t材质槽种类\t图像\tMiB\t骨骼\t动作")
    for path in ([args.source] if args.source else []) + args.levels:
        original = source_count is None and args.source is not None
        try:
            count, materials, images, bones, motions = inspect(path, args.rig, args.pbr and not original)
            if previous is not None:
                require(count < previous, f"面数未递减（前一档 {previous}，本档 {count}）")
            if baseline is not None:
                prior_bones, prior_clips = baseline
                require(bones == prior_bones, "骨名或父子关系变化")
                require(motions.keys() == prior_clips.keys(), "动作集合变化")
                for key in motions:
                    require(abs(motions[key] - prior_clips[key]) <= .001, f"{key} 时长变化")
            else:
                baseline = bones, motions
            ratio = f"{1-count/source_count:.2%}" if source_count else "—"
            print(path.name, count, ratio, materials, images, f"{path.stat().st_size / 1048576:.2f}",
                  len(bones) if args.rig else "—", ",".join(sorted(motions)) or "—", sep="\t")
            source_count = source_count or count
            previous = count
        except (ValueError, KeyError, TypeError, AttributeError, IndexError, OSError, struct.error) as exc:
            print(f"{path} 检查失败，{exc}", file=sys.stderr)
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
