# OS PERSONAGENS DA GALERIA (Fase 25.3): transforma um avatar pronto num .glb com o esqueleto
# do hub. É Python puro (numpy e Pillow), sem o Blender:
#
#   python -I tools/blender/avatar_vrm.py <pasta de saída> <arquivo>...
#   python -I tools/blender/avatar_vrm.py assets/models/avatar/personagens <galeria>/CoolTiger.vrm
#
# O arquivo é um VRM 0.x, ou um .glb que já tem os ossos com os nomes do hub (o astronauta, que
# sai do avatar_astronauta.py). As fontes ficam fora do repositório e são só lidas. O nome do
# arquivo, em minúsculas, é o id do personagem. Saem <id>.glb, as imagens <id>_*.png e, se ainda
# não existirem, os .import. No fim, o script diz a linha do rosto para o catálogo
# (tools/gerar_avatar_galeria.gd).
#
# O que ele faz com cada um:
#   - vira o corpo para +Z, põe o quadril no centro e os pés em y = 0;
#   - dá os nomes humanoides aos ossos e cria os que faltam (o alto do peito, os dedos do pé e
#     as pontas HeadTop_End e *Toe_End);
#   - guarda só o piscar e a boca, com nomes iguais em todos: blink, a, e, i, o, u;
#   - troca o material do VRM por um comum. O TETO DA PINTURA é um fator de cor nele: a parte
#     mais clara (98% da área fica abaixo) reflete no máximo TETO. A imagem não muda de tom;
#   - reduz as imagens e estica a pintura para fora das ilhas do desenho, para o fundo preto
#     não aparecer nas emendas quando a imagem encolhe com a distância;
#   - grava a malha SEM CABEÇA (nó "SemCabeca"), que o corpo de primeira pessoa usa: a mesma
#     malha, sem nenhum triângulo que toque o pescoço, a cabeça ou os filhos deles.
import io
import json
import os
import struct
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw

TETO = 0.55
LADO = 1024
# Um desenho tão simples que a metade do tamanho dá na mesma (erro abaixo disto, em dB) fica com a
# metade. É melhor do que comprimir mais: o BC1 no tamanho inteiro erra de 31 a 38 dB.
DESENHO_SIMPLES = 39.0
EXPRESSOES = ["blink", "a", "e", "i", "o", "u"]
CORPO, SEM_CABECA = "Corpo", "SemCabeca"
# A malha sem cabeça, por personagem. Quem tem a gola larga ganha um REMENDO: olhando de cima, sem
# ele se via o chão por dentro do corpo. O número é quantos metros a frente dele desce: o Yeti é
# corcunda, e o peito na altura da gola tapava as pernas; a frente do remendo vai até a barriga.
# E, além da cabeça, os ossos que também saem: no abacate a
# câmera fica dentro da casca, então sobram só os braços e as pernas.
COM_REMENDO = {"astronauta": 0, "chillpenguin": 0, "cooltiger": 0, "cutesaurus": 0, "cyberpal": 0, "meganthefox": 0, "yetidude": 0.42}
TAMBEM_SAI = {"avocado": ["Hips", "Spine", "Chest", "UpperChest"]}
MAPA_DE_OSSOS = "res://assets/models/avatar/personagens/ossos_humanoides.tres"

TIPOS = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
PARTES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


# --- Ler -----------------------------------------------------------------------------------

def abrir(caminho):
    dados = open(caminho, "rb").read()
    tamanho = struct.unpack("<I", dados[12:16])[0]
    return json.loads(dados[20:20 + tamanho]), dados[28 + tamanho:]


def ler(j, dados, indice):
    a = j["accessors"][indice]
    v = j["bufferViews"][a["bufferView"]]
    tipo, partes = np.dtype(TIPOS[a["componentType"]]), PARTES[a["type"]]
    tamanho = tipo.itemsize * partes
    passo = v.get("byteStride", tamanho)
    inicio = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    bruto = np.frombuffer(dados, "u1", passo * (a["count"] - 1) + tamanho, inicio)
    posicoes = np.arange(a["count"])[:, None] * passo + np.arange(tamanho)[None]
    return np.frombuffer(bruto[posicoes].tobytes(), tipo).reshape(-1, partes).copy()


def matriz_do_no(no):
    if "matrix" in no:
        return np.array(no["matrix"], float).reshape(4, 4).T
    x, y, z, w = no.get("rotation", [0, 0, 0, 1])
    giro = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    m = np.eye(4)
    m[:3, :3] = giro * np.array(no.get("scale", [1, 1, 1]))
    m[:3, 3] = no.get("translation", [0, 0, 0])
    return m


