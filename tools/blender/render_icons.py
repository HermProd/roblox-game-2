# Renders the HUD button icons (Shop, Items, Stats, Daily) as see-through 512x512 PNGs:
# glossy 3D cartoon objects with thick dark navy outlines, seen from a slightly tilted 3/4 view.
#   Shop  = a little storefront (red/white striped awning, shop window, wooden sides, roof)
#   Items = a blue backpack (straps, pockets, stitching, buckle)
#   Stats = a big shiny gold star
#   Daily = a pink/red calendar with rings and a gold star on the page
# The names ("Shop" etc.) are NOT in the pictures: the game draws them on navy nameplates.
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
NAVY = (0.035, 0.03, 0.09)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"; s.cycles.samples = 96; s.cycles.device = "CPU"
    s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = 512
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "Medium High Contrast"
    s.render.use_freestyle = True
    s.render.line_thickness_mode = "ABSOLUTE"; s.render.line_thickness = 2.6
    fs = s.view_layers[0].freestyle_settings
    fs.crease_angle = math.radians(120)
    ls = fs.linesets[0] if len(fs.linesets) else fs.linesets.new("lines")
    if ls.linestyle is None:
        ls.linestyle = bpy.data.linestyles.new("ink")
    ls.linestyle.color = NAVY
    ls.linestyle.caps = "ROUND"
    ls.select_by_visibility = True; ls.select_silhouette = True; ls.select_border = True
    ls.select_crease = False; ls.select_external_contour = False
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.9, 0.93, 1.0, 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    return s

def mat(name, color, metal=0.0, rough=0.35, emit=0.0, coat=0.6):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = coat; b.inputs["Coat Roughness"].default_value = 0.08
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1); b.inputs["Emission Strength"].default_value = emit
    return m

def finish(o, material, bevel=0.0, sub=0, segs=3):
    if bevel:
        m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = segs; m.limit_method = "NONE"
    if sub:
        m = o.modifiers.new("s", "SUBSURF"); m.levels = sub; m.render_levels = sub
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = True
    return o

def cube(size, loc, material, bevel=0.06, rot=(0, 0, 0), sub=0, segs=3):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object; o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, material, bevel, sub, segs)

def cyl(r, depth, loc, material, rot=(0, 0, 0), verts=40, bevel=0.03):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, location=loc, rotation=rot, vertices=verts)
    return finish(bpy.context.active_object, material, bevel)

def ball(r, loc, material, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=32, ring_count=16)
    o = bpy.context.active_object; o.scale = scale
    return finish(o, material)

def torus(R, r, loc, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=48, minor_segments=14)
    return finish(bpy.context.active_object, material)

def prism(name, pts, depth, material, bevel=0.05, segs=3):
    """an outline (x, z) pushed out along Y by depth (centered)"""
    bm = bmesh.new()
    front = [bm.verts.new((x, -depth / 2, z)) for x, z in pts]
    back = [bm.verts.new((x, depth / 2, z)) for x, z in pts]
    bm.faces.new(front); bm.faces.new(list(reversed(back)))
    n = len(pts)
    for i in range(n):
        bm.faces.new((front[i], front[(i + 1) % n], back[(i + 1) % n], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    return finish(o, material, bevel, 0, segs)

def star_pts(R, r, n=5, rot=0.0):
    pts = []
    for i in range(n * 2):
        a = math.pi / 2 + rot + i * math.pi / n
        rad = R if i % 2 == 0 else r
        pts.append((math.cos(a) * rad, math.sin(a) * rad))
    return list(reversed(pts))

def group(objs, rot=(0, 0, 0), loc=(0, 0, 0)):
    """parent everything to one empty so the whole object can be tilted"""
    e = bpy.data.objects.new("root", None); bpy.context.scene.collection.objects.link(e)
    for o in objs:
        o.parent = e
    e.rotation_euler = rot; e.location = loc
    return e

def everything():
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]

def shoot(s, name, target=(0, 0, 0), scale=4.6, yaw=28, elev=24, roll=-6):
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); s.collection.objects.link(cam); s.camera = cam
    y, e = math.radians(yaw), math.radians(elev)
    d = 12
    cam.location = Vector(target) + Vector((math.sin(y) * math.cos(e) * d, -math.cos(y) * math.cos(e) * d, math.sin(e) * d))
    q = (Vector(target) - cam.location).to_track_quat("-Z", "Y")
    cam.rotation_euler = (q.to_matrix().to_4x4() @ Matrix.Rotation(math.radians(roll), 4, "Z")).to_euler()
    cam.data.type = "ORTHO"; cam.data.ortho_scale = scale
    for loc, energy, size in (((4, -6, 7), 700, 5), ((-6, -2, 3), 260, 4), ((1, 5, 4), 300, 3), ((0, -7, -2), 90, 4)):
        l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA")); l.data.energy = energy; l.data.size = size
        l.location = loc; l.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        s.collection.objects.link(l)
    s.render.filepath = os.path.join(OUT, name)
    bpy.ops.render.render(write_still=True)
    outline(os.path.join(OUT, name))

