"""Blender -b BlackWolf_v2.blend -P export_game.py. UV.x carries the pigment slot."""
from pathlib import Path
import bpy

root = Path(__file__).resolve().parents[3]
out = root / "godot_project/assets/enemies/black_wolf.glb"
out.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action="DESELECT")
parts = [obj for obj in bpy.context.scene.objects
         if obj.type == "MESH" and obj.name != "Wash"]
for obj in parts:
    obj.select_set(True)
    # Leave the fine hairs at cage resolution for the side view.
    if obj.name.startswith("Thicket"):
        obj.modifiers.clear()
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.convert(target="MESH")
bpy.ops.object.join()
wolf = bpy.context.object
wolf.name = "BlackWolf"
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
mesh = wolf.data
uv = mesh.uv_layers.new(name="Pigment")
slots = [(int(m.name[:2]) - .5) / 11 for m in mesh.materials]
for poly in mesh.polygons:
    u = slots[poly.material_index]
    for loop in poly.loop_indices:
        uv.data[loop].uv = (u, .5)
mesh.materials.clear()
bpy.ops.export_scene.gltf(filepath=str(out), use_selection=True, export_format="GLB",
    export_materials="NONE", export_animations=False, export_cameras=False, export_yup=True)