class Personagem:
    """O corpo na pose de descanso: os ossos são só posições, porque a importação da Godot
    refaz os eixos deles pelo mapa de ossos."""

    def __init__(self, caminho):
        self.j, self.dados = abrir(caminho)
        j = self.j
        self.vrm = j.get("extensions", {}).get("VRM")
        self.nomes, self.pais, self.pos = [], [], []       # os ossos, os pais primeiro
        self._ossos()
        self._malha()

    def _ossos(self):
        nos = self.j["nodes"]
        pai = {f: i for i, n in enumerate(nos) for f in n.get("children", [])}
        mundo = {}

        def no_mundo(i):
            if i not in mundo:
                acima = no_mundo(pai[i]) if i in pai else np.eye(4)
                mundo[i] = acima @ matriz_do_no(nos[i])
            return mundo[i]

        self.no_mundo = no_mundo
        nome = {}
        if self.vrm:
            for h in self.vrm["humanoid"]["humanBones"]:
                n = h["bone"][0].upper() + h["bone"][1:]
                # O VRM 0.x conta os ossos do polegar um adiante.
                n = n.replace("ThumbProximal", "ThumbMetacarpal").replace("ThumbIntermediate", "ThumbProximal")
                nome[h["node"]] = n
        else:
            nome = {i: n["name"] for i, n in enumerate(nos) if "mesh" not in n}
        quadril = next(i for i, n in nome.items() if n == "Hips")
        self.osso_do_no = {}
        com_peso = set()
        for m in self.j["meshes"]:
            for p in m["primitives"]:
                juntas, pesos = (ler(self.j, self.dados, p["attributes"][c]) for c in ("JOINTS_0", "WEIGHTS_0"))
                com_peso |= {self.j["skins"][0]["joints"][k] for k in np.unique(juntas[pesos > 0])}

        def entra(i, pai_novo):
            n = nome.get(i)
            if n is None:
                n = nos[i].get("name", "osso_%d" % i).replace(":", "_").replace("/", "_")
                ponta = n.endswith(("HeadTop_End", "Toe_End"))
                if ponta and i not in com_peso and not nos[i].get("children"):
                    return                                  # as pontas são refeitas pela malha
                if n in nome.values() or n in ("UpperChest", "LeftToes", "RightToes", "Root"):
                    n += "_x"
            self.osso_do_no[i] = self._osso(n, pai_novo, no_mundo(i)[:3, 3])
            for f in nos[i].get("children", []):
                if "mesh" not in nos[f]:
                    entra(f, self.osso_do_no[i])

        entra(quadril, -1)

    def _osso(self, nome, pai, pos):
        assert nome not in self.nomes, "osso repetido: " + nome
        self.nomes.append(nome)
        self.pais.append(pai)
        self.pos.append(np.array(pos, float))
        return len(self.nomes) - 1

    def osso(self, nome):
        return self.nomes.index(nome)

    def _malha(self):
        """Junta todas as malhas numa só, na pose de descanso (a malha pode vir deslocada do
        esqueleto, como a do cavaleiro)."""
        j = self.j
        pele = j["skins"][0]
        inversas = ler(j, self.dados, pele["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        ligacao = np.stack([self.no_mundo(n) @ inversas[k] for k, n in enumerate(pele["joints"])])
        # Um osso com peso fora do quadril (não há nenhum na galeria) segue o quadril.
        novo = np.array([self.osso_do_no.get(n, 0) for n in pele["joints"]])
        self.superficies = []
        for i, malha in enumerate(j["meshes"]):
            for p in malha["primitives"]:
                at = p["attributes"]
                juntas = ler(j, self.dados, at["JOINTS_0"]).astype(int)
                pesos = ler(j, self.dados, at["WEIGHTS_0"]).astype(float)
                pesos /= pesos.sum(1, keepdims=True)
                m = (ligacao[juntas] * pesos[:, :, None, None]).sum(1)
                s = {"material": p["material"], "indices": ler(j, self.dados, p["indices"]).reshape(-1, 3).astype(int),
                     "uv": ler(j, self.dados, at["TEXCOORD_0"]).astype(float), "juntas": np.where(pesos > 0, novo[juntas], 0),
                     "pesos": pesos, "formas": {}}
                s["pos"] = np.einsum("nij,nj->ni", m[:, :3, :3], ler(j, self.dados, at["POSITION"])) + m[:, :3, 3]
                s["normal"] = np.einsum("nij,nj->ni", m[:, :3, :3], ler(j, self.dados, at["NORMAL"]))
                for nome, formas in self._expressoes(i).items():
                    delta = [np.zeros_like(s["pos"]), np.zeros_like(s["pos"])]
                    for alvo, forca in formas:
                        for k, canal in enumerate(("POSITION", "NORMAL")):
                            if canal in p["targets"][alvo]:
                                delta[k] += forca * ler(j, self.dados, p["targets"][alvo][canal])
                    s["formas"][nome] = [np.einsum("nij,nj->ni", m[:, :3, :3], d) for d in delta]
                self.superficies.append(s)
        # O pinguim e o esqueleto têm um piscar vazio, que não mexe em nada: é como não ter.
        for nome in EXPRESSOES:
            if all(np.abs(s["formas"].get(nome, [0])[0]).max() < 0.001 for s in self.superficies):
                for s in self.superficies:
                    s["formas"].pop(nome, None)

    def _expressoes(self, malha):
        """O piscar e a boca: nome → [(forma da malha, força)]."""
        achadas = {}
        for g in (self.vrm or {}).get("blendShapeMaster", {}).get("blendShapeGroups", []):
            nome = (g.get("presetName") or g["name"]).lower()
            formas = [(b["index"], b["weight"] / 100.0) for b in g["binds"] if b["mesh"] == malha]
            if nome in EXPRESSOES and formas:
                achadas[nome] = formas
        return {n: achadas[n] for n in EXPRESSOES if n in achadas}

    # --- O corpo no lugar ------------------------------------------------------------------

    def pontos(self, ossos=None):
        """Os pontos da malha; com a lista, só os que seguem mais algum destes ossos."""
        achados = []
        for s in self.superficies:
            dono = s["juntas"][np.arange(len(s["pos"])), s["pesos"].argmax(1)]
            achados.append(s["pos"] if ossos is None else s["pos"][np.isin(dono, ossos)])
        return np.concatenate(achados)

    def pe(self, lado):
        """Os pontos de um pé. A perna da fada acaba em ponta, sem nada preso ao pé: vale a canela."""
        v = self.pontos([self.osso(lado + p) for p in ("Foot", "Toes") if lado + p in self.nomes])
        return v if len(v) else self.pontos([self.osso(lado + "LowerLeg")])

    def por_no_lugar(self):
        if self.vrm:                                        # o VRM 0.x olha para -Z
            for s in self.superficies:
                for v in [s["pos"], s["normal"]] + [d for f in s["formas"].values() for d in f]:
                    v[:, [0, 2]] *= -1
            self.pos = [p * [-1, 1, -1] for p in self.pos]
        quadril = self.pos[self.osso("Hips")]
        sola = min(self.pe(l)[:, 1].min() for l in ("Left", "Right"))
        desvio = np.array([quadril[0], sola, quadril[2]])
        for s in self.superficies:
            s["pos"] -= desvio
        self.pos = [p - desvio for p in self.pos]
        return desvio

    def completar_ossos(self):
        criados = []
        if "UpperChest" not in self.nomes:
            peito, pescoco = self.osso("Chest"), self.osso("Neck")
            novo = self._osso("UpperChest", peito, (self.pos[peito] + self.pos[pescoco]) / 2)
            for n in ("Neck", "LeftShoulder", "RightShoulder"):
                if self.pais[self.osso(n)] == peito:
                    self.pais[self.osso(n)] = novo
            criados.append("UpperChest")
        alto = self.pontos()[:, 1].max()
        for n in ("HeadTop_End", "LeftToe_End", "RightToe_End"):
            if n in self.nomes:                             # o do astronauta: vale a malha
                self.nomes[self.osso(n)] = n + "_x"
        cabeca = self.pos[self.osso("Head")]
        self._osso("HeadTop_End", self.osso("Head"), [cabeca[0], alto, cabeca[2]])
        for l in ("Left", "Right"):
            pe = self.osso(l + "Foot")
            v = self.pe(l)
            frente, sola = v[:, 2].max(), v[:, 1].min()
            if l + "Toes" not in self.nomes:
                x, y, z = self.pos[pe]
                self._osso(l + "Toes", pe, [x, sola + (y - sola) * 0.25, z + (frente - z) * 0.6])
                criados.append(l + "Toes")
            dedos = self.pos[self.osso(l + "Toes")]
            self._osso(l + "Toe_End", self.osso(l + "Toes"), [dedos[0], sola, max(frente, dedos[2] + 0.02)])
        self._ordenar()
        return criados

    def _ordenar(self):
        """Os pais antes dos filhos (o alto do peito criado nasce depois dos ombros)."""
        ordem = []

        def entra(i):
            ordem.append(i)
            for f in range(len(self.pais)):
                if self.pais[f] == i:
                    entra(f)

        entra(self.pais.index(-1))
        lugar = np.argsort(ordem)
        self.nomes = [self.nomes[i] for i in ordem]
        self.pos = [self.pos[i] for i in ordem]
        self.pais = [-1 if self.pais[i] < 0 else int(lugar[self.pais[i]]) for i in ordem]
        for s in self.superficies:
            s["juntas"] = lugar[s["juntas"]]

    # --- A pintura -------------------------------------------------------------------------

    def imagem(self, textura):
        """A imagem de uma textura do arquivo, sem mexer, ou None."""
        if textura is None:
            return None
        im = self.j["images"][self.j["textures"][textura["index"]]["source"]]
        v = self.j["bufferViews"][im["bufferView"]]
        inicio = v.get("byteOffset", 0)
        return Image.open(io.BytesIO(self.dados[inicio:inicio + v["byteLength"]]))

    def pintar(self):
        """Os materiais, com as imagens já no tamanho e o teto da pintura."""
        self.materiais = []
        for i, m in enumerate(self.j["materials"]):
            pbr = m.get("pbrMetallicRoughness", {})
            cor = self.imagem(pbr.get("baseColorTexture"))
            fator = np.array(pbr.get("baseColorFactor", [1, 1, 1, 1]), float)
            modo = m.get("alphaMode", "OPAQUE")
            uv = [s["uv"][s["indices"]] for s in self.superficies if s["material"] == i]
            if cor is not None and all(a == b for a, b in cor.convert("RGBA").getextrema()):
                unica = np.array(cor.convert("RGBA").getpixel((0, 0))) / 255.0
                fator *= np.append(linear(unica[:3]), unica[3])   # uma cor só: não precisa de imagem
                cor = None
            novo = {"nome": m.get("name", "mat_%d" % i), "modo": modo, "corte": m.get("alphaCutoff", 0.5), "fator": fator,
                    "dois_lados": m.get("doubleSided", False), "aspereza": pbr.get("roughnessFactor", 1.0), "metal": 0.0, "imagens": {}}
            if cor is not None:
                novo["imagens"]["cor"] = reduzir(cor.convert("RGB" if modo == "OPAQUE" else "RGBA"), uv)
            if "normalTexture" in m:
                novo["imagens"]["relevo"] = reduzir(self.imagem(m["normalTexture"]).convert("RGB"), uv)
            # Metal só com um mapa que diga onde (o visor do astronauta). O tigre diz "metal"
            # no corpo inteiro, por engano de quem exportou.
            if "metallicRoughnessTexture" in pbr:
                mapa = self.imagem(pbr["metallicRoughnessTexture"]).convert("RGB")
                if all(a == b for a, b in mapa.getextrema()):
                    novo["aspereza"] *= mapa.getpixel((0, 0))[1] / 255.0
                    novo["metal"] = pbr.get("metallicFactor", 1.0) * mapa.getpixel((0, 0))[2] / 255.0
                else:
                    novo["imagens"]["metal"] = reduzir(mapa, uv)
                    novo["metal"] = pbr.get("metallicFactor", 1.0)
            self.materiais.append(novo)
        claro = self.claridade()
        ajuste = min(1.0, TETO / claro)
        for m in self.materiais:
            m["fator"][:3] *= ajuste
        return claro, ajuste

    def cor_dos_triangulos(self, s):
        """A cor, em luz linear, no meio de cada triângulo."""
        m, t = self.materiais[s["material"]], s["indices"]
        cor = np.tile(m["fator"][:3], (len(t), 1))
        if "cor" in m["imagens"]:
            im = np.asarray(m["imagens"]["cor"].convert("RGB")) / 255.0
            meio = s["uv"][t].mean(1) % 1.0
            cor *= linear(im[(meio[:, 1] * (im.shape[0] - 1)).astype(int), (meio[:, 0] * (im.shape[1] - 1)).astype(int)])
        return cor

    def claridade(self):
        """Quanto reflete (0 a 1, em luz linear) a parte mais clara do corpo: o valor que 98%
        da área não passa. O que é transparente não conta."""
        luz, area = [], []
        for s in self.superficies:
            m = self.materiais[s["material"]]
            if m["modo"] == "BLEND":
                continue
            p, t = s["pos"], s["indices"]
            area.append(np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1))
            luz.append(self.cor_dos_triangulos(s) @ [0.2126, 0.7152, 0.0722])
        luz, area = np.concatenate(luz), np.concatenate(area)
        ordem = np.argsort(luz)
        return luz[ordem][np.searchsorted(np.cumsum(area[ordem]) / area.sum(), 0.98)]


def linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def reduzir(im, uv):
    """A imagem com até LADO px e a pintura esticada para fora das ilhas do desenho."""
    pontos = np.concatenate(uv) if uv else np.zeros((0, 3, 2))
    if len(pontos) and pontos.min() > -0.001 and pontos.max() < 1.001:
        ilhas = Image.new("L", im.size)
        lapis = ImageDraw.Draw(ilhas)
        for t in pontos * [im.width - 1, im.height - 1]:
            lapis.polygon([tuple(p) for p in t], fill=255, outline=255)
        im = esticar(im, np.asarray(ilhas) > 0)
    im.thumbnail((LADO, LADO), Image.LANCZOS)
    metade = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
    erro = np.asarray(metade.resize(im.size, Image.BICUBIC)).astype(float) - np.asarray(im)
    return metade if 10 * np.log10(255 ** 2 / max((erro ** 2).mean(), 1e-9)) >= DESENHO_SIMPLES else im


def esticar(im, ilhas):
    """Fora das ilhas, a média das cores mais perto: encolhe a imagem até tudo ter cor e volta
    preenchendo só os buracos."""
    cor = np.asarray(im).astype("f4")
    niveis = [(cor * ilhas[..., None], ilhas.astype("f4"))]
    while min(niveis[-1][1].shape) > 1:
        c, p = niveis[-1]
        a, l = p.shape[0] // 2, p.shape[1] // 2
        niveis.append((c.reshape(a, 2, l, 2, -1).sum((1, 3)), p.reshape(a, 2, l, 2).sum((1, 3))))
        c, p = niveis[-1]
        niveis[-1] = (c / np.maximum(p, 1)[..., None], (p > 0).astype("f4"))
    cheio = niveis[-1][0]
    for c, p in reversed(niveis[:-1]):
        cheio = np.where(p[..., None] > 0, c, cheio.repeat(2, 0).repeat(2, 1))
    return Image.fromarray(np.where(ilhas[..., None], cor, cheio).round().astype("u1"), im.mode)


# --- Gravar --------------------------------------------------------------------------------

class Glb:
    def __init__(self):
        self.bin, self.vistas, self.leitores = bytearray(), [], []

    def vista(self, a):
        self.bin += b"\0" * (-len(self.bin) % 4)
        self.vistas.append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": a.nbytes})
        self.bin += a.tobytes()
        return len(self.vistas) - 1

    def leitor(self, a, tipo, **mais):
        a = np.ascontiguousarray(a)
        componente = next(k for k, v in TIPOS.items() if np.dtype(v) == a.dtype)
        self.leitores.append({"bufferView": self.vista(a), "componentType": componente, "count": len(a), "type": tipo, **mais})
        return len(self.leitores) - 1

    def posicoes(self, a):
        a = a.astype("<f4")
        return self.leitor(a, "VEC3", min=a.min(0).tolist(), max=a.max(0).tolist())

    def diferencas(self, a):
        """Uma forma do rosto: só os pontos que mexem (o resto é zero)."""
        a = a.astype("<f4")
        a[np.abs(a) < 1e-6] = 0.0
        quais = np.flatnonzero(a.any(1)).astype("<u4")
        r = {"componentType": 5126, "count": len(a), "type": "VEC3", "min": a.min(0).tolist(), "max": a.max(0).tolist()}
        if len(quais):
            r["sparse"] = {"count": len(quais), "indices": {"bufferView": self.vista(quais), "componentType": 5125},
                           "values": {"bufferView": self.vista(a[quais])}}
        self.leitores.append(r)
        return len(self.leitores) - 1

    def superficie(self, s, indices, material, formas):
        """Só os pontos que os triângulos usam."""
        usados, novos = np.unique(indices, return_inverse=True)
        p = {"material": material, "indices": self.leitor(novos.reshape(-1, 1).astype("<u4"), "SCALAR"), "attributes": {
            "POSITION": self.posicoes(s["pos"][usados]), "NORMAL": self.leitor(unitario(s["normal"][usados]).astype("<f4"), "VEC3"),
            "TEXCOORD_0": self.leitor(s["uv"][usados].astype("<f4"), "VEC2"),
            "JOINTS_0": self.leitor(s["juntas"][usados].astype("u1"), "VEC4"),
            "WEIGHTS_0": self.leitor(s["pesos"][usados].astype("<f4"), "VEC4")}}
        if formas:
            p["targets"] = [{"POSITION": self.diferencas(pos[usados]), "NORMAL": self.diferencas(normal[usados])}
                            for pos, normal in s["formas"].values()]
        return p


def unitario(v):
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-9)


