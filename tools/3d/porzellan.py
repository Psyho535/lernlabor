"""3D-Objekte für das IT-Lernlabor im Porzellan-Stil: mattes Weiß, ein sattes Blau, Gelb als Detail.
Rendern:     EXPO=0.0 RES=768 SAMPLES=160 blenv/bin/python tools/3d/porzellan.py AUSGABE [name ...]
Zuschneiden: python3 tools/3d/zuschneiden.py AUSGABE img/3d osi netz ...
Braucht objekte.py (Hilfsfunktionen) im selben Ordner."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Euler
import objekte as h
from objekte import box, cyl, sphere, torus, text3d, smooth, aim, render

# Palette
WEISS = "#f3f2ee"      # Porzellan
HELL = "#e4e6ec"       # helles Grau für Nebenteile
LINIE = "#c3c8d4"
BLAU = "#1e4fd8"
BLAU_H = "#7f9ff2"
BLAU_HH = "#c9d6f8"
GELB = "#f5c542"
NACHT = "#0f1b3d"


def porz(name, col=WEISS, rough=0.4, coat=0.25):
    return h.mat(name, col, rough=rough, coat=coat)


def szene():
    """Gleiches Licht wie bei den bewegten Objekten (bewegung.py)"""
    h.MATS.clear()
    sc, cam = h.reset()
    sc.view_settings.view_transform = "Khronos PBR Neutral"
    sc.view_settings.look = "None"
    sc.view_settings.exposure = float(os.environ.get("EXPO", "0.0"))
    bg = sc.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.86, 0.9, 1.0, 1)
    bg.inputs[1].default_value = 0.42
    for n, e in (("Key", 620), ("Rim", 420), ("Fill", 90)):
        bpy.data.lights[n].energy = e
    return sc, cam


def osi():
    sc, cam = szene()
    cols = ["#f3f2ee", "#e6ebf7", "#d2dcf8", "#aec2f6", "#7c9cf0", "#4a74e8", BLAU]
    hgt, gap = 0.17, 0.065
    for i, c in enumerate(cols):
        z = i * (hgt + gap) + hgt / 2 + 0.02
        box((0, 0, z), (1.9, 1.9, hgt), porz("L%d" % i, c, rough=0.36, coat=0.35), bevel=0.06)
    top = 7 * (hgt + gap)
    sphere((0.38, -0.32, top + 0.2), 0.18, h.mat("Paket", GELB, rough=0.3, coat=0.5))
    aim(cam, target=(0, 0, 0.84), dist=8.4, elev=27, azim=-40)
    render("osi")


def netz():
    sc, cam = szene()
    sphere((0, 0, 1.05), 0.95, porz("Globus"))
    line = h.mat("Linie", BLAU, rough=0.35, coat=0.3)
    torus((0, 0, 1.05), 0.962, 0.018, line)
    for la in (-50, -25, 25, 50):
        z = 0.95 * math.sin(math.radians(la))
        R = 0.95 * math.cos(math.radians(la)) + 0.012
        torus((0, 0, 1.05 + z), R, 0.016, line)
    for lo in (0, 45, 90, 135):
        torus((0, 0, 1.05), 0.962, 0.016, line, rot=(math.radians(90), 0, math.radians(lo)))
    tilt = (math.radians(68), math.radians(-18), 0)
    torus((0, 0, 1.05), 1.42, 0.022, porz("Bahn", HELL), rot=tilt)
    E = Euler(tilt).to_matrix()
    for k, (a, c) in enumerate(((25, BLAU), (150, GELB), (265, BLAU))):
        p = E @ Vector((1.42 * math.cos(math.radians(a)), 1.42 * math.sin(math.radians(a)), 0))
        sphere((p.x, p.y, 1.05 + p.z), 0.13, h.mat("Knoten%d" % k, c, rough=0.3, coat=0.5))
    aim(cam, target=(0, 0, 1.0), dist=8.2, elev=18, azim=-30)
    render("netz")


def sicher():
    sc, cam = szene()
    box((0, 0, 0.62), (1.5, 0.62, 1.22), h.mat("Schloss", BLAU, rough=0.34, coat=0.45), bevel=0.2)
    metal = h.mat("Bügel", "#e9eaee", rough=0.28, metal=1.0, coat=0.0)
    bpy.ops.mesh.primitive_torus_add(location=(0, 0, 1.55), rotation=(math.radians(90), 0, 0), major_radius=0.5, minor_radius=0.12, major_segments=96, minor_segments=32)
    t = bpy.context.active_object
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    for v in t.data.vertices:
        v.select = v.co.y < -0.001
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.delete(type="VERT")
    bpy.ops.object.mode_set(mode="OBJECT")
    smooth(t)
    t.data.materials.append(metal)
    for x in (-0.5, 0.5):
        cyl((x, 0, 1.36), 0.12, 0.4, metal)
    loch = h.mat("Loch", WEISS, rough=0.4, coat=0.2)
    cyl((0, -0.3, 0.74), 0.13, 0.1, loch, rot=(math.radians(90), 0, 0))
    box((0, -0.3, 0.54), (0.1, 0.1, 0.3), loch, bevel=0.03)
    aim(cam, target=(0, 0, 1.0), dist=8.2, elev=16, azim=-28)
    render("sicher")


def admin():
    sc, cam = szene()
    body = porz("Gehäuse")
    front = porz("Front", HELL, rough=0.45)
    leds = [h.mat("LedB", BLAU, emit=2.5), h.mat("LedG", GELB, emit=2.0), h.mat("LedB2", BLAU_H, emit=2.0)]
    schlitz = porz("Schlitz", LINIE, rough=0.55)
    for i in range(3):
        z = 0.34 + i * 0.6
        box((0, 0, z), (1.6, 1.25, 0.5), body, bevel=0.1)
        box((0, -0.63, z), (1.36, 0.04, 0.3), front, bevel=0.015)
        for k in range(3):
            box((-0.52 + k * 0.17, -0.66, z), (0.09, 0.03, 0.09), leds[(i + k) % 3], bevel=0.02)
        for k in range(4):
            box((0.1 + k * 0.13, -0.66, z), (0.06, 0.03, 0.22), schlitz, bevel=0.02)
    aim(cam, target=(0, 0, 0.92), dist=8.2, elev=20, azim=-32)
    render("admin")


def platz():
    sc, cam = szene()
    body = porz("Monitor")
    box((0, 0.1, 1.2), (2.0, 0.14, 1.32), body, bevel=0.1)
    box((0, 0.02, 1.23), (1.78, 0.02, 1.1), h.mat("Bildschirm", NACHT, rough=0.2, coat=0.9), bevel=0.01)
    cols = [BLAU_H, "#ffffff", GELB, BLAU_H, "#ffffff"]
    widths = [0.9, 0.6, 1.1, 0.5, 0.75]
    for k, (c, wd) in enumerate(zip(cols, widths)):
        box((-0.75 + wd / 2 + (0.15 if k in (1, 2) else 0), 0.0, 1.6 - k * 0.17), (wd, 0.01, 0.07), h.mat("Z%d" % k, c, emit=2.2), bevel=0.02)
    box((0, 0.15, 0.37), (0.2, 0.12, 0.5), body, bevel=0.05)
    box((0, 0.15, 0.1), (0.8, 0.5, 0.08), body, bevel=0.04)
    box((0, -0.85, 0.1), (1.7, 0.55, 0.1), body, bevel=0.04)
    keys = porz("Tasten", HELL, rough=0.45)
    for r in range(3):
        for k in range(10):
            box((-0.72 + k * 0.16, -1.02 + r * 0.16, 0.17), (0.12, 0.12, 0.05), keys, bevel=0.02)
    aim(cam, target=(0, -0.3, 0.8), dist=8.6, elev=24, azim=-30)
    render("platz")


def wiso():
    sc, cam = szene()
    box((0.1, 0, 0.08), (2.1, 1.1, 0.12), porz("Sockel"), bevel=0.05)
    for k, (hh, c) in enumerate(zip((0.6, 1.05, 1.55), (BLAU_HH, BLAU_H, BLAU))):
        box((-0.55 + k * 0.62, 0, 0.14 + hh / 2), (0.46, 0.46, hh), porz("Balken%d" % k, c, rough=0.36, coat=0.35), bevel=0.07)
    arrow = h.mat("Pfeil", GELB, rough=0.3, coat=0.5)
    pts = [(-0.95, 0.6), (-0.3, 1.0), (0.2, 0.85), (0.85, 1.65)]
    for (x1, z1), (x2, z2) in zip(pts, pts[1:]):
        L = math.hypot(x2 - x1, z2 - z1)
        ang = math.atan2(z2 - z1, x2 - x1)
        bpy.ops.mesh.primitive_cylinder_add(radius=0.065, depth=L + 0.06, location=((x1 + x2) / 2, -0.4, (z1 + z2) / 2 + 0.27), rotation=(0, math.pi / 2 - ang, 0), vertices=48)
        o = bpy.context.active_object
        smooth(o)
        o.data.materials.append(arrow)
        sphere((x1, -0.4, z1 + 0.27), 0.065, arrow, seg=32)
    x2, z2 = pts[-1]
    ang = math.atan2(pts[-1][1] - pts[-2][1], pts[-1][0] - pts[-2][0])
    bpy.ops.mesh.primitive_cone_add(radius1=0.19, depth=0.34, location=(x2 + 0.1 * math.cos(ang), -0.4, z2 + 0.27 + 0.1 * math.sin(ang)), rotation=(0, math.pi / 2 - ang, 0), vertices=48)
    o = bpy.context.active_object
    smooth(o)
    o.data.materials.append(arrow)
    aim(cam, target=(0.1, 0, 0.97), dist=8.4, elev=18, azim=-24)
    render("wiso")


def karten():
    sc, cam = szene()
    for k, c in enumerate((BLAU_HH, BLAU_H, BLAU)):
        o = box((0.12 * (2 - k) - 0.12, 0.05 * k, 0.12 + k * 0.17), (1.9, 1.3, 0.12), porz("K%d" % k, c, rough=0.36, coat=0.35), bevel=0.11)
        o.rotation_euler = (0, 0, math.radians(-14 + k * 8))
    top = box((0, 0.1, 0.6), (1.9, 1.3, 0.12), porz("Oben"), bevel=0.11)
    top.rotation_euler = (0, 0, math.radians(6))
    ln = porz("Zeile", LINIE, rough=0.5)
    parts = [box((-0.62 + w / 2, 0.3 - k * 0.26, 0.075), (w, 0.1, 0.03), ln, bevel=0.015) for k, w in enumerate((0.75, 0.55, 0.65))]
    parts.append(text3d("?", (0.5, -0.02, 0.07), 0.85, 0.035, h.mat("Frage", BLAU, rough=0.34, coat=0.4), rot=(0, 0, 0)))
    for o in parts:
        o.parent = top
    aim(cam, target=(0, 0, 0.37), dist=8.0, elev=42, azim=-28)
    render("karten")


def quiz():
    sc, cam = szene()
    body = porz("Blase")
    bpy.ops.mesh.primitive_cylinder_add(radius=1.0, depth=0.45, location=(0, 0, 1.1), rotation=(math.radians(90), 0, 0), vertices=96)
    o = bpy.context.active_object
    o.scale = (1.15, 1.0, 1.0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    smooth(o, bevel=0.16, seg=8)
    o.data.materials.append(body)
    bpy.ops.mesh.primitive_cone_add(radius1=0.32, radius2=0.04, depth=0.75, location=(-0.62, 0, 0.23), rotation=(0, math.radians(205), 0), vertices=48)
    t = bpy.context.active_object
    t.scale = (1, 0.62, 1)
    smooth(t, bevel=0.04, seg=4)
    t.data.materials.append(body)
    text3d("?", (0.02, -0.24, 1.07), 1.25, 0.06, h.mat("Zeichen", BLAU, rough=0.34, coat=0.4), bevel=0.03)
    aim(cam, target=(0, 0, 0.95), dist=8.0, elev=12, azim=-22)
    render("quiz")


def rechnen():
    sc, cam = szene()
    box((0, 0, 0.13), (1.5, 2.0, 0.22), porz("Rechner"), bevel=0.14)
    box((0, 0.55, 0.25), (1.2, 0.55, 0.06), h.mat("Anzeige", NACHT, rough=0.2, coat=0.9), bevel=0.04)
    text3d("42", (0.25, 0.55, 0.285), 0.36, 0.01, h.mat("Ziffer", GELB, emit=2.5), rot=(0, 0, 0), bevel=0.0)
    keyw = porz("Taste", HELL, rough=0.45)
    keyb = h.mat("TasteB", BLAU, rough=0.34, coat=0.4)
    for r in range(3):
        for c in range(4):
            box((-0.48 + c * 0.32, 0.0 - r * 0.32, 0.27), (0.24, 0.24, 0.1), keyb if c == 3 else keyw, bevel=0.06)
    aim(cam, target=(0, 0.05, 0.22), dist=8.0, elev=48, azim=-26)
    render("rechnen")


def timer():
    sc, cam = szene()
    case = porz("Uhr")
    cyl((0, 0, 1.0), 0.95, 0.42, case, rot=(math.radians(90), 0, 0), bevel=0.15, verts=96)
    cyl((0, -0.2, 1.0), 0.76, 0.06, porz("Ziffernblatt", "#ffffff", rough=0.35), rot=(math.radians(90), 0, 0), bevel=0.02, verts=96)
    cyl((0, 0, 2.05), 0.11, 0.24, case, bevel=0.03)
    cyl((0, 0, 2.22), 0.24, 0.14, h.mat("Krone", GELB, rough=0.3, coat=0.5), bevel=0.05)
    o = cyl((0.72, 0, 1.8), 0.09, 0.22, case, bevel=0.03)
    o.rotation_euler = (0, math.radians(40), 0)
    tick = h.mat("Strich", NACHT, rough=0.5)
    for k in range(12):
        a = math.radians(k * 30)
        L = 0.14 if k % 3 == 0 else 0.07
        o = box((0.62 * math.sin(a), -0.24, 1.0 + 0.62 * math.cos(a)), (0.045, 0.02, L), tick, bevel=0.01)
        o.rotation_euler = (0, a, 0)
    hand = h.mat("Zeiger", BLAU, rough=0.3)
    o = box((0.17, -0.26, 1.18), (0.06, 0.02, 0.5), hand, bevel=0.02)
    o.rotation_euler = (0, math.radians(42), 0)
    cyl((0, -0.27, 1.0), 0.06, 0.04, hand, rot=(math.radians(90), 0, 0))
    aim(cam, target=(0, 0, 1.2), dist=8.2, elev=10, azim=-22)
    render("timer")


def mix():
    sc, cam = szene()
    d = box((0, 0, 0.8), (1.4, 1.4, 1.4), porz("Würfel"), bevel=0.24)
    d.rotation_euler = (math.radians(8), math.radians(-6), math.radians(28))
    pip = h.mat("Auge", BLAU, rough=0.34, coat=0.4)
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
    aim(cam, target=(0, 0, 0.8), dist=8.0, elev=26, azim=-30)
    render("mix")


ALL = dict(osi=osi, netz=netz, sicher=sicher, admin=admin, platz=platz, wiso=wiso, karten=karten, quiz=quiz, rechnen=rechnen, timer=timer, mix=mix)
for n in (h.ONLY or ALL):
    ALL[n]()
