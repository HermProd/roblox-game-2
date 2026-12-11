# Renders the 3 Store crates (transparent 512x512 PNGs) in Blender.
import bpy, bmesh, math, sys, os
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = 64
    s.cycles.device = "CPU"
    s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = 512
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.8, 0.85, 1.0, 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.45
    return s

def mat(name, color, metal=0.0, rough=0.5, emit=0.0, emit_color=None, coat=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if coat:
        b.inputs["Coat Weight"].default_value = coat
    if emit:
        b.inputs["Emission Color"].default_value = (*(emit_color or color), 1)
        b.inputs["Emission Strength"].default_value = emit
    return m

def wood_mat(name, light, dark):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    wave = nt.nodes.new("ShaderNodeTexWave"); wave.inputs["Scale"].default_value = 3.0; wave.inputs["Distortion"].default_value = 6
    wave.wave_type = "BANDS"; wave.bands_direction = "Z"
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (*dark, 1); ramp.color_ramp.elements[1].color = (*light, 1)
    nt.links.new(wave.outputs["Fac"], ramp.inputs["Fac"]); nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.7
    return m

def add_box(size, loc, material, bevel=0.04, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel:
        m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = 3
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = True
    return o

def add_sphere(r, loc, material, scale=(1, 1, 1), ico=False):
    if ico:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r, location=loc)
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=24, ring_count=12)
        for p in bpy.context.active_object.data.polygons:
            p.use_smooth = True
    o = bpy.context.active_object
    o.scale = scale
    o.data.materials.append(material)
    return o

def edges(half, thick, material, bevel=0.03):
    """frame bars along all 12 edges of a cube of half-size `half`"""
    h, t = half, thick
    for a in (-1, 1):
        for b in (-1, 1):
            add_box((2 * h + t, t, t), (0, a * h, b * h), material, bevel)
            add_box((t, 2 * h + t, t), (a * h, 0, b * h), material, bevel)
            add_box((t, t, 2 * h + t), (a * h, b * h, 0), material, bevel)

def camera_lights(s, target=(0, 0, 0.1), dist=6.2):
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); s.collection.objects.link(cam); s.camera = cam
    cam.location = Vector((dist * 0.62, -dist * 0.78, dist * 0.55))
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    key = bpy.data.objects.new("key", bpy.data.lights.new("key", "AREA")); key.data.energy = 420; key.data.size = 4
    key.location = (2, -4, 5); key.rotation_euler = (Vector((0, 0, 0)) - key.location).to_track_quat("-Z", "Y").to_euler()
    rim = bpy.data.objects.new("rim", bpy.data.lights.new("rim", "AREA")); rim.data.energy = 300; rim.data.size = 3
    rim.location = (-3, 3, 3); rim.rotation_euler = (Vector((0, 0, 0)) - rim.location).to_track_quat("-Z", "Y").to_euler()
    for l in (key, rim):
        s.collection.objects.link(l)

def render(s, name):
    s.render.filepath = os.path.join(OUT, name)
    bpy.ops.render.render(write_still=True)

# ===== Tier 1: wooden crate =====
s = reset()
wood = wood_mat("wood", (0.85, 0.55, 0.28), (0.55, 0.32, 0.14))
plank = wood_mat("plank", (0.6, 0.36, 0.16), (0.38, 0.2, 0.08))
metal = mat("metal", (0.75, 0.76, 0.8), metal=1, rough=0.3)
add_box((1.9, 1.9, 1.9), (0, 0, 0), wood, 0.05)
edges(0.95, 0.24, plank)
for sx in (-1, 1):  # diagonal braces on the front and side
    add_box((0.2, 0.05, 2.3), (0, -0.975 - 0.02 * (sx + 1), 0), plank, 0.02, rot=(0, math.radians(45 * sx), 0))
    add_box((0.05, 0.2, 2.3), (0.975 + 0.02 * (sx + 1), 0, 0), plank, 0.02, rot=(math.radians(45 * sx), 0, 0))
for x in (-1, 1):
    for y in (-1, 1):
        for z in (-1, 1):
            add_box((0.32, 0.32, 0.32), (x * 0.97, y * 0.97, z * 0.97), metal, 0.05)
camera_lights(s)
render(s, "crate-tier1.png")

# ===== Tier 2: golden crate =====
s = reset()
gold = mat("gold", (1.0, 0.72, 0.2), metal=1, rough=0.22)
dark_gold = mat("dgold", (0.75, 0.45, 0.08), metal=1, rough=0.3)
ruby = mat("ruby", (0.9, 0.05, 0.15), rough=0.05, emit=0.6)
pearl = mat("pearl", (1, 0.95, 0.85), metal=0.3, rough=0.2)
add_box((1.9, 1.9, 1.9), (0, 0, 0), gold, 0.08)
edges(0.95, 0.2, dark_gold, 0.04)
for x in (-0.5, 0.5):  # straps over the top and down the front/back
    add_box((0.22, 2.02, 2.02), (x, 0, 0), dark_gold, 0.04)