def abertura(pos, triangulos, pescoco):
    """O anel aberto do pescoço: os pontos dele, em volta do meio. Uma borda é um lado que só um
    triângulo usa; o anel é a borda mais larga perto do pescoço."""
    _, ponto = np.unique(np.round(pos, 4), axis=0, return_inverse=True)
    ponto = ponto.ravel()
    um = np.zeros(ponto.max() + 1, int)
    um[ponto] = np.arange(len(pos))
    t = ponto[triangulos]
    lados, vezes = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0, return_counts=True)
    vizinhos = {}
    for a, b in lados[(vezes == 1) & (lados[:, 0] != lados[:, 1])]:
        vizinhos.setdefault(a, set()).add(b)
        vizinhos.setdefault(b, set()).add(a)
    melhor, largura = None, 0.0
    while vizinhos:
        anel, fila = [], [next(iter(vizinhos))]
        while fila:
            a = fila.pop()
            if a in vizinhos:
                anel.append(a)
                fila += vizinhos.pop(a)
        p = pos[um[anel]]
        meio, tamanho = (p.min(0) + p.max(0)) / 2, np.ptp(p, axis=0)
        if abs(meio[0]) < 0.05 and abs(meio[1] - pescoco[1]) < 0.12 and tamanho[0] * tamanho[2] > largura:
            melhor, largura = um[anel], tamanho[0] * tamanho[2]
    return melhor


