"""Turns free models into the shapes the game loads. Run with Blender:
blender -b --disable-autoexec --python tools/make_models.py -- <folder with the downloads> <output folder> <folder from tools/dump_guns.gd> [only these guns]
Sources and licenses: models/SOURCES.md. tools/pack_models.gd then packs the result."""
import bpy, json, math, os, sys
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

src, out, guns = sys.argv[sys.argv.index("--") + 1:][:3]
v = lambda *a: np.array(a, float)
unit = lambda a: a / np.linalg.norm(a)


def corners(me, uv):
    """Every corner of every triangle: vertex, normal and picture position."""
    me.calc_loop_triangles()
    layer = me.uv_layers[uv].data
    loops = [l for t in me.loop_triangles for l in t.loops]
    return loops, np.array([me.loops[l].vertex_index for l in loops]), np.array([layer[l].uv for l in loops]), [t.polygon_index for t in me.loop_triangles]


def weld(cols):
    """Shares corners that are the same in every way."""
    key = np.round(np.hstack(cols), 5)
    _, first, index = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return first, index.ravel()


def surface(name, pos, nor, uv, flip=True):
    first, index = weld([pos, nor, uv])
    tri = index.reshape(-1, 3)
    if flip:  # The game counts the other way round.
        tri = tri[:, ::-1]
    return {"name": name, "pos": np.round(pos[first], 5).ravel().tolist(), "nor": np.round(nor[first], 4).ravel().tolist(),
            "uv": np.round(uv[first], 5).ravel().tolist(), "index": tri.ravel().tolist()}


def save(name, surfaces, wrist=(0, 0, 0)):
    json.dump({"wrist": list(wrist), "surfaces": surfaces}, open(f"{out}/{name}.json", "w"))
    print("MADE", name, [(s["name"], len(s["index"]) // 3) for s in surfaces])


# ---- The pistol ------------------------------------------------------------

def pistol():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{src}/service_pistol/service_pistol.gltf")
    # Forward is -Z in the game and +X here; up is Y there and Z here.
    turn = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0]], float)
    # The barrel goes on the line the game shoots along, and the grip into the hand.
    body = bpy.data.objects["service_pistol_pistol_a"]
    p = np.array([body.matrix_world @ x.co for x in body.data.vertices])
    tip = p[p[:, 0] > p[:, 0].max() - 0.004]
    bore = (tip[:, 2].min() + tip[:, 2].max()) / 2
    print("PISTOL", p.min(0), p.max(0), "tip", tip.min(0), tip.max(0))
    move = v(0, 0.028 - 0.0605, 0.028)

    def part(names, extra=(0, 0, 0)):
        P, N, U = [], [], []
        for n in names:
            o = bpy.data.objects[n]
            m = np.array(o.matrix_world)
            loops, vi, uv, _ = corners(o.data, 0)
            co = np.array([x.co for x in o.data.vertices]) @ m[:3, :3].T + m[:3, 3] + v(*extra)
            no = np.array([o.data.corner_normals[l].vector for l in loops]) @ m[:3, :3].T
            P.append(co[vi] @ turn.T + move); N.append(no @ turn.T); U.append(uv * [1, -1] + [0, 1])
        return [surface("pistol", np.vstack(P), np.vstack(N), np.vstack(U))]

    save("pistol_body", part(["service_pistol_pistol_a", "service_pistol_hammer_a", "service_pistol_trigger_a"]))
    save("pistol_slide", part(["service_pistol_slide_a"]))
    # The spare magazine lies beside the pistol. It goes up into the grip.
    save("pistol_mag", part(["service_pistol_magazine_empty"], (0.1, 0, -0.15)))
    for n in ["service_pistol_trigger_a", "service_pistol_pistol_a", "service_pistol_slide_a", "service_pistol_magazine_empty"]:
        o = bpy.data.objects[n]
        q = np.array([o.matrix_world @ x.co for x in o.data.vertices]) @ turn.T + move
        print("AT", n, q.min(0).round(4), q.max(0).round(4))


# ---- The hands -------------------------------------------------------------
# Every gun gets its own pair. The palm is pressed onto the gun, each finger closes joint by joint until it touches,
# the first finger goes to the trigger and the thumb lies along whatever is there.

