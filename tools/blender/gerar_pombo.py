# O pombo da praça (Fase 28.9): 32 cm do bico ao rabo, uma malha só, sem
# esqueleto. Quem o move é o components/critters/pigeon.gdshader.
#
#   blender --background --factory-startup --python tools/blender/gerar_pombo.py [-- saida.glb]
#
# As posições são da Godot (Y para cima), em metros, com ele em pé: os pés em
# y = 0, a FRENTE é o +Z, e a ESQUERDA dele, o +X. A malha sai com as ASAS
# ABERTAS, e cada vértice leva o que o shader precisa:
#
#   UV        na asa: x = do ombro (0) à ponta (1), y = da frente (0) a trás (1);
#             no rabo: x = de um lado (-1) ao outro (1), y = da raiz (0) à ponta (1).
#   UV2       x = a parte (veja PARTES), y = quanto o vértice segue o pescoço.
#   CUSTOM0   xyz = onde este vértice fica com a asa FECHADA.
#   CUSTOM1   xyz = a normal dele com a asa fechada.
#
# A cor também é do shader: ela sai da posição do vértice em repouso, para cada
# pombo ter o seu tom. O contrato é conferido pelo tests/check_pigeons.gd.

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.append(os.path.dirname(__file__))
import comum  # noqa: E402

G = comum.G

PARTES = {"corpo": 0, "cabeca": 1, "perna_e": 2, "perna_d": 3, "asa_e": 4, "asa_d": 5, "rabo": 6}

# O CORPO: fatias ovais ao longo da espinha, do rabo ao alto do pescoço.
# (z, y, meia largura, meia altura, quanto segue o pescoço)
FATIAS = [
    (-0.112, 0.085, 0.012, 0.006, 0.0),
    (-0.090, 0.087, 0.027, 0.018, 0.0),
    (-0.055, 0.092, 0.043, 0.033, 0.0),
    (-0.015, 0.099, 0.053, 0.045, 0.0),
    (0.025, 0.111, 0.055, 0.049, 0.0),
    (0.056, 0.132, 0.046, 0.042, 0.10),
    (0.071, 0.156, 0.033, 0.031, 0.42),
    (0.079, 0.179, 0.0255, 0.0245, 0.78),
    (0.083, 0.198, 0.0225, 0.0225, 1.0),
]
LADOS = 12
CABECA = (0.0, 0.207, 0.088)
OMBRO = (0.036, 0.126)      # x, y da raiz da asa aberta
PUNHO = 0.45                # onde o braço acaba e a mão começa (UV.x)


class Malha:
    """Vértices com os dados do shader; as faces guardam a ordem deles."""

    def __init__(self):
        self.bm = bmesh.new()
        self.dados = []

    def v(self, p, parte, segue=0.0, uv=(0.0, 0.0), fechada=None, normal=None):
        vert = self.bm.verts.new(G(*p))
        self.dados.append((uv, (PARTES[parte], segue), fechada or p, normal or (0.0, 1.0, 0.0)))
        return vert

    def f(self, *verts):
        self.bm.faces.new(verts)

    def grade(self, linhas, fecha=False, vira=False):
        """Costura linhas de vértices do mesmo tamanho. "fecha" = cada linha dá a volta."""
        for a, b in zip(linhas, linhas[1:]):
            n = len(a)
            for i in range(n if fecha else n - 1):
                j = (i + 1) % n
                quad = (a[i], a[j], b[j], b[i])
                self.f(*(reversed(quad) if vira else quad))


def anel(centro, para, rx, ry, lados):
    """Uma fatia oval em volta de "centro", de frente para "para" (no plano z, y)."""
    dz, dy = para
    tam = math.hypot(dz, dy)
    cima = (dz / tam, -dy / tam)  # (y, z) de quem está de pé nesta fatia
    pontos = []
    for i in range(lados):
        a = math.tau * i / lados
        x, h = math.cos(a) * rx, math.sin(a) * ry
        pontos.append((centro[0] + x, centro[1] + cima[0] * h, centro[2] + cima[1] * h))
    return pontos


def corpo(m):
    linhas = []
    for i, (z, y, rx, ry, segue) in enumerate(FATIAS):
        antes, depois = FATIAS[max(i - 1, 0)], FATIAS[min(i + 1, len(FATIAS) - 1)]
        aro = anel((0.0, y, z), (depois[0] - antes[0], depois[1] - antes[1]), rx, ry, LADOS)
        linhas.append([m.v(p, "cabeca" if segue > 0.0 else "corpo", segue) for p in aro])
    m.grade(linhas, fecha=True, vira=True)
    m.f(*linhas[0])