def outline(path, width=15):
    """a thick, smooth dark navy outline around the whole object (like a sticker)"""
    img = bpy.data.images.load(path)
    w, h = img.size
    import numpy as np
    px = np.array(img.pixels[:]).reshape(h, w, 4)
    a = px[:, :, 3]
    # grow the shape by `width` pixels with a round brush
    grown = np.zeros_like(a)
    for dy in range(-width, width + 1):
        for dx in range(-width, width + 1):
            if dx * dx + dy * dy <= width * width:
                grown = np.maximum(grown, np.roll(np.roll(a, dy, 0), dx, 1))
    # soften the outer edge a little
    soft = (grown + np.roll(grown, 1, 0) + np.roll(grown, -1, 0) + np.roll(grown, 1, 1) + np.roll(grown, -1, 1)) / 5
    out = np.zeros_like(px)
    out[:, :, 0], out[:, :, 1], out[:, :, 2] = NAVY[0], NAVY[1], NAVY[2]
    out[:, :, 3] = soft
    # put the object on top of its outline
    out[:, :, :3] = px[:, :, :3] * a[..., None] + out[:, :, :3] * (1 - a[..., None])
    out[:, :, 3] = np.maximum(a, soft)
    img.pixels[:] = out.reshape(-1)
    img.filepath_raw = path; img.file_format = "PNG"; img.save()

GOLD = (1.0, 0.68, 0.08)

# ===== Shop: a little storefront =====
s = reset()
cream = mat("cream", (1.0, 0.9, 0.72)); wood = mat("wood", (0.55, 0.28, 0.1), rough=0.5); dwood = mat("dwood", (0.36, 0.16, 0.05), rough=0.55)
red = mat("red", (0.92, 0.08, 0.1)); white = mat("white", (1, 0.97, 0.94)); roof = mat("roof", (0.7, 0.05, 0.08))
glass = mat("glass", (0.55, 0.85, 1.0), rough=0.05, emit=0.25); gold = mat("gold", GOLD, metal=1, rough=0.22)
W, D = 2.8, 1.7
cube((W, D, 2.0), (0, 0, -0.3), cream, 0.08)                            # walls
cube((W + 0.3, D + 0.3, 0.3), (0, 0, -1.35), dwood, 0.08)                # wooden base
for x in (-W / 2, W / 2):                                                # wooden corner posts
    cube((0.32, 0.32, 2.1), (x, -D / 2, -0.25), wood, 0.07)
