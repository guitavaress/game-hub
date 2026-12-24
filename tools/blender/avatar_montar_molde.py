# O MOLDE DO AVATAR MONTADO (Fase 25.13): lê o corpo, as formas, o esqueleto e as peças do
# MakeHuman direto dos arquivos do perfil isolado do Blender, sem abrir o Blender. Só o
# avatar_montar.py usa este módulo.
#
# O MakeHuman trabalha em decímetros, com Y para cima, o rosto para +Z e a esquerda em +X: é o
# eixo da Godot. Aqui tudo sai em metros.
import functools
import glob
import gzip
import json
import os

import numpy as np

_ROOT = os.environ.get("BLENDER_USER_RESOURCES", "")
if not os.path.isdir(os.path.join(_ROOT, "extensions")):
    raise SystemExit("Aponte BLENDER_USER_RESOURCES para o perfil isolado do Blender, com o MPFB e os pacotes do MakeHuman.")
BASE_DATA = os.path.join(_ROOT, "extensions/user_default/mpfb/data") + "/"        # o corpo, os alvos e o esqueleto
PACKS = os.path.join(_ROOT, "extensions/.user/user_default/mpfb/data") + "/"      # as peças dos pacotes

# Os pontos de 0 a BODY - 1 são a pele; os outros são ajudas (dentes, olhos, cubos das juntas).
BODY = 13380

BONE_NAMES = {"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Chest", "spine_03": "UpperChest", "neck_01": "Neck", "head": "Head"}
for _s, _side in (("l", "Left"), ("r", "Right")):
    for _a, _b in (("clavicle", "Shoulder"), ("upperarm", "UpperArm"), ("lowerarm", "LowerArm"), ("hand", "Hand"),
                   ("thigh", "UpperLeg"), ("calf", "LowerLeg"), ("foot", "Foot"), ("ball", "Toes"),
                   ("thumb_01", "ThumbMetacarpal"), ("thumb_02", "ThumbProximal"), ("thumb_03", "ThumbDistal")):
        BONE_NAMES["%s_%s" % (_a, _s)] = _side + _b
    for _d, _finger in (("index", "Index"), ("middle", "Middle"), ("ring", "Ring"), ("pinky", "Little")):
        for _i, _part in enumerate(("Proximal", "Intermediate", "Distal")):
            BONE_NAMES["%s_0%d_%s" % (_d, _i + 1, _s)] = _side + _finger + _part


# --- Ler -----------------------------------------------------------------------------------

def read_obj(path):
    """Pontos, UV, faces (por ponto e por UV) e o grupo de cada face."""
    points, uvs, faces, uv_faces, face_group, groups, group = [], [], [], [], [], {}, 0
    with open(path, encoding="utf8", errors="replace") as f:
        for line in f:
            w = line.split()
            if not w:
                continue
            if w[0] == "v":
                points.append([float(x) for x in w[1:4]])
            elif w[0] == "vt":
                uvs.append([float(x) for x in w[1:3]])
            elif w[0] == "g":
                group = groups.setdefault(w[1], len(groups))
            elif w[0] == "f":
                corners = [x.split("/") for x in w[1:]]
                faces.append([int(c[0]) - 1 for c in corners])
                uv_faces.append([int(c[1]) - 1 if len(c) > 1 and c[1] else 0 for c in corners])
                face_group.append(group)
    return np.array(points), np.array(uvs) if uvs else np.zeros((1, 2)), faces, uv_faces, np.array(face_group), groups


BASE, UV, FACES, UV_FACES, FACE_GROUP, GROUPS = read_obj(BASE_DATA + "3dobjs/base.obj")
BASE = BASE * 0.1


def group_points(name):
    """Os pontos de um grupo do molde (ex.: "helper-tongue")."""
    return sorted({i for f, g in zip(FACES, FACE_GROUP) if g == GROUPS[name] for i in f})


@functools.lru_cache(None)
def target(name):
    """Um alvo do MakeHuman: (pontos, deslocamento em metros)."""
    ids, moves = [], []
    with gzip.open(BASE_DATA + "targets/" + name + ".target.gz", "rt", encoding="utf8") as f:
        for line in f:
            w = line.split()
            if len(w) == 4 and w[0][0] != "#":
                ids.append(int(w[0]))
                moves.append([float(x) for x in w[1:]])
    return np.array(ids, int), np.array(moves).reshape(-1, 3) * 0.1


