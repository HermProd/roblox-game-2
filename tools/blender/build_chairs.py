# Builds the MIDDLE WORD chair meshes in Blender, exports one FBX (+ GLB), records each mesh's center/size
# in Roblox coordinates, and renders a preview.  Blender is Z-up with the chair facing +Y (its back at -Y);
# Roblox is Y-up with the chair facing -Z (its back at +Z):  roblox = (x, z, -y).
import bpy, bmesh, math, json, sys, os
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def new_obj(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    return ob

def activate(ob):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)

def apply_mods(ob):
    activate(ob)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)

def smooth(ob, subsurf=2, bevel=0.0, solidify=0.0, auto=True):
    if solidify:
        m = ob.modifiers.new("solid", "SOLIDIFY"); m.thickness = solidify; m.offset = -1
    if bevel:
        m = ob.modifiers.new("bevel", "BEVEL"); m.width = bevel; m.segments = 2; m.limit_method = "ANGLE"
    if subsurf:
        m = ob.modifiers.new("sub", "SUBSURF"); m.levels = subsurf; m.render_levels = subsurf
    apply_mods(ob)
    for p in ob.data.polygons:
        p.use_smooth = True

def join(name, obs):
    activate(obs[0])
    for o in obs[1:]:
        o.select_set(True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob

def box(name, size, loc, rot=(0, 0, 0), bevel=0.08, subsurf=1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    ob = new_obj(name, bm)
    smooth(ob, subsurf=subsurf, bevel=bevel)
    ob.rotation_euler = rot
    ob.location = loc
    activate(ob); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return ob

def sphere(name, r, loc, scale=(1, 1, 1), seg=24):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=r)
    bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    ob = new_obj(name, bm)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob

def cone(name, r1, r2, depth, loc, seg=16):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=depth)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    ob = new_obj(name, bm)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob

def torus(name, R, r, loc=(0, 0, 0), major=48, minor=12):
    bm = bmesh.new()
    verts = []
    for i in range(major):
        a = i / major * 2 * math.pi
        ring = []
        for j in range(minor):
            b = j / minor * 2 * math.pi
            x = (R + r * math.cos(b)) * math.cos(a)
            y = (R + r * math.cos(b)) * math.sin(a)
            z = r * math.sin(b)
            ring.append(bm.verts.new((x + loc[0], y + loc[1], z + loc[2])))
        verts.append(ring)
    for i in range(major):
        for j in range(minor):
            a, b = verts[i][j], verts[(i + 1) % major][j]
            c, d = verts[(i + 1) % major][(j + 1) % minor], verts[i][(j + 1) % minor]
            bm.faces.new((a, b, c, d))
    ob = new_obj(name, bm)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob

def arch_outline(width, bottom, straight_top, steps=24):
    """2D outline (x, z) of a panel with a round arch on top"""
    hw = width / 2
    pts = [(-hw, bottom), (hw, bottom), (hw, straight_top)]
    for i in range(1, steps):
        a = i / steps * math.pi
        pts.append((hw * math.cos(a), straight_top + hw * 0.9 * math.sin(a)))
    pts.append((-hw, straight_top))
    return pts

def extrude_outline(name, pts, y0, y1):
    bm = bmesh.new()
    front = [bm.verts.new((x, y0, z)) for x, z in pts]
    back = [bm.verts.new((x, y1, z)) for x, z in pts]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(pts)
    for i in range(n):
        bm.faces.new((front[i], front[(i + 1) % n], back[(i + 1) % n], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_obj(name, bm)

def tube(name, pts3, radius):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = 4
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts3) - 1)
    for p, co in zip(sp.points, pts3):
        p.co = (co[0], co[1], co[2], 1)
    cu.use_fill_caps = True
    ob = bpy.data.objects.new(name, cu)
    scene.collection.objects.link(ob)
    activate(ob)
    bpy.ops.object.convert(target="MESH")
    ob = bpy.context.view_layer.objects.active
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob

# ================= the meshes =================
# (seat center is the origin; the seat top is at z = 0.3; Roblox's original back is at y = -1.2)