# roof: a red gable with a wooden ridge
hw = W / 2 + 0.35
prism("roof", [(-hw, 0.7), (hw, 0.7), (0, 1.75)], D + 0.5, roof, 0.06)
cube((0.22, D + 0.6, 0.22), (0, 0, 1.72), dwood, 0.06)
cube((W + 0.75, D + 0.55, 0.18), (0, 0, 0.66), dwood, 0.05)             # eave plank
# sign board on the gable with a gold coin
cyl(0.36, 0.12, (0, -D / 2 - 0.3, 1.08), gold, rot=(math.radians(90), 0, 0))
cyl(0.24, 0.13, (0, -D / 2 - 0.31, 1.08), mat("gold2", (1.0, 0.82, 0.3), metal=1, rough=0.3), rot=(math.radians(90), 0, 0))
# shop window (left) and door (right) with wooden frames
cube((1.3, 0.12, 0.95), (-0.55, -D / 2 - 0.02, -0.45), wood, 0.05)
cube((1.1, 0.14, 0.78), (-0.55, -D / 2 - 0.05, -0.45), glass, 0.03)
cube((0.07, 0.16, 0.8), (-0.55, -D / 2 - 0.07, -0.45), wood, 0.02)
cube((1.15, 0.12, 0.07), (-0.55, -D / 2 - 0.07, -0.45), wood, 0.02)
cube((1.4, 0.4, 0.12), (-0.55, -D / 2 - 0.15, -0.98), dwood, 0.04)     # window sill
cube((0.75, 0.12, 1.3), (0.8, -D / 2 - 0.02, -0.6), dwood, 0.05)
cube((0.58, 0.14, 1.12), (0.8, -D / 2 - 0.05, -0.62), wood, 0.04)
ball(0.07, (0.62, -D / 2 - 0.14, -0.6), gold)
# striped awning: slanted slabs (alternating red / white) + round scallops at the front edge
N = 7; sw = (W + 0.5) / N
for i in range(N):
    m = red if i % 2 == 0 else white
    x = -(W + 0.5) / 2 + sw * (i + 0.5)
    cube((sw + 0.01, 1.25, 0.1), (x, -D / 2 - 0.58, 0.28), m, 0.02, rot=(math.radians(-28), 0, 0))
    bpy.ops.mesh.primitive_cylinder_add(radius=sw / 2, depth=0.1, location=(x, -D / 2 - 1.15, -0.02), rotation=(math.radians(90 - 28), 0, 0), vertices=32)
    sc = bpy.context.active_object
    bm = bmesh.new(); bm.from_mesh(sc.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 1, 0), clear_outer=True)
    bm.to_mesh(sc.data); bm.free()
    finish(sc, m, 0.01)
group(everything(), rot=(0, 0, math.radians(14)))
shoot(s, "icon-shop.png", target=(0, -0.4, 0.15), scale=5.1, yaw=24, elev=20)

# ===== Items: a blue backpack =====
s = reset()
blue = mat("blue", (0.08, 0.45, 1.0)); dblue = mat("dblue", (0.04, 0.24, 0.72)); light = mat("light", (0.35, 0.7, 1.0))
stitch = mat("stitch", (0.85, 0.93, 1.0), coat=0); yellow = mat("yel", (1.0, 0.78, 0.1), metal=0.6, rough=0.25)
body = cube((2.2, 1.3, 2.7), (0, 0, 0), blue, 0.55, sub=2)                          # main bag
cube((2.25, 1.0, 0.95), (0, -0.2, 1.0), dblue, 0.4, sub=2)                         # top flap
cube((1.55, 0.5, 1.05), (0, -0.72, -0.55), light, 0.28, sub=2)                     # front pocket
for x in (-1.15, 1.15):                                                            # side pockets
    cube((0.35, 0.8, 0.9), (x, -0.05, -0.65), dblue, 0.15, sub=2)
for x in (-0.45, 0.45):                                                            # flap straps + buckles
    cube((0.24, 0.1, 0.95), (x, -0.72, 0.55), dblue, 0.04)
    cube((0.34, 0.13, 0.26), (x, -0.77, 0.22), yellow, 0.05)
    cube((0.16, 0.15, 0.12), (x, -0.79, 0.22), dblue, 0.02)
