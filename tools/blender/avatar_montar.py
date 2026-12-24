# AS PEÇAS DO AVATAR MONTADO (Fase 25.13): refaz tudo com um comando, a partir do MakeHuman que
# mora no perfil isolado do Blender. É Python puro (numpy, scipy e Pillow), sem abrir o Blender:
#
#   BLENDER_USER_RESOURCES=<perfil isolado> python tools/blender/avatar_montar.py <pasta de trabalho>
#
# A ideia: a FORMA mora só no molde (o corpo). Toda peça (roupa, cabelo, dente, cílio) guarda em
# que três pontos do molde cada ponto dela se apoia, e é vestida na hora de montar. Assim uma peça
# serve aos 2 corpos, às 4 formas e a todo rosto.
#
# Os passos, na ordem (dá para pedir só alguns, com --so=formas,pinturas,furos,recursos):
#   formas     o molde e as peças, crus, na pasta de trabalho;
#   pinturas   as imagens, direto em assets/models/avatar/montar/;
#   furos      quanto a pele encolhe debaixo de cada roupa, para não furar o pano nas poses do hub
#              (avatar_montar_furos.py). As poses vêm da Godot;
#   recursos   os .res e o catálogo (tools/gerar_avatar_pecas.gd, na Godot).
#
# As fontes ficam fora do repositório e são só lidas. A pasta de trabalho também fica fora dele.
import json
import os
import subprocess
import sys
import time
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import numpy as np

import avatar_montar_chapeus as hats
import avatar_montar_lista as parts
from avatar_montar_molde import (BASE, BODY, BONE, BONES, BONE_NAMES, FACE_GROUP, FACES, GROUPS, PARENTS, UV, UV_FACES, WEIGHTS,
                                 add_targets, bend, best_four, drawing, dress, group_points, islands, joints_of, lean, macro,
                                 normals, piece_weights, read_piece, rest_turns, triangles)

ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets/models/avatar/montar")
STATES = [(b, s) for b in parts.BODIES for s in parts.SHAPES]
# As medidas saem em passos de 1/16384 m (0,06 mm): o que não se vê vira zero e comprime bem.
STEP = 16384.0
CAP_DEEP = 14054             # um ponto da junta do pescoço do MakeHuman, uns 5 cm abaixo do buraco em todos os corpos
FACE_PARTS_BACK = 0.0045     # os dentes e a língua ficam isto (m) para dentro: num rosto magro, apareciam com a boca fechada


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


class Raw:
    """Um .bin com vetores crus e o índice deles (o gerar_avatar_pecas.gd lê)."""
    def __init__(self):
        self.data, self.index = bytearray(), {}

    def put(self, name, a, kind="f4"):
        a = np.asarray(a)
        if kind == "f4":
            step = {"tangents": 64.0, "bone_weights": 256.0}.get(name.split("/")[-1], STEP)
            a = np.round(a * step) / step
        a = np.ascontiguousarray(a, dtype=kind)
        self.index[name] = [kind, len(self.data), a.nbytes]
        self.data += a.tobytes()

    def put_morph(self, name, moves, least=3e-5):
        """Só os pontos que se mexem."""
        ids = np.where(np.abs(moves).max(1) > least)[0]
        self.put(name + ":ids", ids, "i4")
        self.put(name + ":moves", moves[ids])

    def put_drawing(self, d, prefix=""):
        for key, kind in (("source", "i4"), ("uv", "f4"), ("triangles", "i4"), ("tangents", "f4"), ("bones", "i4"), ("bone_weights", "f4"), ("above_neck", "u1")):
            self.put(prefix + key, d[key], kind)

    def save(self, path):
        with open(path, "wb") as f:
            f.write(self.data)
        return self.index


# --- O molde -------------------------------------------------------------------------------

