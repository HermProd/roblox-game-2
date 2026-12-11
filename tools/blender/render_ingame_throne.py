import bpy, json, math, sys, os
from mathutils import Matrix as _M
RAISE = _M.Rotation(-math.radians(20), 4, "Y")
from mathutils import Vector, Matrix
OUT = sys.argv[sys.argv.index("--") + 1]
REPO = "/home/user/roblox-game-2"
bpy.ops.wm.open_mainfile(filepath=REPO + "/assets/ChairMeshes.blend")
s = bpy.context.scene
info = json.load(open(REPO + "/tools/blender/meshes.json"))
def blender(v):  # roblox (x, y, z) -> blender (x, -z, y)
    return Vector((v[0], -v[2], v[1]))
def mat(name, color, metal=0.0, rough=0.4, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1); b.inputs["Emission Strength"].default_value = emit
    return m
purple = mat("purple", (0.4, 0.15, 0.95)); gold = mat("gold", (1, 0.72, 0.15), metal=1, rough=0.25)
cyan = mat("cyan", (0.3, 0.85, 1.0), emit=2.5); pink = mat("pink", (1, 0.35, 0.8), emit=1.2)
root = bpy.data.objects.new("root", None); s.collection.objects.link(root)
def place(name, material, matrix):
    src = bpy.data.objects[name]
    o = src.copy(); o.data = src.data.copy(); s.collection.objects.link(o)
    o.data.materials.clear(); o.data.materials.append(material)
    o.matrix_world = matrix
    o.parent = root
    return o
for name, m in (("ThroneBody", purple), ("ThroneTrim", gold)):
    place(name, m, Matrix.Translation(blender(info[name]["center"])))
ring = place("HoverRing", cyan, Matrix.Translation(Vector((0, 0, -1.15))))
halo = place("Halo", gold, Matrix.Translation(Vector((0, -1.1, 6.7))))
c = blender(info["Wing"]["center"])
wings = []
for side in (-1, 1):
    turn = Matrix.Identity(4) if side == 1 else Matrix.Rotation(math.pi, 4, "Z")
    # in-game placement: raised 55 degrees, 0.85 size, further back (roblox (side*0.6, 2.8, 1.95))
    raise_ = Matrix.Rotation(math.radians(55), 4, "Y").inverted()  # roblox Rz(+a) == blender rotation about -Y... check below
    m = Matrix.Translation(Vector((side * 1.0, -2.15, 2.8))) @ turn @ Matrix.Rotation(math.radians(-65) * side, 4, "Z") @ RAISE @ Matrix.Scale(0.9, 4) @ Matrix.Translation(c)
    wings.append(place("Wing", pink, m))
for o in list(s.objects):
    if o.parent is None and o is not root:
        o.hide_render = True
# orbs
orb_m = mat("orb", (1, 0.5, 0.9), emit=3)
for i in range(3):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.3, location=(math.cos(i * 2.09) * 1.9, -1.1 + math.sin(i * 2.09) * 1.9, 6.7))
    o = bpy.context.active_object; o.data.materials.append(orb_m); o.parent = root
    for p in o.data.polygons: p.use_smooth = True
# turntable
FR = int(os.environ.get("FR", "72"))
s.frame_start, s.frame_end = 1, FR
root.rotation_euler = (0, 0, 0); root.keyframe_insert("rotation_euler", frame=1)
root.rotation_euler = (0, 0, math.radians(360)); root.keyframe_insert("rotation_euler", frame=FR + 1)
for fc in root.animation_data.action.fcurves if hasattr(root.animation_data.action, "fcurves") else []:
    for k in fc.keyframe_points: k.interpolation = "LINEAR"
# camera + light
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); s.collection.objects.link(cam); s.camera = cam
cam.location = (0, -15, 5.5); cam.rotation_euler = (Vector((0, 0, 2.4)) - cam.location).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = 50
for loc, e in (((4, -6, 8), 900), ((-5, 3, 4), 500)):
    l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA")); l.data.energy = e; l.data.size = 5
    l.location = loc; l.rotation_euler = (Vector((0, 0, 2)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); s.collection.objects.link(l)
w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.7, 0.75, 1, 1); w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.5
s.render.engine = "CYCLES"; s.cycles.samples = 20; s.cycles.use_denoising = True; s.cycles.device = "CPU"
s.render.film_transparent = True; s.view_settings.view_transform = "Standard"
s.render.resolution_x, s.render.resolution_y = 760, 900
s.render.filepath = os.path.join(OUT, "f_")
s.render.image_settings.file_format = "PNG"
# linear rotation via driver-free approach: set rotation per frame
root.animation_data_clear()
def per_frame(scene, depsgraph=None):
    f = scene.frame_current
    root.rotation_euler = (0, 0, (f - 1) / FR * 2 * math.pi)
    ring.rotation_euler = (0, 0, f * 0.15)
bpy.app.handlers.frame_change_pre.append(per_frame)
bpy.ops.render.render(animation=True)
print("DONE")