cube((1.1, 0.1, 0.1), (0, -0.99, -0.22), yellow, 0.04)                             # pocket zipper
ball(0.12, (0.5, -1.03, -0.3), yellow, scale=(1, 0.7, 1.4))
# stitching: little dashes around the pocket
for i in range(9):
    x = -0.62 + i * 0.155
    cube((0.08, 0.04, 0.03), (x, -0.98, -0.98), stitch, 0.01)
for i in range(5):
    z = -0.9 + i * 0.13
    for x in (-0.7, 0.7):
        cube((0.03, 0.04, 0.08), (x, -0.98, z), stitch, 0.01)
for i in range(11):                                                                # flap stitching
    cube((0.09, 0.04, 0.03), (-0.85 + i * 0.17, -0.71, 0.6), stitch, 0.01)
torus(0.4, 0.11, (0, 0.05, 1.55), dblue, rot=(math.radians(90), 0, 0))           # top handle
for x in (-0.6, 0.6):                                                              # shoulder straps (back)
    cube((0.3, 0.2, 2.3), (x, 0.72, -0.05), dblue, 0.08)
group(everything(), rot=(0, 0, math.radians(14)))
shoot(s, "icon-items.png", target=(0, 0, 0.25), scale=4.5, yaw=34)

# ===== Stats: a big shiny gold star =====
s = reset()
gold = mat("gold", GOLD, metal=1, rough=0.18, coat=0.8)
star = prism("star", star_pts(2.0, 0.95), 0.7, gold, bevel=0.34, segs=8)
group(everything(), rot=(math.radians(8), math.radians(-10), math.radians(-10)))
shoot(s, "icon-stats.png", target=(0, 0, 0.05), scale=4.7, yaw=22, elev=14)

# ===== Daily: a calendar with rings and a gold star =====
s = reset()
pink = mat("pink", (1.0, 0.35, 0.6)); red = mat("red", (0.9, 0.08, 0.2)); page = mat("page", (1.0, 0.95, 0.96))
edge = mat("edge", (0.95, 0.8, 0.86)); silver = mat("silver", (0.85, 0.88, 0.95), metal=1, rough=0.2)
gold = mat("gold", GOLD, metal=1, rough=0.2, coat=0.8)
cube((2.9, 0.4, 3.0), (0, 0.15, -0.15), pink, 0.2)                     # back board (pink)
for i in range(3):                                                    # the page stack (edges show at the bottom)
    cube((2.6, 0.08, 2.35), (0, -0.1 - i * 0.07, -0.42 + i * 0.03), edge if i < 2 else page, 0.06)
cube((2.95, 0.5, 0.85), (0, -0.05, 1.05), red, 0.18)                   # red header
for x in (-0.85, 0, 0.85):                                            # rings through the header
    cyl(0.12, 0.2, (x, -0.31, 1.25), mat("hole", (0.25, 0.02, 0.08)), rot=(math.radians(90), 0, 0), bevel=0.01)
    torus(0.28, 0.07, (x, -0.08, 1.52), silver, rot=(0, math.radians(90), 0))
star = prism("star", star_pts(0.8, 0.37), 0.22, gold, bevel=0.11, segs=5)
star.location = (0, -0.36, -0.45)
for i, (x, z) in enumerate(((-1.0, 0.35), (1.0, 0.35), (-1.0, -1.25), (1.0, -1.25))):   # little day dots
    cyl(0.1, 0.05, (x, -0.29, z), red if i == 0 else pink, rot=(math.radians(90), 0, 0), bevel=0.01)
group(everything(), rot=(0, 0, math.radians(-12)))
shoot(s, "icon-daily.png", target=(0, 0, 0.1), scale=4.6, yaw=26)
print("DONE")
