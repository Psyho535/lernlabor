"""Bewegte 3D-Objekte für die Themenköpfe: 36 Bilder je Objekt, die App spielt sie beim Scrollen ab.
Rendern:     RES=560 SAMPLES=96 blenv/bin/python tools/3d/bewegung.py AUSGABE [name ...]
Bögen bauen: python3 tools/3d/bogen.py AUSGABE img/3d/lauf netz sicher ...
Braucht objekte.py (Hilfsfunktionen) im selben Ordner. FRAMES=0,12,35 rendert nur einzelne Bilder zum Prüfen."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Euler, Matrix
import objekte as h
from objekte import box, cyl, sphere, torus, smooth, aim

N = 36
WEISS, HELL, LINIE = "#f1f1ee", "#dfe3ec", "#b9c1d2"
BLAU, BLAU_H, BLAU_HH, GELB, NACHT = "#1e4fd8", "#7f9ff2", "#c9d6f8", "#f5c542", "#0f1b3d"


def porz(name, col=WEISS, rough=0.42, coat=0.2):
    return h.mat(name, col, rough=rough, coat=coat)


def farbe(name, col, rough=0.34, coat=0.4):
    return h.mat(name, col, rough=rough, coat=coat)


def licht(name, col):
    """Eigenes Leuchtmaterial, dessen Stärke sich pro Bild ändern lässt"""
    m = h.mat(name, col, rough=0.4, coat=0.0, emit=0.001)
    p = m.node_tree.nodes["Principled BSDF"]
    return lambda v: setattr(p.inputs["Emission Strength"], "default_value", v)


def szene():
    h.MATS.clear()
    sc, cam = h.reset()
    sc.view_settings.view_transform = "Khronos PBR Neutral"
    sc.view_settings.look = "None"
    sc.view_settings.exposure = float(os.environ.get("EXPO", "0.0"))
    sc.render.use_persistent_data = True
    bg = sc.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.86, 0.9, 1.0, 1)
    bg.inputs[1].default_value = 0.42
    for n, e in (("Key", 620), ("Rim", 420), ("Fill", 90)):
        bpy.data.lights[n].energy = e
    return sc, cam


def weich(t, a=0.0, b=1.0):
    """0 vor a, 1 nach b, dazwischen weich"""
    x = min(1.0, max(0.0, (t - a) / (b - a)))
    return x * x * x * (x * (6 * x - 15) + 10)


def mix(a, b, k):
    return a + (b - a) * k


def leer(loc=(0, 0, 0)):
    o = bpy.data.objects.new("Leer", None)
    o.location = loc
    bpy.context.scene.collection.objects.link(o)
    return o


def rohr(punkte, r, m, zyl=False):
    cu = bpy.data.curves.new("Rohr", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 12
    cu.use_fill_caps = True
    s = cu.splines.new("POLY")
    s.points.add(len(punkte) - 1)
    for p, q in zip(s.points, punkte):
        p.co = (*q, 1)
    s.use_smooth = True
    o = bpy.data.objects.new("Rohr", cu)
    bpy.context.scene.collection.objects.link(o)
    cu.materials.append(m)
    return o


def fuellen(name, frames=(0, 6, 12, 18, 24, 30, 35)):
    """Schiebt und zoomt die Kamera so, dass das Objekt über den ganzen Lauf in das quadratische Bild passt"""
    from bpy_extras.object_utils import world_to_camera_view
    sc = bpy.context.scene
    cam = sc.camera
    lo, hi = [9, 9], [-9, -9]
    pose = AKTIV["pose"]
    for f in frames:
        pose(f / (N - 1))
        dg = bpy.context.evaluated_depsgraph_get()
        for inst in dg.object_instances:
            o = inst.object
            if o.type not in {"MESH", "CURVE"}:
                continue
            me = o.to_mesh()
            mw = inst.matrix_world
            for v in me.vertices:
                q = world_to_camera_view(sc, cam, mw @ v.co)
                for a in (0, 1):
                    lo[a], hi[a] = min(lo[a], q[a]), max(hi[a], q[a])
            o.to_mesh_clear()
    gr = max(hi[0] - lo[0], hi[1] - lo[1])
    cam.data.shift_x = ((lo[0] + hi[0]) / 2 - 0.5) / gr * 0.95
    cam.data.shift_y = ((lo[1] + hi[1]) / 2 - 0.5) / gr * 0.95
    cam.data.lens *= 0.95 / gr
    print("ausschnitt", name, [round(x, 3) for x in lo + hi], flush=True)


AKTIV = {}


def kamera(cam, t, von, bis, target, dist, elev):
    aim(cam, target=target, dist=dist, elev=elev, azim=mix(von, bis, weich(t)))


# ---------------- Objekte: jede Funktion baut die Szene und gibt pose(t) zurück ----------------

def netz():
    sc, cam = szene()
    kugel = leer((0, 0, 1.0))
    g = sphere((0, 0, 0), 0.95, porz("Globus"), seg=96)
    g.parent = kugel
    line = farbe("Linie", BLAU, rough=0.4, coat=0.2)
    teile = [torus((0, 0, 0), 0.955, 0.017, line)]
    for la in (-52, -26, 26, 52):
        z, R = 0.95 * math.sin(math.radians(la)), 0.95 * math.cos(math.radians(la)) + 0.005
        teile.append(torus((0, 0, z), R, 0.015, line))
    for lo in range(0, 180, 30):
        teile.append(torus((0, 0, 0), 0.955, 0.015, line, rot=(math.radians(90), 0, math.radians(lo))))
    for o in teile:
        o.parent = kugel
    kugel.rotation_euler = (math.radians(14), 0, 0)
    bahn = leer((0, 0, 1.0))
    ring = torus((0, 0, 0), 1.42, 0.026, farbe("Bahn", BLAU_HH, rough=0.4))
    ring.parent = bahn
    kn = []
    for a, c, r in ((20, BLAU, 0.14), (150, GELB, 0.16), (262, BLAU, 0.11)):
        s = sphere((1.42 * math.cos(math.radians(a)), 1.42 * math.sin(math.radians(a)), 0), r, farbe("Knoten%d" % a, c))
        s.parent = bahn
        kn.append(s)
    kippen = Euler((math.radians(68), math.radians(-18), 0)).to_matrix().to_4x4()

    def pose(t):
        kugel.rotation_euler = (math.radians(14), 0, math.radians(mix(-20, 100, t)))
        bahn.matrix_world = Matrix.Translation((0, 0, 1.0)) @ kippen @ Matrix.Rotation(math.radians(mix(0, 165, t)), 4, "Z")
        aim(cam, target=(0, 0, 1.0), dist=8.6, elev=16, azim=-30)
    return pose


def sicher():
    sc, cam = szene()
    box((0, 0, 0.62), (1.56, 0.66, 1.24), farbe("Schloss", BLAU), bevel=0.2)
    stahl = h.mat("Buegel", "#dfe2ea", rough=0.3, metal=1.0, coat=0.0)
    R, unten, oben = 0.47, 0.2, 1.52
    pts = [(-R, 0, unten), (-R, 0, oben)] + [(-R * math.cos(math.pi * k / 40), 0, oben + R * math.sin(math.pi * k / 40)) for k in range(1, 40)] + [(R, 0, oben), (R, 0, 0.95)]
    pts = [(x + R, y, z) for x, y, z in pts]  # Drehpunkt: linkes Bein
    b = rohr(pts, 0.115, stahl)
    weiss = porz("Loch", "#f4f6fb")
    dreh = leer((0, -0.335, 0.7))
    s1 = cyl((0, 0, 0), 0.15, 0.03, weiss, rot=(math.radians(90), 0, 0), bevel=0.008)
    s2 = box((0, 0.001, -0.2), (0.115, 0.028, 0.36), weiss, bevel=0.012)
    for o in (s1, s2):
        o.parent = dreh

    def pose(t):
        auf = 1 - weich(t, 0.08, 0.5)
        hoch = 1 - weich(t, 0.42, 0.78)
        b.location = (-R, 0, 0.36 * hoch)
        b.rotation_euler = (0, 0, math.radians(-52) * auf)
        dreh.rotation_euler = (0, math.radians(90) * (1 - weich(t, 0.72, 1.0)), 0)
        kamera(cam, t, -46, -20, (0, 0, 1.08), 8.6, 15)
    return pose


def admin():
    sc, cam = szene()
    einheiten, leds = [], []
    for i in range(3):
        e = leer()
        z = 0.0
        ts = [box((0, 0, z), (1.7, 1.25, 0.5), porz("Gehäuse"), bevel=0.1),
              box((0, -0.625, z), (1.44, 0.04, 0.3), porz("Front", HELL, rough=0.5), bevel=0.018)]
        for k in range(3):
            c = (BLAU, GELB, BLAU_H)[(i + k) % 3]
            leds.append((licht("Led%d%d" % (i, k), c), i, k))
            m = h.MATS[("Led%d%d" % (i, k), c, 0.4, 0.0, 0.0, 0.001, 0.0)]
            ts.append(box((-0.56 + k * 0.17, -0.65, z), (0.09, 0.03, 0.09), m, bevel=0.014))
        for k in range(5):
            ts.append(box((0.08 + k * 0.125, -0.648, z), (0.05, 0.02, 0.2), porz("Schlitz", LINIE, rough=0.6), bevel=0.009))
        for o in ts:
            o.parent = e
        einheiten.append(e)

    def pose(t):
        for i, e in enumerate(einheiten):
            ein = weich(t, 0.05 + 0.18 * i, 0.5 + 0.18 * i) if i else 1.0
            e.location = (0, 0, 0.27 + i * 0.56 + (1 - ein) * (0.42 * i))
            e.rotation_euler = (0, 0, math.radians(-26 * i) * (1 - ein))
        for setze, i, k in leds:
            a = 0.3 + 0.2 * i + 0.05 * k
            setze(2.4 * weich(t, a, a + 0.1))
        kamera(cam, t, -46, -24, (0, 0, 1.02), 8.8, 20)
    return pose


def platz():
    sc, cam = szene()
    body = porz("Monitor")
    box((0, 0.1, 1.25), (2.1, 0.14, 1.36), body, bevel=0.08)
    box((0, 0.024, 1.25), (1.92, 0.02, 1.18), h.mat("Bildschirm", NACHT, rough=0.35, coat=0.5), bevel=0.009)
    box((0, 0.16, 0.38), (0.22, 0.12, 0.55), body, bevel=0.05)
    box((0, 0.15, 0.08), (0.86, 0.5, 0.07), body, bevel=0.03)
    zeilen = []
    plan = [(0.0, 0.85, BLAU_H), (0.16, 0.62, "#ffffff"), (0.16, 1.08, GELB), (0.32, 0.7, BLAU_H), (0.16, 0.45, "#ffffff"), (0.0, 0.3, BLAU_H)]
    for k, (ein, w, c) in enumerate(plan):
        o = box((0, 0, 0), (1, 0.012, 0.065), h.mat("Z%d" % k, c, rough=0.5, coat=0, emit=1.3), bevel=0.005)
        zeilen.append((o, -0.8 + ein, w, 1.66 - k * 0.165))
    tast = leer()
    ts = [box((0, 0, 0.09), (1.75, 0.58, 0.09), body, bevel=0.035)]
    kapp = porz("Tasten", HELL, rough=0.5)
    for r in range(3):
        for k in range(10):
            ts.append(box((-0.72 + k * 0.16, -0.16 + r * 0.16, 0.145), (0.125, 0.125, 0.045), kapp, bevel=0.018))
    for o in ts:
        o.parent = tast

    def pose(t):
        for k, (o, x, w, z) in enumerate(zeilen):
            v = max(0.004, w * weich(t, 0.1 + 0.12 * k, 0.34 + 0.12 * k))
            o.scale = (v, 1, 1)
            o.location = (x + v / 2, 0.008, z)
        tast.location = (0, mix(-1.5, -0.88, weich(t, 0.0, 0.55)), 0)
        kamera(cam, t, -48, -22, (0, -0.35, 0.88), 9.6, 20)
    return pose


def wiso():
    sc, cam = szene()
    box((0.05, 0, 0.07), (2.2, 1.15, 0.12), porz("Sockel"), bevel=0.045)
    balken = []
    for k, (hh, c) in enumerate(zip((0.6, 1.05, 1.55), (BLAU_HH, BLAU_H, BLAU))):
        o = box((0, 0, 0), (0.48, 0.48, 1.0), porz("Balken%d" % k, c, rough=0.36, coat=0.35), bevel=0.055)
        bev = o.modifiers["Bevel"]
        balken.append((o, bev, -0.62 + k * 0.67, hh))
    gelb = farbe("Pfeil", GELB, rough=0.32)
    eck = [Vector((-1.0, -0.42, 0.82)), Vector((-0.32, -0.42, 1.24)), Vector((0.18, -0.42, 1.08)), Vector((0.88, -0.42, 1.98))]
    # Ecken abrunden, dann gleichmäßig verteilen
    weg = [eck[0]]
    for a, b, c in zip(eck, eck[1:], eck[2:]):
        p, q = b + (a - b).normalized() * 0.16, b + (c - b).normalized() * 0.16
        weg += [(p * (1 - s) ** 2 + b * 2 * s * (1 - s) + q * s * s) for s in [k / 8 for k in range(9)]]
    weg.append(eck[-1])
    lang = [0.0]
    for a, b in zip(weg, weg[1:]):
        lang.append(lang[-1] + (b - a).length)

    def punkt(s):
        s = min(max(s, 0), lang[-1])
        for i in range(len(weg) - 1):
            if s <= lang[i + 1]:
                f = (s - lang[i]) / (lang[i + 1] - lang[i])
                return weg[i].lerp(weg[i + 1], f), (weg[i + 1] - weg[i]).normalized()
        return weg[-1], (weg[-1] - weg[-2]).normalized()
    halter = {"o": None}
    start = sphere(weg[0], 0.066, gelb, seg=32)
    bpy.ops.mesh.primitive_cone_add(radius1=0.19, depth=0.36, vertices=64)
    kopf = bpy.context.active_object
    smooth(kopf, bevel=0.025, seg=4)
    kopf.data.materials.append(gelb)

    def pose(t):
        for k, (o, bev, x, hh) in enumerate(balken):
            v = mix(0.14, hh, weich(t, 0.02 + 0.13 * k, 0.5 + 0.16 * k))
            # Höhe über die Punkte ändern, damit die Rundung gleich bleibt
            for vert in o.data.vertices:
                vert.co.z = (v / 2) * (1 if vert.co.z > 0 else -1)
            o.data.update()
            o.location = (x, 0, 0.13 + v / 2)
        s = mix(0.05, lang[-1], weich(t, 0.15, 0.95))
        if halter["o"]:
            cu = halter["o"].data
            bpy.data.objects.remove(halter["o"])
            bpy.data.curves.remove(cu)
        n = max(2, int(s / 0.03))
        halter["o"] = rohr([tuple(punkt(s * i / n)[0]) for i in range(n + 1)], 0.066, gelb)
        p, d = punkt(s)
        kopf.location = p + d * 0.13
        kopf.scale = (max(0.001, weich(t, 0.12, 0.3)),) * 3
        start.scale = kopf.scale
        kopf.rotation_mode = "QUATERNION"
        kopf.rotation_quaternion = d.to_track_quat("Z", "Y")
        kamera(cam, t, -40, -18, (0.05, 0, 1.05), 8.9, 17)
    return pose


def timer():
    sc, cam = szene()
    case = porz("Uhr")
    cyl((0, 0, 1.0), 0.95, 0.42, case, rot=(math.radians(90), 0, 0), bevel=0.13, verts=128)
    cyl((0, -0.2, 1.0), 0.78, 0.05, porz("Blatt", "#ffffff", rough=0.45, coat=0.1), rot=(math.radians(90), 0, 0), bevel=0.015, verts=128)
    cyl((0, 0, 2.03), 0.1, 0.24, case, bevel=0.02)
    krone = cyl((0, 0, 2.2), 0.23, 0.15, farbe("Krone", GELB), bevel=0.045)
    o = cyl((0.7, 0, 1.76), 0.085, 0.24, case, bevel=0.03)
    o.rotation_euler = (0, math.radians(42), 0)
    tick = h.mat("Strich", NACHT, rough=0.5)
    for k in range(60):
        a = math.radians(k * 6)
        gross = k % 5 == 0
        L = 0.13 if k % 15 == 0 else 0.09 if gross else 0.035
        r = 0.7 - L / 2
        q = box((r * math.sin(a), -0.228, 1.0 + r * math.cos(a)), (0.034 if gross else 0.013, 0.012, L), tick, bevel=0.004)
        q.rotation_euler = (0, a, 0)
    zeiger = leer((0, -0.245, 1.0))
    z1 = box((0, 0, 0.24), (0.052, 0.022, 0.66), farbe("Zeiger", BLAU), bevel=0.01)
    z2 = cyl((0, -0.004, 0), 0.07, 0.034, farbe("Zeiger", BLAU), rot=(math.radians(90), 0, 0), bevel=0.008)
    for q in (z1, z2):
        q.parent = zeiger

    def pose(t):
        krone.location = (0, 0, 2.2 - 0.05 * (weich(t, 0.0, 0.08) - weich(t, 0.08, 0.16)))
        zeiger.rotation_euler = (0, math.radians(300 * weich(t, 0.06, 1.0)), 0)
        kamera(cam, t, -40, -14, (0, 0, 1.13), 8.6, 9)
    return pose


ALL = dict(netz=netz, sicher=sicher, admin=admin, platz=platz, wiso=wiso, timer=timer)
if __name__ == "__main__":
    bilder = [int(x) for x in os.environ["FRAMES"].split(",")] if os.environ.get("FRAMES") else range(N)
    for n in (h.ONLY or ALL):
        pose = AKTIV["pose"] = ALL[n]()
        sc = bpy.context.scene
        fuellen(n)
        for i in bilder:
            pose(i / (N - 1))
            sc.render.filepath = os.path.join(os.path.abspath(h.OUT), "%s_%02d.png" % (n, i))
            bpy.ops.render.render(write_still=True)
        print("rendered", n, flush=True)
