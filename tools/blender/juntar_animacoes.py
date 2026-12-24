# O CORPO E OS MOVIMENTOS DO AVATAR (Fase 24.5). Roda no Blender, sem janela, e escreve:
#   - assets/quaternius/animated_human.glb: o corpo "Animated Human" da Quaternius,
#     sem animação, em metros, virado para +Z e com o descanso em T (o do arquivo
#     original é uma pose de luta, que torce as pernas em qualquer conversão);
#   - assets/models/avatar/movimentos.glb: só o esqueleto do corpo e os clipes da
#     lista CLIPES, das três fontes (todas CC0).
#
# Uso, da raiz do repositório. As fontes ficam fora dele: a pasta tem ual1/ (Quaternius)
# e m2m/mais/ (os .blend do Mesh2Motion). O corpo original, com a pose de luta e os
# clipes de antes, está no git:
#   git show c6c7e4e:assets/quaternius/animated_human.glb > original.glb
#   blender --background --factory-startup --disable-autoexec \
#     --python tools/blender/juntar_animacoes.py -- <pasta das fontes> <corpo original .glb> [pasta de saída]
# Com a pasta de saída, nada do repositório muda. No fim, o script escreve as medidas
# (velocidade, ciclo e contatos) que vão para components/avatar/avatar_clips.gd.
#
# Na importação: o BoneMap (assets/models/avatar/ossos_do_corpo.tres) mora em
# PATH:RootNode/Human Armature/Skeleton3D no .import. Com o caminho errado a Godot não
# avisa; quem acusa é o check_animacoes. O .import dos movimentos desliga o otimizador
# (tirava os braços até 0,3° do lugar) e guarda as trilhas que não mudam (sem elas, o
# osso ficaria na pose do clipe anterior).
#
# A conta de cada osso é a mesma do BoneMap da Godot: o giro do osso em relação à T
# DA FONTE, aplicado na T do corpo. Ela é feita aqui, e não na importação, porque um
# .glb com um esqueleto só não pode ter três descansos diferentes.
import json
import math
import os
import struct
import sys

import bpy
import numpy as np

QUADROS_POR_SEGUNDO = 30.0
UAL1 = "ual1/extraido/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb"
M2M = "m2m/mais/animation-human-%s.blend"
# [nome no hub, fonte, nome na fonte, como encosta no chão, se é um ciclo de passos]
#   chão: "tudo" = o ponto mais baixo do clipe; "começo"/"fim" = esse quadro;
#   outro nome = usa a mesma altura desse clipe (o pulo no ar não toca o chão).
# O sufixo _loop faz a Godot repetir o clipe, e ela tira o sufixo do nome.
CLIPES = [
    ("Idle_loop", "ual", "Idle_Loop", "tudo", None),
    ("IdleSubtle_loop", "m2m", "idle-subtle", "tudo", None),
    ("IdleFoldArms_loop", "m2m", "idle-foldarms", "tudo", None),
    ("IdleListening_loop", "m2m", "idle-listening", "tudo", None),
    ("Talk_loop", "ual", "Idle_Talking_Loop", "tudo", None),
    ("Walk_loop", "hoje", "Walk", "tudo", 1),
    ("Run_loop", "hoje", "Run", "tudo", 1),
    ("Sprint_loop", "ual", "Sprint_Loop", "tudo", 1),
    ("WalkBack_loop", "m2m", "walk-backwards", "tudo", -1),
    ("JumpStart", "ual", "Jump_Start", "começo", None),
    ("JumpAir_loop", "ual", "Jump_Loop", "JumpStart", None),
    ("JumpLand", "ual", "Jump_Land", "fim", None),
    ("Wave", "m2m", "greeting", "tudo", None),
    ("Cheer", "m2m", "victory", "tudo", None),
    ("SitGround_loop", "m2m", "sit-ground-idle", "tudo", None),
    ("Dance1_loop", "m2m", "dance-body-roll", "tudo", None),
    ("Dance2_loop", "m2m", "dance-reach-hip", "tudo", None),
]
# O JEITO DE ANDAR (Fase 25.20): cada um vira dois clipes, o passo ("Walk" + nome) e a pose
# parada ("Idle" + nome). As pernas e o quadril são os do Walk e do Idle, sem mudar nada: a
# velocidade natural, os apoios e o pé no chão continuam os mesmos. O tronco, a cabeça e os
# braços vêm do clipe do Mesh2Motion, na mesma fase do passo. Por cima, ajustes pequenos:
#   tronco, cabeça: graus para a frente (negativo = para trás);
#   braço: quantas vezes o balanço do clipe;
#   ginga: graus que o tronco pende para o lado do pé que está no chão;
#   abre: graus que os braços se afastam do corpo (negativo = junto dele).
# [nome, clipe do Mesh2Motion, tronco, cabeça, braço, ginga, abre]
JEITOS = [
    ("Relaxed", "walk-relaxed", 10.0, 5.0, 1.7, 6.0, 3.0),
    ("Formal", "walk-formal", -7.0, -5.0, 0.4, 0.0, -9.0),
    ("Happy", "walk-happy", -2.0, 5.0, 1.05, 3.0, -1.0),
]
# Os clipes de hoje foram gravados a 30 quadros por segundo e exportados a 24: o
# arquivo termina antes de fechar a volta (a pose pulava 15° no andar e 9° no
# correr). O tempo que falta foi medido pela velocidade dos ossos na emenda.
CICLO_DE_HOJE = {"Walk": 31 / 30.0, "Run": 19 / 30.0}
# A altura do corpo no hub antes da 24.5 (m por unidade da malha): ele não muda de tamanho.
ESCALA = 0.3246659174545084 * 69.1827087402344
# A malha original olha para +X; o corpo do hub olha para +Z.
VIRA = np.array([[0, 0, -1.0], [0, 1, 0], [1, 0, 0]])
# O Blender tem o Z para cima; o glTF e a Godot, o Y.
DE_PE = np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1.0]])