SIZE = 0.09
FINGERS = ["index", "middle", "ring", "pinky"]
CLOTH = 0.0016
rng = np.random.default_rng(7)


class Solid:
    """How far any point is from a shape, below zero inside it. Worked out once on a grid."""
    STEP = 0.0025

    def __init__(self, faces, middle, reach):
        tris = faces.reshape(-1, 3, 3)
        tris = tris[np.linalg.norm(np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]), axis=1) > 1e-10]
        low, high = tris.min(1), tris.max(1)
        self.low = middle - reach
        self.count = np.ceil(2 * np.array(reach) / self.STEP).astype(int) + 1
        near = ((high > self.low - 0.05) & (low < middle + reach + 0.05)).all(1)
        tris = tris[near]
        tree = BVHTree.FromPolygons(tris.reshape(-1, 3).tolist(), np.arange(len(tris) * 3).reshape(-1, 3).tolist())
        ways = [Vector(unit(v(*w))) for w in [(0.93, 0.31, 0.21), (-0.27, 0.9, 0.33), (0.2, -0.35, 0.91)]]
        self.d = np.zeros(self.count)
        for i, j, k in np.ndindex(*self.count):
            p = Vector(self.low + np.array([i, j, k]) * self.STEP)
            _, _, _, d = tree.find_nearest(p, 0.06)
            d = 0.06 if d is None else d
            if d < 0.03 and sum(self.inside(tree, p, w) for w in ways) >= 2:
                d = -d
            self.d[i, j, k] = d

    @staticmethod
    def inside(tree, p, way):
        depth, at = 0, p
        for _ in range(40):
            hit, nor, _, _ = tree.ray_cast(at, way)
            if hit is None:
                break
            depth += 1 if nor.dot(way) > 0 else -1
            at = hit + way * 2e-6
        return depth != 0

    def at(self, p):
        q = np.clip((p - self.low) / self.STEP, 0, self.count - 1.001)
        i = q.astype(int); f = q - i
        total = 0.0
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    w = np.abs(1 - a - f[:, 0]) * np.abs(1 - b - f[:, 1]) * np.abs(1 - c - f[:, 2])
                    total = total + w * self.d[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c]
        return total


def shape(name):
    d = json.load(open(f"{guns}/{name}.json"))
    return np.array(d["faces"], float), np.array(d["hold"], float)


def turned(r):
    a = np.linalg.norm(r)
    if a < 1e-9:
        return np.eye(3)
    x, y, z = r / a; k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * k @ k


def between(a, b):
    a, b = unit(a), unit(b); c = np.cross(a, b); d = a @ b
    k = np.array([[0, -c[2], c[1]], [c[2], 0, -c[0]], [-c[1], c[0], 0]])
    return np.eye(3) + k + k @ k / (1 + d)


def search(cost, start, size, rounds):
    """Small random steps, keeping what is better."""
    best = np.array(start, float); low = cost(best); step = 1.0
    size = np.array(size, float)
    for _ in range(rounds):
        way = rng.normal(size=len(best)) * (rng.random(len(best)) < 0.4)
        tried = best + way * size * step
        c = cost(tried)
        if c < low:
            best, low, step = tried, c, min(step * 1.5, 2.0)
        else:
            step = max(step * 0.985, 0.02)
    return best, low