def add_targets(points, stack):
    """Soma uma pilha de (alvo, força). "?" no nome vale para os dois lados."""
    points = points.copy()
    for name, amount in stack:
        for each in ((name.replace("?", "l"), name.replace("?", "r")) if "?" in name else (name,)):
            ids, moves = target(each)
            points[ids] += moves * amount
    return points


_MACRO = json.load(open(BASE_DATA + "targets/macrodetails/macro.json"))["macrotargets"]


def _macro_parts(name, value):
    found = []
    for p in _MACRO[name]["parts"]:
        if p["lowest"] < value < p["highest"]:
            k = (value - p["lowest"]) / (p["highest"] - p["lowest"])
            found += [(p[end], share) for end, share in (("low", 1 - k), ("high", k)) if p[end]]
    return found


def macro(gender, age=0.5, muscle=0.5, weight=0.5, race=None):
    """A pilha de alvos de um corpo inteiro: a mesma conta do MPFB
    (calculate_target_stack_from_macro_info_dict)."""
    race = race or {"asian": 1 / 3, "caucasian": 1 / 3, "african": 1 / 3}
    values = {"gender": gender, "age": age, "muscle": muscle, "weight": weight, "proportions": 0.6, "height": 0.55,
              "cupsize": 0.5, "firmness": 0.5}
    c = {k: _macro_parts(k, min(1 - 1e-4, max(1e-4, v))) for k, v in values.items()}
    stack = []
    for g, pg in c["gender"]:
        for a, pa in c["age"]:
            stack += [("macrodetails/%s-%s-%s" % (r, g, a), pr * pg * pa) for r, pr in race.items()]
            for m, pm in c["muscle"]:
                for w, pw in c["weight"]:
                    k, kind = pg * pa * pm * pw, "%s-%s-%s-%s" % (g, a, m, w)
                    stack.append(("macrodetails/universal-" + kind, k))
                    stack += [("macrodetails/height/%s-%s" % (kind, h), k * ph) for h, ph in c["height"]]
                    stack += [("macrodetails/proportions/%s-%s" % (kind, q), k * pq) for q, pq in c["proportions"]]
                    if g == "female":
                        stack += [("breast/%s-%s-%s" % (kind, u, f), k * pu * pf) for u, pu in c["cupsize"] for f, pf in c["firmness"]]
    return [(n, p) for n, p in stack if p > 0.01 and os.path.exists(BASE_DATA + "targets/" + n + ".target.gz")]


# --- O esqueleto ---------------------------------------------------------------------------

RIG = json.load(open(BASE_DATA + "rigs/standard/rig.game_engine.json"))
_CUBES = {name: group_points(name) for name in GROUPS if name.startswith("joint")}


def _order(parent):
    for name, bone in RIG.items():
        if bone["parent"] == parent:
            yield name
            yield from _order(name)


BONES = list(_order("Root"))
BONE = {n: i for i, n in enumerate(BONES)}
PARENTS = [BONE.get(RIG[n]["parent"], -1) for n in BONES]

WEIGHTS = np.zeros((len(BASE), len(BONES)))
for _name, _list in json.load(open(BASE_DATA + "rigs/standard/weights.game_engine.json"))["weights"].items():
    if _name in BONE:
        for _i, _w in _list:
            WEIGHTS[_i, BONE[_name]] = _w
WEIGHTS[WEIGHTS.sum(1) < 1e-6, BONE["head"]] = 1   # as ajudas sem peso (dentes, olhos) seguem a cabeça
WEIGHTS /= WEIGHTS.sum(1, keepdims=True)

# Do pescoço para cima: o pescoço, a cabeça e o que sai deles.
HEAD_BONES = [i for i, n in enumerate(BONES) if n in ("neck_01", "head")]


def joints_of(points):
    def place(p):
        if p["strategy"] == "CUBE":
            return points[_CUBES[p["cube_name"]]].mean(0)
        if p["strategy"] == "MEAN":
            return points[p["vertex_indices"]].mean(0)
        return points[p["vertex_index"]]
    return np.array([place(RIG[n]["head"]) for n in BONES])


def _turn(a, b):
    """O menor giro que leva a direção "a" à "b"."""
    a, b = a / np.linalg.norm(a), np.asarray(b, float) / np.linalg.norm(b)
    x, y, z = np.cross(a, b)
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + k + k @ k / (1 + a @ b)


