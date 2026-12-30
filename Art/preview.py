"""Renders posed characters and the level so art can be checked without Unreal.

Usage: python Art/preview.py <sheet> <out.png>     sheets: cast, moves, props, level
"""
import json, math, subprocess, sys, tempfile
from pathlib import Path
import bpy
from mathutils import Matrix, Vector
sys.path.insert(0, str(Path(__file__).parent))
import build_meshes as B

HERE = Path(__file__).parent
TMP = Path(tempfile.mkdtemp())
subprocess.check_call(["c++", "-std=c++17", "-O1", str(HERE / "pose_dump.cpp"), "-o", str(TMP / "pd")])
ACTS = "None Blade1 Blade2 Blade3 Ward Cast CastUp Lash Time Hurt Down Claw Throw Slam Beam Bound".split()
MOVES = "Ground Air Dash Float".split()
CACHE = {}


def mesh(name):
    if name not in CACHE:
        ob = B.build(name)
        CACHE[name] = ob.data
        bpy.data.objects.remove(ob)
    return CACHE[name]


def put(name, M):
    ob = bpy.data.objects.new(name, mesh(name))
    ob.matrix_world = M
    bpy.context.scene.collection.objects.link(ob)
    return ob


def ue(rows):
    """Unreal row-axes matrix (left-handed) to a Blender matrix (right-handed, Y mirrored)."""
    S = Matrix.Diagonal((1, -1, 1, 1))
    m = Matrix([[rows[c][r] for c in range(3)] + [rows[3][r] * .01] for r in range(3)] + [[0, 0, 0, 1]])
    return S @ m @ S


FIG = {
    "Hero": dict(Pelvis="Hero_Pelvis", Chest="Hero_Chest", Head="Hero_Head", ArmUL="Hero_ArmU", ArmUR="Hero_ArmU", ArmLL="Hero_ArmL", ArmLR="Hero_ArmL", LegUL="Hero_LegU", LegUR="Hero_LegU", LegLL="Hero_LegL", LegLR="Hero_LegL", Tail="Hero_Tail"),
    "Sage": dict(Pelvis="Sage_Pelvis", Chest="Sage_Chest", Head="Sage_Head", ArmUL="Sage_ArmU", ArmUR="Sage_ArmU", ArmLL="Sage_ArmL", ArmLR="Sage_ArmL"),
    "Acolyte": dict(Pelvis="Acolyte_Pelvis", Chest="Acolyte_Chest", Head="Acolyte_Head", ArmUL="Acolyte_ArmU", ArmUR="Acolyte_ArmU", ArmLL="Acolyte_ArmL", ArmLR="Acolyte_ArmL", Tail="Acolyte_Tail"),
    "Archon": dict(Pelvis="Archon_Pelvis", Chest="Archon_Chest", Head="Archon_Head", ArmUL="Archon_ArmU", ArmUR="Archon_ArmU", ArmLL="Archon_ArmL", ArmLR="Archon_ArmL", Tail="Archon_Tail"),
}


def figure(kind, at, yaw=0, scale=1, move="Ground", act="None", t=0.0, phase=0.0, speed=0.0, extra=()):
    J = json.loads(subprocess.check_output([str(TMP / "pd"), str(MOVES.index(move)), str(ACTS.index(act)), str(t), str(phase), str(speed)]))
    base = Matrix.Translation(at) @ Matrix.Rotation(math.radians(yaw), 4, 'Z') @ Matrix.Scale(scale, 4)
    for j, m in FIG[kind].items():
        put(m, base @ ue(J[j]))
    for j, m, local in extra:
        put(m, base @ ue(J[j]) @ local)


def light(kind, loc, energy, color, size=2, target=(0, 0, 1)):
    d = bpy.data.lights.new("L", kind)
    d.energy, d.color = energy, color
    if kind == 'AREA':
        d.size = size
    o = bpy.data.objects.new("L", d)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.collection.objects.link(o)