# --- Pod chair (Hover/Orbit chairs): a rounded egg-shaped shell + cushions ---
bm = bmesh.new()
bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=16, radius=1.0)
bmesh.ops.scale(bm, vec=Vector((1.75, 1.6, 2.15)), verts=bm.verts)
bmesh.ops.translate(bm, vec=Vector((0, -0.15, 1.2)), verts=bm.verts)
# cut the front open (keep the bowl under you and the high back behind you)
res = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=Vector((0, 0.9, 0.2)), plane_no=Vector((0, 0.95, 0.3)).normalized(), clear_outer=True)
shell = new_obj("PodShell", bm)
smooth(shell, subsurf=1, solidify=0.16)
# the cushions are rounded pillows sized to sit fully inside the shell (boxes poked out through it)
def pillow(name, rx, ry, depth, loc, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=1.0, radius2=1.0, depth=depth)
    bmesh.ops.scale(bm, vec=Vector((rx, ry, 1)), verts=bm.verts)
    ob = new_obj(name, bm)
    smooth(ob, subsurf=2, bevel=0.12)
    ob.rotation_euler = rot
    ob.location = loc
    activate(ob); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return ob
seat_c = pillow("c1", 1.1, 0.95, 0.4, (0, -0.1, 0.1))
back_c = pillow("c2", 0.95, 1.0, 0.35, (0, -1.05, 1.4), rot=(math.radians(90 - 8), 0, 0))
cushion = join("PodCushion", [seat_c, back_c])

# --- Throne body: seat, tall arched back, scrolled armrests, a skirt underneath ---
seat = box("t_seat", (2.9, 2.9, 0.7), (0, 0, -0.05), bevel=0.12, subsurf=2)
skirt = box("t_skirt", (2.5, 2.5, 0.45), (0, 0, -0.55), bevel=0.1, subsurf=2)
back = extrude_outline("t_back", arch_outline(2.9, -0.2, 3.6), -1.05, -1.55)
smooth(back, subsurf=2, bevel=0.1)
arms = []
for s in (-1, 1):
    arms.append(box("t_arm", (0.5, 2.7, 0.45), (s * 1.6, -0.05, 0.85), bevel=0.12, subsurf=2))
    arms.append(box("t_armpost", (0.4, 0.4, 0.6), (s * 1.6, 1.0, 0.4), bevel=0.1, subsurf=2))
throne = join("ThroneBody", [seat, skirt, back] + arms)

# --- Throne trim (gold): arch edging, crown spikes with balls, armrest scrolls, back emblem ---
outline = arch_outline(3.0, 0.2, 3.6, steps=32)[2:] + [arch_outline(3.0, 0.2, 3.6)[0]]
pts = [(x, -1.58, z) for x, z in arch_outline(3.0, 0.25, 3.6, steps=32)[2:]]
pts = [(1.5, -1.58, 0.25)] + pts + [(-1.5, -1.58, 0.25)]
trim_parts = [tube("t_edge", pts, 0.09)]
top = 3.6 + 1.5 * 0.9
for x, h in ((-0.9, 0.7), (0, 1.0), (0.9, 0.7)):
    zbase = 3.6 + math.sqrt(max(0, 1.5 ** 2 - x ** 2)) * 0.9
    trim_parts.append(cone("t_spike", 0.22, 0.0, h, (x, -1.3, zbase + h / 2 - 0.05)))
    trim_parts.append(sphere("t_ball", 0.14, (x, -1.3, zbase + h + 0.05)))
for s in (-1, 1):
    trim_parts.append(torus("t_scroll", 0.22, 0.08, (0, 0, 0)))
    sc = trim_parts[-1]
    sc.rotation_euler = (0, math.radians(90), 0)
    sc.location = (s * 1.6, 1.25, 0.95)
    activate(sc); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
emblem = torus("t_emblem", 0.42, 0.07)
emblem.rotation_euler = (math.radians(90), 0, 0)
emblem.location = (0, -1.0, 2.6)
activate(emblem); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
trim_parts.append(emblem)
trim_parts.append(sphere("t_gem", 0.26, (0, -0.98, 2.6), scale=(1, 0.5, 1)))
trim = join("ThroneTrim", trim_parts)

