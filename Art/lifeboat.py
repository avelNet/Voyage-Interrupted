"""Generate the prototype low-poly lifeboat and export it to Unity Resources."""

from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parent.parent
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    result.diffuse_color = (*color, 1)
    result.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (*color, 1)
    return result


orange = material("Rescue orange", (0.94, 0.25, 0.04))
navy = material("Hull interior", (0.055, 0.10, 0.14))
cream = material("Bench ivory", (0.83, 0.74, 0.55))

outline = [(0, -2.15), (0.68, -1.53), (0.78, 1.28), (0.47, 1.84),
           (-0.47, 1.84), (-0.78, 1.28), (-0.68, -1.53)]
vertices = [(x * scale, y * scale, z)
            for scale, z in ((0.68, 0), (1, 0.62), (0.84, 0.62), (0.69, 0.23))
            for x, y in outline]

count = len(outline)
faces = [tuple(reversed(range(count)))]
for ring in range(3):
    start = ring * count
    for i in range(count):
        next_i = (i + 1) % count
        faces.append((start + i, start + next_i, start + count + next_i, start + count + i))
faces.append(tuple(range(3 * count, 4 * count)))

mesh = bpy.data.meshes.new("Faceted hull")
mesh.from_pydata(vertices, [], faces)
mesh.update()
hull = bpy.data.objects.new("Lifeboat hull", mesh)
bpy.context.collection.objects.link(hull)
mesh.materials.append(orange)
mesh.materials.append(navy)
for polygon in mesh.polygons:
    polygon.material_index = int(polygon.index > 2 * count)

for index, y in enumerate((-0.9, 0.15, 1.05), start=1):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, y, 0.49))
    bench = bpy.context.object
    bench.name = f"Bench {index}"
    bench.dimensions = (1.11, 0.32, 0.11)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bench.data.materials.append(cream)

bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "Art/Lifeboat.blend"), compress=True)
bpy.ops.export_scene.fbx(
    filepath=str(ROOT / "Assets/Resources/Lifeboat.fbx"),
    axis_forward="-Z",
    axis_up="Y",
    apply_unit_scale=True,
    apply_scale_options="FBX_SCALE_UNITS",
    object_types={"MESH"},
    bake_anim=False,
)