class Hand:
    """One hand in its own measure: x along it, y from the first finger to the last, z out of the palm, from the middle knuckle."""

    def __init__(self, side):
        bpy.ops.wm.open_mainfile(filepath=f"{src}/arms/FPS ARMS RIG 1.blend", use_scripts=False)
        self.side = side
        rig = bpy.data.objects["caucasian_male_1"]
        body = bpy.data.objects["caucasian_male_1:Body"]
        m = np.array(rig.matrix_world); bm = np.array(body.matrix_world)
        at = lambda p: (m[:3, :3] @ np.array(p) + m[:3, 3])
        bones = {b.name[:-2]: (at(b.head_local), at(b.tail_local)) for b in rig.data.bones if b.name.endswith("." + side)}
        wrist, knuckle = bones["hand"][0], bones["f_middle.01"][0]
        along = unit(knuckle - wrist)
        across = bones["f_pinky.01"][0] - bones["f_index.01"][0]
        across = unit(across - along * (across @ along))
        out_of = np.cross(along, across)
        if out_of @ (bones["thumb.03"][1] - bones["f_index.01"][0]) < 0:
            out_of = -out_of
        old = np.stack([along, across, out_of], 1)
        self.turn = np.linalg.det(old) > 0
        place = lambda p: (p - knuckle) @ old * SIZE
        self.names = [f"f_{f}.0{i}" for f in FINGERS for i in (1, 2, 3)] + [f"thumb.0{i}" for i in (1, 2, 3)]
        self.head = np.array([place(bones[n][0]) for n in self.names])
        self.tail = np.array([place(bones[n][1]) for n in self.names])
        self.wrist = place(wrist)
        me = body.data
        groups = [g.name for g in body.vertex_groups]
        co = np.array([x.co for x in me.vertices]) @ bm[:3, :3].T + bm[:3, 3]
        no = np.array([x.normal for x in me.vertices]) @ bm[:3, :3].T
        no = no / np.linalg.norm(no, axis=1, keepdims=True) @ old
        rest = np.array([place(p) for p in co])
        # The arm is cut off straight, inside the sleeve.
        edge = self.wrist[0] - 0.045
        W = np.zeros((len(rest), 16)); mine = np.zeros(len(rest), bool)
        for i, x in enumerate(me.vertices):
            w = [(groups[g.group], g.weight) for g in x.groups if g.weight > 0]
            total = sum(k for _, k in w)
            if total <= 0 or sum(k for n, k in w if n.endswith("." + side)) / total < 0.5:
                continue
            if rest[i, 0] < edge - 0.05:
                continue
            mine[i] = True
            for n, k in w:
                n = n[:-2]
                W[i, self.names.index(n) + 1 if n in self.names else 0] += k / total
        loops, vi, uv, _ = corners(me, 0)
        tri = vi.reshape(-1, 3); keep = mine[tri].all(1) & (rest[tri][:, :, 0] > edge).any(1)
        rest[:, 0] = np.maximum(rest[:, 0], edge)
        # Only the hand's own points are kept.
        number = np.cumsum(mine) - 1
        self.tri = number[tri[keep]]; self.uv = uv.reshape(-1, 3, 2)[keep]
        self.rest, self.no, self.W = rest[mine], no[mine], W[mine]
        tip = self.W[:, [2, 3, 5, 6, 8, 9, 11, 12, 14, 15]].sum(1)
        self.bare = tip[self.tri].mean(1) > 0.62
        self.skin = self.rest + self.no * CLOTH
        most = self.W.argmax(1)
        self.of = {f: np.isin(most, [1 + i * 3, 2 + i * 3, 3 + i * 3]) for i, f in enumerate(FINGERS + ["thumb"])}
        self.palm = (most == 0) & (self.rest[:, 0] > self.wrist[0] + 0.012)
        self.back = most == 0
        self.pads = self.palm & (self.no[:, 2] > 0.45)

    def ways(self, bends, lean):
        """The three directions of a finger from its bends in degrees."""
        a = np.radians(np.cumsum(bends))
        return [unit(np.array([math.cos(x), lean, math.sin(x)])) for x in a]

    def chain(self, finger, ways):
        """Turns and moves for one finger's three bones."""
        first = (FINGERS + ["thumb"]).index(finger) * 3
        R, a, b, out = np.eye(3), np.zeros(3), np.zeros(3), []
        for n, way in enumerate(ways):
            h, t = self.head[first + n], self.tail[first + n]
            start = R @ (h - a) + b
            R = between(R @ (t - h), way) @ R
            a, b = h, start
            out.append((R, a, b))
        return first, out

    def bend(self, points, W, first, moves):
        P = points * (1 - W[:, first + 1:first + 4].sum(1, keepdims=True))
        for i, (R, a, b) in enumerate(moves):
            P = P + ((points - a) @ R.T + b) * W[:, first + 1 + i, None]
        return P

    def frame(self, forward, palm):
        F = unit(v(*forward)); N = v(*palm); N = unit(N - F * (N @ F))
        C = np.cross(N, F) if self.turn else np.cross(F, N)
        return np.stack([F, C, N], 1)

    def grab(self, name, solid, forward, palm, knuckle, thumb, start, spread=(-0.08, 0.0, 0.03, 0.07), trigger=None, loose=0.012, stiff=0.8, least=(20, 25, 12), zero=(0, 0, 0)):
        """Closes the hand on `solid`. `forward` is where the back of the hand points and `palm` where the palm faces,
        `knuckle` about where the middle knuckle goes, `thumb` three directions, `stiff` how dear it is to turn from that, `start` the first joint's least bend."""
        B0, k0 = self.frame(forward, palm), v(*knuckle)
        W, skin = self.W, self.skin
        soft = lambda d, give=0.0008: np.clip(-d - give, 0, None) * 1000
        palm_at, pads = skin[self.back], skin[self.pads]
        index = skin[self.of["index"]]; indexW = W[self.of["index"]]
        pad = 0.0085
        second, secondW = skin[self.of["middle"]], W[self.of["middle"]]
        inside = self.no[self.of["middle"]][:, 2] > 0.35

        def wrapped(bends, d, under):
            """How badly a finger holds: sunk in, not touching, or bent like no finger bends."""
            c = (soft(d) ** 2).sum() / 8 + np.clip(d[under], 0, 0.02).mean() * 700
            c += ((bends[2] - bends[1] * 0.6) / 16) ** 2 + ((bends[1] - bends[0] - 8) / 45) ** 2
            return c + (np.clip((v(35, 45, 20) if trigger is not None else v(0, 8, 5)) - bends, 0, None) ** 2).sum() + (np.clip(bends - v(88, 105, 65), 0, None) ** 2).sum()

        def cost(x):
            B = turned(x[3:6]) @ B0; k = k0 + x[:3]
            c = (soft(solid.at(palm_at @ B.T + k)) ** 2).sum() / 25
            d = solid.at(pads @ B.T + k)
            c += np.clip(np.sort(d)[: len(d) * 2 // 3], 0, 0.02).mean() * 900
            c += ((x[:3] / loose) ** 2).sum() * 0.8 + ((x[3:6] / 0.22) ** 2).sum() * stiff
            # The middle finger has to have somewhere to go too.
            c += 0.6 * wrapped(x[10:13], solid.at(self.bend(second, secondW, *self.chain("middle", self.ways(x[10:13], spread[1]))) @ B.T + k), inside)
            if trigger is not None:
                ways = self.ways(x[6:9], x[9])
                first, moves = self.chain("index", ways)
                R, a, b = moves[2]
                mid = R @ ((self.head[2] * 0.4 + self.tail[2] * 0.6) - a) + b
                t = math.radians(x[6:9].sum())
                touch = B @ (mid + np.array([-math.sin(t), 0, math.cos(t)]) * pad) + k
                c += np.linalg.norm(touch - trigger) * 1000 * 0.9
                c += (soft(solid.at(self.bend(index, indexW, first, moves) @ B.T + k), 0.0004) ** 2).sum() / 12
                c += (np.clip(v(3, 5, 3) - x[6:9], 0, None) ** 2).sum() + (np.clip(x[6:9] - v(75, 95, 60), 0, None) ** 2).sum()
                c += (x[9] / 0.16) ** 2 + ((x[8] - x[7] * 0.6) / 25) ** 2
            return c

        best = None
        for _ in range(3):
            x, c = search(cost, [0] * 6 + [25, 30, 18, -0.08, 55, 65, 40], [0.004] * 3 + [0.08] * 3 + [8, 8, 6, 0.04, 10, 10, 7], 3500)
            if best is None or c < best[1]:
                best = x, c
        x, c = best
        B, k = turned(x[3:6]) @ B0, k0 + x[:3]
        moves, said = {}, {}
        if trigger is not None:
            moves["index"], said["index"] = self.chain("index", self.ways(x[6:9], x[9])), x[6:9]
        for f in [f for f in ("middle", "ring", "pinky", "index") if f not in moves]:
            n = FINGERS.index(f)
            mine = self.of[f]
            under = self.no[mine][:, 2] > 0.35
            close = lambda bends: solid.at(self.bend(skin[mine], W[mine], *self.chain(f, self.ways(bends, spread[n]))) @ B.T + k)
            # It starts open and closes joint by joint until it touches.
            bends = [start, least[1], least[2]]
            floor = max(1.0, min(soft(close([a, least[1], least[2]]), 0.0).max() for a in range(0, 60, 6)) + 0.2)
            for joint, most in ((0, 80), (1, 100), (2, 60)):
                while bends[joint] < most and soft(close(bends), 0.0).max() <= floor:
                    bends[joint] += 2
                bends[joint] -= 2
            # Then it settles: as much of it on the gun as there can be, bent like a finger bends.
            beside = said.get({"ring": "middle", "pinky": "ring", "index": "middle"}.get(f))
            def settle(bends):
                c = wrapped(bends, close(bends), under)
                return c + (0 if beside is None else (((bends - beside) / 22) ** 2).sum())
            tries = [search(settle, b, [10, 10, 7], 500) for b in [bends, x[10:13]] + ([] if beside is None else [beside])]
            bends = min(tries, key=lambda t: t[1])[0]
            moves[f], said[f] = self.chain(f, self.ways(bends, spread[n])), bends
        said = {f: b.round().astype(int).tolist() for f, b in said.items()}
        # The thumb lies on the gun near where it is asked to, clear of the fingers.
        bone = lambda m: np.array([R @ (q - a) + b for i, (R, a, b) in enumerate(m[1]) for q in (self.head[m[0] + i] * (1 - s) + self.tail[m[0] + i] * s for s in (0.2, 0.5, 0.8, 1.0))])
        others = np.vstack([bone(moves[f]) for f in FINGERS])
        nominal = [unit(B0.T @ unit(v(*w))) for w in thumb]
        mine = self.of["thumb"]
        def thumb_ways(y):
            return [unit(w + y[i * 3:i * 3 + 3]) for i, w in enumerate(nominal)]
        def thumb_cost(y):
            m = self.chain("thumb", thumb_ways(y))
            d = solid.at(self.bend(skin[mine], W[mine], *m) @ B.T + k)
            c = (soft(d) ** 2).sum() / 6 + np.clip(np.sort(d)[: len(d) // 4], 0, 0.03).mean() * 700
            gap = np.linalg.norm(bone(m)[4:, None] - others[None], axis=2).min(1)
            w = thumb_ways(y)
            c += (np.clip(0.0165 - gap, 0, None) * 1000).sum() * 0.8 + (y ** 2).sum() * 5
            return c + np.clip(0.75 - w[0] @ w[1], 0, None) * 40 + np.clip(0.75 - w[1] @ w[2], 0, None) * 40
        y, tc = search(thumb_cost, [0] * 9, [0.12] * 9, 3000)
        moves["thumb"] = self.chain("thumb", thumb_ways(y))
        print(f"FIT {name} cost {c:.1f} thumb {tc:.1f} moved {(x[:3] * 1000).round(1).tolist()} turned {x[3:6].round(2).tolist()} bends {said}")
        return self.write(name, moves, B, k - v(*zero))

    def write(self, name, moves, B, k):
        P = self.rest * self.W[:, :1]; D = self.no * self.W[:, :1]
        for first, m in moves.values():
            for i, (R, a, b) in enumerate(m):
                w = self.W[:, first + 1 + i, None]
                P = P + ((self.rest - a) @ R.T + b) * w
                D = D + self.no @ R.T * w
        D = D / np.linalg.norm(D, axis=1, keepdims=True) @ B.T
        P = P @ B.T + k
        surfaces, every = [], []
        for label, which in [("glove", ~self.bare), ("skin", self.bare)]:
            tri = self.tri[which]; f = self.uv[which]; c = tri.ravel()
            pos = P[c] + D[c] * (CLOTH if label == "glove" else 0.0)
            u = f.reshape(-1, 2) * [1, -1] + [0, 1]
            if label == "glove":
                # Cloth is measured in meters.
                e = P[tri]
                real = np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1).sum()
                g1, g2 = f[:, 1] - f[:, 0], f[:, 2] - f[:, 0]
                u = u * math.sqrt(real / np.abs(g1[:, 0] * g2[:, 1] - g1[:, 1] * g2[:, 0]).sum())
            surfaces.append(surface(label, pos, D[c], u))
            every.append(pos.reshape(-1, 3, 3)[:, ::-1])
        # The arm ends a little behind the wrist.
        save(name, surfaces, B @ (self.wrist - v(0.012, 0, 0)) + k)
        return np.vstack(every).ravel()


def box(size):
    """A block to close on, for hands that hold no gun."""
    x, y, z = np.array(size) / 2
    c = np.array([[i * x, j * y, k * z] for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)])
    quads = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return np.array([c[q] for a, b, d, e in quads for q in (a, b, d, a, d, e)]).ravel()


# The right hand: where it points, where the palm faces, where the middle knuckle is, the thumb, and the trigger.
OVER = [(-0.85, 0.12, -0.5), (-0.3, -0.05, -0.95), (0.05, -0.2, -0.96)]
GRIP = dict(forward=(0.24, -0.2, -0.95), palm=(-0.95, 0.0, -0.24), knuckle=(0.032, -0.066, 0.0), thumb=OVER)
STOCK = dict(stiff=6.0, forward=(0.24, -0.12, -0.96), palm=(-0.95, 0.1, -0.2), knuckle=(0.034, -0.048, 0.004), thumb=[(-0.25, 0.6, -0.75), (-0.12, 0.1, -0.98), (0.0, -0.05, -1.0)])
RIGHT = {
    "pm9": dict(GRIP, knuckle=(0.026, -0.038, 0.012)),
    "breaker": STOCK, "harrow": STOCK, "longbow": STOCK,
    "tusk": dict(forward=(0.24, -0.25, -0.93), palm=(-0.95, 0.0, -0.24), knuckle=(0.034, -0.05, 0.015), thumb=OVER),
}
TRIGGER = {"pm9": (0.0, -0.013, -0.034)}
# The left hand. Under the barrel with the palm up, unless said otherwise.
UNDER = dict(forward=(0.6, -0.05, -0.8), palm=(0.0, 1.0, 0.0), knuckle=(0.022, -0.012, -0.02), thumb=[(-0.5, 0.45, -0.75), (-0.15, 0.62, -0.76), (0.12, 0.45, -0.9)])
TWO = dict(forward=(0.33, -0.3, -0.9), palm=(0.93, 0.0, 0.36), knuckle=(-0.036, -0.004, -0.034), thumb=[(0.35, 0.4, -0.85), (0.1, 0.15, -0.98), (0.02, 0.0, -1.0)])
UPRIGHT = dict(forward=(-0.24, 0.0, -0.97), palm=(0.95, 0.0, -0.24), knuckle=(-0.03, 0.0, -0.008), thumb=[(0.8, 0.15, -0.5), (0.3, 0.0, -0.95), (-0.1, 0.0, -0.99)])

only = sys.argv[sys.argv.index("--") + 4:]
wanted = lambda n: not only or n in only
if wanted("pistol"):
    pistol()
names = sorted(f[:-5] for f in os.listdir(guns) if not f.endswith("grip.json"))
held = {}
right = Hand("R")
for id in names:
    if not wanted(id):
        continue
    faces, _ = shape(id)
    solid = Solid(faces, v(0, -0.05, 0.02), v(0.085, 0.115, 0.13))
    held[id] = right.grab(f"hand_r_{id}", solid, start=20, trigger=v(*TRIGGER.get(id, (0.0, -0.041, -0.046))), **RIGHT.get(id, GRIP))
left = Hand("L")
for id in names:
    if not wanted(id):
        continue
    faces, hold = shape(id)
    two = id in ("pm9", "rook", "sparrow")
    solid = Solid(np.concatenate([faces, held[id]]) if two else faces, hold, v(0.1, 0.1, 0.12))
    how = dict(TWO if two else UNDER)
    how["knuckle"] = hold + how["knuckle"]
    left.grab(f"hand_l_{id}", solid, start=5, zero=hold, **how)
for name, faces, middle in [("wrap", box((0.026, 0.3, 0.05)), (0, 0, 0)), ("vgrip", None, (0, -0.05, 0)), ("agrip", None, (0, -0.045, 0))]:
    if not wanted(name):
        continue
    if faces is None:
        # With the underside of the gun above it.
        faces = np.concatenate([shape(name)[0], (box((0.046, 0.04, 0.4)).reshape(-1, 3) + [0, 0.022, 0]).ravel()])
    how = dict(UNDER if name == "agrip" else UPRIGHT)
    how["knuckle"] = v(*middle) + how["knuckle"]
    if name == "agrip":
        how["forward"] = (0.45, -0.15, -0.88)
    left.grab(f"hand_l_{name}", Solid(faces, v(*middle), v(0.09, 0.1, 0.1)), start=5 if name == "agrip" else 20, **how)