# --- Wing: a fan of pointed feathers. Root at the origin, spreading out to +X and up (+Z), flat in Y ---
feathers = []
for i in range(7):
    a = math.radians(12 + i * 12)
    length = 3.4 - i * 0.28
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.5)
    bmesh.ops.scale(bm, vec=Vector((length, 0.08, 0.32)), verts=bm.verts)
    # make the tip pointy: pull the far end's verts together
    for v in bm.verts:
        if v.co.x > 0:
            v.co.z *= max(0.15, 1 - (v.co.x / (length / 2)) ** 2 * 0.7)
    bmesh.ops.translate(bm, vec=Vector((length / 2, 0, 0)), verts=bm.verts)
    # rotate so feathers fan upward: rotate about Y by -a (x toward z)
    for v in bm.verts:
        x, z = v.co.x, v.co.z
        v.co.x, v.co.z = x * math.cos(a), x * math.sin(a) + z
    bmesh.ops.translate(bm, vec=Vector((0, (i % 2) * 0.05, 0)), verts=bm.verts)
    ob = new_obj("w_f", bm)
    for p in ob.data.polygons:
        p.use_smooth = True
    feathers.append(ob)
feathers.append(sphere("w_root", 0.35, (0.15, 0, 0.15), scale=(1.2, 0.5, 1)))
wing = join("Wing", feathers)

# --- Halo: a gold ring with little beads ---
halo_parts = [torus("h_ring", 1.15, 0.09)]
for i in range(12):
    a = i / 12 * 2 * math.pi
    halo_parts.append(sphere("h_bead", 0.14, (math.cos(a) * 1.15, math.sin(a) * 1.15, 0), seg=12))
halo = join("Halo", halo_parts)

# --- Hover ring: a glowing ring with studs, spins under the floating chairs ---
ring_parts = [torus("r_ring", 1.6, 0.13)]
for i in range(10):
    a = i / 10 * 2 * math.pi
    s = sphere("r_stud", 0.2, (math.cos(a) * 1.6, math.sin(a) * 1.6, 0), scale=(1, 1, 0.7), seg=12)
    ring_parts.append(s)
hover = join("HoverRing", ring_parts)

# --- Diamond: a brilliant-cut gem ---
bm = bmesh.new()
pts = [(0, 0, -0.75)]
for i in range(16):
    a = i / 16 * 2 * math.pi
    pts.append((math.cos(a) * 0.62, math.sin(a) * 0.62, 0))
for i in range(8):
    a = (i + 0.5) / 8 * 2 * math.pi
    pts.append((math.cos(a) * 0.5, math.sin(a) * 0.5, 0.18))
for i in range(8):
    a = i / 8 * 2 * math.pi
    pts.append((math.cos(a) * 0.32, math.sin(a) * 0.32, 0.3))
for p in pts:
    bm.verts.new(p)
bmesh.ops.convex_hull(bm, input=bm.verts)
diamond = new_obj("Diamond", bm)

MESHES = [shell, cushion, throne, trim, wing, halo, hover, diamond]

# ================= slim the heavy meshes (for phones) =================
# Smooth curved shapes have far more triangles than they need. Collapse-decimate anything over the
# budget down to it; the shape (and its size) stays the same to the eye.
TRI_BUDGET = 6000
for ob in MESHES:
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris > TRI_BUDGET:
        m = ob.modifiers.new("slim", "DECIMATE"); m.decimate_type = "COLLAPSE"; m.ratio = TRI_BUDGET / tris
        m.use_collapse_triangulate = True
        apply_mods(ob)
        for p in ob.data.polygons:
            p.use_smooth = True

# ================= record centers/sizes (Roblox coords) =================
info = {}
for ob in MESHES:
    ob.data.update()
    cs = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    mn = Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs)))
    mx = Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)))
    c = (mn + mx) / 2
    size = mx - mn
    info[ob.name] = {"center": [round(c.x, 3), round(c.z, 3), round(-c.y, 3)], "size": [round(size.x, 3), round(size.z, 3), round(size.y, 3)], "tris": sum(len(p.vertices) - 2 for p in ob.data.polygons)}

