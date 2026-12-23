"""Turns free models into the shapes the game loads. Run with Blender:
blender -b --disable-autoexec --python tools/make_models.py -- <folder with the downloads> <output folder>
Sources and licenses: models/SOURCES.md. tools/pack_models.gd then packs the result."""
import bpy, json, math, sys
import numpy as np

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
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
    for n in ["service_pistol_pistol_a", "service_pistol_slide_a", "service_pistol_magazine_empty"]:
        o = bpy.data.objects[n]
        q = np.array([o.matrix_world @ x.co for x in o.data.vertices]) @ turn.T + move
        print("AT", n, q.min(0).round(4), q.max(0).round(4))


# ---- The hands -------------------------------------------------------------

SIZE = 0.09
FINGERS = ["index", "middle", "ring", "pinky"]


def hand(name, side, forward, palm, knuckle, curls, thumb, spread):
    """Bends one hand. `forward` is where the back of the hand points and `palm` where the palm faces, in the gun's space.
    `knuckle` is where the middle knuckle goes. `curls` gives each finger's bend in degrees, joint by joint, and `thumb` three directions."""
    bpy.ops.wm.open_mainfile(filepath=f"{src}/arms/FPS ARMS RIG 1.blend", use_scripts=False)
    rig = bpy.data.objects["caucasian_male_1"]
    body = bpy.data.objects["caucasian_male_1:Body"]
    m = np.array(rig.matrix_world); bm = np.array(body.matrix_world)
    at = lambda p: (m[:3, :3] @ np.array(p) + m[:3, 3])
    bones = {b.name: (at(b.head_local), at(b.tail_local), b.parent.name if b.parent else None) for b in rig.data.bones if b.name.endswith("." + side)}
    head = lambda n: bones[f"{n}.{side}"][0]
    tail = lambda n: bones[f"{n}.{side}"][1]
    wrist = head("hand")
    # The hand as it is: along it, across it from the first finger, and out of the palm.
    along = unit(head("f_middle.01") - wrist)
    across = head("f_pinky.01") - head("f_index.01")
    across = unit(across - along * (across @ along))
    out_of = np.cross(along, across)
    if out_of @ (tail("thumb.03") - head("f_index.01")) < 0:
        out_of = -out_of
    old = np.stack([along, across, out_of], 1)
    F = unit(v(*forward)); N = v(*palm); N = unit(N - F * (N @ F))
    C = np.cross(N, F) if np.linalg.det(old) > 0 else np.cross(F, N)
    new = np.stack([F, C, N], 1)
    R0 = new @ old.T
    print(name, "det", round(np.linalg.det(R0), 3))
    place = lambda p: (R0 @ (p - head("f_middle.01"))) * SIZE + v(*knuckle)

    def between(a, b):
        a, b = unit(a), unit(b); c = np.cross(a, b); d = a @ b
        k = np.array([[0, -c[2], c[1]], [c[2], 0, -c[0]], [-c[1], c[0], 0]])
        return np.eye(3) + k + k @ k / (1 + d)

    move = {}  # For every bone: turn, and where its own start goes from and to.
    still = (np.eye(3), place(wrist), place(wrist))
    def chain(names, ways):
        R, a, b = still
        for n, way in zip(names, ways):
            h, t = place(head(n)), place(tail(n))
            start = R @ (h - a) + b
            R = between(R @ (t - h), way) @ R
            a, b = h, start
            move[f"{n}.{side}"] = (R, a, b)
    for f, bends, lean in zip(FINGERS, curls, spread):
        total, ways = 0.0, []
        for bend in bends:
            total += math.radians(bend)
            ways.append(unit(F * math.cos(total) + N * math.sin(total) + C * lean))
        chain([f"f_{f}.0{i}" for i in (1, 2, 3)], ways)
    chain(["thumb.01", "thumb.02", "thumb.03"], [unit(v(*w)) for w in thumb])

    me = body.data
    names = [g.name for g in body.vertex_groups]
    co = np.array([x.co for x in me.vertices]) @ bm[:3, :3].T + bm[:3, 3]
    rest = np.array([place(p) for p in co])
    no = np.array([x.normal for x in me.vertices]) @ bm[:3, :3].T
    no = (no / np.linalg.norm(no, axis=1, keepdims=True)) @ R0.T
    P = np.zeros_like(rest); D = np.zeros_like(rest); mine = np.zeros(len(rest), bool); tip = np.zeros(len(rest))
    for i, x in enumerate(me.vertices):
        w = [(names[g.group], g.weight) for g in x.groups if g.weight > 0]
        total = sum(k for _, k in w)
        if total <= 0 or sum(k for n, k in w if n.endswith("." + side)) / total < 0.5:
            continue
        # The hand and a little of the arm, which the sleeve covers.
        if (co[i] - wrist) @ along * SIZE < -0.05:
            continue
        mine[i] = True
        for n, k in w:
            R, a, b = move.get(n, still)
            P[i] += (R @ (rest[i] - a) + b) * k / total
            D[i] += R @ no[i] * k / total
            if n.startswith(("f_", "thumb")) and n[-4:-2] in ("02", "03"):
                tip[i] += k / total
    D[mine] /= np.linalg.norm(D[mine], axis=1, keepdims=True)
    loops, vi, uv, poly = corners(me, 0)
    vi3 = vi.reshape(-1, 3)
    keep = mine[vi3].all(1)
    bare = tip[vi3].mean(1) > 0.62
    surfaces = []
    for label, which in [("glove", keep & ~bare), ("skin", keep & bare)]:
        c = np.repeat(which, 3)
        # Cloth sits over the skin, and runs a little past its edge.
        thick = 0.0016 if label == "glove" else 0.0
        pos = P[vi[c]] + D[vi[c]] * thick
        u = uv[c] * [1, -1] + [0, 1]
        if label == "glove":
            # Cloth is measured in meters.
            tri = vi3[which]
            area = lambda q: 0.5 * np.abs(q)
            e = P[tri]; f = uv.reshape(-1, 3, 2)[which]
            real = np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1).sum()
            g1, g2 = f[:, 1] - f[:, 0], f[:, 2] - f[:, 0]
            flat = np.abs(g1[:, 0] * g2[:, 1] - g1[:, 1] * g2[:, 0]).sum()
            u = u * math.sqrt(real / flat)
        surfaces.append(surface(label, pos, D[vi[c]], u))
    # The arm ends a little behind the wrist.
    save(name, surfaces, place(wrist - along * 0.012 / SIZE))
    print("   wrist", place(wrist).round(3), "tips", [(R @ (place(tail(n)) - a) + b).round(3).tolist() for n in ["f_index.03", "f_middle.03", "thumb.03"] for R, a, b in [move[f"{n}.{side}"]]])


