"""Models every character part and prop for Starwright and exports them as GLB.

Run:  python Art/build_meshes.py            (needs the `bpy` and `numpy` packages)
All designs are original to this project. Blender +X is forward, so Unreal +X is forward too.
Character parts have their origin at the joint they hang from (see Core/PoseLibrary.h).
"""
import json, math, random, sys
from pathlib import Path
import bpy, bmesh
from mathutils import Vector, Matrix, noise

OUT = Path(__file__).resolve().parent.parent / "Art" / "Export" / "Meshes"
CM = 0.01
MATS = {
    # name: (rgb, metallic, roughness, emissive strength)
    "Skin": ((0.55, 0.30, 0.19), 0, .55, 0), "SkinOld": ((0.30, 0.17, 0.11), 0, .6, 0),
    "Copper": ((0.42, 0.12, 0.045), 0, .45, 0), "White": ((0.82, 0.80, 0.76), 0, .6, 0),
    "CoatTeal": ((0.018, 0.105, 0.125), 0, .7, 0), "CoatLight": ((0.05, 0.23, 0.25), 0, .65, 0),
    "Linen": ((0.62, 0.55, 0.43), 0, .85, 0), "Leather": ((0.085, 0.045, 0.03), 0, .6, 0),
    "Brass": ((0.72, 0.46, 0.17), 1, .28, 0), "Ink": ((0.022, 0.03, 0.085), 0, .75, 0),
    "InkTrim": ((0.16, 0.20, 0.42), 0, .6, 0), "Paper": ((0.80, 0.73, 0.58), 0, .9, 0),
    "Eye": ((0.01, 0.01, 0.015), 0, .15, 0), "EyeWhite": ((0.85, 0.85, 0.83), 0, .3, 0),
    "Shadow": ((0.018, 0.012, 0.030), 0, .9, 0), "ShadowMid": ((0.065, 0.04, 0.115), 0, .8, 0),
    "Bone": ((0.50, 0.46, 0.42), 0, .7, 0), "Obsidian": ((0.012, 0.012, 0.022), .3, .18, 0),
    "Stone": ((0.36, 0.34, 0.40), 0, .85, 0), "StoneDark": ((0.13, 0.125, 0.17), 0, .9, 0),
    "StoneLight": ((0.58, 0.55, 0.58), 0, .75, 0), "Moss": ((0.09, 0.17, 0.10), 0, .95, 0),
    "Rock": ((0.12, 0.11, 0.15), 0, .95, 0),
    "GlowTeal": ((0.10, 1.0, 0.82), 0, .4, 6), "GlowViolet": ((0.50, 0.12, 1.0), 0, .4, 7),
    "GlowGold": ((1.0, 0.72, 0.22), 0, .4, 5), "GlowRose": ((1.0, 0.28, 0.55), 0, .4, 5),
    "GlowPale": ((0.62, 0.70, 1.0), 0, .4, 4),
}