# ================= preview render (assembled chairs) =================
def mat(name, color, emit=0.0, metal=0.0, rough=0.4):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m

def copy_at(ob, offset, material, rot=None):
    c = ob.copy()
    c.data = ob.data.copy()
    scene.collection.objects.link(c)
    c.data.materials.clear()
    c.data.materials.append(material)
    c.hide_render = False
    c.hide_set(False)
    if rot:
        c.matrix_world = Matrix.Translation(offset) @ rot
    else:
        c.location = offset
    return c

gold = mat("gold", (1.0, 0.72, 0.15), metal=1, rough=0.25)
purple = mat("purple", (0.35, 0.12, 0.9))
pink = mat("pink", (1.0, 0.3, 0.75), emit=0.6)
cyan = mat("cyan", (0.3, 0.85, 1.0), emit=2.0)
orange = mat("orange", (1.0, 0.45, 0.1))
cream = mat("cream", (1.0, 0.9, 0.75))
gem = mat("gem", (0.6, 0.95, 1.0), emit=0.8, rough=0.05)
for ob in MESHES:
    ob.hide_render = True
    ob.hide_set(True)
# chair 1: Hover pod (Nebula colors)
x0 = -4.5
copy_at(shell, Vector((x0, 0, 0)), purple)
copy_at(cushion, Vector((x0, 0, 0)), pink)
copy_at(hover, Vector((x0, 0, -1.1)), cyan)
# chair 2: Cosmic Throne (Galaxy colors)
x1 = 0
copy_at(throne, Vector((x1, 0, 0)), purple)
copy_at(trim, Vector((x1, 0, 0)), gold)
copy_at(hover, Vector((x1, 0, -1.1)), cyan)
copy_at(halo, Vector((x1, -1.1, 6.4)), gold)
for s in (-1, 1):
    rot = Matrix.Rotation(math.radians(-15 * s), 4, "Z") if s > 0 else Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Rotation(math.radians(-15), 4, "Z")
    copy_at(wing, Vector((x1 + s * 1.2, -1.75, 2.8)), pink, rot=rot)
# chair 3: Royal Throne (VIP)
x2 = 4.8
copy_at(throne, Vector((x2, 0, 0)), cream)
copy_at(trim, Vector((x2, 0, 0)), gold)
copy_at(hover, Vector((x2, 0, -1.1)), cyan)
copy_at(diamond, Vector((x2, -1.2, 6.9)), gem, rot=Matrix.Rotation(0.4, 4, "Z"))
# ground, lights, camera
bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, -1.85))
bpy.context.active_object.data.materials.append(mat("grass", (0.35, 0.75, 0.2)))
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.8, 1.0, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.5
sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(150)); scene.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.location = (6, 19, 7)
direction = Vector((0, 0, 2.2)) - cam.location
cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 38
scene.view_settings.view_transform = "Standard"
scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.cycles.device = "CPU"
scene.render.resolution_x, scene.render.resolution_y = 1400, 760
scene.render.filepath = os.path.join(OUT, "preview.png")
bpy.ops.render.render(write_still=True)

# ================= export only the meshes, each centered on its own origin =================
for o in list(scene.objects):
    if o not in MESHES:
        bpy.data.objects.remove(o, do_unlink=True)
for ob in MESHES:
    ob.hide_set(False); ob.hide_render = False
    activate(ob)
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
    ob.location = (0, 0, 0)
    ob.data.materials.clear()
# spread them out a bit in the file so they're easy to see after importing (the game moves them anyway)
for i, ob in enumerate(MESHES):
    ob.location = (i * 6, 0, 0)
for o in bpy.context.selected_objects:
    o.select_set(False)
for ob in MESHES:
    ob.select_set(True)
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "ChairMeshes.fbx"), use_selection=True, axis_forward="-Z", axis_up="Y", apply_unit_scale=True, apply_scale_options="FBX_SCALE_ALL", mesh_smooth_type="FACE", object_types={"MESH"})
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "ChairMeshes.glb"), use_selection=True, export_format="GLB")
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "ChairMeshes.blend"))
json.dump(info, open(os.path.join(OUT, "meshes.json"), "w"), indent=1)
print("INFO", json.dumps(info))