def shoot(out, loc, target, lens, w, h, samples=48, ortho=None):
    s = bpy.context.scene
    c = bpy.data.cameras.new("C")
    c.lens, c.clip_end = lens, 5000
    if ortho:
        c.type, c.ortho_scale = 'ORTHO', ortho
    o = bpy.data.objects.new("C", c)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    s.collection.objects.link(o)
    s.camera = o
    s.render.engine = 'CYCLES'
    s.cycles.device, s.cycles.samples, s.cycles.use_denoising = 'CPU', samples, True
    s.render.resolution_x, s.render.resolution_y = w, h
    s.view_settings.view_transform = 'AgX'
    s.render.filepath = out
    bpy.ops.render.render(write_still=True)


def world(rgb, k=1.0):
    w = bpy.data.worlds.new("W")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*rgb, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = k
    bpy.context.scene.world = w


def floor(z=0):
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, z))
    bpy.context.object.data.materials.append(B.mat("StoneDark"))


BLADES = [("ArmLR", "WristBlade", Matrix.Translation((0, 0, -.30)) @ B.rot(-90)), ("ArmLL", "WristBlade", Matrix.Translation((0, 0, -.30)) @ B.rot(-90))]
GREAT = [("ArmLR", "Greatblade", Matrix.Translation((.02, .10, -.32)) @ B.rot(-62))]


def studio():
    world((.05, .06, .10), 1.0)
    floor()
    light('AREA', (6, -4, 7), 900, (1, .93, .82), 4)
    light('AREA', (-5, -6, 4), 380, (.5, .65, 1), 5)
    light('AREA', (-4, 6, 6), 700, (.65, .5, 1), 3)


def sheet_cast(out):
    studio()
    figure("Hero", (0, -2.7, 0), 0, act="None", t=.6)
    figure("Hero", (-.4, -1.35, 0), 180, t=.6)
    figure("Sage", (0, 0, 0), 0, t=1)
    figure("Acolyte", (0, 1.35, 0), 0, move="Float", t=.6)
    figure("Archon", (-1.6, 3.7, 0), 0, 1.7, move="Float", t=.6)
    shoot(out, (9.6, .9, 2.1), (0, .9, 1.55), 42, 1500, 850, 40)


def sheet_moves(out):
    studio()
    rows = [
        [dict(speed=1, phase=.08), dict(speed=1, phase=.33), dict(move="Air", t=.3), dict(move="Dash", t=.2), dict(act="Ward", t=.3), dict(act="Cast", t=.15), dict(act="CastUp", t=.4)],
        [dict(act="Blade1", t=.07, extra=BLADES), dict(act="Blade1", t=.16, extra=BLADES), dict(act="Blade2", t=.16, extra=BLADES), dict(act="Blade3", t=.22, extra=GREAT), dict(act="Blade3", t=.38, extra=GREAT), dict(act="Time", t=.42), dict(act="Down", t=1.0)],
    ]
    for r, row in enumerate(rows):
        for i, k in enumerate(row):
            figure("Hero", (-r * 0.0, i * 2.1 - 6.3, (1 - r) * 3.0), -38, **k)
    for r in range(1):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 2.93), scale=(2.2, 15, .1))
        bpy.context.object.data.materials.append(B.mat("Stone"))
    shoot(out, (17, 0, 4.2), (0, 0, 2.55), 40, 1700, 760, 40)


def sheet_props(out):
    studio()
    names = [("Tome", 1, 1), ("Pedestal", 1, 0), ("Lantern", 1, 0), ("Statue", .55, 0), ("Pillar", .5, 0), ("PillarBroken", .5, 0), ("Crystal", .9, 0), ("Arch", .4, 0), ("RiftArch", .45, 0)]
    y = -8.2
    for n, s, z in names:
        w = {"Arch": 2.6, "RiftArch": 2.9}.get(n, 1.7)
        y += w / 2
        put(n, Matrix.Translation((0, y, z)) @ Matrix.Rotation(math.radians(-20), 4, 'Z') @ Matrix.Scale(s, 4))
        y += w / 2
    for i, (n, s) in enumerate((("SkyStep", 1), ("WristBlade", 1.2), ("Greatblade", .8), ("GateFrame", .55), ("Hourwheel", 1), ("Spear", .8), ("Shard", 1.4), ("Wisp", 1.2), ("Anchor", .7))):
        yaw = 60 if n in ("WristBlade", "Greatblade", "Spear") else -15
        put(n, Matrix.Translation((1.5, i * 1.85 - 7.6, 4.1)) @ Matrix.Rotation(math.radians(yaw), 4, 'Z') @ (B.rot(28) if n == "SkyStep" else Matrix()) @ Matrix.Scale(s, 4))
    for k in range(6):
        put("WardPetal", Matrix.Translation((1.5, 8.7, 2.4)) @ Matrix.Rotation(math.radians(60 * k), 4, 'X'))
    shoot(out, (19, 0, 3.6), (0, .3, 2.6), 38, 1800, 800, 40)