def rest_body(points, height, gap):
    """O corpo no descanso do hub: em T, os pés no zero e na altura pedida. "how" é o que falta
    para vestir uma peça e levá-la à mesma pose."""
    scale = height / np.ptp(points[:BODY, 1])
    for _ in range(3):              # o descanso muda um pouco a altura: duas voltas acertam
        p = points * scale
        p = p - [0, p[:BODY, 1].min(), 0]
        joints = joints_of(p)
        turns, new = rest_turns(joints, gap)
        out = bend(p, WEIGHTS, joints, turns, new)
        floor = out[:BODY, 1].min()
        tall = out[:BODY, 1].max() - floor
        scale *= height / tall
    out[:, 1] -= floor
    new = new - [0, floor, 0]
    tips = [[new[BONE["head"]][0], out[:BODY, 1].max(), new[BONE["head"]][2]]]
    for side in "lr":
        ball = new[BONE["ball_" + side]]
        near = (np.abs(out[:BODY, 0] - ball[0]) < 0.06) & (out[:BODY, 1] < 0.12)
        tips.append([ball[0], 0.0, out[:BODY][near][:, 2].max()])
    return {"points": out, "joints": np.vstack([new, tips]), "how": (p, joints, turns, new), "scale": p[:BODY, 1].max() / np.ptp(points[:BODY, 1])}


def make_bodies():
    """O molde: os 8 corpos, os 12 rostos e as formas soltas (os controles e as vivas)."""
    average = {b: add_targets(BASE, macro(parts.GENDER[b], 0.5, *parts.SHAPE_MACROS[b]["average"])) for b in parts.BODIES}
    bodies = {}
    for b, s in STATES:
        far = add_targets(BASE, macro(parts.GENDER[b], 0.5, *parts.SHAPE_MACROS[b][s])) - average[b]
        bodies[b, s] = rest_body(average[b] + parts.SHAPE_POWER[s] * far, parts.HEIGHT[b], parts.ANKLE_GAP[b][s])

    faces, masks = {}, {}
    for b in parts.BODIES:
        body = bodies[b, "average"]
        p, neck = body["points"], body["joints"][BONE["neck_01"]]
        # a emenda: 0 na base do pescoço e 1 na altura do queixo, inclinada como o pescoço
        masks[b] = smooth((p[:, 1] + 0.35 * (p[:, 2] - neck[2]) - (neck[1] + 0.035)) / 0.06) * (np.abs(p[:, 0]) < 0.2)
        ring = (np.abs(p[:BODY, 1] - neck[1] - 0.02) < 0.02) & (np.abs(p[:BODY, 0]) < 0.1)
        for name, age, race, traits, _ in parts.FACES[b]:
            # a cabeça não gira no descanso: basta alinhar pelo pescoço
            face = add_targets(BASE, macro(parts.GENDER[b], age, *parts.SHAPE_MACROS[b]["average"], race=race) + traits + parts.REST_FACE)
            move = face * body["scale"] - p
            faces[name] = (move - move[:BODY][ring].mean(0)) * masks[b][:, None]

    loose = {}
    for name, ends in parts.CONTROLS.items():
        for sign, stack in zip("-+", ends):
            loose["control/%s%s" % (name, sign)] = add_targets(np.zeros_like(BASE), stack)
    for name, stack in parts.LIVE_SHAPES.items():
        loose["live/" + name] = add_targets(np.zeros_like(BASE), stack)
    for group, move in parts.MOUTH_INSIDE.items():
        loose["live/a"][group_points(group)] += move
    for name in loose:
        loose[name] = loose[name] * masks["man"][:, None] * 0.97
    return bodies, faces, loose


def skin_faces(points):
    """Os quadrados da cabeça e os do resto da pele. A cabeça tem a pintura do rosto e as formas vivas."""
    skin = np.array([g == GROUPS["body"] for g in FACE_GROUP])
    uv = np.array([UV[f].mean(0) for f in UV_FACES])
    head = skin & (uv[:, 0] > 0.625) & (uv[:, 1] > 0.14) & (uv[:, 1] < 0.83)
    # nesse canto da pintura caem também uns retalhos do braço, que furavam a manga
    head &= np.array([np.abs(points[f][:, 0]).max() < 0.2 and points[f][:, 1].min() > 1.3 for f in FACES])
    return skin, head


def neck_cap(d):
    """O TAMPO do pescoço para a 1ª pessoa: sem a cabeça, a pele fica aberta ali. Liga em leque a
    borda do buraco. São pontos do molde, no sentido em que o tampo olha para cima."""
    keep = ~d["above_neck"][d["triangles"]].any(1)
    rest, gone = d["source"][d["triangles"][keep]], d["source"][d["triangles"][~keep]]
    sides = {(a, b) for t in rest for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0]))}
    other = {(a, b) for t in gone for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0]))}
    after = {a: b for a, b in sides if (b, a) in other}
    start = ring = max(after)
    loop = [start]
    while after[ring] != start and len(loop) <= len(after):
        ring = after[ring]
        loop.append(ring)
    assert len(loop) == len(after), "o buraco do pescoço não é um anel só"
    # até um ponto FUNDO, dentro do peito: ligar a borda a ela mesma passava por cima da camisa
    return np.array([[b, a, CAP_DEEP] for a, b in zip(loop, loop[1:] + loop[:1])])


