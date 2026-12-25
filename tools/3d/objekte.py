"""3D-Objekte für das IT-Lernlabor, gerendert mit Blender (Python-Modul bpy, Cycles).

Einrichten:  python3 -m venv blenv && blenv/bin/pip install bpy
Rendern:     RES=768 SAMPLES=128 blenv/bin/python tools/3d/objekte.py render [name ...]
Zuschneiden: python3 tools/3d/zuschneiden.py render img/3d osi netz ...   (braucht Pillow)

Ohne Namen werden alle Objekte gerendert. Die fertigen WebP-Dateien liegen in img/3d."""
import bpy, math, sys, os
from mathutils import Vector

OUT = sys.argv[1]
ONLY = sys.argv[2:]
RES = int(os.environ.get("RES", "512"))
SAMPLES = int(os.environ.get("SAMPLES", "96"))


def lin(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c) + (1.0,)


C = dict(teal="#40c8e0", blau="#0a84ff", indigo="#5e5ce6", rot="#ff453a", orange="#ff9f0a",
         gelb="#ffd60a", gruen="#30d158", pink="#ff375f", weiss="#f5f5f7", graphit="#3a3a3c",
         dunkel="#1c1c1e", silber="#d1d1d6")


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    sc.render.film_transparent = True
    sc.render.resolution_x = RES
    sc.render.resolution_y = RES
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "AgX"
    try:
        sc.view_settings.look = "AgX - Punchy"
    except Exception:
        pass
    sc.view_settings.exposure = float(os.environ.get("EXPO", "0.0"))
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.55, 0.57, 0.62, 1)
    bg.inputs[1].default_value = 0.55
    # Kamera: leicht von oben, 3/4-Ansicht
    cam = bpy.data.cameras.new("Cam")
    cam.lens = 85
    co = bpy.data.objects.new("Cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    # Licht: großes Softbox-Hauptlicht, Gegenlicht für die Kante, Aufheller
    def area(name, loc, energy, size, color=(1, 1, 1)):
        l = bpy.data.lights.new(name, "AREA")
        l.energy = energy
        l.size = size
        l.color = color
        o = bpy.data.objects.new(name, l)
        o.location = loc
        sc.collection.objects.link(o)
        d = Vector((0, 0, 0.4)) - Vector(loc)
        o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    area("Key", (-3.2, -3.0, 5.2), 760, 4.0)
    area("Rim", (3.0, 3.6, 3.0), 700, 3.0, (0.85, 0.92, 1.0))
    area("Fill", (4.0, -3.5, 1.2), 260, 4.0, (1.0, 0.96, 0.92))
    return sc, co


def aim(cam, target=(0, 0, 0.45), dist=7.2, elev=24, azim=-38):
    e, a = math.radians(elev), math.radians(azim)
    t = Vector(target)
    cam.location = t + Vector((dist * math.cos(e) * math.sin(a), -dist * math.cos(e) * math.cos(a), dist * math.sin(e)))
    cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()


MATS = {}


def mat(name, col, rough=0.32, metal=0.0, coat=0.6, emit=0.0, trans=0.0, sub=0.0):
    key = (name, col, rough, metal, coat, emit, trans)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = lin(col) if isinstance(col, str) else col
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    p.inputs["Coat Weight"].default_value = coat
    p.inputs["Coat Roughness"].default_value = 0.08
    if sub:
        p.inputs["Subsurface Weight"].default_value = sub
        p.inputs["Subsurface Radius"].default_value = (0.3, 0.3, 0.3)
    if trans:
        p.inputs["Transmission Weight"].default_value = trans
        p.inputs["IOR"].default_value = 1.45
    if emit:
        p.inputs["Emission Color"].default_value = lin(col) if isinstance(col, str) else col
        p.inputs["Emission Strength"].default_value = emit
    MATS[key] = m
    return m


def smooth(o, bevel=0.0, seg=6, sub=0):
    if bevel:
        b = o.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = seg
        b.limit_method = "NONE"
    if sub:
        s = o.modifiers.new("Sub", "SUBSURF")
        s.levels = sub
        s.render_levels = sub
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def box(loc, size, m, bevel=0.08, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    smooth(o, bevel=min(bevel, min(size) / 2.05), seg=8)
    o.data.materials.append(m)
    return o


def cyl(loc, r, d, m, rot=(0, 0, 0), bevel=0.0, verts=64):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d, location=loc, rotation=rot, vertices=verts)
    o = bpy.context.active_object
    smooth(o, bevel=bevel, seg=6)
    o.data.materials.append(m)
    return o


def sphere(loc, r, m, seg=64):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=seg, ring_count=seg // 2)
    o = bpy.context.active_object
    smooth(o)
    o.data.materials.append(m)
    return o


def torus(loc, R, r, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(location=loc, rotation=rot, major_radius=R, minor_radius=r, major_segments=96, minor_segments=24)
    o = bpy.context.active_object
    smooth(o)
    o.data.materials.append(m)
    return o


def render(name):
    sc = bpy.context.scene
    sc.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("rendered", name)


# ---------------- Objekte ----------------

def osi():
    sc, cam = reset()
    cols = [C["teal"], C["blau"], C["indigo"], C["rot"], C["orange"], C["gelb"], C["gruen"]]
    h, gap = 0.17, 0.07
    for i, c in enumerate(cols):
        z = i * (h + gap) + h / 2
        box((0, 0, z), (1.9, 1.9, h), mat("L%d" % i, c, rough=0.36 if i == 6 else 0.28, coat=0.5 if i == 6 else 0.8), bevel=0.075)
    top = 7 * (h + gap)
    sphere((0.35, -0.3, top + 0.18), 0.17, mat("Paket", C["weiss"], emit=2.5, rough=0.2))
    aim(cam, target=(0, 0, 0.82), dist=8.4, elev=27, azim=-40)
    render("osi")


def netz():
    sc, cam = reset()
    g = sphere((0, 0, 0.9), 0.95, mat("Globus", C["blau"], rough=0.3, coat=0.8))
    line = mat("Linie", "#8fd0ff", rough=0.3, coat=0.4)
    torus((0, 0, 0.9), 0.968, 0.022, line)
    for la in (-50, -25, 25, 50):
        z = 0.95 * math.sin(math.radians(la))
        R = 0.95 * math.cos(math.radians(la)) + 0.018
        torus((0, 0, 0.9 + z), R, 0.02, line)
    for lo in (0, 45, 90, 135):
        torus((0, 0, 0.9), 0.968, 0.02, line, rot=(math.radians(90), 0, math.radians(lo)))
    # Umlaufbahn mit Knoten
    tilt = (math.radians(68), math.radians(-18), 0)
    orbit = torus((0, 0, 0.9), 1.42, 0.03, mat("Bahn", C["weiss"], rough=0.2, coat=0.5), rot=tilt)
    from mathutils import Euler
    E = Euler(tilt).to_matrix()
    for k, (a, c) in enumerate(((25, C["gruen"]), (150, C["orange"]), (265, C["pink"]))):
        p = E @ Vector((1.42 * math.cos(math.radians(a)), 1.42 * math.sin(math.radians(a)), 0))
        sphere((p.x, p.y, 0.9 + p.z), 0.14, mat("Knoten%d" % k, c, rough=0.25, emit=0.6))
    aim(cam, target=(0, 0, 0.9), dist=8.2, elev=18, azim=-30)
    render("netz")


def sicher():
    sc, cam = reset()
    body = box((0, 0, 0.62), (1.5, 0.62, 1.22), mat("Schloss", C["pink"], rough=0.3, coat=0.8), bevel=0.2)
    metal = mat("Bügel", C["silber"], rough=0.18, metal=1.0, coat=0.0)
    # Bügel: halber Torus plus zwei Säulen
    bpy.ops.mesh.primitive_torus_add(location=(0, 0, 1.55), rotation=(math.radians(90), 0, 0), major_radius=0.5, minor_radius=0.12, major_segments=96, minor_segments=32)
    t = bpy.context.active_object
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    for v in t.data.vertices:
        v.select = v.co.y < -0.001  # untere Hälfte (lokal y nach Drehung = Welt-z)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.delete(type="VERT")
    bpy.ops.object.mode_set(mode="OBJECT")
    smooth(t)
    t.data.materials.append(metal)
    for x in (-0.5, 0.5):
        cyl((x, 0, 1.36), 0.12, 0.4, metal)
    dark = mat("Loch", C["dunkel"], rough=0.5, coat=0.2)
    cyl((0, -0.3, 0.72), 0.13, 0.1, dark, rot=(math.radians(90), 0, 0))
    box((0, -0.3, 0.52), (0.1, 0.1, 0.3), dark, bevel=0.03)
    aim(cam, target=(0, 0, 1.0), dist=8.2, elev=16, azim=-28)
    render("sicher")


def admin():
    sc, cam = reset()
    body = mat("Gehäuse", C["indigo"], rough=0.32, coat=0.8)
    front = mat("Front", "#2c2b6e", rough=0.4, coat=0.5)
    leds = [mat("LedG", C["gruen"], emit=6), mat("LedB", C["teal"], emit=6), mat("LedO", C["orange"], emit=6)]
    for i in range(3):
        z = 0.32 + i * 0.6
        box((0, 0, z), (1.6, 1.25, 0.5), body, bevel=0.1)
        box((0, -0.63, z), (1.36, 0.04, 0.3), front, bevel=0.015)
        for k in range(3):
            box((-0.52 + k * 0.17, -0.66, z), (0.09, 0.03, 0.09), leds[(i + k) % 3], bevel=0.02)
        for k in range(4):
            box((0.1 + k * 0.13, -0.66, z), (0.06, 0.03, 0.22), mat("Schlitz", "#14133a", rough=0.6), bevel=0.02)
    aim(cam, target=(0, 0, 0.9), dist=8.2, elev=20, azim=-32)
    render("admin")


def platz():
    sc, cam = reset()
    body = mat("Monitor", C["gruen"], rough=0.3, coat=0.8)
    box((0, 0.1, 1.15), (2.0, 0.14, 1.32), body, bevel=0.1)
    scr = mat("Bildschirm", "#0f2e1a", rough=0.15, coat=1.0)
    box((0, 0.02, 1.18), (1.78, 0.02, 1.1), scr, bevel=0.01)
    # Code-Zeilen auf dem Schirm
    cols = [C["gruen"], C["teal"], C["gelb"], C["gruen"], C["orange"]]
    widths = [0.9, 0.6, 1.1, 0.5, 0.75]
    for k, (c, w) in enumerate(zip(cols, widths)):
        box((-0.75 + w / 2 + (0.15 if k in (1, 2) else 0), 0.0, 1.55 - k * 0.17), (w, 0.01, 0.07), mat("Z%d" % k, c, emit=3.5), bevel=0.02)
    box((0, 0.15, 0.32), (0.2, 0.12, 0.5), body, bevel=0.05)
    box((0, 0.15, 0.06), (0.8, 0.5, 0.08), body, bevel=0.04)
    kb = mat("Tastatur", C["weiss"], rough=0.35, coat=0.5)
    box((0, -0.85, 0.07), (1.7, 0.55, 0.1), kb, bevel=0.04)
    keys = mat("Tasten", "#d8d8de", rough=0.4)
    for r in range(3):
        for k in range(10):
            box((-0.72 + k * 0.16, -1.02 + r * 0.16, 0.14), (0.12, 0.12, 0.05), keys, bevel=0.02)
    aim(cam, target=(0, -0.3, 0.75), dist=8.6, elev=24, azim=-30)
    render("platz")


def wiso():
    sc, cam = reset()
    base = mat("Sockel", C["weiss"], rough=0.35, coat=0.6)
    box((0.1, 0, 0.06), (2.1, 1.1, 0.12), base, bevel=0.05)
    shades = ["#ffc35c", C["orange"], "#ff7a00"]
    for k, (hgt, c) in enumerate(zip((0.6, 1.05, 1.55), shades)):
        box((-0.55 + k * 0.62, 0, 0.12 + hgt / 2), (0.46, 0.46, hgt), mat("Balken%d" % k, c, rough=0.28, coat=0.8), bevel=0.08)
    # Pfeil nach oben rechts
    arrow = mat("Pfeil", C["gruen"], rough=0.25, coat=0.8, emit=0.3)
    import bmesh
    pts = [(-0.95, 0.6), (-0.3, 1.0), (0.2, 0.85), (0.85, 1.65)]
    for (x1, z1), (x2, z2) in zip(pts, pts[1:]):
        L = math.hypot(x2 - x1, z2 - z1)
        ang = math.atan2(z2 - z1, x2 - x1)
        bpy.ops.mesh.primitive_cylinder_add(radius=0.07, depth=L + 0.07, location=((x1 + x2) / 2, -0.4, (z1 + z2) / 2 + 0.25), rotation=(0, math.pi / 2 - ang, 0), vertices=48)
        o = bpy.context.active_object
        smooth(o)
        o.data.materials.append(arrow)
        sphere((x1, -0.4, z1 + 0.25), 0.07, arrow, seg=32)
    x2, z2 = pts[-1]
    ang = math.atan2(pts[-1][1] - pts[-2][1], pts[-1][0] - pts[-2][0])
    bpy.ops.mesh.primitive_cone_add(radius1=0.2, depth=0.36, location=(x2 + 0.1 * math.cos(ang), -0.4, z2 + 0.25 + 0.1 * math.sin(ang)), rotation=(0, math.pi / 2 - ang, 0), vertices=48)
    o = bpy.context.active_object
    smooth(o)
    o.data.materials.append(arrow)
    aim(cam, target=(0.1, 0, 0.95), dist=8.4, elev=18, azim=-24)
    render("wiso")


def text3d(txt, loc, size, depth, m, rot=(math.radians(90), 0, 0), bevel=0.02):
    cu = bpy.data.curves.new("T", "FONT")
    cu.body = txt
    cu.size = size
    cu.extrude = depth
    cu.bevel_depth = bevel
    cu.bevel_resolution = 4
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    o = bpy.data.objects.new("T", cu)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = rot
    o.data.materials.append(m)
    return o


def karten():
    sc, cam = reset()
    cols = ["#64b5ff", "#3d9bff", C["blau"]]
    for k, c in enumerate(cols):
        box((0.12 * (2 - k) - 0.12, 0.05 * k, 0.1 + k * 0.17), (1.9, 1.3, 0.12), mat("K%d" % k, c, rough=0.3, coat=0.8), bevel=0.12).rotation_euler = (0, 0, math.radians(-14 + k * 8))
    top = box((0, 0.1, 0.58), (1.9, 1.3, 0.12), mat("Oben", C["weiss"], rough=0.35, coat=0.6), bevel=0.12)
    top.rotation_euler = (0, 0, math.radians(6))
    ln = mat("Zeile", "#c3ccd8", rough=0.5)
    parts = [box((-0.62 + w / 2, 0.3 - k * 0.26, 0.075), (w, 0.1, 0.03), ln, bevel=0.015) for k, w in enumerate((0.75, 0.55, 0.65))]
    parts.append(text3d("?", (0.5, -0.02, 0.07), 0.85, 0.035, mat("Frage", C["blau"], rough=0.3, coat=0.5), rot=(0, 0, 0)))
    for o in parts:
        o.parent = top
    aim(cam, target=(0, 0, 0.35), dist=8.0, elev=42, azim=-28)
    render("karten")


def quiz():
    sc, cam = reset()
    body = mat("Blase", C["orange"], rough=0.3, coat=0.8)
    bpy.ops.mesh.primitive_cylinder_add(radius=1.0, depth=0.45, location=(0, 0, 1.05), rotation=(math.radians(90), 0, 0), vertices=96)
    o = bpy.context.active_object
    o.scale = (1.15, 1.0, 1.0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    smooth(o, bevel=0.16, seg=8)
    o.data.materials.append(body)
    bpy.ops.mesh.primitive_cone_add(radius1=0.32, radius2=0.04, depth=0.75, location=(-0.62, 0, 0.18), rotation=(0, math.radians(205), 0), vertices=48)
    t = bpy.context.active_object
    t.scale = (1, 0.62, 1)
    smooth(t, bevel=0.04, seg=4)
    t.data.materials.append(body)
    text3d("?", (0.02, -0.24, 1.02), 1.25, 0.06, mat("Zeichen", C["weiss"], rough=0.3, coat=0.4), bevel=0.03)
    aim(cam, target=(0, 0, 0.9), dist=8.0, elev=12, azim=-22)
    render("quiz")


def rechnen():
    sc, cam = reset()
    body = box((0, 0, 0.1), (1.5, 2.0, 0.22), mat("Rechner", C["gruen"], rough=0.3, coat=0.8), bevel=0.14)
    box((0, 0.55, 0.22), (1.2, 0.55, 0.06), mat("Anzeige", "#0d2416", rough=0.15, coat=1.0), bevel=0.04)
    text3d("42", (0.25, 0.55, 0.255), 0.36, 0.01, mat("Ziffer", "#7dffa6", emit=4), rot=(0, 0, 0), bevel=0.0)
    keyw = mat("Taste", C["weiss"], rough=0.35, coat=0.5)
    keyo = mat("TasteO", C["orange"], rough=0.3, coat=0.6)
    for r in range(3):
        for c in range(4):
            box((-0.48 + c * 0.32, 0.0 - r * 0.32, 0.24), (0.24, 0.24, 0.1), keyo if c == 3 else keyw, bevel=0.06)
    aim(cam, target=(0, 0.05, 0.2), dist=8.0, elev=48, azim=-26)
    render("rechnen")


def timer():
    sc, cam = reset()
    case = mat("Uhr", C["orange"], rough=0.3, coat=0.8)
    cyl((0, 0, 0.95), 0.95, 0.42, case, rot=(math.radians(90), 0, 0), bevel=0.15, verts=96)
    cyl((0, -0.2, 0.95), 0.76, 0.06, mat("Ziffernblatt", C["weiss"], rough=0.35, coat=0.6), rot=(math.radians(90), 0, 0), bevel=0.02, verts=96)
    cyl((0, 0, 2.0), 0.11, 0.24, case, bevel=0.03)
    cyl((0, 0, 2.17), 0.24, 0.14, case, bevel=0.05)
    btn = mat("Knopf", C["silber"], metal=1.0, rough=0.2, coat=0)
    o = cyl((0.72, 0, 1.75), 0.09, 0.22, btn, bevel=0.03)
    o.rotation_euler = (0, math.radians(40), 0)
    tick = mat("Strich", C["graphit"], rough=0.5)
    for k in range(12):
        a = math.radians(k * 30)
        L = 0.14 if k % 3 == 0 else 0.07
        o = box((0.62 * math.sin(a), -0.24, 0.95 + 0.62 * math.cos(a)), (0.045, 0.02, L), tick, bevel=0.01)
        o.rotation_euler = (0, a, 0)
    hand = mat("Zeiger", C["rot"], rough=0.3)
    o = box((0.17, -0.26, 1.13), (0.06, 0.02, 0.5), hand, bevel=0.02)
    o.rotation_euler = (0, math.radians(42), 0)
    cyl((0, -0.27, 0.95), 0.06, 0.04, hand, rot=(math.radians(90), 0, 0))
    aim(cam, target=(0, 0, 1.15), dist=8.2, elev=10, azim=-22)
    render("timer")


def mix():
    sc, cam = reset()
    d = box((0, 0, 0.75), (1.4, 1.4, 1.4), mat("Würfel", C["gruen"], rough=0.3, coat=0.8), bevel=0.24)
    d.rotation_euler = (math.radians(8), math.radians(-6), math.radians(28))
    pip = mat("Auge", C["weiss"], rough=0.3, coat=0.5)
    import mathutils
    R = d.rotation_euler.to_matrix()
    faces = {(0, 0, 1): [(0, 0), (-0.32, -0.32), (0.32, 0.32), (-0.32, 0.32), (0.32, -0.32)],
             (0, -1, 0): [(-0.3, -0.3), (0.3, 0.3)],
             (-1, 0, 0): [(-0.32, -0.32), (0, 0), (0.32, 0.32)]}
    for n, pts in faces.items():
        n = Vector(n)
        u = Vector((1, 0, 0)) if abs(n.x) < 0.5 else Vector((0, 1, 0))
        v = n.cross(u)
        for a, b in pts:
            s = sphere(n * 0.64 + u * a + v * b, 0.13, pip, seg=32)
            s.parent = d
            s.location = n * 0.64 + u * a + v * b
    aim(cam, target=(0, 0, 0.75), dist=8.0, elev=26, azim=-30)
    render("mix")


if __name__ == "__main__":
  ALL = dict(osi=osi, netz=netz, sicher=sicher, admin=admin, platz=platz, wiso=wiso, karten=karten, quiz=quiz, rechnen=rechnen, timer=timer, mix=mix)
  for n in (ONLY or ALL):
    ALL[n]()