def mat(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    rgb, metal, rough, glow = MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if glow:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


class Part:
    """Collects geometry in centimetres, then becomes one mesh object."""

    def __init__(self, name):
        self.name, self.bm, self.mats = name, bmesh.new(), []

    def _slot(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def _finish(self, verts, faces, m, smooth, xf):
        slot = self._slot(m)
        for f in faces:
            f.material_index, f.smooth = slot, smooth
        if xf is not None:
            bmesh.ops.transform(self.bm, matrix=xf, verts=list(verts))
        return verts

    def loft(self, rings, m, seg=20, smooth=True, caps=(True, True), xf=None, arc=None, power=2.0, wave=None):
        """rings: (z, rx, ry[, cx, cy]). arc=(start, end) degrees leaves the tube open."""
        full = arc is None
        a0, a1 = (0, 360) if full else arc
        n = seg if full else seg + 1
        rows = []
        for ri, r in enumerate(rings):
            z, rx, ry = r[:3]
            cx, cy = (r[3], r[4]) if len(r) > 3 else (0, 0)
            row = []
            for i in range(n):
                a = math.radians(a0 + (a1 - a0) * i / seg)
                c, s = math.cos(a), math.sin(a)
                k = (abs(c) ** power + abs(s) ** power) ** (-1 / power)
                w = wave(a, ri / max(1, len(rings) - 1)) if wave else 1
                row.append(self.bm.verts.new((cx + rx * c * k * w, cy + ry * s * k * w, z)))
            rows.append(row)
        faces = []
        for A, B in zip(rows, rows[1:]):
            for i in range(n if full else n - 1):
                j = (i + 1) % n
                faces.append(self.bm.faces.new((A[i], A[j], B[j], B[i])))
        if full:
            if caps[0]:
                faces.append(self.bm.faces.new(list(reversed(rows[0]))))
            if caps[1]:
                faces.append(self.bm.faces.new(rows[-1]))
        verts = [v for r in rows for v in r]
        return self._finish(verts, faces, m, smooth, xf)

    def tube(self, pts, radii, m, seg=10, smooth=True):
        """Sweeps a circle along points."""
        pts = [Vector(p) for p in pts]
        if not hasattr(radii, "__len__"):
            radii = [radii] * len(pts)
        rows, up = [], Vector((0.13, 0.31, 0.94)).normalized()
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if abs(d.dot(up)) > .97:
                up = Vector((1, 0.1, 0)).normalized()
            x = d.cross(up).normalized()
            y = d.cross(x)
            up = -y if (-y).dot(up) > 0 else y
            rows.append([self.bm.verts.new(p + (x * math.cos(t) + y * math.sin(t)) * radii[i])
                         for t in (2 * math.pi * k / seg for k in range(seg))])
        faces = [self.bm.faces.new((A[k], A[(k + 1) % seg], B[(k + 1) % seg], B[k]))
                 for A, B in zip(rows, rows[1:]) for k in range(seg)]
        faces += [self.bm.faces.new(list(reversed(rows[0]))), self.bm.faces.new(rows[-1])]
        return self._finish([v for r in rows for v in r], faces, m, smooth, None)

    def ball(self, c, r, m, seg=16, xf=None):
        rx, ry, rz = r if hasattr(r, "__len__") else (r, r, r)
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=max(6, seg // 2), radius=1)
        M = Matrix.Translation(c) @ (xf or Matrix()) @ Matrix.Diagonal((rx, ry, rz, 1))
        faces = {f for v in res["verts"] for f in v.link_faces}
        return self._finish(res["verts"], faces, m, True, M)

    def box(self, c, s, m, xf=None, bevel=0.0):
        res = bmesh.ops.create_cube(self.bm, size=1)
        M = Matrix.Translation(c) @ (xf or Matrix()) @ Matrix.Diagonal((*s, 1))
        verts = res["verts"]
        bmesh.ops.transform(self.bm, matrix=M, verts=verts)
        slot = self._slot(m)
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = slot
        if bevel:
            edges = {e for v in verts for e in v.link_edges}
            bmesh.ops.bevel(self.bm, geom=list(edges), offset=bevel, segments=2, affect='EDGES', profile=.6)
        return verts

    def gem(self, c, r, h, m, sides=6, xf=None, waist=0.35):
        rings = [(-h * waist, r * .02, r * .02), (0, r, r), (h * (1 - waist), r * .02, r * .02)]
        M = Matrix.Translation(c) @ (xf or Matrix())
        return self.loft(rings, m, seg=sides, smooth=False, xf=M)

    def ring(self, c, R, r, m, xf=None, seg=40, tseg=8, flat=1.0):
        rows = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            rows.append([self.bm.verts.new(((R + r * math.cos(t)) * math.cos(a), (R + r * math.cos(t)) * math.sin(a), r * flat * math.sin(t)))
                         for t in (2 * math.pi * k / tseg for k in range(tseg))])
        faces = [self.bm.faces.new((rows[i][k], rows[(i + 1) % seg][k], rows[(i + 1) % seg][(k + 1) % tseg], rows[i][(k + 1) % tseg]))
                 for i in range(seg) for k in range(tseg)]
        return self._finish([v for r_ in rows for v in r_], faces, m, True, Matrix.Translation(c) @ (xf or Matrix()))

    def rough(self, verts, amp, scale, seed=0.0):
        for v in verts:
            v.co += noise.noise_vector(v.co * scale + Vector((seed, seed * 1.7, -seed))) * amp

    def solidify(self, verts, t):
        faces = list({f for v in verts for f in v.link_faces})
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)
        bmesh.ops.solidify(self.bm, geom=faces, thickness=t)

    def build(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.transform(Matrix.Scale(CM, 4))
        me = bpy.data.meshes.new("SM_" + self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(mat(m))
        ob = bpy.data.objects.new("SM_" + self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def rot(p=0, y=0, r=0):
    """Pitch about -Y (nose up), yaw about Z, roll about X, in Blender axes."""
    return Matrix.Rotation(math.radians(y), 4, 'Z') @ Matrix.Rotation(math.radians(-p), 4, 'Y') @ Matrix.Rotation(math.radians(r), 4, 'X')


PARTS = {}


def part(fn):
    PARTS[fn.__name__] = fn
    return fn


# --------------------------------------------------------------------------- shared body helpers
def limb(p, m, L, r0, r1, bulge=.12, seg=14):
    p.loft([(3, r0 * .75, r0 * .75), (0, r0, r0), (-L * .35, r0 * (1 + bulge * .4), r0 * (1 + bulge * .4)),
            (-L * .8, r1 * 1.04, r1 * 1.04), (-L - 1, r1, r1), (-L - 3, r1 * .7, r1 * .7)], m, seg)


def face(p, skin, side_eye="Eye", brow="Copper", old=False):
    """Skull, jaw, nose, eyes. The head joint is at the base of the neck."""
    p.loft([(-3, 5.4, 5.6), (4, 4.9, 5.1), (8, 5.1, 5.3)], skin, 14)
    p.loft([(6.2, 3.0, 3.2, 4.2, 0), (7.6, 5.6, 5.0, 2.6, 0), (10, 7.6, 6.5, 1.2, 0), (13.5, 8.9, 7.5, .3, 0), (17.5, 9.5, 8.0, -.2, 0),
            (21.5, 9.4, 8.0, -.6, 0), (25, 8.1, 7.0, -1, 0), (27.6, 5.4, 4.8, -1.2, 0), (28.8, 1.8, 1.6, -1.3, 0)], skin, 22)
    p.loft([(12.8, 1.5, 1.7, 9.0, 0), (14.2, 1.9, 1.5, 9.4, 0), (17.5, 1.0, .9, 9.0, 0), (19.6, .5, .6, 8.7, 0)], skin, 10)
    p.ball((8.0, 0, 9.9), (1.5, 2.6, .55), "Copper" if not old else "SkinOld", 10)
    for s in (-1, 1):
        p.ball((7.7, s * 3.3, 17.5), (1.75, 1.75, 1.15), "EyeWhite", 12)
        p.ball((8.75, s * 3.25, 17.5), (.85, .95, .95), side_eye, 10)
        p.tube([(8.9, s * 1.5, 19.6), (8.8, s * 3.6, 20.4), (7.4, s * 5.7, 19.7)], [.42, .55, .3], brow, 6)
        p.ball((-.4, s * 7.9, 16.6), (1.9, .9, 2.6), skin, 10)


# --------------------------------------------------------------------------- hero: Maren Quill
@part
def Hero_Head(p):
    face(p, "Skin")
    # swept fringe and a crown of overlapping locks, then one long braid down the back
    p.loft([(15, 9.7, 8.9, -2.6, 0), (19, 10.4, 9.3, -2.0, 0), (23, 10.2, 9.1, -1.6, 0), (26.5, 8.6, 7.8, -1.6, 0), (29.4, 5.4, 5, -1.7, 0), (30.8, 1.6, 1.6, -1.8, 0)],
           "Copper", 24, arc=(48, 312), wave=lambda a, t: 1 + .035 * math.sin(a * 9 + t * 3))
    for i, (y, z, dz) in enumerate(((5.5, 26.5, -9), (3.2, 28.6, -7), (.4, 29.6, -5.4), (-2.6, 29.0, -4.6))):
        p.tube([(-1, y * .5 - 1, 30.2), (6.2, y * .8, z - .5), (9.3, y * 1.12 + 1.6, z + dz * .52), (8.6, y * 1.2 + 3.0, z + dz)], [2.6, 2.7, 1.7, .3], "Copper", 9)
    for s in (-1, 1):
        p.tube([(4.5, s * 6.8, 24), (4.2, s * 8.6, 18), (3.2, s * 8.9, 11), (3.8, s * 8.0, 6)], [2.0, 1.7, 1.2, .3], "Copper", 8)
    for i in range(9):
        t = i / 8
        for s in (-1, 1):
            p.ball((-9.5 - 5.5 * math.sin(t * 2.2), s * 1.3 * (1 - t * .3), 18 - i * 4.0), (2.5 - t * .9, 2.2 - t * .7, 3.0 - t * .6), "Copper", 9, rot(25 * s, 0, 28 * s))
    p.ring((-13.4, 0, -16.5), 1.7, .7, "Brass", seg=14)
    p.gem((-13.0, 0, -21), 1.7, 6, "GlowTeal", 5, rot(180))
    p.gem((2.2, -8.9, 12.6), .8, 3.6, "GlowTeal", 5, rot(180))
    # high split collar
    v = p.loft([(-4, 9.2, 9.6), (2, 9.2, 9.8), (8, 10.2, 11.2)], "CoatLight", 26, arc=(42, 318), caps=(0, 0))
    p.solidify(v, .9)


@part
def Hero_Chest(p):
    p.loft([(-6, 9.4, 13.0), (4, 9.2, 12.6), (14, 10.4, 14.4), (26, 11.6, 16.8), (36, 11.0, 17.8), (42, 9.0, 16.4), (47, 6.4, 9.0), (50, 5.4, 6.0)], "CoatTeal", 26, power=2.25)
    p.loft([(-5, 3.0, 4.4, 7.4, 0), (6, 3.2, 4.6, 7.6, 0), (16, 3.4, 5.0, 8.5, 0), (28, 3.6, 5.8, 9.5, 0), (38, 3.2, 6.6, 8.9, 0), (44, 2.6, 5.6, 6.6, 0), (47, 1.8, 4.6, 5.0, 0)], "Linen", 14)
    # diagonal lapel with constellation studs
    p.tube([(9.6, 7.6, 43), (12.7, 5.8, 30), (11.9, 1.5, 16), (10.4, -4.6, 2), (9.8, -7.6, -6)], [1.4, 1.7, 1.6, 1.5, 1.2], "CoatLight", 8)
    for x, y, z in ((13.8, 5.6, 31), (13.6, 3.5, 24), (12.9, .7, 15.5), (11.9, -3.0, 6.5)):
        p.ball((x, y, z), 1.0, "GlowTeal", 8)
    # brass astrolabe pauldron on her left shoulder (Blender +Y is the character's left)
    for R, t, a in ((9.4, 1.0, (18, 0, -38)), (7.2, .7, (48, 30, -20)), (5.0, .6, (-20, 60, 0))):
        p.ring((0, 19.5, 43), R, t, "Brass", rot(*a), 34)
    p.loft([(0, 8.0, 8.0), (3.4, 6.8, 6.8), (5.8, 3.8, 3.8), (6.6, .8, .8)], "Brass", 20, xf=Matrix.Translation((0, 19.5, 41.5)) @ rot(0, 0, -28))
    p.gem((0, 22.4, 47), 2.3, 7, "GlowTeal", 6, rot(0, 0, -28))
    p.loft([(0, 5.6, 5.6), (3.0, 4.6, 4.6), (4.4, 1.4, 1.4)], "CoatLight", 16, xf=Matrix.Translation((0, -18.6, 43)) @ rot(0, 0, 28))
    # chart tube slung across the back
    p.tube([(-12.5, -15, 6), (-14.5, 13, 42)], 2.9, "Leather", 12)
    for a in (.1, .9):
        q = Vector((-12.5, -15, 6)).lerp(Vector((-14.5, 13, 42)), a)
        p.ball(q, 3.5, "Brass", 12)


@part
def Hero_Pelvis(p):
    p.loft([(-9, 8.6, 11.8), (-3, 10.0, 14.0), (5, 10.0, 13.6), (10, 9.6, 13.0)], "CoatTeal", 24, power=2.2)
    p.loft([(3, 10.7, 14.3), (8.2, 10.5, 14.0)], "Leather", 26, power=2.2)
    p.ring((11.1, 0, 5.6), 2.8, .7, "Brass", rot(90), 20)
    p.gem((11.4, 0, 5.6), 1.4, 2.2, "GlowTeal", 6, rot(90), .5)
    p.box((2, -15.0, 2), (7, 4, 8), "Leather", bevel=.9)
    # front coat panels: long on her left, short on her right
    for a0, a1, L in ((14, 74, 52), (286, 336, 26)):
        v = p.loft([(4, 10.8, 14.4), (-12, 13.0, 17.2), (-L, 17.5, 22.5)], "CoatTeal", 9, arc=(a0, a1), caps=(0, 0))
        p.solidify(v, .9)
        v = p.loft([(-L + 1, 17.8, 22.8), (-L - 1.6, 18.1, 23.2)], "CoatLight", 9, arc=(a0, a1), caps=(0, 0))
        p.solidify(v, 1.3)


@part
def Hero_Tail(p):
    pleat = lambda a, t: 1 + .06 * t * math.sin(a * 10)
    v = p.loft([(4, 4.5, 14.4, 2, 0), (-14, 8, 18.0, -1, 0), (-38, 12.5, 23.5, -4, 0), (-66, 17, 28.5, -7, 0)], "CoatTeal", 26, arc=(84, 276), caps=(0, 0), wave=pleat)
    p.solidify(v, 1.0)
    v = p.loft([(-64, 17.0, 28.4, -7, 0), (-68, 17.6, 29.2, -7.2, 0)], "CoatLight", 26, arc=(84, 276), caps=(0, 0), wave=lambda a, t: 1 + .06 * math.sin(a * 10))
    p.solidify(v, 1.4)
    stars = [(118, -16), (140, -30), (168, -24), (196, -40), (222, -33), (246, -50)]
    pts = []
    for a, z in stars:
        t = (4 - z) / 70
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        k = 1.07 + .06 * t  # sit just proud of the pleats
        pts.append(((4.6 + 12.8 * t) * c * k + 2 - 9 * t - .8, (14.4 + 14.6 * t) * s * k, z))
    p.tube(pts, .42, "Brass", 5)
    for q in pts:
        p.ball(q, 1.05, "GlowTeal", 8)


@part
def Hero_ArmU(p):
    p.ball((0, 0, 0), (6.0, 6.0, 5.6), "CoatTeal", 16)
    limb(p, "CoatTeal", 28, 5.5, 4.5)


@part
def Hero_ArmL(p):
    p.loft([(3, 3.8, 3.8), (0, 4.8, 4.8), (-9, 5.0, 5.0), (-17, 5.9, 5.9), (-19, 6.2, 6.2)], "CoatTeal", 16)
    p.loft([(-17.5, 6.4, 6.4), (-20.6, 6.6, 6.6)], "CoatLight", 18)
    p.loft([(-16, 3.4, 3.4), (-25, 2.9, 2.7)], "Skin", 12)
    p.ring((0, 0, -22.6), 3.5, .8, "Brass", seg=18)
    hand(p, "Skin", "GlowTeal")


def hand(p, skin, tip=None, claw=0):
    p.loft([(-24, 2.6, 2.2), (-27.5, 3.9, 2.0), (-31, 3.9, 1.8), (-32.5, 3.2, 1.4)], skin, 12)
    for i, y in enumerate((-2.7, -.9, .9, 2.7)):
        L = (6.4, 7.6, 7.2, 5.6)[i] + claw
        p.tube([(y, 0, -31.4), (y * 1.08 + .1, .5, -31.4 - L * .55), (y * 1.1, 1.5, -31.4 - L)], [.95, .85, .3 if claw else .6], skin, 7)
        if tip:
            p.ball((y * 1.1, 1.5, -31.4 - L), .8, tip, 7)
    p.tube([(3.2, .3, -26.5), (5.3, 1.2, -29.5), (5.6, 1.9, -32.4)], [1.1, 1.0, .5], skin, 7)


@part
def Hero_LegU(p):
    p.ball((0, 0, 0), (7.4, 6.9, 6.6), "Leather", 16)
    limb(p, "Leather", 42, 7.2, 5.3, .06)


@part
def Hero_LegL(p):
    p.loft([(4, 4.4, 4.4), (0, 5.4, 5.3), (-10, 5.9, 5.4, -.8, 0), (-24, 4.7, 4.4, -.3, 0), (-38, 4.2, 4.0), (-44, 4.7, 4.4)], "Leather", 16)
    p.loft([(1, 5.9, 5.8), (-3, 6.3, 6.1)], "CoatLight", 16)
    p.loft([(-20, 5.4, 5.1), (-22.6, 5.3, 5.0)], "Brass", 16)
    p.loft([(-49, 11.4, 4.7, 4.4, 0), (-46.5, 11.2, 4.7, 4.2, 0), (-43.5, 7.6, 4.5, 1.8, 0), (-39, 4.6, 4.2)], "Leather", 18, power=2.3)
    p.loft([(-50, 11.9, 5.1, 4.4, 0), (-48.4, 11.9, 5.1, 4.4, 0)], "StoneDark", 18, power=2.3)


# --------------------------------------------------------------------------- mentor: Archivist Tobren Hale
@part
def Sage_Head(p):
    face(p, "SkinOld", brow="White", old=True)
    for i, y in enumerate((-4.2, -2.1, 0, 2.1, 4.2)):  # braided beard, tapering to a brass ring
        p.tube([(7.0, y, 9.4), (8.6, y * .9, 4), (8.4, y * .55, -6), (7.8, y * .2, -17)], [1.7, 2.0, 1.6, .7], "White", 8)
    p.ring((7.8, 0, -15), 1.6, .6, "Brass", seg=14)
    v = p.loft([(12, 10.6, 9.6, -1.2, 0), (20, 11.0, 9.8, -1.4, 0), (24, 10.6, 9.4, -1.6, 0)], "White", 20, arc=(70, 290), caps=(0, 0), wave=lambda a, t: 1 + .04 * math.sin(a * 11))
    p.solidify(v, 1.6)
    # tall folded-paper archivist's cap
    p.loft([(22.5, 10.8, 9.6, -1.2, 0), (25.5, 11.0, 9.8, -1.2, 0)], "InkTrim", 8, smooth=False)
    p.loft([(25.5, 10.0, 8.8, -1.2, 0), (34, 8.4, 8.2, -2, 0), (43, 9.4, 4.0, -4, 0)], "Ink", 8, smooth=False)
    p.gem((9.6, 0, 25), 1.6, 5, "GlowPale", 6)


@part
def Sage_Chest(p):
    p.loft([(-6, 10.0, 13.5), (14, 9.8, 14.0), (30, 10.2, 16.5), (40, 9.2, 16.8), (46, 6.4, 9.4), (50, 5.6, 6.2)], "Ink", 24)
    v = p.loft([(30, 14, 22), (40, 12, 21), (47, 8, 11)], "InkTrim", 28, caps=(0, 0), wave=lambda a, t: 1 + .035 * (1 - t) * math.sin(a * 14))
    p.solidify(v, 1.0)
    p.tube([(11.6, 0, 44), (12.6, 0, 20), (11.4, 0, -6)], [1.2, 1.2, 1.2], "InkTrim", 6)
    # loose pages orbiting the shoulders
    rnd = random.Random(4)
    for i in range(11):
        a = i / 11 * 2 * math.pi
        p.box((math.cos(a) * 27, math.sin(a) * 31, 36 + 5 * math.sin(a * 3)), (.35, 7.5, 10), "Paper",
              rot(rnd.uniform(-25, 25), math.degrees(a) + rnd.uniform(-20, 20), rnd.uniform(-30, 30)))


@part
def Sage_Pelvis(p):
    fold = lambda a, t: 1 + .07 * t * math.sin(a * 13)
    p.loft([(10, 9.8, 13.2), (3, 10.6, 14.4), (-20, 14, 18.5), (-55, 19, 23.5), (-92, 24, 28)], "Ink", 52, wave=fold, caps=(1, 1))
    p.loft([(-84, 23.2, 27.4), (-93, 24.6, 28.6)], "InkTrim", 52, wave=lambda a, t: 1 + .07 * math.sin(a * 13))
    p.loft([(2, 11.4, 15.2), (7, 11.0, 14.8)], "Leather", 24)
    for i, a in enumerate((-40, 25, 60)):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        p.box((13 * c, 17 * s, -4), (4, 7, 9), ("Leather", "Brass", "Leather")[i], rot(0, a), .6)


@part
def Sage_Tail(p):
    p.ball((0, 0, 0), 1.0, "Ink", 6)


@part
def Sage_ArmU(p):
    p.ball((0, 0, 0), (6, 6, 5.6), "Ink", 14)
    limb(p, "Ink", 28, 5.4, 5.6)


@part
def Sage_ArmL(p):
    v = p.loft([(2, 5.4, 5.4), (-8, 6.4, 6.4), (-22, 9.6, 8.6, -1.4, 0)], "Ink", 20, caps=(0, 0))
    p.solidify(v, .8)
    v = p.loft([(-20.5, 9.6, 8.6, -1.3, 0), (-23.4, 10.2, 9.1, -1.5, 0)], "InkTrim", 20, caps=(0, 0))
    p.solidify(v, 1.1)
    p.loft([(-10, 3.0, 3.0), (-25, 2.7, 2.5)], "SkinOld", 10)
    hand(p, "SkinOld")


# --------------------------------------------------------------------------- Shadow Acolyte
@part
def Acolyte_Head(p):
    v = p.loft([(-6, 11, 13, -1, 0), (4, 10.5, 11.5, -1, 0), (14, 11.8, 11.0, -1.5, 0), (24, 11.2, 10, -3, 0), (32, 7.5, 6.6, -6.5, 0), (40, 2.4, 2.2, -12, 0), (44, .4, .4, -16, 0)],
               "ShadowMid", 24, arc=(38, 322), caps=(0, 0))
    p.solidify(v, 1.2)
    p.ball((-1, 0, 14), (8.4, 8.2, 11), "Shadow", 16)
    # split bone mask: three vertical shards with light leaking between them
    for y, w, zt, zb, r in ((-4.4, 3.4, 23, 4, 8), (0, 3.2, 27, 1, 0), (4.4, 3.4, 23, 4, -8)):
        p.loft([(zb, .5, .4, 8.6, y * .6), (zb + 6, 1.1, w * .5, 9.4, y), (zt - 6, 1.1, w * .56, 9.2, y), (zt, .4, .5, 7.4, y * .8)], "Bone", 8, smooth=False)
    for s in (-1, 1):
        p.gem((9.9, s * 2.2, 14.2), 1.0, 6.4, "GlowViolet", 4, None, .5)


@part
def Acolyte_Chest(p):
    p.loft([(-6, 7.4, 10), (8, 7.8, 10.6), (24, 9.6, 15), (36, 9.6, 18), (42, 8.0, 16), (48, 5, 7)], "Shadow", 20)
    v = p.loft([(22, 13.0, 19.5), (34, 12.4, 21.5), (44, 9.4, 15)], "ShadowMid", 11, caps=(0, 0), smooth=False)
    p.solidify(v, 1.1)
    p.gem((9.6, 0, 22), 2.8, 13, "GlowViolet", 5)
    for s in (-1, 1):
        for i in range(3):
            p.gem((-2 - i * 3, s * (17 + i * 2.4), 40 + i * 2), 2.4 - i * .4, 17 - i * 3, "Obsidian", 5, rot(24 + i * 9, 0, s * -(34 + i * 12)), .15)


@part
def Acolyte_Pelvis(p):
    rag = lambda a, t: 1 + .10 * t * math.sin(a * 7) + .06 * t * math.sin(a * 17 + 1)
    v = p.loft([(10, 7.8, 10.6), (2, 9, 12), (-18, 13, 16), (-44, 15.5, 18.5), (-66, 12, 14)], "Shadow", 42, wave=rag, caps=(1, 1))
    for i in range(9):  # torn hem, ending well above the ground
        a = i / 9 * 2 * math.pi
        L = 16 + 9 * math.sin(i * 2.7)
        c, s = math.cos(a), math.sin(a)
        p.tube([(11.5 * c, 13.5 * s, -62), (11 * c, 12.5 * s, -66 - L * .6), (7.5 * c, 8.5 * s, -68 - L)], [3.4, 2.2, .2], "ShadowMid" if i % 3 == 0 else "Shadow", 6)
    p.ring((0, 0, 4), 12.4, 1.0, "Bone", rot(6, 0, 4), 24, flat=1.4)


@part
def Acolyte_Tail(p):
    for s, L in ((-1, 50), (0, 62), (1, 46)):
        p.tube([(-3, s * 6, 4), (-11, s * 9, -18), (-17, s * 11, -L * .75), (-26, s * 12, -L)], [3.4, 3.8, 2.6, .2], "ShadowMid", 7)


@part
def Acolyte_ArmU(p):
    p.ball((0, 0, 0), (4.6, 4.6, 4.8), "Shadow", 12)
    limb(p, "Shadow", 28, 4.2, 3.2)


@part
def Acolyte_ArmL(p):
    v = p.loft([(2, 3.9, 3.9), (-10, 4.8, 4.8), (-20, 7.8, 7.0, -1.4, 0)], "ShadowMid", 11, caps=(0, 0), smooth=False)
    p.solidify(v, .8)
    p.loft([(-8, 2.4, 2.4), (-25, 2.2, 2.0)], "Bone", 9)
    hand(p, "Bone", None, 4.5)


# --------------------------------------------------------------------------- boss: the Dread Archon
@part
def Archon_Head(p):
    p.loft([(-4, 5, 6), (8, 5, 5.4)], "Shadow", 12)
    # no face: a cracked obsidian monolith split by a vertical slit of light
    for s in (-1, 1):
        p.loft([(3, 1.6, .7, 3.5, s * 2.2), (10, 6.6, 3.2, 1.6, s * 4.5), (22, 7.6, 3.7, 0, s * 5.0), (33, 5.8, 2.8, -2, s * 4.6), (42, .7, .7, -4.5, s * 5.6)], "Obsidian", 6, smooth=False)
    p.loft([(4, 1.4, .5, 3, 0), (22, 5.4, 1.1, 1, 0), (38, .9, .4, -3, 0)], "GlowViolet", 6, smooth=False)
    for i in range(9):  # broken crown floating behind the head
        a = math.radians(-112 + i * 28)
        L = 13 + 9 * math.cos(a) ** 2 + (5 if i % 2 == 0 else 0)
        p.gem((-9, math.sin(a) * 21, 23 + math.cos(a) * 21), 2.6, L, "Bone" if i % 2 == 0 else "Obsidian", 5, rot(0, 0, -math.degrees(a)), .25)
    p.ring((-9, 0, 23), 16.5, .7, "GlowViolet", rot(90), 40)


@part
def Archon_Chest(p):
    p.loft([(-6, 7.6, 9.4), (8, 8.0, 10.4), (24, 12, 18), (36, 12.6, 22), (43, 9.4, 18), (49, 5, 7)], "Shadow", 18, smooth=False)
    # ribs of bone plate wrapped around an open rift
    for i, z in enumerate((2, 9, 16, 23)):
        for s in (-1, 1):
            w = 9.6 + i * 2.3
            p.tube([(-7, s * w * .8, z + 5), (2, s * (w + 1.8), z + 3), (10 + i * .6, s * w * .62, z), (12.2 + i * .7, s * 3.0, z - 2)], [1.5, 1.9, 1.6, .5], "Bone", 7)
    p.gem((9, 0, 12), 3.8, 28, "GlowViolet", 6, None, .45)
    for s in (-1, 1):  # layered shoulder blades
        for i in range(4):
            p.loft([(0, 7.5 - i, 1.6), (12, 6 - i * .7, 1.3), (25 - i * 3, .4, .3)], "Obsidian" if i % 2 else "ShadowMid", 6, smooth=False,
                   xf=Matrix.Translation((-1 - i * 1.6, s * (17 + i * 2.4), 37 + i * 2.8)) @ rot(6 + i * 5, 0, s * -(82 - i * 17)))


@part
def Archon_Pelvis(p):
    rag = lambda a, t: 1 + .09 * t * math.sin(a * 9) + .05 * t * math.sin(a * 21)
    p.loft([(10, 8.2, 9.8), (2, 9.6, 12), (-20, 15, 19), (-52, 22, 27), (-78, 21, 26)], "Shadow", 54, wave=rag)
    for i in range(12):
        a = (i + .5) / 12 * 2 * math.pi
        c, s = math.cos(a), math.sin(a)
        L = 58 + 14 * math.sin(i * 1.9)
        p.loft([(0, 1.0, 5.2), (-L * .5, 1.2, 5.8), (-L, .3, .5)], "Obsidian" if i % 2 else "ShadowMid", 6, smooth=False,
               xf=Matrix.Translation((10.5 * c, 13 * s, 4)) @ rot(0, math.degrees(a)) @ rot(17))
    p.ring((0, 0, 5), 13.2, 1.5, "Bone", rot(4), 28, flat=1.5)
    p.gem((13, 0, 5), 2.6, 9, "GlowViolet", 5)


@part
def Archon_Tail(p):
    for s in (-2, -1, 0, 1, 2):
        L = 92 - abs(s) * 13
        p.tube([(-6, s * 5, 6), (-18, s * 9, -22), (-29, s * 13, -L * .72), (-46, s * 16, -L)], [3.8, 4.6, 3.0, .2], "ShadowMid" if s % 2 else "Shadow", 7)


@part
def Archon_ArmU(p):
    p.loft([(4, 4, 4), (0, 6.2, 6.2), (-14, 5.4, 5.4), (-29, 4.0, 4.0)], "Shadow", 9, smooth=False)
    p.loft([(-5, 6.9, 6.9), (-9, 6.9, 6.9)], "Bone", 9, smooth=False)


@part
def Archon_ArmL(p):
    p.loft([(3, 3.6, 3.6), (0, 4.9, 4.9), (-12, 6.8, 6.4), (-23, 4.8, 4.4)], "Obsidian", 7, smooth=False)
    for i in range(3):
        p.gem((-5, 0, -4 - i * 6), 1.9, 15 - i * 3, "Bone", 5, rot(118), .15)
    p.ring((0, 0, -20), 5.6, .8, "GlowViolet", seg=20)
    hand(p, "Bone", "GlowViolet", 7)


# --------------------------------------------------------------------------- props
@part
def Tome(p):
    for s in (-1, 1):  # open book, spine along X
        p.box((0, s * 13.5, -.6 + 2.4), (36, 27, 1.8), "Leather", rot(0, 0, s * 11), .5)
        for i in range(4):
            p.box((0, s * (12.6 - i * .3), 4.2 + i * 1.1), (33 - i * .5, 24 - i * .8, 1.0), "Paper", rot(0, 0, s * (11 - i * 2.2)))
        for x in (-16, 16):
            p.box((x, s * 25, 4.6), (6, 6, 2.6), "Brass", rot(0, 0, s * 11), .4)
        for i in range(5):
            p.box((-10 + i * 5, s * 12.5, 8.6), (1.0, 14 - (i % 3) * 3, .3), "GlowGold", rot(0, 0, s * 4))
    p.tube([(-19, 0, 0), (19, 0, 0)], 2.3, "Brass", 10)
    p.gem((0, 0, 24), 4.4, 15, "GlowGold", 6, None, .5)
    p.ring((0, 0, 24), 9.5, .7, "Brass", rot(24, 0, 14), 32)


@part
def Pedestal(p):
    p.loft([(0, 46, 46), (10, 46, 46), (12, 42, 42), (18, 42, 42)], "StoneDark", 8, smooth=False)
    p.loft([(18, 26, 26), (30, 21, 21), (70, 19, 19), (84, 27, 27)], "Stone", 8, smooth=False)
    p.loft([(84, 34, 34), (92, 36, 36), (96, 33, 33)], "StoneLight", 8, smooth=False)
    p.ring((0, 0, 50), 21.5, 1.4, "GlowGold", seg=8, tseg=4)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 8
        p.gem((math.cos(a) * 40, math.sin(a) * 40, 18), 3.6, 24, "GlowGold", 5, None, .1)


def pillar(p, h, broken):
    p.box((0, 0, 14), (104, 104, 28), "StoneDark", None, 4)
    p.loft([(28, 46, 46), (42, 44, 44), (50, 37, 37)], "Stone", 24)
    flute = lambda a, t: 1 - .055 * abs(math.sin(a * 8))
    n = 12
    v = p.loft([(50 + (h - 50) * i / n, 34 - 3 * i / n, 34 - 3 * i / n) for i in range(n + 1)], "StoneLight", 64, wave=flute, smooth=False)
    if broken:
        for q in v:
            if q.co.z > h - 1:
                q.co.z += 46 * noise.noise(q.co * .05) + q.co.x * .7
        rnd = random.Random(3)
        for i in range(5):
            r = 9 + rnd.random() * 14
            w = p.ball((rnd.uniform(-90, 90), rnd.uniform(60, 100) * rnd.choice((-1, 1)), r * .5), r, "StoneLight", 7)
            p.rough(w, 7, .06, i)
    else:
        p.loft([(h, 37, 37), (h + 14, 46, 46), (h + 22, 46, 46)], "Stone", 24)
        p.box((0, 0, h + 34), (108, 108, 24), "StoneDark", None, 4)
        p.gem((0, 0, h + 66), 14, 56, "GlowPale", 6, None, .35)
    p.ring((0, 0, 150), 35.5, 2.0, "GlowPale", seg=40, tseg=4)


@part
def Pillar(p):
    pillar(p, 430, False)


@part
def PillarBroken(p):
    pillar(p, 260, True)


@part
def Statue(p):
    """A sentinel star-reader holding up an orrery."""
    p.loft([(0, 86, 86), (24, 86, 86), (30, 76, 76), (58, 72, 72)], "StoneDark", 8, smooth=False)
    fold = lambda a, t: 1 + .06 * (1 - t) * math.sin(a * 12)
    p.loft([(58, 50, 56), (110, 42, 47), (180, 33, 38), (235, 28, 36), (285, 27, 44), (318, 22, 44), (334, 13, 18), (350, 9, 10)], "Stone", 60, wave=fold)
    p.loft([(340, 9, 9, 4, 0), (352, 15, 13.5, 2, 0), (372, 17, 15, 0, 0), (390, 14, 12.5, -2, 0), (398, 4, 4, -2, 0)], "StoneLight", 18)
    v = p.loft([(322, 26, 28, -4, 0), (350, 23, 21, -3, 0), (378, 22, 19, -4, 0), (400, 14, 12, -8, 0), (412, 2, 2, -13, 0)], "Stone", 22, arc=(44, 316), caps=(0, 0))
    p.solidify(v, 3)
    for s in (-1, 1):
        p.tube([(0, s * 40, 306), (26, s * 47, 262), (56, s * 27, 296), (62, s * 15, 318)], [15, 13, 10, 7], "Stone", 12)
    p.ball((66, 0, 334), 11, "GlowTeal", 16)
    for R, a in ((24, (15, 0, 0)), (31, (60, 40, 0)), (38, (-35, 80, 20))):
        p.ring((66, 0, 334), R, 1.7, "Brass", rot(*a), 40)
    for i in range(7):
        a = i / 7 * 2 * math.pi
        w = p.ball((80 * math.cos(a), 80 * math.sin(a), 28), (13, 13, 5), "Moss", 8)
        p.rough(w, 5, .08, i)


@part
def Lantern(p):
    p.loft([(0, 22, 22), (8, 22, 22), (12, 10, 10)], "StoneDark", 8, smooth=False)
    p.tube([(0, 0, 10), (0, 0, 120), (0, 6, 160), (0, 24, 178), (0, 42, 168)], [4.2, 3.4, 3, 2.6, 1.8], "Brass", 10)
    p.tube([(0, 42, 168), (0, 42, 156)], .8, "Brass", 6)
    p.loft([(150, 3, 3, 0, 42), (156, 11, 11, 0, 42), (158, 3, 3, 0, 42)], "Brass", 6, smooth=False)
    p.gem((0, 42, 134), 8.5, 34, "GlowPale", 6, None, .5)
    for i in range(3):
        a = i / 3 * 2 * math.pi
        p.tube([(10 * math.cos(a), 42 + 10 * math.sin(a), 151), (12 * math.cos(a), 42 + 12 * math.sin(a), 134), (0, 42, 112)], .9, "Brass", 6)


@part
def Crystal(p):
    rnd = random.Random(9)
    for i in range(9):
        a, d = rnd.uniform(0, 6.28), rnd.uniform(0, 34)
        h = 190 - d * 3.2 + rnd.uniform(-20, 20)
        p.gem((d * math.cos(a), d * math.sin(a), 6), 20 - d * .28, h, "GlowPale" if i == 4 else ("InkTrim" if i % 2 else "StoneLight"), 6,
              rot(rnd.uniform(-16, 16) - d * .3 * math.cos(a), 0, d * .3 * math.sin(a)), .12)


@part
def Arch(p):
    pts, n = [], 26
    for i in range(n + 1):  # pointed arch spanning Y
        t = i / n * 2 - 1
        y = 240 * (1 if t > 0 else -1) * min(1, abs(t) * 1.5) ** .72 if abs(t) < .667 else 240 * (1 if t > 0 else -1)
        z = 300 + 230 * (1 - min(1, abs(t) * 1.5) ** 1.5) if abs(t) < .667 else 300 * (1 - abs(t)) * 3
        pts.append((0, y, z))
    p.tube(pts, [30 + 8 * abs(i / n * 2 - 1) for i in range(n + 1)], "Stone", 6, smooth=False)
    p.tube([(q[0] + 27, q[1], q[2]) for q in pts], 4, "GlowPale", 6)
    p.tube([(q[0] - 27, q[1], q[2]) for q in pts], 4, "GlowPale", 6)
    for s in (-1, 1):
        p.box((0, s * 240, 26), (124, 124, 52), "StoneDark", None, 5)
        p.box((0, s * 240, 300), (88, 88, 20), "StoneLight", None, 4)
    p.gem((0, 0, 575), 20, 110, "GlowPale", 6, None, .4)


@part
def RiftArch(p):
    """A cracked doorway of standing slabs around a wound in the sky."""
    rnd = random.Random(21)
    for i in range(13):
        a = math.radians(-125 + i * 250 / 12)
        c = Vector((rnd.uniform(-14, 14), math.sin(a) * 250, 285 + math.cos(a) * 270))
        v = p.box(c, (76, 88, 128), "StoneDark" if i % 3 else "Obsidian", rot(rnd.uniform(-9, 9), rnd.uniform(-12, 12), -math.degrees(a) + 90 + rnd.uniform(-8, 8)), 5)
    for k, (R, m, x) in enumerate(((.84, "GlowViolet", 0), (.77, "Shadow", 9), (.77, "Shadow", -9))):
        p.loft([(-3, 198 * R, 228 * R), (3, 198 * R, 228 * R)], m, 48, xf=Matrix.Translation((x, 0, 288)) @ rot(90), wave=lambda a, t: 1 + .05 * math.sin(a * 9) + .03 * math.sin(a * 23))
    for i in range(8):
        a = i / 8 * 6.28
        p.gem((14, math.sin(a) * 110, 288 + math.cos(a) * 100), 6, 44, "GlowViolet", 4, rot(0, 0, -math.degrees(a)), .4)


@part
def ArenaDial(p):
    """Inlaid floor dial: concentric rings, hour marks and an eight-point star."""
    for R, w, m in ((1180, 14, "Brass"), (1120, 5, "GlowPale"), (820, 9, "Brass"), (470, 12, "Brass"), (430, 4, "GlowPale")):
        p.ring((0, 0, 0), R, w, m, seg=96, tseg=4, flat=.18)
    for i in range(24):
        a = i / 24 * 360
        L = 170 if i % 3 == 0 else 80
        p.box(Vector((1100 - L / 2 - 20, 0, 0)), (L, 16 if i % 3 == 0 else 8, 4), "Brass" if i % 3 else "GlowPale")
        vs = self_last(p, 8)
        bmesh.ops.transform(p.bm, matrix=rot(0, a), verts=vs)
    for i in range(8):
        L, w = (790, 74) if i % 2 == 0 else (560, 52)
        a = math.radians(i * 45)
        d, n = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        for s, m in ((1, "StoneLight"), (-1, "StoneDark")):
            vs = [p.bm.verts.new(q) for q in (Vector((0, 0, 2)), d * L + Vector((0, 0, 2)), d * w * 2.2 + n * s * w + Vector((0, 0, 2)))]
            p._finish(vs, [p.bm.faces.new(vs)], m, False, None)


def self_last(p, n):
    p.bm.verts.ensure_lookup_table()
    return p.bm.verts[-n:]


@part
def SkyStep(p):
    p.loft([(-14, 58, 58), (-6, 82, 82), (0, 86, 86)], "Brass", 6, smooth=False)
    p.loft([(0, 80, 80), (.8, 78, 78)], "StoneLight", 6, smooth=False)
    p.ring((0, 0, 1.4), 66, 2.4, "GlowGold", seg=6, tseg=4)
    p.ring((0, 0, 1.4), 34, 2.0, "GlowGold", seg=24, tseg=4)
    for i in range(6):
        a = i / 6 * 360
        p.box((50, 0, 1.4), (26, 3, 1.4), "GlowGold")
        bmesh.ops.transform(p.bm, matrix=rot(0, a), verts=self_last(p, 8))
    p.gem((0, 0, -16), 12, 34, "GlowGold", 6, rot(180), .1)


def blade(p, L, w, glow="GlowTeal"):
    """A crescent of starglass along +X."""
    n = 14
    top, bot, mid = [], [], []
    for i in range(n + 1):
        t = i / n
        c = math.sin(t * math.pi * .62) * L * .16
        h = w * (math.sin(min(1, t * 2.4) * math.pi / 2)) * (1 - t ** 2.6) + .15
        x = 6 + L * t
        top.append((x, 0, c + h)); bot.append((x, 0, c - h * .55)); mid.append((x, h * .22, c + h * .12))
    P = lambda pts: [p.bm.verts.new(q) for q in pts]
    T, B, M1, M2 = P(top), P(bot), P(mid), P([(x, -y, z) for x, y, z in mid])
    faces = []
    for i in range(n):
        for A, C in ((T, M1), (M1, B), (B, M2), (M2, T)):
            faces.append(p.bm.faces.new((A[i], A[i + 1], C[i + 1], C[i])))
    p._finish([], faces, glow, False, None)


@part
def WristBlade(p):
    blade(p, 78, 6.5)
    p.ring((3, 0, 0), 6.4, 1.1, "Brass", rot(90), 22)
    for s in (-1, 1):
        p.gem((8, 0, s * 9), 1.6, 9, "GlowPale", 4, rot(0 if s > 0 else 180), .3)


@part
def Greatblade(p):
    blade(p, 205, 17)
    p.tube([(-46, 0, 0), (6, 0, 0)], 2.5, "Leather", 10)
    p.ball((-49, 0, 0), 4.4, "Brass", 12)
    for s in (-1, 1):
        p.tube([(4, 0, 0), (14, 0, s * 17), (34, 0, s * 27)], [3.4, 2.6, .6], "Brass", 8)
    p.ring((8, 0, 0), 12, 1.3, "Brass", rot(90), 30)


@part
def WardPetal(p):
    """One of the six glass petals of a Halo Ward; the game fans six of them around each forearm."""
    v = [(0, 14, 0), (0, 34, -13), (0, 62, 0), (0, 34, 13)]
    f = [p.bm.verts.new((1.1, y, z)) for _, y, z in v] + [p.bm.verts.new((-1.1, y, z)) for _, y, z in v]
    q = [p.bm.faces.new(f[:4]), p.bm.faces.new(list(reversed(f[4:])))] + [p.bm.faces.new((f[i], f[(i + 1) % 4], f[4 + (i + 1) % 4], f[4 + i])) for i in range(4)]
    p._finish([], q, "GlowPale", False, None)
    pts = [Vector(x) for x in v] + [Vector(v[0])]
    p.tube(pts, .8, "Brass", 5)


@part
def GateFrame(p):
    """Pointed eclipse doorway, facing +X, origin at its centre."""
    def outline(k, n=48):
        out = []
        for i in range(n):
            a = i / n * 2 * math.pi
            y, z = 92 * math.sin(a), 150 * math.cos(a)
            out.append((y * k * (1 - .22 * max(0, math.cos(a)) ** 3), z * k))
        return out
    for k, r, m in ((1.0, 3.4, "GlowPale"), (1.07, 1.4, "InkTrim")):
        o = outline(k)
        p.tube([(0, y, z) for y, z in o] + [(0, *o[0])], r, m, 6)
    vs = [p.bm.verts.new((0, y * .98, z * .98)) for y, z in outline(1)]
    p._finish([], [p.bm.faces.new(vs)], "Shadow", False, None)
    rnd = random.Random(5)
    for i, (y, z) in enumerate(outline(1.13, 16)):
        a = math.degrees(math.atan2(y, z))
        p.gem((0, y, z), 3.4, 26 if i % 2 == 0 else 15, "GlowPale", 4, rot(0, 0, -a), .2)


@part
def Hourwheel(p):
    """Dial worn behind the shoulders while time magic is active. Faces +X."""
    F = rot(90)
    p.ring((0, 0, 0), 52, 2.2, "Brass", F, 56)
    p.ring((0, 0, 0), 45, 1.0, "GlowRose", F, 56)
    p.ring((0, 0, 0), 17, 1.6, "Brass", F, 30)
    for i in range(12):
        a = i * 30
        L = 13 if i % 3 == 0 else 7
        p.gem((0, math.sin(math.radians(a)) * 59, math.cos(math.radians(a)) * 59), 2.4, L * 1.5, "GlowRose" if i % 3 == 0 else "Brass", 4, rot(0, 0, -a), .3)
    for i in range(6):
        a = math.radians(i * 60 + 30)
        p.tube([(0, math.sin(a) * 18, math.cos(a) * 18), (0, math.sin(a) * 50, math.cos(a) * 50)], .9, "Brass", 6)


@part
def HourHand(p):
    p.loft([(-10, .8, 1.6), (6, .9, 3.2), (38, .3, .3)], "GlowRose", 4, smooth=False)


@part
def Spear(p):
    p.tube([(-120, 0, 0), (60, 0, 0)], [1.0, 2.6], "GlowGold", 8)
    p.loft([(0, 9, 3), (20, 7, 2.4), (74, .3, .2)], "GlowGold", 4, smooth=False, xf=Matrix.Translation((56, 0, 0)) @ rot(-90))
    p.ring((44, 0, 0), 9, 1.2, "Brass", rot(90), 20)
    p.ring((24, 0, 0), 6, .9, "Brass", rot(90), 18)


@part
def Shard(p):
    p.loft([(-30, .8, 1.5), (-6, 2.2, 12), (10, 2.2, 9), (38, .4, .6)], "GlowPale", 5, smooth=False)


@part
def Wisp(p):
    p.ball((0, 0, 0), 13, "GlowGold", 16)
    for R, a in ((24, (0, 0, 0)), (30, (70, 20, 0)), (36, (30, 95, 40))):
        p.ring((0, 0, 0), R, 1.8, "Brass", rot(*a), 36)
    p.tube([(0, 0, -40), (0, 0, -72)], [2.4, .3], "Brass", 7)


@part
def Anchor(p):
    p.gem((0, 0, 0), 24, 92, "GlowGold", 6, None, .5)
    for R, a in ((46, (20, 0, 0)), (58, (70, 45, 0))):
        p.ring((0, 0, 0), R, 2.6, "Brass", rot(*a), 44)


@part
def Urn(p):
    p.loft([(-23, 8, 8), (-21, 10, 10), (-10, 19, 19), (2, 21, 21), (12, 15, 15), (17, 8, 8), (21, 8, 8), (24, 11, 11)], "InkTrim", 18)
    p.ring((0, 0, 3), 21, 1.2, "Brass", seg=28)
    p.ring((0, 0, 23.5), 10.6, 1.2, "Brass", seg=20)


@part
def StairTread(p):
    """100 x 100 unit tread, scaled to fit each flight."""
    p.box((0, 0, -30), (100, 100, 60), "Stone", None, 1.2)
    p.box((-46, 0, -3), (9, 100.4, 7), "StoneLight", None, 1)
    p.box((-51, 0, -10), (1.2, 92, 2), "GlowPale")


def isle(p, R, depth, seed):
    """Paved disc on an inverted mountain."""
    p.loft([(-26, R * .985, R * .985), (0, R, R)], "StoneLight", 72, smooth=False)
    p.loft([(-52, R * .95, R * .95), (-26, R * 1.012, R * 1.012), (-20, R * 1.012, R * 1.012)], "StoneDark", 72, smooth=False)
    n = max(3, int(R / 230))
    for i in range(1, n + 1):  # paving seams
        p.ring((0, 0, .2), R * i / (n + .35), 5, "StoneDark", seg=72, tseg=4, flat=.12)
        k = 6 * i
        r0, r1 = R * (i - 1) / (n + .35), R * i / (n + .35)
        for j in range(k):
            a = (j + .5 * (i % 2)) / k * 360
            p.box(((r0 + r1) / 2, 0, .2), (r1 - r0, 8, 1.2), "StoneDark")
            bmesh.ops.transform(p.bm, matrix=rot(0, a), verts=self_last(p, 8))
    rings, N = [], 11
    for i in range(N + 1):
        t = i / N
        rr = R * .97 * (1 - t ** 1.35) ** .8 + R * .02
        rings.append((-46 - depth * t, rr, rr))
    v = p.loft(rings, "Rock", 46, smooth=False)
    for q in v:
        t = min(1, (-46 - q.co.z) / depth)
        k = min(1, t * 5)
        q.co += noise.noise_vector(q.co * (2.6 / R) + Vector((seed, 0, 0))) * R * .26 * k
        q.co += noise.noise_vector(q.co * (8 / R) + Vector((0, seed, 0))) * R * .09 * k
        q.co.z = min(q.co.z, -44)
    rnd = random.Random(seed)
    for i in range(int(6 + R / 180)):
        a, t = rnd.uniform(0, 6.28), rnd.uniform(.2, .7)
        d = R * (1 - t) * .8
        p.gem((d * math.cos(a), d * math.sin(a), -46 - depth * t * .9), R * .03 + 8, R * .22 + 50, "GlowPale" if i % 3 == 0 else "InkTrim", 6, rot(180 + rnd.uniform(-30, 30), 0, rnd.uniform(-30, 30)), .1)
    for i in range(int(5 + R / 130)):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(20, 46)
        w = p.ball((R * .965 * math.cos(a), R * .965 * math.sin(a), 0), (r, r, 9), "Moss", 9)
        p.rough(w, 7, .05, i)


ISLES = [("Courtyard", 1400, 900), ("Shrine", 460, 420), ("Arena", 1900, 1200), ("RiftTerrace", 720, 700), ("Lantern", 600, 620), ("MirrorHollow", 500, 520), ("SpearPerch", 500, 560)]
for k, (n, R, D) in enumerate(ISLES):
    PARTS["Isle_" + n] = (lambda R, D, k: lambda p: isle(p, R, D, k * 7 + 3))(R, D, k)


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def build(name):
    p = Part(name)
    PARTS[name](p)
    return p.build()


def main(only=None):
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {}
    clear()
    for name in PARTS:
        if only and name not in only:
            continue
        ob = build(name)
        bpy.ops.object.select_all(action='DESELECT')
        ob.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(OUT / f"SM_{name}.glb"), export_format='GLB', use_selection=True, export_apply=True)
        c = [ob.matrix_world @ Vector(b) for b in ob.bound_box]
        lo = [min(q[i] for q in c) * 100 for i in range(3)]
        hi = [max(q[i] for q in c) * 100 for i in range(3)]
        manifest[name] = {"min": [round(lo[0], 1), round(-hi[1], 1), round(lo[2], 1)], "max": [round(hi[0], 1), round(-lo[1], 1), round(hi[2], 1)],
                          "tris": sum(len(f.vertices) - 2 for f in ob.data.polygons)}
        bpy.data.objects.remove(ob)
    if not only:
        (OUT / "manifest.json").write_text(json.dumps(manifest, indent=1))
        (OUT / "materials.json").write_text(json.dumps({k: {"color": v[0], "metallic": v[1], "roughness": v[2], "glow": v[3]} for k, v in MATS.items()}, indent=1))
    print("exported", len(manifest), "meshes,", sum(m["tris"] for m in manifest.values()), "triangles")


if __name__ == "__main__":
    main(sys.argv[1:] or None)