pistol()
# Round a pistol grip, with the first finger on the trigger.
hand("hand_r", "R", (0.22, 0.3, -0.93), (-0.95, -0.02, -0.25), (0.035, -0.05, 0.0),
     [(24, 26, 24), (62, 84, 45), (64, 86, 46), (64, 88, 48)], [(-0.85, 0.12, -0.5), (-0.25, 0.0, -0.97), (0.25, -0.12, -0.96)], (-0.1, 0.0, 0.02, 0.05))
# Under the barrel, palm up.
hand("hand_l", "L", (0.62, -0.05, -0.78), (0.0, 1.0, 0.0), (0.026, -0.034, -0.022),
     [(38, 52, 26), (42, 54, 28), (46, 54, 28), (50, 54, 28)], [(-0.5, 0.45, -0.75), (-0.15, 0.62, -0.76), (0.12, 0.45, -0.9)], (-0.12, 0.0, 0.06, 0.12))
# Round an upright grip or a magazine.
hand("hand_l_wrap", "L", (-0.2, 0.25, -0.93), (0.95, 0.0, -0.25), (-0.036, 0.0, -0.014),
     [(58, 80, 40), (60, 84, 44), (62, 86, 45), (64, 88, 46)], [(0.8, 0.15, -0.5), (0.3, 0.0, -0.95), (-0.2, 0.0, -0.97)], (-0.05, 0.0, 0.02, 0.05))
# Over the other hand on a pistol. Measured from the middle of the grip.
hand("hand_l_two", "L", (0.36, 0.08, -0.93), (0.93, 0.02, 0.36), (-0.037, -0.004, -0.04),
     [(62, 60, 30), (64, 62, 32), (66, 62, 32), (68, 64, 34)], [(0.45, 0.35, -0.82), (0.15, 0.2, -0.96), (0.02, 0.05, -1.0)], (-0.05, 0.0, 0.02, 0.05))
