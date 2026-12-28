"""Validate the saved scene and reimport the delivery GLB in clean Blender."""
import json
from pathlib import Path
import struct
import sys

import bpy

out = Path(sys.argv[sys.argv.index("--") + 1])
a2 = "--a2" in sys.argv
variant = "A2" if a2 else "Haori"
stem = out / ("Naomi-" + variant)
bpy.ops.wm.open_mainfile(filepath=str(stem.with_suffix(".blend")), load_ui=False)
scene = bpy.context.scene
rig = bpy.data.objects["Naomi"]
frames = 240 if a2 else 180
assert scene.frame_end == frames and scene.render.fps == 30
assert bpy.data.objects[variant+" • front alignment"].data.packed_file
ref = bpy.data.collections["09 Reference • "+("A2" if a2 else "A")]
assert ref.hide_render and ref.hide_viewport
phones = bpy.data.collections["08 Headphones"]
assert phones.hide_render == phones.hide_viewport == (not a2)
if a2:
    assert len(phones.objects) == 3
    assert scene.camera.name == "Portrait" and "Full body" in scene.objects
    assert scene.timeline_markers["Headphones"].frame == 211
    for view in ("Portrait","Gesture"):
        assert bpy.data.node_groups["A2 • "+view]
    for name in ("Eye.L", "Eye.R", "A2 • cheeks and jaw", "A2 • swept fringe"):
        surface = bpy.data.objects[name].data
        for view in ("Portrait","Gesture"):
            assert surface.uv_layers.get(view) and surface.attributes.get(view+" coverage")
    for name in ("Court sneaker.L", "Court sneaker.R", "Balloon sleeve.L",
                 "Balloon sleeve.R", "Scoop tee", "Box pleats", "Lilac slides"):
        assert name in bpy.data.objects
meshes = [ob for ob in scene.objects if ob.type == "MESH"]
triangles = 0
for ob in meshes:
    assert ob.parent == rig and ob.modifiers[0].object == rig, ob.name
    assert not ob.data.validate(verbose=True), ob.name
    assert all(g.name in rig.data.bones for g in ob.vertex_groups)
    for v in ob.data.vertices:
        assert 1 <= len(v.groups) <= 4, (ob.name, v.index)
        assert abs(1 - sum(g.weight for g in v.groups)) < .0001, (ob.name, v.index)
    triangles += len(ob.data.loop_triangles)


def matrix_error(a, b):
    return max(abs(x-y) for u,v in zip(a,b) for x,y in zip(u,v))


def check_loop(armature, start):
    scene = bpy.context.scene
    bones = armature.pose.bones
    scene.frame_set(start)
    initial = {b.name: b.matrix.copy() for b in bones}
    peak = dict.fromkeys(initial, 0.)
    eyes = [ob.data.shape_keys.key_blocks["Blink"] for ob in scene.objects
            if ob.type == "MESH" and ob.data.shape_keys]
    assert len(eyes) == 2
    for i in range(frames+1):
        scene.frame_set(i+start)
        for bone in bones:
            delta = matrix_error(bone.matrix, initial[bone.name])
            if a2 and i == 210 and bone.name in ("Hand.R", "Head"):
                assert delta > .15, (bone.name, "missing second pose")
            if i in (180, frames):
                assert delta < .00002, (bone.name, "seam", delta)
            peak[bone.name] = max(peak[bone.name], delta)
        assert abs(eyes[0].value - eyes[1].value) < .001
        if i in (38,115):
            assert eyes[0].value > .99
        if i in (0,70,180):
            assert eyes[0].value < .01
    for name in ("Foot.L","Foot.R"):
        assert peak[name] < .00002, (name, "sliding", peak[name])
    for name in ("Pelvis", "Chest", "Head", "Hair", "Hand", "Thigh", "Shin", "Hem"):
        for suffix in ("",) if name in initial else (".L", ".R"):
            assert peak[name+suffix] > .0005, (name, suffix, "static")
    print("Loop OK", len(eyes), "lids, maximum foot transform delta",
          max(peak["Foot.L"], peak["Foot.R"]))


print("Blend", len(meshes), "meshes", triangles, "triangles", len(rig.data.bones), "bones")
check_loop(rig, 1)
glb = stem.with_suffix(".glb")
with glb.open("rb") as stream:
    magic, version, total, length, tag = struct.unpack("<4sIII4s", stream.read(20))
    assert magic == b"glTF" and version == 2 and tag == b"JSON"
    assert total == glb.stat().st_size
    doc = json.loads(stream.read(length))
assert len(doc["animations"]) == len(doc["skins"]) == 1
assert not doc.get("images") and not doc.get("cameras")
assert len(doc["meshes"]) == len(meshes) - (0 if a2 else len(phones.objects))
paths = [c["target"]["path"] for c in doc["animations"][0]["channels"]]
assert paths.count("weights") == 2
for mesh in doc["meshes"]:
    for primitive in mesh["primitives"]:
        attrs = primitive["attributes"]
        assert {"POSITION", "JOINTS_0", "WEIGHTS_0", "NORMAL"} <= attrs.keys()
        mat = doc["materials"][primitive["material"]]["name"]
        if mat in ("Bob", "Plum silk", "Violet glass", "Velvet", "Blush", "Stockings"):
            assert "COLOR_0" in attrs, mat

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = 30
bpy.ops.import_scene.gltf(filepath=str(glb))
[imported] = [ob for ob in bpy.context.scene.objects if ob.type == "ARMATURE"]
assert imported.animation_data and imported.animation_data.action
assert len(bpy.context.scene.objects) >= len(doc["meshes"])
check_loop(imported, 0)
print("GLB OK", len(doc["meshes"]), "meshes,", len(paths), "channels")