def sheet_level(out):
    world((.035, .035, .10), 1.0)
    src = TMP / "l.cpp"
    src.write_text('#include <cstdio>\n#include "%s"\nusing namespace sw;int main(){FLayout L=MakeLayout();for(auto&I:L.Isles)printf("I %%s|%%f %%f %%f\\n",I.Name,I.Top.x,I.Top.y,I.Top.z);'
                   'for(auto&P:L.Props)printf("P %%s|%%f %%f %%f %%f %%f\\n",P.Mesh,P.Pos.x,P.Pos.y,P.Pos.z,P.Yaw,P.Scale);for(auto&S:L.Stairs)printf("S s|%%f %%f %%f %%f %%f %%f %%f %%d\\n",S.From.x,S.From.y,S.From.z,S.To.x,S.To.y,S.To.z,S.Width,S.Steps);'
                   'for(auto&T:L.Tomes){V3 p=L.TomePos(T);printf("T t|%%f %%f %%f\\n",p.x,p.y,p.z);}for(auto&A:L.Anchors)printf("A a|%%f %%f %%f\\n",A.x,A.y,A.z);}' % (HERE.parent / "Source/Starwright/Core/SanctumLayout.h"))
    subprocess.check_call(["c++", "-std=c++17", str(src), "-o", str(TMP / "l")])
    keys = {"Courtyard": "Courtyard", "Dawn Shrine": "Shrine", "Ritual Arena": "Arena", "Rift Terrace": "RiftTerrace", "Lantern Isle": "Lantern", "Mirror Hollow": "MirrorHollow", "Spear Perch": "SpearPerch"}
    for line in subprocess.check_output([str(TMP / "l")], text=True).splitlines():
        kind, rest = line[0], line[2:]
        n, v = rest.split("|")
        v = [float(x) for x in v.split()]
        loc = lambda x, y, z: Matrix.Translation((x * .01, -y * .01, z * .01))
        if kind == "I":
            put("Isle_" + keys[n], loc(*v[:3]))
        elif kind == "P":
            put(n, loc(*v[:3]) @ Matrix.Rotation(math.radians(-v[3]), 4, 'Z') @ Matrix.Scale(v[4], 4))
        elif kind == "T":
            put("Pedestal", loc(*v)); put("Tome", loc(v[0], v[1], v[2] + 150))
        elif kind == "A":
            put("Anchor", loc(*v))
        elif kind == "S":
            a, b, w, k = Vector(v[:3]), Vector(v[3:6]), v[6], int(v[7])
            run = (b.x - a.x) / k
            for i in range(k):
                z = a.z + (b.z - a.z) * (i + 1) / k
                bpy.ops.mesh.primitive_cube_add(size=1, location=((a.x + run * (i + .5)) * .01, -a.y * .01, (z - 30) * .01), scale=(run * .0104, w * .01, .6))
                bpy.context.object.data.materials.append(B.mat("Stone" if i % 2 else "StoneLight"))
    figure("Archon", (9, 0, 3), 180, 2.6, move="Float", t=.5)
    light('SUN', (-60, -50, 80), 3.2, (1, .80, .62))
    light('SUN', (60, 60, 40), 1.1, (.45, .5, 1))
    shoot(out, (-92, 34, 38), (-14, -6, -1), 30, 1400, 780, 20)
    if len(sys.argv) > 3:
        shoot(sys.argv[3], (-56, -1.2, 3.4), (-30, 0, 3.4), 24, 1200, 675, 24)


B.clear()
globals()["sheet_" + sys.argv[1]](sys.argv[2])