def rest_turns(joints, ankle_gap):
    """Os giros que levam o corpo do MakeHuman ao descanso do hub, por osso: (giro, posição nova).

    Os braços ficam em T. As PERNAS CONVERGEM até os tornozelos ficarem a "ankle_gap" metros um do
    outro. O quadril do MakeHuman é largo (22 cm entre as juntas, contra 17 cm no Clássico) e a
    perna é comprida: com elas retas, o mesmo clipe parava os pés a 45 cm, em vez de 34."""
    turns, new = np.repeat(np.eye(3)[None], len(BONES), 0), joints.copy()
    aim = {}
    for s, sign in (("l", 1), ("r", -1)):
        for a, b in (("upperarm", "lowerarm"), ("lowerarm", "hand"), ("hand", "middle_01")):
            aim["%s_%s" % (a, s)] = ("%s_%s" % (b, s), (sign, 0, 0))
        hip, knee, ankle = (joints[BONE["%s_%s" % (n, s)]] for n in ("thigh", "calf", "foot"))
        leg = np.linalg.norm(knee - hip) + np.linalg.norm(ankle - knee)
        side = (ankle_gap / 2 - abs(hip[0])) / leg
        for a, b in (("thigh", "calf"), ("calf", "foot")):
            aim["%s_%s" % (a, s)] = ("%s_%s" % (b, s), (sign * side, -np.sqrt(1 - side * side), 0))
    for i, name in enumerate(BONES):
        p = PARENTS[i]
        if p >= 0:
            new[i] = new[p] + turns[p] @ (joints[i] - joints[p])
        if name in aim:
            child, direction = aim[name]
            turns[i] = _turn(joints[BONE[child]] - joints[i], direction)
        elif p >= 0 and not name.startswith("foot"):   # a sola continua reta no chão
            turns[i] = turns[p]
    return turns, new


def bend(points, weights, joints, turns, new):
    """O ponto acompanha os ossos (a mesma conta da placa de vídeo)."""
    out = np.zeros_like(points)
    for i in range(len(BONES)):
        w = weights[:, i]
        q = w > 0
        if q.any():
            out[q] += w[q, None] * ((points[q] - joints[i]) @ turns[i].T + new[i])
    return out


# --- As peças ------------------------------------------------------------------------------

def read_piece(kind, name):
    """Uma peça do MakeHuman: em que três pontos do corpo cada ponto dela se apoia, com que peso e
    a que distância, e que pontos da pele ela esconde."""
    path = glob.glob("%s%s/%s/*.mhclo" % (PACKS, kind, name))[0]
    refs, weights, offsets, hides, scales, obj, state = [], [], [], [], {}, None, ""
    with open(path, encoding="utf8", errors="replace") as f:
        for line in f:
            w = line.split()
            if not w or w[0] == "#":
                continue
            if state == "verts" and w[0].isnumeric():
                one = len(w) == 1
                refs.append([int(w[0])] * 3 if one else [int(x) for x in w[:3]])
                weights.append([1, 0, 0] if one else [float(x) for x in w[3:6]])
                offsets.append([0, 0, 0] if one else [float(x) for x in w[6:9]])
                continue
            if state == "delete_verts" and w[0].isnumeric():   # "12 40 - 58 77": pontos e faixas
                for word in " ".join(w).replace(" - ", "-").split():
                    first, _, last = word.partition("-")
                    hides += range(int(first), int(last or first) + 1)
                continue
            if w[0] in ("material", "vertexboneweights_file"):
                continue            # em algumas peças, vem depois do "verts" e antes dos pontos
            state = w[0] if w[0] in ("verts", "delete_verts") else ""
            if w[0] == "obj_file":
                obj = os.path.join(os.path.dirname(path), w[1])
            elif w[0] in ("x_scale", "y_scale", "z_scale"):
                scales["xyz".index(w[0][0])] = (int(w[1]), int(w[2]), float(w[3]))
    _, uvs, faces, uv_faces, _, _ = read_obj(obj)
    return {"name": name, "folder": os.path.dirname(path), "refs": np.array(refs), "ref_weights": np.array(weights),
            "offsets": np.array(offsets), "hides": np.array(hides, int), "scales": scales, "uv": uvs, "faces": faces, "uv_faces": uv_faces}