# --- As peças ------------------------------------------------------------------------------

def make_piece(work, kind, name, bodies, skin_tri):
    ours = name in hats.MAKERS
    average = bodies["man", "average"]
    if ours:
        piece = hats.MAKERS[name][0](average["points"], skin_tri)
        drawn_on, plain, weights = "man", (), np.zeros((len(piece["refs"]), len(BONES)))
        weights[:, BONE["head"]] = 1
        solid = piece["solid"]
        worn = lean(piece, average["points"]) + solid
    else:
        pack, source, drawn_on, plain = parts.KINDS[kind][name]
        piece = read_piece(pack, source)
        weights = piece_weights(piece)
        body = bodies[drawn_on, "average"]
        worn = bend(dress(piece, body["how"][0]), weights, *body["how"][1:])
        solid = worn - lean(piece, body["points"])
        if name in ("teeth", "tongue"):
            solid = solid - [0, 0, FACE_PARTS_BACK]

    # A folga cresce com o tamanho da parte (o pé, a cabeça): uma escala por corpo e forma.
    def size(state):
        p = bodies[state]["how"][0]
        return np.array([abs(p[piece["scales"][k][0], k] - p[piece["scales"][k][1], k]) if k in piece["scales"] else 1.0 for k in range(3)])
    scales = np.array([size(s) / size((drawn_on, "average")) for s in STATES])

    worst = 0.0
    if not ours:    # quanto a conta simples (a folga em escala) erra em relação à do MakeHuman
        for k, state in enumerate(STATES):
            right = bend(dress(piece, bodies[state]["how"][0]), weights, *bodies[state]["how"][1:])
            worst = max(worst, np.percentile(np.linalg.norm(lean(piece, bodies[state]["points"]) + solid * scales[k] - right, axis=1), 95))

    island = islands(piece["faces"], len(piece["refs"]))
    count = np.bincount(island)[island]
    tint = np.ones(len(worn))
    if kind == "outfit":
        tint = 1.0 - np.isin(count, plain)
    elif name == "eyes":
        tint = (count == 256) * 1.0     # 1 = a córnea, transparente; 0 = o globo
    d = drawing(piece["faces"], piece["uv_faces"], piece["uv"], worn, best_four(weights))
    if kind == "eyebrows":              # a imagem é só a faixa onde há fio
        x0, y0, x1, y1 = parts.BROW_CROP
        d["uv"] = (d["uv"] - [x0, y0]) / [x1 - x0, y1 - y0]
    # Na 1ª pessoa, o que é da cabeça sai inteiro, até a trança, e a roupa fica inteira, com a gola:
    # tirar triângulos dela abria buracos no peito, com a pele aparecendo.
    d["above_neck"][:] = kind not in ("outfit", "shoes")
    raw = Raw()
    raw.put("refs", piece["refs"], "i4")
    raw.put("ref_weights", piece["ref_weights"])
    raw.put("offsets", solid)
    raw.put("scales", scales)
    raw.put("hides", piece["hides"][piece["hides"] < BODY], "i4")
    raw.put("tint", tint[d["source"]] > 0.5, "u1")
    raw.put_drawing(d)
    if kind == "hat":
        refs, offsets = hats.hair_line(name, average["points"], skin_tri)
        raw.put("hair_line_refs", refs, "i4")
        raw.put("hair_line_offsets", offsets)
    return {"kind": kind, "hem": round(float(worn[:, 1].min()), 4) if name in parts.LONG_LEGS else 0.0, "error_mm": round(worst * 1000, 2),
            "data": raw.save(os.path.join(work, name + ".bin"))}


