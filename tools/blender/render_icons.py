# Renders the HUD icons (Shop, Items, Stats, Daily) as see-through 512x512 PNGs with cartoon outlines.
import bpy, bmesh, math, sys, os
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"; s.cycles.samples = 64; s.cycles.device = "CPU"
    s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = 512
    s.view_settings.view_transform = "Standard"
    s.render.use_freestyle = True
    s.render.line_thickness_mode = "ABSOLUTE"; s.render.line_thickness = 5
    fs = s.view_layers[0].freestyle_settings
    ls = fs.linesets[0] if len(fs.linesets) else fs.linesets.new("lines")
    if ls.linestyle is None:
        ls.linestyle = bpy.data.linestyles.new("ink")
    ls.linestyle.color = (0.08, 0.05, 0.14)
    ls.select_by_visibility = True; ls.select_silhouette = True; ls.select_border = True; ls.select_crease = False
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.85, 0.9, 1.0, 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.55
    return s

def mat(name, color, metal=0.0, rough=0.45, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = 0.5
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1); b.inputs["Emission Strength"].default_value = emit
    return m

def finish(o, material, bevel=0.0, sub=0):
    if bevel:
        m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = 3
    if sub:
        m = o.modifiers.new("s", "SUBSURF"); m.levels = sub; m.render_levels = sub
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = True
    return o

def cube(size, loc, material, bevel=0.06, rot=(0, 0, 0), sub=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object; o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, material, bevel, sub)

def cyl(r, depth, loc, material, rot=(0, 0, 0), verts=32, bevel=0.03):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, location=loc, rotation=rot, vertices=verts)
    return finish(bpy.context.active_object, material, bevel)

def ball(r, loc, material, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=32, ring_count=16)
    o = bpy.context.active_object; o.scale = scale
    return finish(o, material)

def torus(R, r, loc, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=48, minor_segments=12)
    return finish(bpy.context.active_object, material)

def coin(loc, rot, gold):
    c = cyl(0.42, 0.12, loc, gold, rot=rot)
    return c

def shoot(s, name, target=(0, 0, 0), dist=7.0, lens=55, elev=0.42, side=0.45, scale=4.0):
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); s.collection.objects.link(cam); s.camera = cam
    cam.location = Vector(target) + Vector((dist * side, -dist, dist * elev))
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = scale
    for loc, e in (((3, -5, 6), 500), ((-4, 2, 3), 250), ((0, -6, -1), 120)):
        l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA")); l.data.energy = e; l.data.size = 4
        l.location = loc; l.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        s.collection.objects.link(l)
    s.render.filepath = os.path.join(OUT, name)
    bpy.ops.render.render(write_still=True)

GOLD = (1.0, 0.72, 0.15)

# ===== Shop: a red shopping basket full of coins =====
s = reset()
red = mat("red", (0.95, 0.15, 0.2)); dred = mat("dred", (0.65, 0.05, 0.1)); gold = mat("gold", GOLD, metal=1, rough=0.25)
# basket: a solid tapered red basket with dark slots, a handle, and coins on top
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1)
for v in bm.verts:
    v.co.x *= 2.7 if v.co.z > 0 else 2.1
    v.co.y *= 1.8 if v.co.z > 0 else 1.4
    v.co.z *= 1.4
me = bpy.data.meshes.new("basket"); bm.to_mesh(me); bm.free()
basket = bpy.data.objects.new("basket", me); s.collection.objects.link(basket)
finish(basket, red, bevel=0.12)
# slots on the front (dark, slightly sunk)
cube((2.85, 1.95, 0.22), (0, 0, 0.72), dred, 0.1)  # rim
handle = torus(1.15, 0.13, (0, 0, 0.75), dred, rot=(math.radians(90), 0, 0))
for x, z, ry in ((-0.55, 1.05, -20), (0.15, 1.25, 8), (0.7, 1.0, 25)):
    coin((x, 0.05, z), (math.radians(90), math.radians(ry), 0), gold)
shoot(s, "icon-shop.png", target=(0, 0, 0.35), dist=7.8, scale=4.0)