def cabeca(m):
    cx, cy, cz = CABECA
    aneis = 5
    linhas = []
    for k in range(1, aneis):
        a = math.pi * k / aneis
        r, z = math.sin(a), -math.cos(a)
        linhas.append([m.v((cx + math.cos(t) * r * 0.0235, cy + math.sin(t) * r * 0.0245 + max(z, 0.0) * -0.003, cz + z * 0.0275),
                           "cabeca", 1.0) for t in (math.tau * i / LADOS for i in range(LADOS))])
    m.grade(linhas, fecha=True, vira=True)
    for linha, z in ((linhas[0], -0.0275), (linhas[-1], 0.0275)):
        ponta = m.v((cx, cy - (0.003 if z > 0 else 0.0), cz + z), "cabeca", 1.0)
        for i in range(LADOS):
            par = (linha[i], linha[(i + 1) % LADOS], ponta)
            m.f(*(par if z > 0 else reversed(par)))
    # O bico: um cone de cinco lados, com a ponta um pouco caída.
    base = [m.v((math.cos(t) * 0.0068, cy - 0.004 + math.sin(t) * 0.0062, cz + 0.022), "cabeca", 1.0)
            for t in (math.tau * i / 5 + math.pi / 2 for i in range(5))]
    meio = [m.v((math.cos(t) * 0.0045, cy - 0.0055 + math.sin(t) * 0.0040, cz + 0.036), "cabeca", 1.0)
            for t in (math.tau * i / 5 + math.pi / 2 for i in range(5))]
    ponta = m.v((0.0, cy - 0.0105, cz + 0.047), "cabeca", 1.0)
    m.grade([base, meio], fecha=True, vira=False)
    for i in range(5):
        m.f(meio[i], meio[(i + 1) % 5], ponta)


def perna(m, lado):
    parte = "perna_e" if lado > 0 else "perna_d"
    x0 = 0.022 * lado

    def torno(perfil, lados):
        linhas = []
        for y, z, r in perfil:
            linhas.append([m.v((x0 + math.cos(t) * r, y, z + math.sin(t) * r), parte)
                           for t in (math.tau * i / lados for i in range(lados))])
        m.grade(linhas, fecha=True, vira=True)

    torno([(0.076, 0.002, 0.019), (0.046, -0.003, 0.0100), (0.038, -0.004, 0.0042)], 6)  # a coxa de penas
    torno([(0.046, -0.004, 0.0040), (0.008, 0.000, 0.0036)], 4)                          # a canela
    # Três dedos para a frente e um para trás: cunhas baixas.
    for graus, comprido in ((0, 0.034), (38, 0.029), (-38, 0.029), (180, 0.016)):
        a = math.radians(graus) + 0.10 * lado
        dx, dz = math.sin(a), math.cos(a)
        largo = 0.0042
        e = m.v((x0 - dz * largo, 0.001, dx * largo), parte)
        d = m.v((x0 + dz * largo, 0.001, -dx * largo), parte)
        alto = m.v((x0 - dx * 0.002, 0.0095, -dz * 0.002), parte)
        ponta = m.v((x0 + dx * comprido, 0.0015, dz * comprido), parte)
        m.f(e, ponta, alto)
        m.f(ponta, d, alto)


def fatia_em(z):
    """O corpo na altura z da espinha: (y do meio, meia largura, meia altura)."""
    fatias = FATIAS[:6]
    z = max(min(z, fatias[-1][0]), fatias[0][0])
    for a, b in zip(fatias, fatias[1:]):
        if z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            return tuple(a[k] + (b[k] - a[k]) * t for k in (1, 2, 3))
    return fatias[-1][1:4]


def no_corpo(z, graus, folga):
    """Um ponto rente ao corpo, no lado esquerdo: 90 = no meio das costas, 0 = no lado."""
    y, rx, ry = fatia_em(z)
    rx, ry = max(rx, 0.017), max(ry, 0.013)
    a = math.radians(graus)
    return Vector((math.cos(a) * (rx + folga), y + math.sin(a) * (ry + folga), z))


def mistura(a, b, t):
    return a + (b - a) * t


def ao_longo(tabela, t):
    """Lê uma tabela [(t, valor), ...] em t."""
    for (t0, a), (t1, b) in zip(tabela, tabela[1:]):
        if t <= t1:
            return mistura(a, b, (t - t0) / (t1 - t0))
    return tabela[-1][1]