def make_shapes(work):
    bodies, faces, loose = make_bodies()
    base = bodies["man", "average"]
    raw = Raw()
    raw.put("points", base["points"])
    for (b, s), body in bodies.items():
        raw.put_morph("shape/%s/%s" % (b, s), body["points"] - base["points"])
        raw.put("joints/%s/%s" % (b, s), body["joints"])
    for name, move in faces.items():
        raw.put_morph("face/" + name, move)
    for name, move in loose.items():
        raw.put_morph(name, move)
    skin, head = skin_faces(base["points"])
    skin_weights = best_four(WEIGHTS)
    for name, use in (("head", head), ("body", skin & ~head)):
        d = drawing(FACES, UV_FACES, UV, base["points"], skin_weights, use)
        raw.put_drawing(d, name + "/")
    raw.put("neck_cap", neck_cap(drawing(FACES, UV_FACES, UV, base["points"], skin_weights, skin)), "i4")
    index = {"bones": [BONE_NAMES[b] for b in BONES] + ["HeadTop_End", "LeftToe_End", "RightToe_End"],
             "parents": PARENTS + [BONE["head"], BONE["ball_l"], BONE["ball_r"]], "body_points": BODY, "pieces": {}}
    index["mold"] = raw.save(os.path.join(work, "mold.bin"))
    skin_tri = triangles(FACES, UV_FACES, skin)[0]
    for kind, names in parts.KINDS.items():
        for name in list(names) + (list(hats.MAKERS) if kind == "hat" else []):
            index["pieces"][name] = make_piece(work, kind, name, bodies, skin_tri)
    # O que a prova dos furos precisa, sem refazer nada.
    np.savez(os.path.join(work, "bodies.npz"), weights=np.hstack([skin_weights, np.zeros((len(BASE), 3))]), skin=skin_tri, head=triangles(FACES, UV_FACES, head)[0],
             **{"%s/%s" % s: b["points"] for s, b in bodies.items()}, **{"joints/%s/%s" % s: b["joints"] for s, b in bodies.items()})
    with open(os.path.join(work, "index.json"), "w") as f:
        json.dump(index, f)
    for name, p in sorted(index["pieces"].items(), key=lambda x: -x[1]["error_mm"])[:4]:
        print("  encaixe de %-14s: 95%% dos pontos a menos de %.1f mm da conta do MakeHuman" % (name, p["error_mm"]))


# --- Os passos -----------------------------------------------------------------------------

def godot(*args):
    """A Godot da bateria, sem janela e na fila."""
    bash = "C:/Program Files/Git/bin/bash.exe" if os.name == "nt" else "bash"
    done = subprocess.run([bash, "tools/godot_da_bateria.sh", "--headless", "--path", ".", *args], cwd=ROOT, capture_output=True, text=True, encoding="utf8", errors="replace")
    lines = [x for x in done.stdout.splitlines() + done.stderr.splitlines() if x.startswith("PEÇAS") or "ERROR" in x]
    print("\n".join(lines))
    if done.returncode:
        raise SystemExit("A Godot parou com o erro %d." % done.returncode)


def make_paint(work):
    import avatar_montar_pinturas as paint
    os.makedirs(OUT + "/pinturas", exist_ok=True)
    notes = {}
    with ProcessPoolExecutor(6) as pool:
        for job in [pool.submit(run, OUT + "/pinturas", *args) for run, args in paint.jobs()]:
            if job.result():
                notes[job.result()[0]] = job.result()[1]
    with open(os.path.join(work, "paint.json"), "w") as f:
        json.dump(notes, f)


def main():
    folders = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(folders) != 1:
        raise SystemExit("Uso: python tools/blender/avatar_montar.py <pasta de trabalho> [--so=formas,pinturas,furos,recursos]")
    work = os.path.abspath(folders[0])
    os.makedirs(work, exist_ok=True)
    steps = next((a[5:].split(",") for a in sys.argv if a.startswith("--so=")), ["formas", "pinturas", "furos", "recursos"])
    script = ("-s", "res://tools/gerar_avatar_pecas.gd", "--")
    for step in steps:
        start = time.time()
        if step == "formas":
            make_shapes(work)
        elif step == "pinturas":
            make_paint(work)
            godot("--import")
        elif step == "furos":
            import avatar_montar_furos
            if not os.path.exists(work + "/poses.json"):
                godot(*script, "poses", work)
            avatar_montar_furos.run(work)
        elif step == "recursos":
            godot(*script, "recursos", work)
        print("%s: %.0f s" % (step, time.time() - start))


if __name__ == "__main__":
    main()