for x in (-1, 1):
    for y in (-1, 1):
        for z in (-1, 1):
            add_sphere(0.17, (x * 0.96, y * 0.96, z * 0.96), pearl)
gem = add_sphere(0.38, (0, -1.08, 0.05), ruby, ico=True)
gem.rotation_euler = (math.radians(90), 0, 0)
add_box((0.62, 0.1, 0.62), (0, -1.0, 0.05), pearl, 0.05, rot=(0, math.radians(45), 0))
for x in (-1, 1):
    for z in (-1, 1):
        add_sphere(0.09, (x * 0.6, -1.0, z * 0.6), pearl)
camera_lights(s)
render(s, "crate-tier2.png")

# ===== Tier 3: galaxy crate =====
s = reset()
space = mat("space", (0.08, 0.03, 0.25), metal=0.2, rough=0.2, coat=1.0)
nt = space.node_tree; bsdf = nt.nodes["Principled BSDF"]
tc = nt.nodes.new("ShaderNodeTexCoord")
noise = nt.nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = 2.2; noise.inputs["Detail"].default_value = 6
cr = nt.nodes.new("ShaderNodeValToRGB")
cr.color_ramp.elements[0].color = (0.05, 0.02, 0.2, 1); cr.color_ramp.elements[1].color = (0.55, 0.12, 0.65, 1)
cr.color_ramp.elements.new(0.5).color = (0.1, 0.15, 0.6, 1)
nt.links.new(tc.outputs["Object"], noise.inputs["Vector"]); nt.links.new(noise.outputs["Fac"], cr.inputs["Fac"]); nt.links.new(cr.outputs["Color"], bsdf.inputs["Base Color"])
vor = nt.nodes.new("ShaderNodeTexVoronoi"); vor.inputs["Scale"].default_value = 14
nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])
dots = nt.nodes.new("ShaderNodeMath"); dots.operation = "LESS_THAN"; dots.inputs[1].default_value = 0.06
nt.links.new(vor.outputs["Distance"], dots.inputs[0])
bsdf.inputs["Emission Color"].default_value = (1, 1, 1, 1)
nt.links.new(dots.outputs[0], bsdf.inputs["Emission Strength"])
neon_c = mat("neonc", (0.3, 0.9, 1.0), emit=2.2)
neon_p = mat("neonp", (1.0, 0.35, 0.9), emit=2.5)
star_m = mat("star", (1, 1, 0.9), emit=5)
add_box((1.9, 1.9, 1.9), (0, 0, 0), space, 0.08)
edges(0.95, 0.12, neon_c, 0.03)
# a glowing star on the front, a glowing planet + ring orbiting, little stars around
bm = bmesh.new()
pts = []
for i in range(10):
    a = math.pi / 2 + i * math.pi / 5
    r = 0.55 if i % 2 == 0 else 0.23
    pts.append(bm.verts.new((math.cos(a) * r, 0, math.sin(a) * r)))
f = bm.faces.new(pts)
bmesh.ops.extrude_face_region(bm, geom=[f])
for v in bm.verts:
    if abs(v.co.y) < 1e-6 and v not in pts:
        pass
me = bpy.data.meshes.new("star"); bm.to_mesh(me); bm.free()
star = bpy.data.objects.new("star", me); s.collection.objects.link(star)
star.location = (0, -0.97, 0.05); star.scale = (1, 1, 1)
mod = star.modifiers.new("solid", "SOLIDIFY"); mod.thickness = 0.06
star.data.materials.append(neon_p)
for x, y, z, r in ((1.35, -0.6, 1.25, 0.06), (-1.3, -0.9, 0.9, 0.05), (-1.1, 0.3, 1.45, 0.07), (1.4, 0.8, -0.2, 0.05), (0.2, -1.2, 1.4, 0.04)):
    add_sphere(r, (x, y, z), star_m)
planet_m = mat("planet", (1.0, 0.5, 0.25), rough=0.4, emit=0.3, emit_color=(1, 0.5, 0.3))
add_sphere(0.28, (1.25, -0.95, 0.95), planet_m)
bpy.ops.mesh.primitive_torus_add(major_radius=1.55, minor_radius=0.035, location=(0, 0, 0.1), rotation=(math.radians(70), math.radians(18), 0))
bpy.context.active_object.data.materials.append(neon_p)
camera_lights(s)
render(s, "crate-tier3.png")
print("DONE")