def remendo(c, superficies, desce):
    """Fecha a gola com uma calota baixa, da cor do que está em volta e presa só ao peito."""
    pos = np.concatenate([s["pos"] for s in superficies])
    inicio = np.cumsum([0] + [len(s["pos"]) for s in superficies])
    t = np.concatenate([s["indices"] + i for s, i in zip(superficies, inicio)])
    anel = pos[abertura(pos, t, c.pos[c.osso("Neck")])]
    meio = (anel.min(0) + anel.max(0)) / 2

    # A cor: a do meio (por área) entre os triângulos de fora perto do anel. O forro olha para dentro.
    canto = pos[t]
    face = np.cross(canto[:, 1] - canto[:, 0], canto[:, 2] - canto[:, 0]) / 2
    centro = canto.mean(1)
    fora = (face * (centro - meio) * [1, 0, 1]).sum(1) > 0
    perto = np.linalg.norm(centro[:, None] - anel[None], axis=2).min(1) < 0.12
    cores = np.concatenate([c.cor_dos_triangulos(s) for s in superficies])[fora & perto]
    area = np.linalg.norm(face, axis=1)[fora & perto]
    ordem = np.argsort(cores @ [0.2126, 0.7152, 0.0722])
    cor = cores[ordem][np.searchsorted(np.cumsum(area[ordem]) / area.sum(), 0.5)]

    if desce:  # atrás e dos lados, o anel; na frente, o contorno do tronco mais embaixo
        tronco = [c.osso(n) for n in ("Hips", "Spine", "Chest", "UpperChest")]
        todas, fortes = (np.concatenate([s[n] for s in superficies]) for n in ("juntas", "pesos"))
        fatia = np.abs(pos[:, 1] - (anel[:, 1].mean() - desce)) < 0.04
        baixo = pos[fatia & ((fortes * np.isin(todas, tronco)).sum(1) > 0.5) & np.isin(np.arange(len(pos)), t)]
        setor = np.round(baixo[:, 0] / 0.03).astype(int)  # o ponto mais à frente de cada faixa de 3 cm
        baixo = baixo[[max(np.nonzero(setor == k)[0], key=lambda i: baixo[i, 2]) for k in np.unique(setor)]]
        anel = np.concatenate([anel[anel[:, 2] < baixo[:, 2].min()], baixo + [0, 0, 0.02]])  # por baixo da barriga
        meio = (anel.min(0) + anel.max(0)) / 2

    # A calota: 32 raios que acompanham o anel, e 5 voltas até o meio, que é só um pouco mais alto:
    # a 55 graus ela não pode aparecer na frente das pernas.
    raios, voltas = 32, 5
    angulo = np.arctan2(anel[:, 2] - meio[2], anel[:, 0] - meio[0])
    ordem = np.argsort(angulo)
    raio = np.hypot(anel[:, 0] - meio[0], anel[:, 2] - meio[2])
    volta = np.linspace(-np.pi, np.pi, raios, endpoint=False)

    def em_volta(valor):
        return np.interp(volta, angulo[ordem], valor[ordem], period=2 * np.pi)

    def liso(v):
        return sum(np.roll(v, k) for k in range(-3, 4)) / 7

    # Quanto o anel segue o UpperChest (o resto é do Chest): o remendo dobra junto com a gola.
    todas, fortes = (np.concatenate([s[n] for s in superficies]) for n in ("juntas", "pesos"))
    do_ponto = np.linalg.norm(pos[:, None] - anel[None], axis=2).argmin(0)
    alto, baixo = ((fortes * (todas == c.osso(n))).sum(1)[do_ponto] for n in ("UpperChest", "Chest"))
    r, y, segue = em_volta(raio), em_volta(anel[:, 1]) - 0.004, em_volta(np.where(alto + baixo > 0, alto / np.maximum(alto + baixo, 1e-6), 0.0))
    p, sobe = [[meio[0], y.mean() + 0.05 * r.mean(), meio[2]]], [segue.mean()]
    for k in range(1, voltas + 1):
        f = k / voltas
        borda = f ** 4  # os dentes do anel somem para dentro
        rf, yf = (borda * v + (1 - borda) * liso(v) for v in (r, y))
        yf = yf * f + y.mean() * (1 - f) + 0.05 * r.mean() * (1 - f * f)
        p += np.stack([meio[0] + np.cos(volta) * rf * f, yf, meio[2] + np.sin(volta) * rf * f], 1).tolist()
        sobe += (liso(segue) * f + segue.mean() * (1 - f)).tolist()
    tri = [[0, 1 + (i + 1) % raios, 1 + i] for i in range(raios)]
    for k in range(voltas - 1):
        for i in range(raios):
            a, b = 1 + k * raios + i, 1 + k * raios + (i + 1) % raios
            tri += [[a, b, b + raios], [a, b + raios, a + raios]]
    p, tri = np.array(p, float), np.array(tri)
    face = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
    assert (face[:, 1] > 0).mean() > 0.9, "o remendo está virado para baixo"
    normal = np.zeros_like(p)
    for k in range(3):
        np.add.at(normal, tri[:, k], face)

    juntas, pesos = np.zeros((len(p), 4), int), np.zeros((len(p), 4))
    juntas[:, :2] = c.osso("UpperChest"), c.osso("Chest")
    pesos[:, 0], pesos[:, 1] = sobe, 1 - np.array(sobe)
    return {"pos": p, "normal": normal, "uv": np.zeros((len(p), 2)), "juntas": juntas, "pesos": pesos, "indices": tri}, cor


