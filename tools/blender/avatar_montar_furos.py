# A PELE FURA A ROUPA? (Fase 25.13): confere cada roupa nos dois corpos, nas quatro formas e nas poses
# de verdade do hub, e diz quanto a pele precisa encolher debaixo do pano. O mesmo para a meia do
# calçado dentro da calça comprida. Só o avatar_montar.py usa este módulo.
#
# "Furar" = um ponto da pele que aparece, mais de 1 mm para FORA do pano que está bem em cima dele, na
# mesma parte do corpo e sem outra camada de pano por cima.
import json
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation

import avatar_montar_lista as parts
from avatar_montar_molde import normals

MARGIN = 0.002          # a folga (m) que fica entre a pele e o pano
MOST = 0.014            # o máximo (m) que a pele encolhe
ROUNDS = 3
SPREAD = np.array([(x, y, 1 - x - y) for x in (0, 0.25, 0.5, 0.75, 1) for y in np.arange(0, 1.01 - x, 0.25)])   # os pontos por triângulo
STATES = [(b, s) for b in parts.BODIES for s in parts.SHAPES]


class Work:
    """O que o passo "formas" deixou na pasta de trabalho."""
    def __init__(self, folder):
        self.folder = folder
        self.index = json.load(open(os.path.join(folder, "index.json")))
        self.bodies = np.load(os.path.join(folder, "bodies.npz"))
        self.weights, self.skin = self.bodies["weights"], self.bodies["skin"]
        self.head = {tuple(t) for t in np.sort(self.bodies["head"], 1)}
        data = json.load(open(os.path.join(folder, "poses.json")))
        names = self.index["bones"]
        at = [data["bones"].index(n) if n in data["bones"] else -1 for n in names]
        self.parents = self.index["parents"]
        self.base = np.stack([Rotation.from_quat(data["bases"][i]).as_matrix() if i >= 0 else np.eye(3) for i in at])
        self.poses = {k: np.stack([Rotation.from_quat(p[i]).as_matrix() if i >= 0 else np.eye(3) for i in at]) for k, p in data["poses"].items()}
        hands = [i for i, n in enumerate(names) if any(k in n for k in ("Hand", "Thumb", "Index", "Middle", "Ring", "Little"))]
        # a mão nunca encolhe: ela aparece inteira, e a pele fina atravessaria para o outro lado
        self.hand = self.weights[:, hands].sum(1) > 0.5

    def piece(self, name):
        note = self.index["pieces"][name]
        raw = open(os.path.join(self.folder, name + ".bin"), "rb").read()
        d = {k: np.frombuffer(raw, t, n // np.dtype(t).itemsize, at) for k, (t, at, n) in note["data"].items()}
        source, count = d["source"], len(d["offsets"]) // 3
        weights = np.zeros((count, self.weights.shape[1]))
        weights[source[:, None], d["bones"].reshape(-1, 4)] = d["bone_weights"].reshape(-1, 4)
        return {"refs": d["refs"].reshape(-1, 3), "ref_weights": d["ref_weights"].reshape(-1, 3), "offsets": d["offsets"].reshape(-1, 3), "scales": d["scales"].reshape(-1, 3),
                "faces": source[d["triangles"].reshape(-1, 3)][:, ::-1], "hides": d["hides"], "weights": weights, "hem": note["hem"]}

    def pose(self, joints, turns):
        """A pose do hub neste esqueleto: (giro, de onde, para onde) de cada osso."""
        turn, place = np.zeros((len(turns), 3, 3)), np.zeros_like(joints)
        for i, up in enumerate(self.parents):
            if up < 0:
                turn[i], place[i] = turns[i], joints[i]
            else:
                turn[i] = turn[up] @ turns[i]
                place[i] = place[up] + turn[up] @ self.base[up].T @ (joints[i] - joints[up])
        return np.einsum("nij,nkj->nik", turn, self.base), joints, place


def worn(piece, points, state):
    return (points[piece["refs"]] * piece["ref_weights"][..., None]).sum(1) + piece["offsets"] * piece["scales"][state]


def moved(points, weights, pose):
    turn, old, new = pose
    out = np.zeros_like(points)
    for i in np.where(weights.any(0))[0]:
        q = weights[:, i] > 0
        out[q] += weights[q, i, None] * ((points[q] - old[i]) @ turn[i].T + new[i])
    return out


def sample(values, tri):
    return (values[tri][:, None] * SPREAD[None, :, :, None]).sum(2).reshape(-1, values.shape[1])


def holes(skin, skin_n, skin_w, cloth, cloth_n, cloth_w):
    """Quanto (m) cada ponto da pele passa para fora do pano."""
    tree = cKDTree(cloth)
    away, i = tree.query(skin, distance_upper_bound=0.015)
    out = np.zeros(len(skin))
    q = np.where(np.isfinite(away))[0]
    i = i[q]
    move = skin[q] - cloth[i]
    above = (move * cloth_n[i]).sum(1)
    side = np.linalg.norm(move - above[:, None] * cloth_n[i], axis=1)
    # o avesso de uma gola dobrada olha para o pescoço: só conta o pano virado para o mesmo lado
    bad = (side < 0.0035) & (above > 0.001) & (np.minimum(skin_w[q], cloth_w[i]).sum(1) > 0.3) & ((skin_n[q] * cloth_n[i]).sum(1) > 0.75)
    q, above = q[bad], above[bad]
    if len(q):      # se há outra camada de pano mais para fora, não se vê
        steps = np.concatenate([np.arange(0.003, 0.045, 0.003), np.arange(0.05, 0.16, 0.008)])
        ray = skin[q][:, None] + skin_n[q][:, None] * steps[None, :, None]
        near = tree.query(ray.reshape(-1, 3), distance_upper_bound=0.02)[0].reshape(len(q), -1)
        free = ~(near < 0.004 + 0.1 * steps).any(1)
        out[q[free]] = above[free]
    return out


def shown_skin(work, *pieces):
    """Os triângulos da pele que aparecem com estas peças. A cabeça é sempre desenhada."""
    hidden = np.zeros(len(work.weights), bool)
    for p in pieces:
        hidden[p["hides"]] = True
    head = np.array([tuple(t) in work.head for t in np.sort(work.skin, 1)])
    return work.skin[head | ~hidden[work.skin].all(1)]


def grow(depth, faces, times):
    """Espalha o aparo pelos vizinhos, para a pele não fazer degrau."""
    for _ in range(times):
        most, wide = depth[faces].max(1), depth.copy()
        for c in range(3):
            np.maximum.at(wide, faces[:, c], most * 0.6)
        depth = wide
    return depth


def shrink(old, depth, normal, faces, most, times):
    """Soma o aparo novo ao que já havia."""
    depth = grow(np.where(depth > 0, depth + MARGIN, 0), faces, times)
    out = old - normal * depth[:, None]
    far = np.linalg.norm(out, axis=1)
    return out * np.minimum(1, most / np.maximum(far, 1e-9))[:, None]


def check(folder, outfit, shoes):
    """Confere uma roupa com um calçado; devolve o aparo da pele e o da meia, e o que ainda fura."""
    work = Work(folder)
    cloth, shoe = work.piece(outfit), work.piece(shoes)
    seen = shown_skin(work, cloth, shoe)
    bodies = {state: (work.bodies["%s/%s" % state].astype(float), work.bodies["joints/%s/%s" % state].astype(float)) for state in STATES}
    # só interessa a pele perto do pano, e o pano perto da pele (ou da meia)
    drawn = STATES.index(("woman" if outfit in ("skirt", "shorts") else "man", "average"))
    p = bodies[STATES[drawn]][0]
    a, b = worn(cloth, p, drawn), worn(shoe, p, drawn)
    near = cKDTree(np.vstack([p[np.unique(seen)], b])).query(a[cloth["faces"]].mean(1), distance_upper_bound=0.05)[0] < 0.05
    cf = cloth["faces"][near]
    cw = sample(cloth["weights"], cf)
    ids = np.unique(seen)
    ids = ids[cKDTree(sample(a, cf)).query(p[ids], distance_upper_bound=0.05)[0] < 0.05]
    middle = seen[np.isin(seen, ids).any(1)]
    around = seen[np.isin(seen, middle).any(1)]
    used = np.unique(around)
    trim, sock = np.zeros((len(p), 3)), np.zeros((len(shoe["refs"]), 3))
    report = []
    for turn in range(ROUNDS + 1):
        hurt, hurt_sock, report = np.zeros(len(p)), np.zeros(len(sock)), []
        for k, state in enumerate(STATES):
            p, joints = bodies[state]
            a, b = worn(cloth, p, k), worn(shoe, p, k)
            inside = b[:, 1] > cloth["hem"] + 0.018
            if cloth["hem"]:
                b = b + sock
            p = p + trim
            for name, turns in work.poses.items():
                pose = work.pose(joints, turns)
                x = np.zeros_like(p)
                x[used] = moved(p[used], work.weights[used], pose)
                over, foot = moved(a, cloth["weights"], pose), moved(b, shoe["weights"], pose)
                skin_n, cloth_n = normals(x, around), sample(normals(over, cloth["faces"]), cf)
                cloth_n /= np.maximum(np.linalg.norm(cloth_n, axis=1, keepdims=True), 1e-9)
                over = sample(over, cf)
                h = holes(x[ids], skin_n[ids], work.weights[ids], over, cloth_n, cw)
                hm = holes(x[middle].mean(1), skin_n[middle].mean(1), work.weights[middle].mean(1), over, cloth_n, cw)
                np.maximum.at(hurt, ids, h)
                np.maximum.at(hurt, middle.ravel(), np.repeat(hm, 3))
                hs = np.zeros(1)
                if cloth["hem"]:
                    hs = np.where(inside, 0, holes(foot, normals(foot, shoe["faces"]), shoe["weights"], over, cloth_n, cw))
                    hurt_sock = np.maximum(hurt_sock, hs)
                report.append((max(h.max(initial=0), hm.max(initial=0)) * 1000, hs.max() * 1000, "/".join(state), name, int((h > 0).sum() + (hm > 0).sum())))
        if turn < ROUNDS:
            q = bodies["man", "average"][0]
            trim = shrink(trim, hurt, normals(q, seen), seen, MOST, 2)
            trim[work.hand] = 0
            sock = shrink(sock, hurt_sock, normals(worn(shoe, q, 1), shoe["faces"]), shoe["faces"], 0.006, 1)
    return outfit, shoes, trim, sock, report


def run(folder):
    """Confere tudo e grava trims.bin: a pele de cada roupa e a meia de cada calçado."""
    from avatar_montar import Raw
    jobs = [(o, "sneakers") for o in parts.OUTFITS] + [("long_sleeve", s) for s in parts.SHOES if s != "sneakers"] + [("suit", s) for s in parts.SHOES if s != "sneakers"]
    raw, socks = Raw(), {}
    with ProcessPoolExecutor(8) as pool:
        for outfit, shoes, trim, sock, report in pool.map(check, [folder] * len(jobs), *zip(*jobs)):
            bad = [r for r in report if r[0] > 0]
            worst = max(report)
            print("  %-14s com %-10s: a pele fura em %3d de %d casos, até %.1f mm (%s, %s, %d pontos); a meia, até %.1f mm" % (
                outfit, shoes, len(bad), len(report), worst[0], worst[2], worst[3], worst[4], max(r[1] for r in report)))
            if shoes == "sneakers":
                raw.put_morph(outfit, trim, 1e-4)
            socks[shoes] = np.where(np.linalg.norm(sock, axis=1, keepdims=True) > np.linalg.norm(socks.get(shoes, sock * 0), axis=1, keepdims=True), sock, socks.get(shoes, sock * 0))
    for name, sock in socks.items():
        raw.put_morph(name, sock, 1e-4)
    index = json.load(open(os.path.join(folder, "index.json")))
    data = raw.save(os.path.join(folder, "trims.bin"))
    index["trims"] = {n: {"ids": data[n + ":ids"], "moves": data[n + ":moves"]} for n in {k.split(":")[0] for k in data}}
    json.dump(index, open(os.path.join(folder, "index.json"), "w"))