def dress(piece, points):
    """Veste a peça no corpo como ele sai do MakeHuman (antes do descanso do hub)."""
    size = [abs(points[a, k] - points[b, k]) / d for k, (a, b, d) in sorted(piece["scales"].items())] if len(piece["scales"]) == 3 else [0.1] * 3
    return lean(piece, points) + piece["offsets"] * np.array(size)


def lean(piece, points):
    """Onde a peça se apoia: a média dos três pontos do corpo."""
    return (points[piece["refs"]] * piece["ref_weights"][..., None]).sum(1)


def piece_weights(piece):
    return best_four(np.clip((WEIGHTS[piece["refs"]] * piece["ref_weights"][..., None]).sum(1), 0, None))


def best_four(weights):
    """Só os quatro ossos mais fortes de cada ponto, somando 1."""
    w = weights.copy()
    w[w < np.sort(w, 1)[:, -4][:, None]] = 0
    w[w < 0.001] = 0
    for i in np.where((w > 0).sum(1) > 4)[0]:
        w[i, np.argsort(w[i])[:-4]] = 0
    return w / w.sum(1, keepdims=True)


# --- As malhas -----------------------------------------------------------------------------

def triangles(faces, uv_faces, use=None):
    a, b = [], []
    for k, (f, t) in enumerate(zip(faces, uv_faces)):
        if use is None or use[k]:
            for i in range(1, len(f) - 1):
                a.append((f[0], f[i], f[i + 1]))
                b.append((t[0], t[i], t[i + 1]))
    return np.array(a, int).reshape(-1, 3), np.array(b, int).reshape(-1, 3)


def normals(points, tri):
    face = np.cross(points[tri[:, 1]] - points[tri[:, 0]], points[tri[:, 2]] - points[tri[:, 0]])
    out = np.zeros_like(points)
    for k in range(3):
        np.add.at(out, tri[:, k], face)
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


def islands(faces, count):
    """A que pedaço solto da malha pertence cada ponto."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    sides = np.array([(f[i], f[(i + 1) % len(f)]) for f in faces for i in range(len(f))])
    return connected_components(coo_matrix((np.ones(len(sides)), sides.T), (count, count)))[1]


def drawing(faces, uv_faces, uvs, points, weights, use=None):
    """Os pontos de DESENHO: um por par (ponto, UV). Cada um sabe de que ponto veio ("source"). A
    tangente sai do corpo médio. A Godot quer os triângulos no sentido do relógio."""
    tri, uv_tri = triangles(faces, uv_faces, use)
    pair, index = np.unique(np.stack([tri.ravel(), uv_tri.ravel()], 1), axis=0, return_inverse=True)
    index = index.reshape(-1, 3)
    p, uv, n = points[pair[:, 0]], uvs[pair[:, 1]] * [1, -1] + [0, 1], normals(points, tri)[pair[:, 0]]
    e1, e2 = p[index[:, 1]] - p[index[:, 0]], p[index[:, 2]] - p[index[:, 0]]
    a, b = uv[index[:, 1]] - uv[index[:, 0]], uv[index[:, 2]] - uv[index[:, 0]]
    det = a[:, 0] * b[:, 1] - b[:, 0] * a[:, 1]
    det = np.where(np.abs(det) < 1e-12, 1e-12, det)[:, None]
    along, down = (e1 * b[:, 1:] - e2 * a[:, 1:]) / det, (e2 * a[:, :1] - e1 * b[:, :1]) / det
    area = np.linalg.norm(np.cross(e1, e2), axis=1)[:, None]
    x, y = np.zeros_like(p), np.zeros_like(p)
    for q, total in ((along, x), (down, y)):
        q /= np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9)
        for k in range(3):
            np.add.at(total, index[:, k], q * area)
    x -= n * (n * x).sum(1, keepdims=True)
    x /= np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1e-9)
    w = np.where((np.cross(n, x) * y).sum(1) < 0, 1.0, -1.0)   # o V da Godot cresce para baixo
    mine = weights[pair[:, 0]]
    bones = np.argsort(-mine, 1)[:, :4]
    strong = np.take_along_axis(mine, bones, 1)
    bones[strong == 0] = 0
    return {"source": pair[:, 0], "uv": uv, "triangles": index[:, ::-1], "tangents": np.hstack([x, w[:, None]]),
            "bones": bones, "bone_weights": strong / strong.sum(1, keepdims=True),
            "above_neck": mine[:, HEAD_BONES].sum(1) >= 0.5}