def gravar(c, pasta, nome):
    g = Glb()
    # Os ossos são os primeiros nós.
    nos = [{"name": n, "translation": (p - (c.pos[a] if a >= 0 else 0)).tolist()} for n, p, a in zip(c.nomes, c.pos, c.pais)]
    for i, a in enumerate(c.pais):
        if a >= 0:
            nos[a].setdefault("children", []).append(i)
    assert len(nos) < 256
    inversas = np.tile(np.eye(4, dtype="<f4"), (len(nos), 1, 1))
    inversas[:, 3, :3] = -np.array(c.pos)
    pele = {"joints": list(range(len(nos))), "inverseBindMatrices": g.leitor(inversas.reshape(-1, 16), "MAT4")}

    imagens, texturas, materiais = [], [], []

    def textura(tipo, im, m):
        arquivo = "%s_%s%s.png" % (nome, tipo, "" if len(c.materiais) == 1 else "_%d" % c.materiais.index(m))
        im.save(os.path.join(pasta, arquivo), optimize=True)
        escrever_import(os.path.join(pasta, arquivo), IMPORT_IMAGEM % {
            "relevo": 1 if tipo == "relevo" else 2, "bc7": "true" if tipo == "cor" else "false"})
        imagens.append({"uri": arquivo})
        texturas.append({"source": len(imagens) - 1})
        return {"index": len(texturas) - 1}

    for m in c.materiais:
        pbr = {"baseColorFactor": m["fator"].tolist(), "metallicFactor": m["metal"], "roughnessFactor": m["aspereza"]}
        saida = {"name": m["nome"], "pbrMetallicRoughness": pbr, "alphaMode": m["modo"], "doubleSided": m["dois_lados"]}
        if m["modo"] == "MASK":
            saida["alphaCutoff"] = m["corte"]
        for tipo, im in m["imagens"].items():
            onde, campo = {"cor": (pbr, "baseColorTexture"), "metal": (pbr, "metallicRoughnessTexture"), "relevo": (saida, "normalTexture")}[tipo]
            onde[campo] = textura(tipo, im, m)
        materiais.append(saida)
    # Sem a cabeça, o corpo está aberto no pescoço: o lado de dentro não se desenha.
    frente = {}
    for i, m in enumerate(c.materiais):
        frente[i] = i
        if m["dois_lados"]:
            materiais.append({**materiais[i], "name": m["nome"] + "_frente", "doubleSided": False})
            frente[i] = len(materiais) - 1

    da_cabeca = {c.osso("Neck")}
    tambem_sai = [c.osso(n) for n in TAMBEM_SAI.get(nome, [])]
    for i, a in enumerate(c.pais):
        if a in da_cabeca:
            da_cabeca.add(i)
    inteira, cortada, restos, triangulos = [], [], [], [0, 0]
    formas = list(c.superficies[0]["formas"])
    for s in c.superficies:
        inteira.append(g.superficie(s, s["indices"], s["material"], bool(formas)))
        # Sai o que segue mais a cabeça do que o corpo. O peito que só acompanha um pouco o
        # pescoço fica, e deixa de seguir: sem isso o Yeti perdia o peito inteiro.
        do_corpo = np.where(np.isin(s["juntas"], list(da_cabeca) + tambem_sai), 0, s["pesos"])
        parte = do_corpo.sum(1, keepdims=True)
        resto = s["indices"][(parte[:, 0] > 0.5)[s["indices"]].all(1)]
        if len(resto):
            sem = {**s, "pesos": (do_corpo / np.maximum(parte, 0.001)).astype(s["pesos"].dtype)}
            cortada.append(g.superficie(sem, resto, frente[s["material"]], False))
            restos.append({**sem, "indices": resto})
        triangulos[0] += len(s["indices"])
        triangulos[1] += len(resto)
    if nome in COM_REMENDO:
        s, cor = remendo(c, restos, COM_REMENDO[nome])
        materiais.append({"name": "Remendo", "pbrMetallicRoughness": {
            "baseColorFactor": cor.tolist() + [1.0], "metallicFactor": 0.0, "roughnessFactor": 0.9}})
        cortada.append(g.superficie(s, s["indices"], len(materiais) - 1, False))
        triangulos[1] += len(s["indices"])
    malhas = [{"name": nome, "primitives": inteira}, {"name": nome + "_sem_cabeca", "primitives": cortada}]
    if formas:
        malhas[0]["extras"] = {"targetNames": formas}
        malhas[0]["weights"] = [0.0] * len(formas)
    n = len(nos)
    nos += [{"name": CORPO, "mesh": 0, "skin": 0}, {"name": SEM_CABECA, "mesh": 1, "skin": 0},
            {"name": "Armature", "children": [0, n, n + 1]}]
    tudo = {"asset": {"version": "2.0", "generator": "Game Hub, tools/blender/avatar_vrm.py"}, "scene": 0, "scenes": [{"nodes": [n + 2]}],
            "nodes": nos, "meshes": malhas, "skins": [pele], "materials": materiais, "accessors": g.leitores, "bufferViews": g.vistas}
    if imagens:
        tudo.update(images=imagens, textures=texturas)
    g.bin += b"\0" * (-len(g.bin) % 4)
    tudo["buffers"] = [{"byteLength": len(g.bin)}]
    texto = json.dumps(tudo, separators=(",", ":")).encode()
    texto += b" " * (-len(texto) % 4)
    caminho = os.path.join(pasta, nome + ".glb")
    with open(caminho, "wb") as f:
        f.write(b"glTF" + struct.pack("<II", 2, 28 + len(texto) + len(g.bin)))
        f.write(struct.pack("<I", len(texto)) + b"JSON" + texto + struct.pack("<I", len(g.bin)) + b"BIN\0" + bytes(g.bin))
    escrever_import(caminho, IMPORT_CENA % {
        "nome": nome, "mapa": MAPA_DE_OSSOS, "tangentes": "true" if any("relevo" in m["imagens"] for m in c.materiais) else "false"})
    return triangulos, formas