# ===== Items: a blue backpack =====
s = reset()
blue = mat("blue", (0.15, 0.5, 1.0)); dblue = mat("dblue", (0.08, 0.3, 0.75)); yellow = mat("yel", (1.0, 0.8, 0.15))
body = cube((2.1, 1.4, 2.6), (0, 0, 0), blue, 0.5, sub=2)
flap = cube((2.05, 1.0, 0.8), (0, -0.25, 0.95), dblue, 0.35, sub=2)
pocket = cube((1.5, 0.55, 1.0), (0, -0.78, -0.5), dblue, 0.3, sub=2)
cube((1.0, 0.12, 0.12), (0, -1.06, -0.2), yellow, 0.05)  # zipper
ball(0.14, (0.42, -1.08, -0.2), yellow)
ball(0.2, (0, -0.78, 0.6), yellow)  # flap buckle
torus(0.38, 0.1, (0, 0.1, 1.5), dblue, rot=(math.radians(90), 0, 0))  # top handle
for x in (-1.08, 1.08):
    cube((0.22, 0.5, 2.0), (x, 0.25, -0.1), dblue, 0.08)  # side straps
shoot(s, "icon-items.png", target=(0, 0, 0.35), dist=7.4, side=0.6, scale=4.2)

# ===== Stats: a bar chart with an arrow going up =====
s = reset()
cols = [mat("g", (0.25, 0.85, 0.35)), mat("y", (1.0, 0.8, 0.15)), mat("p", (0.65, 0.35, 1.0))]
base = mat("base", (0.95, 0.95, 1.0))
cube((3.4, 1.4, 0.25), (0, 0, -1.35), base, 0.08)
for i, h in enumerate((1.2, 1.9, 2.7)):
    cube((0.8, 0.8, h), (-1.05 + i * 1.05, 0, -1.2 + h / 2), cols[i], 0.1)
arrow_m = mat("arrow", (1.0, 0.25, 0.3))
# arrow: a tilted shaft + a cone head
ang = math.radians(35)
shaft = cyl(0.13, 2.8, (0.05, -0.6, 0.45), arrow_m, rot=(0, math.radians(90) - ang, 0), verts=24)
bpy.ops.mesh.primitive_cone_add(radius1=0.42, radius2=0, depth=0.75, vertices=24, location=(0.05 + math.cos(ang) * 1.6, -0.6, 0.45 + math.sin(ang) * 1.6), rotation=(0, math.radians(90) - ang, 0))
finish(bpy.context.active_object, arrow_m)
shoot(s, "icon-stats.png", target=(0.1, 0, 0.1), dist=7.6, scale=4.0)

# ===== Daily: a gift box with a ribbon and bow =====
s = reset()
box_m = mat("box", (1.0, 0.45, 0.1)); ribbon = mat("rib", (0.95, 0.15, 0.4)); lid_m = mat("lid", (1.0, 0.55, 0.2))
cube((2.2, 2.2, 1.8), (0, 0, -0.4), box_m, 0.1)
cube((2.45, 2.45, 0.55), (0, 0, 0.72), lid_m, 0.1)
cube((0.45, 2.5, 2.5), (0, 0, 0.1), ribbon, 0.04)
cube((2.5, 0.45, 2.5), (0, 0, 0.1), ribbon, 0.04)
for sx in (-1, 1):
    loop = torus(0.5, 0.15, (sx * 0.45, 0, 1.35), ribbon, rot=(math.radians(90), math.radians(-30 * sx), 0))
    loop.scale = (1, 1, 0.75)
ball(0.22, (0, 0, 1.2), ribbon)
for x, y, z in ((1.6, -0.8, 1.4), (-1.5, -0.9, 1.6), (1.5, -1.2, -0.4)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.14, location=(x, y, z))
    finish(bpy.context.active_object, mat("spark", (1, 0.95, 0.5), emit=4))
shoot(s, "icon-daily.png", target=(0, 0, 0.3), dist=7.6, scale=4.4)
print("DONE")