def mapa_dos_ossos():
    """Osso do corpo -> osso das fontes (a Quaternius nova e o Mesh2Motion usam os mesmos nomes)."""
    mapa = {"Hips": "pelvis", "Spine": "spine_01", "Spine1": "spine_02", "Spine2": "spine_03",
            "Neck": "neck_01", "Head": "Head"}
    partes = {"Shoulder": "clavicle", "Arm": "upperarm", "ForeArm": "lowerarm", "Hand": "hand",
              "UpLeg": "thigh", "Leg": "calf", "Foot": "foot", "ToeBase": "ball"}
    for lado, letra in (("Left", "_l"), ("Right", "_r")):
        for nosso, deles in partes.items():
            mapa[lado + nosso] = deles + letra
        for k in (1, 2, 3):
            mapa["%sHandThumb%d" % (lado, k)] = "thumb_0%d%s" % (k, letra)
            mapa["%sHandIndex%d" % (lado, k)] = "index_0%d%s" % (k, letra)
    return mapa


MAPA = mapa_dos_ossos()
# Os quatro ossos retos de cada lado: na T, eles apontam para onde apontam na T da fonte.
RETOS = {lado + a: lado + b for lado in ("Left", "Right")
         for a, b in (("Arm", "ForeArm"), ("ForeArm", "Hand"), ("UpLeg", "Leg"), ("Leg", "Foot"))}


# --- Contas de giro ----------------------------------------------------------------

def matriz(q):
    """Quatérnios xyzw (n,4) -> matrizes (n,3,3)."""
    x, y, z, w = np.moveaxis(np.asarray(q, float), -1, 0)
    return np.stack([
        np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], -1),
        np.stack([2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], -1),
        np.stack([2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1)], -2)


def quaternio(matrizes):
    """Matrizes (n,3,3) -> quatérnios xyzw, sem trocar de sinal entre um quadro e outro."""
    saida = np.zeros((len(matrizes), 4))
    for i, m in enumerate(matrizes):
        # O maior dos quatro termos dá a conta mais precisa.
        t = np.array([1 + m[0, 0] - m[1, 1] - m[2, 2], 1 - m[0, 0] + m[1, 1] - m[2, 2],
                      1 - m[0, 0] - m[1, 1] + m[2, 2], 1 + m[0, 0] + m[1, 1] + m[2, 2]])
        k = int(np.argmax(t))
        q = [np.array([t[0], m[0, 1] + m[1, 0], m[0, 2] + m[2, 0], m[2, 1] - m[1, 2]]),
             np.array([m[0, 1] + m[1, 0], t[1], m[1, 2] + m[2, 1], m[0, 2] - m[2, 0]]),
             np.array([m[0, 2] + m[2, 0], m[1, 2] + m[2, 1], t[2], m[1, 0] - m[0, 1]]),
             np.array([m[2, 1] - m[1, 2], m[0, 2] - m[2, 0], m[1, 0] - m[0, 1], t[3]])][k]
        q /= np.linalg.norm(q)
        saida[i] = -q if i and q @ saida[i - 1] < 0 else q
    return saida