def escrever_import(caminho, texto):
    """Só se não existir: o que está lá tem o uid, e pode ter sido ajustado no editor."""
    if not os.path.exists(caminho + ".import"):
        with open(caminho + ".import", "w", encoding="utf-8", newline="\n") as f:
            f.write(texto)


# A Godot completa o que falta. As tangentes só servem ao relevo; a malha sem cabeça fica sempre
# perto da câmera e não faz sombra: não precisa das versões de longe nem da de sombra (2 = não).
IMPORT_CENA = """[remap]

importer="scene"
importer_version=1
type="PackedScene"

[params]

meshes/ensure_tangents=%(tangentes)s
animation/import=false
_subresources={
"meshes": {
"%(nome)s_%(nome)s_sem_cabeca": {
"generate/lods": 2,
"generate/shadow_meshes": 2
}
},
"nodes": {
"PATH:Armature/Skeleton3D": {
"retarget/bone_map": Resource("%(mapa)s")
}
}
}
"""
# A compressão da placa de vídeo, com as imagens menores para a distância (mipmaps).
IMPORT_IMAGEM = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=%(bc7)s
compress/normal_map=%(relevo)d
mipmaps/generate=true
detect_3d/compress_to=0
"""


def converter(entrada, pasta):
    nome = os.path.splitext(os.path.basename(entrada))[0].lower()
    c = Personagem(entrada)
    desvio = c.por_no_lugar()
    criados = c.completar_ossos()
    claro, ajuste = c.pintar()
    (inteira, cortada), formas = gravar(c, pasta, nome)
    return ("%-14s %.2f m | quadril estava em x %.2f z %.2f | %5d triângulos, %5d sem a cabeça | clareza %.2f x %.2f = %.2f | ossos criados: %s" % (
        nome, c.pontos()[:, 1].max(), desvio[0], desvio[2], inteira, cortada, claro, ajuste, c.claridade(), ", ".join(criados) or "nenhum")
            + '\n    "face": {%s}' % ", ".join('"%s": ["%s"]' % (f, f) for f in formas))


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit("Uso: python -I tools/blender/avatar_vrm.py <pasta de saída> <arquivo .vrm ou .glb>...")
    # Um personagem não depende do outro: seis de cada vez.
    with ProcessPoolExecutor(6) as fila:
        for linha in fila.map(converter, sys.argv[2:], [sys.argv[1]] * len(sys.argv[2:])):
            print(linha)