def asa_aberta(s, c):
    """A asa esquerda aberta: o ombro em s = 0, a frente dela em c = 0."""
    x = OMBRO[0] + 0.262 * s
    frente = ao_longo([(0.0, 0.048), (0.25, 0.062), (PUNHO, 0.072), (0.70, 0.058), (0.88, 0.028), (1.0, -0.012)], s)
    tras = ao_longo([(0.0, -0.062), (0.25, -0.070), (PUNHO, -0.066), (0.70, -0.056), (0.88, -0.044), (1.0, -0.030)], s)
    arco = 0.012 * math.sin(math.pi * min(c * 1.25, 1.0)) * (1.0 - 0.6 * s)  # abaulada na frente
    return Vector((x, OMBRO[1] + arco, mistura(frente, tras, c)))


def asa_fechada(s, c):
    """A mesma asa fechada, rente ao corpo. O braço (até o punho) desce das costas para o lado, com
    as penas para trás; a mão se recolhe na borda de baixo, e só a ponta dela aparece, sobre o rabo."""
    if s <= PUNHO:
        u = s / PUNHO
        graus = mistura(66.0, -14.0, u)
        frente = 0.050 - 0.020 * abs(u - 0.6)
        tras = mistura(-0.098, -0.082, u)
        # Mais solta atrás: as penas não colam no corpo.
        return no_corpo(mistura(frente, tras, c), graus, 0.005 + 0.003 * c)
    w = (s - PUNHO) / (1.0 - PUNHO)
    baixo = no_corpo(mistura(0.042, -0.082, c), -14.0, 0.005 + 0.003 * c)
    ponta = Vector((0.013, 0.096 + 0.004 * c, mistura(-0.142, -0.132, c)))
    return baixo.lerp(ponta, w ** 0.75)


def normal_de(funcao, s, c):
    """A normal (para fora) da superfície em (s, c)."""
    e = 0.02
    ds = funcao(min(s + e, 1.0), c) - funcao(max(s - e, 0.0), c)
    dc = funcao(s, min(c + e, 1.0)) - funcao(s, max(c - e, 0.0))
    n = dc.cross(ds)
    if n.length < 1e-9:
        return Vector((0.7, 0.7, 0.0))
    return n.normalized()


def asa(m, lado):
    parte = "asa_e" if lado > 0 else "asa_d"
    linhas = []
    for s in (0.0, 0.15, 0.30, PUNHO, 0.62, 0.80, 0.92, 1.0):
        linha = []
        for c in (0.0, 0.33, 0.68, 1.0):
            p, f, n = asa_aberta(s, c), asa_fechada(s, c), normal_de(asa_fechada, s, c)
            linha.append(m.v((p.x * lado, p.y, p.z), parte, 0.0, (s, c),
                             (f.x * lado, f.y, f.z), (n.x * lado, n.y, n.z)))
        linhas.append(linha)
    m.grade(linhas, vira=lado < 0)


def rabo(m):
    linhas = []
    for v in (0.0, 0.55, 1.0):
        linha = []
        for u in (-1.0, -0.5, 0.0, 0.5, 1.0):
            curva = 0.010 * v * u * u  # a borda dele cai um pouco: visto de lado, não some
            linha.append(m.v((mistura(0.012, 0.024, v) * u, 0.089 - 0.004 * v - curva, -0.098 - 0.062 * v + 0.006 * v * u * u),
                             "rabo", 0.0, (u, v)))
        linhas.append(linha)
    m.grade(linhas, vira=True)


def main():
    caminho = comum.saida("pigeon", "critters")
    comum.iniciar()
    m = Malha()
    corpo(m)
    cabeca(m)
    for lado in (1, -1):
        perna(m, lado)
        asa(m, lado)
    rabo(m)
    for face in m.bm.faces:
        face.smooth = True
    m.bm.verts.index_update()
    # O corpo tem de ficar com as faces para fora, e a asa e o rabo com o lado de cima para cima.
    dados = m.dados
    ob = comum.objeto("pigeon", m.bm)
    malha = ob.data
    # O glTF guarda (u, 1 - v): aqui já vai trocado, para a Godot ler o número certo.
    pares = {
        "UV0": lambda d: d[0],
        "UV1": lambda d: d[1],
        "UV2": lambda d: (d[2][0], d[2][1]),
        "UV3": lambda d: (d[2][2], 0.0),
        "UV4": lambda d: (d[3][0], d[3][1]),
        "UV5": lambda d: (d[3][2], 0.0),
    }
    for nome, le in pares.items():
        camada = malha.uv_layers.new(name=nome)
        for laco in malha.loops:
            u, v = le(dados[laco.vertex_index])
            camada.data[laco.index].uv = (u, 1.0 - v)
    ob.data.materials.append(comum.material_simples("pigeon", (0.35, 0.38, 0.43)))
    comum.exportar([ob], caminho)


main()