def giro_minimo(de, para):
    """O menor giro que leva a direção "de" até "para"."""
    de, para = de / np.linalg.norm(de), para / np.linalg.norm(para)
    v = np.cross(de, para)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + de @ para)


def instantes(duracao):
    """De 1/30 em 1/30 s, e o fim: a grade em que a Godot lê os clipes. Fora dela, ela
    misturaria dois quadros, e um braço rápido saía até 9° do lugar."""
    n = math.ceil(duracao * QUADROS_POR_SEGUNDO - 1e-4)
    return np.append(np.arange(n) / QUADROS_POR_SEGUNDO, duracao)


def amostrar(tempos, valores, quando, ciclo=0.0, giro=False):
    """Os valores em cada instante. Com "ciclo", o fim da volta emenda no começo."""
    if ciclo:
        tempos, valores = np.append(tempos, ciclo), np.vstack([valores, valores[:1]])
    if giro:
        valores = valores.copy()
        for k in range(1, len(valores)):
            if valores[k] @ valores[k - 1] < 0:
                valores[k] = -valores[k]
    r = np.stack([np.interp(quando, tempos, valores[:, k]) for k in range(valores.shape[1])], -1)
    return r / np.linalg.norm(r, axis=1, keepdims=True) if giro else r


# --- Ler e escrever .glb -------------------------------------------------------------

TIPOS = {5121: "<u1", 5123: "<u2", 5125: "<u4", 5122: "<i2", 5126: "<f4"}
LARGURA = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    def __init__(self, caminho):
        with open(caminho, "rb") as arquivo:
            dados = arquivo.read()
        tamanho = struct.unpack("<I", dados[12:16])[0]
        self.json, self.bloco = json.loads(dados[20:20 + tamanho]), dados[28 + tamanho:]
        self.nos = self.json["nodes"]
        self.pai = {c: i for i, no in enumerate(self.nos) for c in no.get("children", [])}
        self.indice = {no.get("name"): i for i, no in enumerate(self.nos)}

    def ler(self, i):
        a = self.json["accessors"][i]
        v = self.json["bufferViews"][a["bufferView"]]
        tipo, n = np.dtype(TIPOS[a["componentType"]]), LARGURA[a["type"]]
        inicio = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.ndarray((a["count"], n), tipo, self.bloco, inicio, (v.get("byteStride", n * tipo.itemsize), tipo.itemsize)).copy()

    def descanso(self):
        """As matrizes de descanso no mundo, por nome de nó."""
        return {self.nos[i].get("name"): m[0] for i, m in self.no_mundo({}, 1).items()}

    def no_mundo(self, canais, n):
        """As matrizes de cada nó no mundo, em n quadros. canais: (nó, caminho) -> valores."""
        pronto = {}

        def no(i):
            if i in pronto:
                return pronto[i]
            dados = self.nos[i]
            local = np.repeat(np.eye(4)[None], n, 0)
            giro = canais.get((i, "rotation"), np.repeat([dados.get("rotation", [0, 0, 0, 1])], n, 0))
            local[:, :3, :3] = matriz(giro) * np.array(dados.get("scale", [1, 1, 1]))
            local[:, :3, 3] = canais.get((i, "translation"), dados.get("translation", [0, 0, 0]))
            pronto[i] = no(self.pai[i]) @ local if i in self.pai else local
            return pronto[i]
        for i in range(len(self.nos)):
            no(i)
        return pronto

    def animacao(self, nome, ciclo=0.0):
        """(canais já amostrados, os instantes dos quadros)."""
        a = next(x for x in self.json["animations"] if x["name"].split("|")[-1] == nome)
        lidos = [(c["target"], self.ler(a["samplers"][c["sampler"]]["input"])[:, 0].astype(float),
                  self.ler(a["samplers"][c["sampler"]]["output"]).astype(float)) for c in a["channels"]]
        duracao = ciclo or max(t[-1] for _, t, _ in lidos)
        quando = instantes(duracao)
        return {(alvo["node"], alvo["path"]): amostrar(t, v, quando, ciclo, alvo["path"] == "rotation")
                for alvo, t, v in lidos if alvo["path"] != "scale"}, quando


class Escritor:
    """Monta um .glb do zero, só com o que entra nele."""
    def __init__(self):
        self.json = {"asset": {"version": "2.0", "generator": "Game Hub, tools/blender/juntar_animacoes.py"},
                     "accessors": [], "bufferViews": []}
        self.bloco = bytearray()

    def por(self, dados, tipo, limites=False, normalizado=False):
        dados = np.asarray(dados)
        dados = dados.astype("<f4") if dados.dtype.kind == "f" else dados
        componente = next(k for k, v in TIPOS.items() if np.dtype(v) == dados.dtype)
        while len(self.bloco) % 4:
            self.bloco.append(0)
        self.json["bufferViews"].append({"buffer": 0, "byteOffset": len(self.bloco), "byteLength": dados.nbytes})
        self.bloco.extend(dados.tobytes())
        a = {"bufferView": len(self.json["bufferViews"]) - 1, "componentType": componente, "count": len(dados), "type": tipo}
        if limites:
            v = dados.reshape(len(dados), -1)
            a["min"], a["max"] = [float(x) for x in v.min(0)], [float(x) for x in v.max(0)]
        if normalizado:
            a["normalized"] = True
        self.json["accessors"].append(a)
        return len(self.json["accessors"]) - 1

    def gravar(self, caminho):
        while len(self.bloco) % 4:
            self.bloco.append(0)
        self.json["buffers"] = [{"byteLength": len(self.bloco)}]
        texto = json.dumps(self.json, separators=(",", ":")).encode()
        texto += b" " * (-len(texto) % 4)
        os.makedirs(os.path.dirname(caminho), exist_ok=True)
        with open(caminho, "wb") as arquivo:
            arquivo.write(struct.pack("<III", 0x46546C67, 2, 28 + len(texto) + len(self.bloco)))
            arquivo.write(struct.pack("<II", len(texto), 0x4E4F534A) + texto)
            arquivo.write(struct.pack("<II", len(self.bloco), 0x004E4942) + bytes(self.bloco))
        print("ESCRITO %s (%d KB)" % (caminho, os.path.getsize(caminho) // 1024))


# --- O corpo -----------------------------------------------------------------------

class Corpo:
    """O modelo original, em metros e virado para +Z, com o descanso em T."""
    def __init__(self, caminho, t_da_fonte):
        self.glb = Glb(caminho)
        pele = self.glb.json["skins"][0]
        inversas = self.glb.ler(pele["inverseBindMatrices"]).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)
        nomes = [self.glb.nos[j]["name"] for j in pele["joints"]]
        presa = {n: np.linalg.inv(inversas[k]) for k, n in enumerate(nomes)}
        # Os ossos na ordem da pele (o pai antes do filho).
        self.ossos = nomes
        self.pai = {n: self.glb.nos[self.glb.pai[self.glb.indice[n]]]["name"] for n in nomes}
        # A pose em que a malha foi presa.
        self.giro_preso = {n: VIRA @ m[:3, :3] for n, m in presa.items()}
        lugar = {n: VIRA @ m[:3, 3] * ESCALA for n, m in presa.items()}
        self.distancia = {n: self.giro_preso[self.pai[n]].T @ (lugar[n] - lugar[self.pai[n]])
                          for n in nomes if self.pai[n] in presa}
        self.preso_em = lugar
        malha = self.glb.json["meshes"][0]["primitives"][0]
        self.malha = malha
        self.pontos = self.glb.ler(malha["attributes"]["POSITION"]) @ VIRA.T * ESCALA
        # A T: a pose presa, com braços e pernas na direção da T da fonte.
        self.giro_t = dict(self.giro_preso)
        for osso, seguinte in RETOS.items():
            alvo = t_da_fonte[MAPA[seguinte]][:3, 3] - t_da_fonte[MAPA[osso]][:3, 3]
            self.giro_t[osso] = giro_minimo(lugar[seguinte] - lugar[osso], alvo) @ self.giro_preso[osso]
        # A sola: o calcanhar anda com o pé, e a ponta, com os dedos.
        self.sola = {}
        for lado, sinal in (("Left", 1), ("Right", -1)):
            p = self.pontos[(self.pontos[:, 0] * sinal > 0) & (self.pontos[:, 1] < 0.02)]
            pe, dedos = lado + "Foot", lado + "ToeBase"
            calcanhar = np.array([lugar[pe][0], p[:, 1].min(), p[:, 2].min() + 0.02])
            ponta = np.array([lugar[dedos][0], p[:, 1].min(), lugar[dedos][2]])
            self.sola[lado] = [(pe, self.giro_preso[pe].T @ (calcanhar - lugar[pe])),
                               (dedos, self.giro_preso[dedos].T @ (ponta - lugar[dedos]))]
        # Em pé na T, com a sola no chão.
        quadril = lugar["Hips"].copy()
        t = {n: g[None] for n, g in self.giro_t.items()}
        quadril[1] -= self.altura_da_sola(t, quadril[None]).min()
        self.lugar_t = {n: p[0] for n, p in self.lugares(t, quadril[None]).items()}
        self.perna = self.lugar_t["LeftUpLeg"][1] - self.lugar_t["LeftFoot"][1]

    def lugares(self, giros, quadril):
        p = {"Hips": quadril}
        for osso in self.ossos[1:]:
            pai = self.pai[osso]
            p[osso] = p[pai] + np.einsum("nij,j->ni", giros[pai], self.distancia[osso])
        return p

    def pontos_da_sola(self, giros, quadril):
        p = self.lugares(giros, quadril)
        return {lado: [p[o] + np.einsum("nij,j->ni", giros[o], v) for o, v in partes] for lado, partes in self.sola.items()}

    def altura_da_sola(self, giros, quadril):
        """O ponto mais baixo das duas solas, por quadro."""
        return np.min([q[:, 1] for partes in self.pontos_da_sola(giros, quadril).values() for q in partes], axis=0)

    def esqueleto(self, escritor):
        """Põe os nós e a pele no arquivo. Devolve osso -> número do nó."""
        no = {"RootNode": 0, "Human Armature": 1}
        no.update({o: k + 2 for k, o in enumerate(self.ossos)})
        nos = [{"name": n} for n in no]
        nos[0]["children"] = [1]
        for osso in self.ossos:
            pai = self.pai[osso]
            nos[no[pai]].setdefault("children", []).append(no[osso])
            local = self.giro_t[pai].T @ self.giro_t[osso] if pai in self.giro_t else self.giro_t[osso]
            nos[no[osso]]["rotation"] = [float(x) for x in quaternio(local[None])[0]]
            nos[no[osso]]["translation"] = [float(x) for x in self.distancia.get(osso, self.lugar_t["Hips"])]
        inversas = []
        for osso in self.ossos:
            m = np.eye(4)
            m[:3, :3], m[:3, 3] = self.giro_preso[osso], self.preso_em[osso]
            inversas.append(np.linalg.inv(m).T.reshape(16))
        escritor.json.update({"scene": 0, "scenes": [{"name": "Root Scene", "nodes": [0]}], "nodes": nos,
                              "skins": [{"joints": [no[o] for o in self.ossos], "skeleton": no["Hips"],
                                         "inverseBindMatrices": escritor.por(np.array(inversas), "MAT4")}]})
        return no

    def gravar(self, caminho):
        e = Escritor()
        self.esqueleto(e)
        at = self.malha["attributes"]
        normais = self.glb.ler(at["NORMAL"]) @ VIRA.T
        e.json["meshes"] = [{"name": "Human_Mesh", "primitives": [{"material": 0, "mode": 4,
            "indices": e.por(self.glb.ler(self.malha["indices"]), "SCALAR"),
            "attributes": {"POSITION": e.por(self.pontos, "VEC3", limites=True), "NORMAL": e.por(normais, "VEC3"),
                           "TEXCOORD_0": e.por(self.glb.ler(at["TEXCOORD_0"]), "VEC2"),
                           "JOINTS_0": e.por(self.glb.ler(at["JOINTS_0"]), "VEC4"),
                           "WEIGHTS_0": e.por(self.glb.ler(at["WEIGHTS_0"]), "VEC4")}}]}]
        e.json["materials"] = self.glb.json["materials"]
        e.json["nodes"][0]["children"].append(len(e.json["nodes"]))
        e.json["nodes"].append({"name": "Human_Mesh", "mesh": 0, "skin": 0})
        e.gravar(caminho)


# --- As três fontes: cada uma devolve (giros dos ossos do corpo, lugar do quadril, instantes) ---

def ler_de_hoje(corpo, nome):
    ciclo = CICLO_DE_HOJE.get(nome, 0.0)
    canais, quando = corpo.glb.animacao(nome, ciclo)
    giros = {}
    for osso in corpo.ossos:
        i = corpo.glb.indice[osso]
        local = matriz(canais.get((i, "rotation"), np.repeat([corpo.glb.nos[i]["rotation"]], len(quando), 0)))
        giros[osso] = giros[corpo.pai[osso]] @ local if corpo.pai[osso] in giros else local
    return giros, canais[(corpo.glb.indice["Hips"], "translation")] * ESCALA, quando


def ler_ual(fonte, nome):
    canais, quando = fonte.animacao(nome)
    mundo = fonte.no_mundo(canais, len(quando))
    return {o: mundo[fonte.indice[o]] for o in MAPA.values()}, fonte.descanso(), quando


def ler_m2m(caminho, partes=0):
    """O Blender calcula a pose (os clipes do Mesh2Motion usam ossos de controle). Com "partes",
    a volta é lida em tantas partes iguais, e não de 1/30 em 1/30 s."""
    bpy.ops.wm.open_mainfile(filepath=caminho, use_scripts=False)
    cena = bpy.context.scene
    armadura = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    if armadura.animation_data is None:
        armadura.animation_data_create()
    if armadura.animation_data.action is None:
        armadura.animation_data.action = bpy.data.actions[0]
    inicio, fim = armadura.animation_data.action.frame_range
    ritmo = cena.render.fps / cena.render.fps_base
    duracao = (fim - inicio) / ritmo
    quando = np.linspace(0.0, duracao, partes + 1) if partes else instantes(duracao)
    nomes = {o: {"Head": "head"}.get(o, o) for o in MAPA.values()}
    pose = {o: np.zeros((len(quando), 4, 4)) for o in nomes}
    for q, segundos in enumerate(quando):
        t = inicio + segundos * ritmo
        cena.frame_set(int(math.floor(t)), subframe=float(t - math.floor(t)))
        for osso, deles in nomes.items():
            pose[osso][q] = DE_PE @ np.array(armadura.matrix_world @ armadura.pose.bones[deles].matrix)
    descanso = {o: DE_PE @ np.array(armadura.matrix_world @ armadura.data.bones[d].matrix_local) for o, d in nomes.items()}
    return pose, descanso, quando


def passar_para_o_corpo(corpo, pose, t_da_fonte):
    """O giro de cada osso desde a T da fonte, aplicado na T do corpo."""
    giros = {}
    for osso in corpo.ossos:
        if osso in MAPA:
            fonte = MAPA[osso]
            giros[osso] = pose[fonte][:, :3, :3] @ t_da_fonte[fonte][:3, :3].T @ corpo.giro_t[osso]
        else:  # as pontas (dedos, topo da cabeça) seguem o pai
            giros[osso] = giros[corpo.pai[osso]] @ (corpo.giro_t[corpo.pai[osso]].T @ corpo.giro_t[osso])
    razao = corpo.perna / (t_da_fonte["thigh_l"][1, 3] - t_da_fonte["foot_l"][1, 3])
    return giros, corpo.lugar_t["Hips"] + (pose["pelvis"][:, :3, 3] - t_da_fonte["pelvis"][:3, 3]) * razao


# --- O passo --------------------------------------------------------------------------

def medir_passo(corpo, giros, quadril, duracao, sentido):
    """Velocidade natural (m/s, pela sola) e o apoio de cada pé: [começo, quanto dura], em frações
    do ciclo. O último quadro é igual ao primeiro. Devolve também o quadro em que o pé esquerdo,
    no chão, passa debaixo do quadril."""
    n = len(quadril) - 1
    dt = duracao / n
    lugares, solas = corpo.lugares(giros, quadril), corpo.pontos_da_sola(giros, quadril)
    velocidades, apoio, debaixo = [], {}, {}
    for lado, (calcanhar, ponta) in solas.items():
        altura = np.minimum(calcanhar[:n, 1], ponta[:n, 1])
        pe = lugares[lado + "Foot"][:n, 2] * sentido
        para_tras = -(np.roll(pe, -1) - np.roll(pe, 1)) / (2 * dt)
        no_chao = (altura - altura.min() < 0.025) & (para_tras > 0.1)
        # O maior trecho seguido, contando a volta do ciclo.
        inicio, dura = 0, 0
        for i in range(n):
            if no_chao[i] and not no_chao[i - 1]:
                k = 0
                while k < n and no_chao[(i + k) % n]:
                    k += 1
                if k > dura:
                    inicio, dura = i, k
        trecho = [(inicio + k) % n for k in range(dura)]
        meio = (calcanhar[:n, 2] + ponta[:n, 2]) * sentido / 2
        velocidades += [-(meio[(q + 1) % n] - meio[q]) / dt for q in trecho[:-1]]
        debaixo[lado] = min(trecho, key=lambda q: abs(pe[q] - quadril[q, 2] * sentido + 0.02))
        apoio[lado] = (inicio / n, dura / n)
    return float(np.median(velocidades)), apoio, debaixo["Left"]


def comecar_no_apoio(corpo, giros, quadril, duracao, sentido):
    """Gira o ciclo para começar com o pé esquerdo debaixo do quadril: todos os passos
    ficam na mesma fase, e a mistura entre eles não cruza os pés."""
    n = len(quadril) - 1
    _, _, zero = medir_passo(corpo, giros, quadril, duracao, sentido)
    ordem = [(zero + k) % n for k in range(n)] + [zero]
    quadril = quadril[ordem].copy()
    quadril[:, [0, 2]] -= quadril[:n, [0, 2]].mean(0)
    return {o: g[ordem] for o, g in giros.items()}, quadril


# --- O jeito de andar -------------------------------------------------------------------

def giro_no_x(graus):
    """Inclinar para a frente (o corpo olha para +Z, com o Y para cima)."""
    c, s = math.cos(math.radians(graus)), math.sin(math.radians(graus))
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def giro_no_z(graus):
    """Pender para a direita do corpo (-X)."""
    c, s = math.cos(math.radians(graus)), math.sin(math.radians(graus))
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def giro_medio(giros):
    """O giro do meio de uma volta: a média das matrizes, de volta a um giro."""
    u, _, v = np.linalg.svd(giros.mean(0))
    return u @ np.diag([1, 1, np.linalg.det(u @ v)]) @ v


def ampliar(giros, vezes):
    """O mesmo balanço em volta do meio dele, "vezes" maior."""
    meio = giro_medio(giros)
    saida = []
    for m in meio.T @ giros:
        angulo = math.acos(np.clip((np.trace(m) - 1) / 2, -1, 1))
        if angulo < 1e-6:
            saida.append(meio @ m)
            continue
        k = (m - m.T) / (2 * math.sin(angulo))
        a = angulo * vezes
        saida.append(meio @ (np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * k @ k))
    return np.array(saida)


def de_cima(osso):
    """O tronco, a cabeça e os braços: o que o jeito de andar muda."""
    return osso != "Hips" and not any(parte in osso for parte in ("Leg", "Foot", "Toe"))


def abertura(corpo, giros, quadril):
    """Quanto o pé esquerdo está à frente do direito, em cada parte da volta."""
    lugares = corpo.lugares(giros, quadril)
    return (lugares["LeftFoot"] - lugares["RightFoot"])[:-1, 2]


def vestir_o_jeito(corpo, fonte, andar, parado, tronco, cabeca, braco, ginga, abre):
    """Os giros do passo e da pose parada deste jeito. "andar" e "parado" são os do Walk e do
    Idle. Parado, vale a postura média do passo, com a respiração do Idle."""
    n = len(andar["Hips"]) - 1
    pose, t, quando = ler_m2m(fonte, n)
    giros, quadril = passar_para_o_corpo(corpo, pose, t)
    # A mesma fase: a volta gira até as pernas do clipe abrirem junto com as do Walk.
    nossas = abertura(corpo, andar, np.zeros((n + 1, 3)))
    deles = abertura(corpo, giros, quadril)
    volta = max(range(n), key=lambda k: nossas @ np.roll(deles, -k))
    ordem = [(volta + k) % n for k in range(n)] + [volta]
    giros = {o: g[ordem] for o, g in giros.items()}
    parte = {"Spine": 1 / 3, "Spine1": 2 / 3, "Neck": None, "Head": None, "HeadTop_End": None}
    passo, em_pe = dict(andar), dict(parado)
    # A volta começa com o pé esquerdo (+X) no chão.
    pende = [-ginga * math.cos(math.tau * q / n) for q in range(n + 1)]
    for osso in filter(de_cima, corpo.ossos):
        if "HandThumb" in osso or "HandIndex" in osso:  # os dedos seguem a mão
            mao = osso[:osso.index("Hand") + 4]
            passo[osso] = passo[mao] @ giros[mao].transpose(0, 2, 1) @ giros[osso]
        elif "Arm" in osso or osso.endswith("Hand"):
            lado = 1 if osso.startswith("Left") else -1
            passo[osso] = giro_no_z(abre * lado) @ ampliar(giros[osso], braco)
        else:
            quanto = parte.get(osso, 1.0)
            if quanto is None:  # a cabeça fica reta
                passo[osso] = giro_no_x(cabeca) @ giros[osso]
            else:
                passo[osso] = np.array([giro_no_x(tronco * quanto) @ giro_no_z(p * quanto) for p in pende]) @ giros[osso]
        em_pe[osso] = parado[osso] @ giro_medio(parado[osso][:-1]).T @ giro_medio(passo[osso][:n])
    return passo, em_pe


def por_clipe(e, corpo, no, nome, giros, quadril, quando):
    """Escreve um clipe no arquivo."""
    tempos = e.por(quando, "SCALAR", limites=True)
    clipe = {"name": nome, "channels": [], "samplers": []}
    for osso in MAPA:
        pai = corpo.pai[osso]
        local = giros[pai].transpose(0, 2, 1) @ giros[osso] if pai in giros else giros[osso]
        # Giros em 16 bits: metade do tamanho, com 0,004° de erro.
        valores = np.round(quaternio(local) * 32767).astype("<i2")
        clipe["samplers"].append({"input": tempos, "output": e.por(valores, "VEC4", normalizado=True), "interpolation": "LINEAR"})
        clipe["channels"].append({"sampler": len(clipe["samplers"]) - 1, "target": {"node": no[osso], "path": "rotation"}})
    clipe["samplers"].append({"input": tempos, "output": e.por(quadril, "VEC3"), "interpolation": "LINEAR"})
    clipe["channels"].append({"sampler": len(clipe["samplers"]) - 1, "target": {"node": no["Hips"], "path": "translation"}})
    e.json["animations"].append(clipe)


def principal():
    argumentos = sys.argv[sys.argv.index("--") + 1:]
    fontes, original = argumentos[0], argumentos[1]
    raiz = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    saida_corpo = os.path.join(raiz, "assets", "quaternius", "animated_human.glb")
    saida_clipes = os.path.join(raiz, "assets", "models", "avatar", "movimentos.glb")
    if len(argumentos) > 2:
        saida_corpo, saida_clipes = (os.path.join(argumentos[2], os.path.basename(p)) for p in (saida_corpo, saida_clipes))
    ual = Glb(os.path.join(fontes, UAL1))
    corpo = Corpo(original, ual.descanso())
    corpo.gravar(saida_corpo)
    print("CORPO do topo da cabeça ao chão, na T: %.4f m" % corpo.lugar_t["HeadTop_End"][1])

    e = Escritor()
    no = corpo.esqueleto(e)
    e.json["animations"] = []
    chao, prontos = {}, {}
    for nome, fonte, deles, onde, passo in CLIPES:
        if fonte == "hoje":
            giros, quadril, quando = ler_de_hoje(corpo, deles)
        else:
            pose, t, quando = ler_ual(ual, deles) if fonte == "ual" else ler_m2m(os.path.join(fontes, M2M % deles))
            giros, quadril = passar_para_o_corpo(corpo, pose, t)
        duracao = quando[-1]
        solas = corpo.altura_da_sola(giros, quadril)
        chao[nome] = {"tudo": solas.min(), "começo": solas[0], "fim": solas[-1]}[onde] if onde not in chao else chao[onde]
        quadril = quadril - np.array([0, chao[nome], 0])
        if nome.endswith("_loop"):  # o fim é o começo, sem sobra de arredondamento
            quadril[-1] = quadril[0]
            for g in giros.values():
                g[-1] = g[0]
        if passo:
            giros, quadril = comecar_no_apoio(corpo, giros, quadril, duracao, passo)
            v, apoio, _ = medir_passo(corpo, giros, quadril, duracao, passo)
            print("PASSO %-14s %.2f m/s, ciclo %.4f s (%.2f m), esquerdo %.3f + %.3f, direito %.3f + %.3f" % (
                nome, v, duracao, v * duracao, *apoio["Left"], *apoio["Right"]))
        print("CLIPE %-18s %.3f s, desceu %.1f cm" % (nome, duracao, chao[nome] * 100))
        por_clipe(e, corpo, no, nome, giros, quadril, quando)
        prontos[nome] = (giros, quadril, quando)
    andar, parado = prontos["Walk_loop"], prontos["Idle_loop"]
    for nome, deles, *ajustes in JEITOS:
        passo, em_pe = vestir_o_jeito(corpo, os.path.join(fontes, M2M % deles), andar[0], parado[0], *ajustes)
        por_clipe(e, corpo, no, "Walk%s_loop" % nome, passo, *andar[1:])
        por_clipe(e, corpo, no, "Idle%s_loop" % nome, em_pe, *parado[1:])
        print("JEITO %s" % nome)
    e.gravar(saida_clipes)


if __name__ == "__main__":
    principal()
