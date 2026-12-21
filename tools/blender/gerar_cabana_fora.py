# A cabana por fora (Fase 23.7): a casca de troncos que mora em volta da sala
# que a Home já monta por dentro, no pé da trilha do RPG, na neve.
#
#   blender --background --factory-startup --python tools/blender/gerar_cabana_fora.py [-- saida.glb]
#
# Sai em assets/models/home/cabin_exterior.glb, uma malha por material:
#   "wood"     troncos, tábuas, caibros, varanda e lenha (a Wood049, pelo UV)
#   "stone"    a base, a chaminé e os degraus (a Rock058, projetada pelo mundo)
#   "roof"     as telhas de madeira (tabuinhas) e a capa do telhado (pelo UV)
#   "snow"     a neve do telhado, da varanda e os pingentes de gelo (a Snow010A)
#   "chinking" a massa clara entre os troncos (fosca, sem textura)
#
# O referencial é o da Home (worlds/home/home.gd): a origem no chão da sala
# (y = 0), no meio dela; x para leste, z para o sul (a porta da rua), -z para o
# norte (a janela). A sala por dentro continua sendo a da Home: esta casca fica
# POR FORA das paredes dela (que vão até x = ±4,8 e z = ±3,8), com o vão da
# janela e o vão da porta nos mesmos lugares. Não há porta, vidro, luz nem
# colisão aqui: isso é da Godot.
#
# A neve do chão fica em y = CHAO (três degraus de 17 cm abaixo do piso).
# Medidas de gente de verdade (Pronto para VR): 1 unidade = 1 metro, degraus
# de 17 cm com piso de 28 cm, corrimão a 0,9 m, vão livre da varanda > 2,1 m.

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.append(os.path.dirname(__file__))
import comum  # noqa: E402

G = comum.G

# --- As medidas da sala (copiadas de worlds/home/home.gd e cabin_decor.gd) ----
SALA = (9.0, 3.0, 7.0)                # ROOM_SIZE (x, y, z), por dentro
PAREDE = 0.3                          # WALL_THICKNESS
FORA_X = SALA[0] / 2.0 + PAREDE       # 4,8: a face de fora das paredes leste/oeste
FORA_Z = SALA[2] / 2.0 + PAREDE       # 3,8: a face de fora das paredes norte/sul
PORTA_LARGURA = 1.3                   # DOOR_WIDTH
PORTA_X = SALA[0] / 2.0 - 0.15 - PORTA_LARGURA / 2.0   # DOOR_X = 3,7
PORTA_ALTURA = 2.3                    # o alto do batente da porta de dentro
MESA = 2.8                            # ComputerDesk.DESK_SIZE.x
JANELA_ESQ = -SALA[0] / 2.0 + 3.0     # WINDOW_LEFT = -1,5
JANELA_DIR = (SALA[0] / 2.0 - 0.1 - MESA / 2.0) - MESA / 2.0 - 0.15  # WINDOW_RIGHT = 1,45
PEITORIL = 0.8                        # WINDOW_SILL_Y
VERGA = SALA[1] - 0.3                 # 2,7: o alto da janela
LAREIRA_X = -SALA[0] / 2.0 + 0.05 + 0.7 + 0.05 + (1.8 + 0.2) / 2.0  # FIREPLACE_X = -2,7

# --- O chão e os troncos ---------------------------------------------------------
DEGRAU = 0.17                         # a altura de um degrau
PISO_DEGRAU = 0.28                    # o piso (fundo) de um degrau
CHAO = -3 * DEGRAU                    # a neve: três degraus abaixo do piso da sala
R = 0.17                              # o raio dos troncos da parede
PASSO = 0.31                          # de uma fiada à outra (os troncos se encaixam)
Y0 = -0.15                            # a 1ª fiada das paredes norte e sul
EIXO_Z = FORA_Z + R - 0.04            # 3,93: o eixo dos troncos norte/sul
EIXO_X = FORA_X + R - 0.04            # 4,93: o eixo dos troncos leste/oeste
SOBRA = 0.32                          # quanto o tronco passa do canto (o cruzamento)
FIADAS = 12                           # fiadas das paredes norte/sul (até o beiral)
TOPO_PAREDE = Y0 + (FIADAS - 1) * PASSO + R   # 3,43: em cima do último tronco

# --- O telhado (duas águas, a cumeeira de leste a oeste, sobre o x) -------------
INCLINACAO = math.radians(36.0)
TAN = math.tan(INCLINACAO)
CAIBRO = 0.18                         # a altura dos caibros
FORRO = 0.05                          # as tábuas sobre os caibros
CAPA = 0.03                           # a capa do telhado (material "roof")
BEIRAL_Z = 4.75                       # a borda do telhado no norte e no sul
BEIRAL_X = 5.75                       # a borda do telhado no leste e no oeste
NEVE = 0.2                            # a espessura da neve no telhado
U_BORDA = BEIRAL_Z / math.cos(INCLINACAO)   # da cumeeira à borda, ao longo da água

# --- A chaminé (por fora da parede norte, em cima da lareira de dentro) --------
BASE_CHAMINE = (LAREIRA_X - 0.85, LAREIRA_X + 0.85, -EIXO_Z, -4.95, 2.1)  # x0, x1, z0, z1, topo
MEIO_CHAMINE = (LAREIRA_X - 0.68, LAREIRA_X + 0.68, -EIXO_Z, -4.88, 2.4)
CANO = (LAREIRA_X - 0.5, LAREIRA_X + 0.5, -EIXO_Z, -4.82, 6.25)

# --- A varanda (na frente da porta, parede sul) ---------------------------------
VARANDA_X = (2.0, 4.72)
VARANDA_Z = (EIXO_Z + R, 5.9)         # da frente dos troncos até a beira do piso
POSTE_Z = 5.8
CORRIMAO = 0.9                        # a altura do corrimão (gente de verdade)
ESCADA_X = (3.0, 4.58)                # a escada, na frente da porta
TELHADINHO_PAREDE = 2.62              # o pé dos caibros da varanda, na parede
TELHADINHO_QUEDA = 0.15               # quanto ele desce por metro
TELHADINHO_Z = 6.12                   # a borda do telhadinho

# --- A pilha de lenha (encostada na parede sul, a oeste da varanda) ------------
LENHA_X = (0.15, 1.75)

rnd = random.Random(2307)
grupos = {nome: [] for nome in ("wood", "stone", "roof", "snow", "chinking")}


# --- Peças ------------------------------------------------------------------------

def guardar(nome, bm, tom=None, pontas=None):
    """Guarda a peça no grupo do material, com o tom dela na cor dos vértices.
    "pontas": o tom das faces de topo (o corte do tronco), mais claras."""
    ob = comum.objeto("peca", bm)
    t = tom if tom is not None else 1.0
    quente = rnd.uniform(-0.02, 0.04)
    if pontas is None:
        comum.pintar(ob, lambda p, n: (t * (1 + quente), t, t * (1 - quente)))
    else:
        eixo = Vector(pontas[0]).normalized()

        def cor(p, n, eixo=eixo, t=t):
            u = pontas[1] if abs(n.dot(eixo)) > 0.75 else t
            return (u * (1 + quente), u, u * (1 - quente))
        comum.pintar(ob, cor)
    grupos[nome].append(ob)
    return ob


def godot(v):
    """Um ponto do Blender de volta na Godot."""
    return Vector((v.x, v.z, -v.y))


def esconder(bm, escondida):
    """Tira as faces que ninguém vê (a parte de trás dos troncos, encostada na
    sala): escondida(centro, normal), na Godot. Menos vértices no arquivo."""
    fora = [f for f in bm.faces if escondida(godot(f.calc_center_median()), godot(f.normal))]
    if fora:
        bmesh.ops.delete(bm, geom=fora, context='FACES')
    return bm


def tora(a, b, raio, tom=None, escondida=None, lados=10, passo=2.2, **opcoes):
    """Um tronco de "a" até "b" (Godot)."""
    a, b = Vector(a), Vector(b)
    bm = comum.tronco((b - a).length, raio, rnd.randint(0, 99999), lados=lados, passo=passo, **opcoes)
    comum.orientar(bm, G(*b) - G(*a), None, G(*((a + b) / 2.0)))
    if escondida is not None:
        esconder(bm, escondida)
    t = tom if tom is not None else rnd.uniform(0.82, 1.06)
    return guardar("wood", bm, t, (G(*b) - G(*a), t * 1.22))


def peca(nome, a, b, largura, espessura, lado, tom=None, escondida=None):
    """Uma peça reta de "a" até "b" (Godot), com a largura para "lado"."""
    a, b = Vector(a), Vector(b)
    bm = comum.viga((b - a).length, largura, espessura, rnd.randint(0, 99999))
    comum.orientar(bm, G(*b) - G(*a), G(*lado), G(*((a + b) / 2.0)))
    if escondida is not None:
        esconder(bm, escondida)
    return guardar(nome, bm, tom if tom is not None else rnd.uniform(0.85, 1.05))


def caixa(nome, minimo, maximo, tom=1.0):
    """Uma caixa reta (Godot) sem UV: o miolo de pedra, a massa."""
    c = [(minimo[k] + maximo[k]) / 2.0 for k in range(3)]
    t = [maximo[k] - minimo[k] for k in range(3)]
    bm = comum.caixa((t[0], t[2], t[1]), G(*c), 0.0)
    return guardar(nome, bm, tom)


def pedra(minimo, maximo, semente, tom=None, escondida=None, redondeza=0.18, divisoes=0, cortes=1):
    """Uma pedra que cabe na caixa (Godot) de "minimo" a "maximo"."""
    t = [maximo[k] - minimo[k] for k in range(3)]
    c = [(minimo[k] + maximo[k]) / 2.0 for k in range(3)]
    tamanho = (t[0], t[2], t[1])
    bm = comum.pedra(tamanho, semente, redondeza=redondeza, ondulacao=0.07, cortes=cortes,
                     funda=(0.03, 0.1), divisoes=divisoes, base=-0.5, chanfro=0.0, cortes_de_lado=True)
    comum.ajustar_caixa(bm, tamanho, G(*c))
    if escondida is not None:
        esconder(bm, escondida)
    return guardar("stone", bm, tom if tom is not None else rnd.uniform(0.78, 1.18))


def menos(intervalo, buracos):
    """O intervalo (a, b) sem os buracos [(a, b), ...]."""
    partes = [intervalo]
    for lo, hi in buracos:
        novas = []
        for a, b in partes:
            if hi <= a or lo >= b:
                novas.append((a, b))
                continue
            if lo > a:
                novas.append((a, lo))
            if hi < b:
                novas.append((hi, b))
        partes = novas
    return [(a, b) for a, b in partes if b - a > 0.12]


# --- As paredes de troncos ----------------------------------------------------------

FORRO_PORTA = 0.04   # a tábua que forra o vão (cobre a ponta dos troncos)


def buracos_norte(y):
    """Onde os troncos da parede norte param na altura y: a janela e a chaminé."""
    b = []
    baixo, alto = y - R, y + R
    if alto > PEITORIL and baixo < VERGA:
        b.append((JANELA_ESQ - FORRO_PORTA, JANELA_DIR + FORRO_PORTA))
    if baixo < MEIO_CHAMINE[4]:
        b.append((BASE_CHAMINE[0] + 0.1, BASE_CHAMINE[1] - 0.1))
    else:
        b.append((CANO[0] + 0.1, CANO[1] - 0.1))
    return b


def buracos_sul(y):
    """Onde os troncos da parede sul param na altura y: a porta."""
    if y + R > 0.05 and y - R < PORTA_ALTURA:   # o tronco de baixo passa sob a soleira
        return [(PORTA_X - PORTA_LARGURA / 2.0 - FORRO_PORTA, PORTA_X + PORTA_LARGURA / 2.0 + FORRO_PORTA)]
    return []


def linha_do_caibro(z):
    """A altura de baixo dos caibros em z (o telhado desce para o norte e o sul)."""
    return TOPO_PAREDE + (EIXO_Z - abs(z)) * TAN


def escondida_na_parede(fora, eixo, primeira, ultima, cobertas=()):
    """Quais faces de um tronco de parede ninguém vê: na parte encostada na
    sala, a metade de trás e também o alto e o baixo do tronco, que ficam
    dentro do tronco de cima e do de baixo (eles se encaixam: só uns 64 graus
    para cada lado da frente aparecem). A primeira e a última fiada guardam o
    baixo e o alto. As pontas (o corte) e o que passa do canto ficam."""
    def escondida(c, n):
        ao_longo = c.dot(eixo)
        if any(abs(ao_longo - p) < 0.04 for p in cobertas):
            return True                   # a ponta escondida no forro do vão
        if abs(n.dot(eixo)) > 0.5:
            return False                  # a ponta cortada
        if abs(c.dot(eixo)) > (FORA_X if eixo.x else FORA_Z) - 0.02:
            return False                  # passa do canto: aparece toda
        de_frente = n.dot(fora)
        if de_frente < -0.3:
            return True
        if de_frente < 0.2:
            return not ((primeira and n.y < 0) or (ultima and n.y > 0))
        return False
    return escondida


def paredes():
    """As quatro paredes de troncos empilhados, com os cantos cruzados: os
    troncos norte/sul e os leste/oeste se alternam meia fiada, e cada um passa
    SOBRA do canto. Entre uma fiada e outra, a massa clara (chinking)."""
    medidas = {}
    for s in (-1.0, 1.0):  # norte (-1) e sul (+1): as paredes do beiral
        z = s * EIXO_Z
        fiadas = []
        for i in range(FIADAS):
            y = Y0 + i * PASSO
            buracos = buracos_norte(y) if s < 0 else buracos_sul(y)
            partes = menos((-EIXO_X - SOBRA, EIXO_X + SOBRA), buracos)
            canto = EIXO_X + SOBRA
            for a, b in partes:
                # As pontas cortadas no vão (ou dentro da chaminé) ficam
                # cobertas pelo forro: sem o topo nem o chanfro.
                cobertas = [p for p in (a, b) if abs(abs(p) - canto) > 0.01]
                tora((a, y, z), (b, y, z), R * rnd.uniform(0.96, 1.04), passo=3.0,
                     escondida=escondida_na_parede(Vector((0.0, 0.0, s)), Vector((1.0, 0.0, 0.0)),
                                                   i == 0, i == FIADAS - 1, cobertas))
            fiadas.append((y, partes))
        massa(fiadas, eixo="x", fixo=z, lado=s, limite=EIXO_X - R * 0.6)
    for s in (-1.0, 1.0):  # oeste (-1) e leste (+1): as paredes da empena
        x = s * EIXO_X
        fiadas = []
        i = 0
        while True:
            y = Y0 + PASSO / 2.0 + i * PASSO
            meio = EIXO_Z + SOBRA
            if y + R * 0.75 > TOPO_PAREDE:
                # Na empena, o tronco acaba onde encontra o caibro.
                meio = min(meio, EIXO_Z - (y + R * 0.75 - TOPO_PAREDE) / TAN)
            if meio < 0.3:
                break
            tora((x, y, -meio), (x, y, meio), R * rnd.uniform(0.96, 1.04), passo=3.0,
                 escondida=escondida_na_parede(Vector((s, 0.0, 0.0)), Vector((0.0, 0.0, 1.0)),
                                               i == 0, y + R * 0.75 + PASSO > TOPO_PAREDE))
            fiadas.append((y, [(-meio, meio)]))
            i += 1
        medidas["empena_fiadas"] = len(fiadas)
        massa(fiadas, eixo="z", fixo=x, lado=s, limite=EIXO_Z - R * 0.6)
    return medidas


def massa(fiadas, eixo, fixo, lado, limite):
    """A massa entre duas fiadas seguidas da mesma parede: uma faixa estreita e
    clara no fundo do vão entre os troncos, só onde os dois existem."""
    afastada = R * 0.71   # do plano dos eixos para fora (os troncos vão até R)
    meia = 0.035          # meia altura da faixa: uns 7 cm aparecem entre os troncos
    for (y1, p1), (y2, p2) in zip(fiadas, fiadas[1:]):
        y = (y1 + y2) / 2.0
        for a1, b1 in p1:
            for a2, b2 in p2:
                a, b = max(a1, a2, -limite), min(b1, b2, limite)
                if b - a < 0.1:
                    continue
                bm = bmesh.new()
                if eixo == "x":
                    z = fixo + lado * afastada
                    pts = [(a, y - meia, z), (b, y - meia, z), (b, y + meia, z), (a, y + meia, z)]
                else:
                    x = fixo + lado * afastada
                    pts = [(x, y - meia, a), (x, y - meia, b), (x, y + meia, b), (x, y + meia, a)]
                vs = [bm.verts.new(G(*p)) for p in pts]
                f = bm.faces.new(vs)
                f.normal_update()
                fora = G(0, 0, lado) if eixo == "x" else G(lado, 0, 0)
                if f.normal.dot(fora) < 0:
                    f.normal_flip()
                bm.normal_update()
                guardar("chinking", bm, rnd.uniform(0.9, 1.05))


def vaos():
    """O forro e o arremate da porta e da janela: as tábuas que cobrem a ponta
    dos troncos cortados (por dentro do vão) e a moldura na face da parede."""
    frente = EIXO_Z + R          # a frente dos troncos
    fundo = FORA_Z - 0.02        # até a parede da sala
    larg = 0.14                  # a largura da moldura
    # A porta (parede sul).
    x0, x1 = PORTA_X - PORTA_LARGURA / 2.0, PORTA_X + PORTA_LARGURA / 2.0
    for x in (x0 - FORRO_PORTA / 2.0, x1 + FORRO_PORTA / 2.0):
        peca("wood", (x, 0.0, (fundo + frente) / 2.0), (x, PORTA_ALTURA, (fundo + frente) / 2.0),
             frente - fundo + 0.01, FORRO_PORTA, (0, 0, 1), 0.9)
    peca("wood", (x0 - FORRO_PORTA, PORTA_ALTURA + FORRO_PORTA / 2.0, (fundo + frente) / 2.0),
         (x1 + FORRO_PORTA, PORTA_ALTURA + FORRO_PORTA / 2.0, (fundo + frente) / 2.0),
         frente - fundo + 0.01, FORRO_PORTA, (0, 0, 1), 0.9)
    # A soleira: uma tábua grossa no chão do vão, 3 cm acima do piso.
    peca("wood", (x0, 0.005, (fundo + frente) / 2.0), (x1, 0.005, (fundo + frente) / 2.0),
         frente - fundo + 0.03, 0.05, (0, 0, 1), 0.75)
    # A moldura da porta na face dos troncos.
    zf = frente + 0.005
    for x in (x0 - larg / 2.0, x1 + larg / 2.0):
        peca("wood", (x, 0.0, zf), (x, PORTA_ALTURA + 0.16, zf), larg, 0.05, (1, 0, 0), 0.78)
    peca("wood", (x0 - larg, PORTA_ALTURA + 0.08, zf + 0.01), (x1 + larg, PORTA_ALTURA + 0.08, zf + 0.01),
         0.16, 0.06, (0, 1, 0), 0.75)
    # A janela (parede norte).
    frente_n, fundo_n = -frente, -fundo
    for x in (JANELA_ESQ - FORRO_PORTA / 2.0, JANELA_DIR + FORRO_PORTA / 2.0):
        peca("wood", (x, PEITORIL, (fundo_n + frente_n) / 2.0), (x, VERGA, (fundo_n + frente_n) / 2.0),
             frente - fundo + 0.01, FORRO_PORTA, (0, 0, 1), 0.9)
    for y in (PEITORIL - FORRO_PORTA / 2.0, VERGA + FORRO_PORTA / 2.0):
        peca("wood", (JANELA_ESQ - FORRO_PORTA, y, (fundo_n + frente_n) / 2.0),
             (JANELA_DIR + FORRO_PORTA, y, (fundo_n + frente_n) / 2.0),
             frente - fundo + 0.01, FORRO_PORTA, (0, 0, 1), 0.9)
    zn = frente_n - 0.005
    for x in (JANELA_ESQ - larg / 2.0, JANELA_DIR + larg / 2.0):
        peca("wood", (x, PEITORIL - 0.02, zn), (x, VERGA, zn), larg, 0.05, (1, 0, 0), 0.78)
    # A verga: uma peça alta por cima (fecha até o tronco inteiro de cima).
    acima = min(Y0 + i * PASSO - R for i in range(FIADAS) if Y0 + i * PASSO - R >= VERGA)
    peca("wood", (JANELA_ESQ - larg, (VERGA + acima) / 2.0 + 0.01, zn - 0.005),
         (JANELA_DIR + larg, (VERGA + acima) / 2.0 + 0.01, zn - 0.005),
         acima - VERGA + 0.04, 0.08, (0, 1, 0), 0.72)
    # O peitoril: grosso, até o tronco inteiro de baixo, saindo da parede.
    abaixo = max(Y0 + i * PASSO + R for i in range(FIADAS) if Y0 + i * PASSO + R <= PEITORIL)
    peca("wood", (JANELA_ESQ - larg - 0.06, (PEITORIL + abaixo) / 2.0, (fundo_n + frente_n) / 2.0 - 0.06),
         (JANELA_DIR + larg + 0.06, (PEITORIL + abaixo) / 2.0, (fundo_n + frente_n) / 2.0 - 0.06),
         frente - fundo + 0.13, PEITORIL - abaixo, (0, 0, 1), 0.7)
    return {"verga": acima, "peitoril": abaixo}


def fundacao():
    """A base de pedra embaixo dos troncos, da neve até o primeiro tronco."""
    k = 0
    for s in (-1.0, 1.0):
        z = s * EIXO_Z
        x = -EIXO_X - 0.12
        while x < EIXO_X + 0.12:
            comp = rnd.uniform(0.42, 0.62)
            b = min(x + comp, EIXO_X + 0.12)
            topo = Y0 - R + 0.03 + rnd.uniform(-0.02, 0.02)
            pedra((x + 0.012, CHAO - 0.1, z - 0.22), (b - 0.012, topo, z + 0.22), 3000 + k,
                  escondida=lambda c, n, s=s: n.z * s < -0.5)
            x = b
            k += 1
    for s in (-1.0, 1.0):
        x = s * EIXO_X
        z = -EIXO_Z + 0.22
        while z < EIXO_Z - 0.22:
            comp = rnd.uniform(0.42, 0.62)
            b = min(z + comp, EIXO_Z - 0.22)
            topo = Y0 + PASSO / 2.0 - R + 0.03 + rnd.uniform(-0.02, 0.02)
            pedra((x - 0.22, CHAO - 0.1, z + 0.012), (x + 0.22, topo, b - 0.012), 3500 + k,
                  escondida=lambda c, n, s=s: n.x * s < -0.5)
            z = b
            k += 1
    # O miolo escuro (a argamassa entre as pedras).
    for s in (-1.0, 1.0):
        caixa("stone", (-EIXO_X - 0.1, CHAO - 0.1, s * EIXO_Z - 0.17), (EIXO_X + 0.1, Y0 - R + 0.01, s * EIXO_Z + 0.17), 0.35)
        caixa("stone", (s * EIXO_X - 0.17, CHAO - 0.1, -EIXO_Z), (s * EIXO_X + 0.17, Y0 + PASSO / 2.0 - R + 0.01, EIXO_Z), 0.35)


# --- O telhado ----------------------------------------------------------------------

def na_agua(s, x, u, h):
    """Um ponto na água s (norte -1, sul +1): x, "u" metros da cumeeira para
    baixo (ao longo da água) e "h" acima do pé dos caibros."""
    desce = Vector((0.0, -math.sin(INCLINACAO), s * math.cos(INCLINACAO)))
    normal = Vector((0.0, math.cos(INCLINACAO), s * math.sin(INCLINACAO)))
    return Vector((x, linha_do_caibro(0.0), 0.0)) + desce * u + normal * h


def telhado():
    medidas = {}
    for s in (-1.0, 1.0):
        normal = (0.0, math.cos(INCLINACAO), s * math.sin(INCLINACAO))
        # Os caibros, da cumeeira ao beiral (as pontas aparecem embaixo do beiral).
        n = 17
        for k in range(n):
            x = -BEIRAL_X + 0.1 + (2 * BEIRAL_X - 0.2) * k / (n - 1)
            peca("wood", na_agua(s, x, 0.0, CAIBRO / 2.0), na_agua(s, x, U_BORDA - 0.02, CAIBRO / 2.0),
                 0.1, CAIBRO, (1, 0, 0), rnd.uniform(0.7, 0.85),
                 escondida=lambda c, n, nr=Vector(normal): n.dot(nr) > 0.9)
        # O forro (as tábuas por cima dos caibros, vistas por baixo do beiral).
        largura = U_BORDA + 0.02
        centro = na_agua(s, 0.0, largura / 2.0 - 0.02, CAIBRO + FORRO / 2.0)
        peca("wood", centro - Vector((BEIRAL_X, 0, 0)), centro + Vector((BEIRAL_X, 0, 0)),
             largura, FORRO, (0.0, -math.sin(INCLINACAO), s * math.cos(INCLINACAO)), 0.8)
        # A capa (as tabuinhas que ficam embaixo da neve).
        centro = na_agua(s, 0.0, largura / 2.0 - 0.02, CAIBRO + FORRO + CAPA / 2.0)
        peca("roof", centro - Vector((BEIRAL_X, 0, 0)), centro + Vector((BEIRAL_X, 0, 0)),
             largura, CAPA, (0.0, -math.sin(INCLINACAO), s * math.cos(INCLINACAO)), 0.8)
        # A última fiada de tabuinhas, na beira (a neve para antes dela).
        tabuinhas(s)
        # A testeira (a tábua de pé na ponta dos caibros).
        baixo = na_agua(s, 0.0, U_BORDA, -0.02)
        cima = na_agua(s, 0.0, U_BORDA, CAIBRO + FORRO + CAPA)
        zt = s * (BEIRAL_Z + 0.02)
        peca("wood", (-BEIRAL_X - 0.03, (baixo.y + cima.y) / 2.0, zt), (BEIRAL_X + 0.03, (baixo.y + cima.y) / 2.0, zt),
             cima.y - baixo.y, 0.035, (0, 1, 0), 0.72)
        medidas["beiral_y_%s" % ("sul" if s > 0 else "norte")] = baixo.y
        # As tábuas de beirada nas empenas (seguem a água).
        for e in (-1.0, 1.0):
            a = na_agua(s, e * (BEIRAL_X + 0.018), -0.04, (CAIBRO + FORRO) / 2.0)
            b = na_agua(s, e * (BEIRAL_X + 0.018), U_BORDA + 0.04, (CAIBRO + FORRO) / 2.0)
            peca("wood", a, b, CAIBRO + FORRO + 0.06, 0.035, normal, 0.72)
        # O bloqueio entre os caibros, em cima da parede (fecha o sótão).
        zb = s * (EIXO_Z + 0.05)
        yb = linha_do_caibro(zb) + 0.09
        peca("wood", (-EIXO_X, yb, zb), (EIXO_X, yb, zb), 0.2, 0.06, (0, 1, 0), 0.6)
        # A neve: uma manta da cumeeira até perto da beira, arredondada na
        # beira e nas empenas, e reta na cumeeira (lá entra o rolo de cima).
        u0, u1 = -0.14, U_BORDA - 0.28
        comp = 2 * BEIRAL_X - 0.16
        bm = comum.manta_de_neve(comp, u1 - u0, NEVE, 700 + int(s), passo=0.7, redondas=(True, True, s > 0, s < 0))
        meio = na_agua(s, 0.0, (u0 + u1) / 2.0, CAIBRO + FORRO + CAPA - 0.01)
        desce = G(0.0, -math.sin(INCLINACAO), s * math.cos(INCLINACAO))
        # O y da manta tem que descer a água com o z da manta para cima.
        comum.orientar(bm, G(1, 0, 0), desce * (-s), G(*meio))
        if sum(f.normal.z for f in bm.faces if f.smooth) < 0.0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
            bm.normal_update()
        guardar("snow", bm, 1.0)
    # O rolo de neve na cumeeira (fecha o encontro das duas mantas).
    topo = na_agua(1.0, 0.0, 0.0, CAIBRO + FORRO + CAPA).y
    bm = comum.tubo([(-BEIRAL_X + 0.1, 0.13), (-BEIRAL_X + 0.16, 0.19), (BEIRAL_X - 0.16, 0.19), (BEIRAL_X - 0.1, 0.13)],
                    lados=10, eixo=G(1, 0, 0), centro=G(0.0, topo + 0.13, 0.0))
    guardar("snow", bm, 1.0)
    medidas["cumeeira_capa"] = topo
    medidas["cumeeira_neve"] = topo + 0.13 + 0.19
    # As terças: as pontas de tronco que saem da empena e seguram o beiral.
    for zt, raio in ((0.0, 0.17), (-2.0, 0.14), (2.0, 0.14)):
        y = linha_do_caibro(zt) - raio + 0.02
        for e in (-1.0, 1.0):
            tora((e * (EIXO_X - 0.4), y, zt), (e * (BEIRAL_X - 0.05), y, zt), raio, rnd.uniform(0.75, 0.9),
                 passo=5.0)
    # O friso das empenas: a tábua que segue o caibro na face da parede.
    for e in (-1.0, 1.0):
        x = e * (EIXO_X + R + 0.01)
        for s in (-1.0, 1.0):
            a = (x, linha_do_caibro(s * (EIXO_Z + 0.2)) - 0.14, s * (EIXO_Z + 0.2))
            b = (x, linha_do_caibro(0.0) - 0.14, 0.0)
            peca("wood", a, b, 0.32, 0.04, (0.0, math.cos(INCLINACAO), s * math.sin(INCLINACAO)), 0.7)
    return medidas


def tabuinhas(s):
    """A fiada de tabuinhas da beira: lascas de madeira lado a lado, de
    larguras diferentes, cada uma um pouco torta."""
    x = -BEIRAL_X
    expo = 0.3
    while x < BEIRAL_X - 0.05:
        larg = min(rnd.uniform(0.12, 0.27), BEIRAL_X - x)
        cx = x + larg / 2.0
        espessura = 0.022
        a = na_agua(s, cx, U_BORDA + 0.02 - expo - 0.2, CAIBRO + FORRO + CAPA + espessura / 2.0)
        b = na_agua(s, cx, U_BORDA + 0.02 + rnd.uniform(-0.015, 0.015), CAIBRO + FORRO + CAPA + espessura / 2.0 + 0.008)
        bm = comum.viga((b - a).length, larg - 0.008, espessura, rnd.randint(0, 99999))
        lado = G(1.0, 0.0, rnd.uniform(-0.04, 0.04))
        comum.orientar(bm, G(*b) - G(*a), lado, G(*((a + b) / 2.0)))
        # Só se vê de cima, de frente e dos lados: tira o fundo e o topo de cima.
        esconder(bm, lambda c, n, s=s: n.dot(Vector((0.0, -math.cos(INCLINACAO), -s * math.sin(INCLINACAO)))) > 0.8
                 or n.dot(Vector((0.0, math.sin(INCLINACAO), -s * math.cos(INCLINACAO)))) > 0.8)
        guardar("roof", bm, rnd.uniform(0.7, 1.08))
        x += larg


def pingentes():
    """Alguns pingentes de gelo pendurados na testeira (poucos e finos)."""
    total = 0
    for s in (-1.0, 1.0):
        y = na_agua(s, 0.0, U_BORDA, -0.02).y
        z = s * (BEIRAL_Z + 0.03)
        x = -BEIRAL_X + rnd.uniform(0.2, 0.6)
        while x < BEIRAL_X - 0.2:
            pula = (s > 0 and VARANDA_X[0] - 0.3 < x < VARANDA_X[1] + 0.4) or \
                   (s < 0 and CANO[0] - 0.2 < x < CANO[1] + 0.2)
            if not pula:
                comp = rnd.uniform(0.08, 0.42) * (1.0 if rnd.random() > 0.3 else 0.4)
                raio = 0.012 + comp * 0.05
                bm = comum.cilindro(0.0015, raio, comp, lados=5, suave=True)
                bmesh.ops.translate(bm, verts=bm.verts[:], vec=G(x, y - comp / 2.0 + 0.01, z))
                guardar("snow", bm, 1.0)
                total += 1
            x += rnd.uniform(0.18, 0.9)
    return total


# --- A chaminé ---------------------------------------------------------------------

def chamine():
    """A chaminé de pedra encostada na parede norte, em cima da lareira de
    dentro: a base larga, um degrau, e o cano que passa do beiral até acima
    da cumeeira. As pedras vão em fiadas sobre um miolo escuro (as juntas)."""
    k = [0]

    def face(x0, x1, y0, y1, z0, z1, normal, ponta):
        """As pedras de uma face de pé da caixa, em fiadas de alturas
        diferentes. Cada pedra sai 4 cm da face e entra 8 cm no miolo. Nas
        fiadas alternadas ("ponta"), as pedras das pontas passam da quina e
        cobrem a face vizinha (como as pedras de canto de verdade)."""
        eixo = 2 if normal[2] != 0 else 0          # para onde a face olha
        sinal = normal[eixo]
        plano = (min(z0, z1) if sinal < 0 else max(z0, z1)) if eixo == 2 else (x0 if sinal < 0 else x1)
        if eixo == 2:
            a0, b0 = x0, x1                       # as pedras correm no x
        else:
            a0, b0 = min(z0, z1), max(z0, z1)     # as pedras correm no z
        y = y0
        fiada = 0
        while y < y1 - 0.06:
            alto = min(rnd.uniform(0.2, 0.3), y1 - y)
            if y1 - (y + alto) < 0.08:
                alto = y1 - y
            a, b = a0, b0
            if (fiada + ponta) % 2 == 0:
                a, b = a - 0.08, b + 0.08
            pos = a
            while pos < b - 0.05:
                comp = rnd.uniform(0.32, 0.58)
                fim = b if b - (pos + comp) < 0.2 else pos + comp
                j = 0.012                         # a junta (o miolo escuro aparece)
                fora = sorted((plano - 0.08 * sinal, plano + 0.04 * sinal))
                if eixo == 2:
                    mn, mx = (pos + j, y + j, fora[0]), (fim - j, y + alto - j, fora[1])
                else:
                    mn, mx = (fora[0], y + j, pos + j), (fora[1], y + alto - j, fim - j)
                pedra(mn, mx, 5000 + k[0], escondida=lambda c, n, nm=Vector(normal): n.dot(nm) < -0.5)
                k[0] += 1
                pos = fim
            y += alto
            fiada += 1

    def bloco(caixa_, y0, atras_desde, pontas=(0, 1)):
        x0, x1, z0, z1, y1 = caixa_
        # As faces (norte, oeste, leste) e o miolo escuro. O lado sul (z0) é a
        # parede e o telhado: só aparece acima do telhado (atras_desde).
        caixa("stone", (x0 + 0.02, y0, z1 + 0.02), (x1 - 0.02, y1, z0), 0.28)
        face(x0, x1, y0, y1, z0, z1, (0, 0, -1), pontas[0])
        face(x0, x1, y0, y1, z0, z1, (-1, 0, 0), pontas[1])
        face(x0, x1, y0, y1, z0, z1, (1, 0, 0), pontas[1])
        if atras_desde is not None:
            face(x0, x1, atras_desde, y1, z0, z1, (0, 0, 1), pontas[0])

    bloco(BASE_CHAMINE, CHAO - 0.1, None)
    bloco(MEIO_CHAMINE, BASE_CHAMINE[4], None, (1, 0))
    # O cano: aparece atrás desde o telhado (a capa na linha da parede).
    atras = linha_do_caibro(EIXO_Z) + CAIBRO + FORRO
    bloco(CANO, MEIO_CHAMINE[4], atras)
    # As lajes que cobrem os degraus (o "chapéu" da base e do meio).
    for cx, prox in ((BASE_CHAMINE, MEIO_CHAMINE), (MEIO_CHAMINE, CANO)):
        x0, x1, z0, z1, y = cx
        pedra((x0 - 0.04, y - 0.02, z1 - 0.06), (x1 + 0.04, y + 0.07, z0 - 0.01), 5900 + k[0],
              tom=0.9, divisoes=2, cortes=0)
        k[0] += 1
    # A coroa: uma laje larga no alto e a boca escura no meio.
    x0, x1, z0, z1, y = CANO
    pedra((x0 - 0.07, y, z1 - 0.07), (x1 + 0.07, y + 0.12, z0 + 0.05), 5990, tom=0.85, divisoes=2, cortes=0)
    caixa("stone", ((x0 + x1) / 2.0 - 0.2, y + 0.1, (z0 + z1) / 2.0 - 0.15),
          ((x0 + x1) / 2.0 + 0.2, y + 0.16, (z0 + z1) / 2.0 + 0.15), 0.06)
    return {"chamine_topo": y + 0.12}


# --- A varanda, a escada e a lenha ----------------------------------------------

def varanda():
    x0, x1 = VARANDA_X
    z0, z1 = VARANDA_Z
    # O piso: tábuas de leste a oeste, com o topo em y = 0 (o piso da sala).
    z = z0 + 0.02
    while z < z1 - 0.05:
        larg = min(0.135, z1 - z)
        peca("wood", (x0 - 0.02, -0.02, z + larg / 2.0), (x1 + 0.02, -0.02, z + larg / 2.0), larg - 0.008, 0.04,
             (0, 0, 1), rnd.uniform(0.8, 1.05), escondida=lambda c, n: n.y < -0.9)
        z += larg
    # As vigas de baixo (troncos) e os pilares de pedra da frente.
    tora((x0 - 0.05, -0.13, POSTE_Z + 0.04), (x1 + 0.05, -0.13, POSTE_Z + 0.04), 0.11)
    for x in (x0 + 0.06, x1 - 0.06):
        tora((x, -0.13, z0), (x, -0.13, z1), 0.1, passo=5.0)
        pedra((x - 0.18, CHAO - 0.1, POSTE_Z - 0.14), (x + 0.18, -0.22, POSTE_Z + 0.22), 6100 + int(x * 10),
              divisoes=1)
    # Os postes (troncos finos) e a viga de cima.
    viga_y = TELHADINHO_PAREDE - (POSTE_Z - VARANDA_Z[0]) * TELHADINHO_QUEDA - 0.1
    postes = (x0 + 0.1, x1 - 0.1)
    for x in postes:
        tora((x, 0.0, POSTE_Z), (x, viga_y, POSTE_Z), 0.085, passo=5.0, lados=9)
    tora((x0 - 0.15, viga_y, POSTE_Z), (x1 + 0.03, viga_y, POSTE_Z), 0.1, passo=5.0)
    # O telhadinho: caibros da parede até a frente, o forro, a capa e a neve.
    def linha(zz):
        return TELHADINHO_PAREDE - (zz - VARANDA_Z[0]) * TELHADINHO_QUEDA
    queda = math.atan(TELHADINHO_QUEDA)
    for k in range(6):
        x = x0 - 0.1 + (x1 - x0 + 0.12) * k / 5.0
        peca("wood", (x, linha(VARANDA_Z[0]) + 0.05, VARANDA_Z[0]), (x, linha(TELHADINHO_Z) + 0.05, TELHADINHO_Z),
             0.08, 0.1, (1, 0, 0), 0.75)
    tora((x0 - 0.15, linha(VARANDA_Z[0]) - 0.05, VARANDA_Z[0] + 0.07), (x1 + 0.03, linha(VARANDA_Z[0]) - 0.05,
         VARANDA_Z[0] + 0.07), 0.08, passo=5.0)
    zc = (VARANDA_Z[0] + TELHADINHO_Z) / 2.0
    lado = (0.0, -math.sin(queda), math.cos(queda))
    cima = (0.0, math.cos(queda), math.sin(queda))
    comp = (TELHADINHO_Z - VARANDA_Z[0]) / math.cos(queda)
    for nome, h, esp, tom in (("wood", 0.115, 0.03, 0.8), ("roof", 0.14, 0.02, 0.8)):
        c = Vector((0.0, linha(zc), zc)) + Vector(cima) * h
        peca(nome, (x0 - 0.18, c.y, c.z), (x1 + 0.06, c.y, c.z), comp + 0.03, esp, lado, tom)
    # A neve do telhadinho: só fora do beiral do telhado grande.
    za, zb = BEIRAL_Z + 0.08, TELHADINHO_Z - 0.1
    bm = comum.manta_de_neve(x1 - x0 + 0.06, (zb - za) / math.cos(queda), 0.12, 777)
    c = Vector((0.0, linha((za + zb) / 2.0), (za + zb) / 2.0)) + Vector(cima) * 0.145
    comum.orientar(bm, G(1, 0, 0), G(*[-v for v in lado]), G((x0 + x1) / 2.0 - 0.06, c.y, c.z))
    if sum(f.normal.z for f in bm.faces if f.smooth) < 0.0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        bm.normal_update()
    guardar("snow", bm, 1.0)
    # O guarda-corpo: oeste, frente (até a escada) e leste.
    corrimao(((x0 + 0.1, VARANDA_Z[0] + 0.08), (x0 + 0.1, POSTE_Z)))
    corrimao(((x0 + 0.1, POSTE_Z), (ESCADA_X[0] - 0.04, POSTE_Z)))
    corrimao(((x1 - 0.1, VARANDA_Z[0] + 0.08), (x1 - 0.1, POSTE_Z)))
    # O pilarzinho da escada, do lado oeste.
    tora((ESCADA_X[0] - 0.04, 0.0, POSTE_Z), (ESCADA_X[0] - 0.04, CORRIMAO + 0.1, POSTE_Z), 0.06, passo=5.0, lados=8)
    escada()
    return {"viga_varanda_baixo": viga_y - 0.1, "telhadinho_neve_z": za}


def corrimao(pontos):
    """Um trecho de guarda-corpo: o corrimão a CORRIMAO m do piso, uma régua
    embaixo e os balaústres redondos entre os dois."""
    (xa, za), (xb, zb) = pontos
    a, b = Vector((xa, 0.0, za)), Vector((xb, 0.0, zb))
    lado = (0, 1, 0)
    peca("wood", a + Vector((0, CORRIMAO - 0.03, 0)), b + Vector((0, CORRIMAO - 0.03, 0)), 0.06, 0.1,
         (0, 0, 1) if abs(xb - xa) > 0.01 else (1, 0, 0), 0.9)
    peca("wood", a + Vector((0, 0.12, 0)), b + Vector((0, 0.12, 0)), 0.07, 0.05, lado, 0.85)
    n = max(1, int((b - a).length / 0.14))
    for k in range(1, n):
        p = a.lerp(b, k / n)
        tora((p.x, 0.145, p.z), (p.x, CORRIMAO - 0.06, p.z), 0.022, passo=5.0, lados=6, chanfro=0.0,
             rugas=0.06, tom=rnd.uniform(0.78, 0.95))
    if abs(zb - za) > 0.01 and za < 4.3:
        tora((xa, 0.0, za), (xa, CORRIMAO + 0.04, za), 0.05, passo=5.0, lados=8)


def escada():
    """Dois degraus de laje de pedra (17 cm cada) da varanda até a neve, e os
    corrimãos dos dois lados, descendo."""
    x0, x1 = ESCADA_X
    z = VARANDA_Z[1]
    for d in (1, 2):
        topo = -d * DEGRAU
        za, zb = z - 0.02 + (d - 1) * PISO_DEGRAU, z + d * PISO_DEGRAU
        meio = (x0 + x1) / 2.0 + rnd.uniform(-0.2, 0.2)
        for k, (a, b) in enumerate(((x0, meio), (meio, x1))):
            pedra((a + 0.008, topo - 0.2, za), (b - 0.008, topo, zb), 6200 + d * 10 + k, tom=rnd.uniform(0.85, 1.05),
                  divisoes=2, cortes=1)
    fim = z + 2 * PISO_DEGRAU + 0.1
    # Corrimão da escada: 0,9 m acima do bico dos degraus, descendo até o pé.
    for x in (ESCADA_X[0] - 0.04, VARANDA_X[1] - 0.1):
        tora((x, CHAO, fim), (x, CHAO + 0.95, fim), 0.06, passo=5.0, lados=8)
        a = Vector((x, CORRIMAO, POSTE_Z))
        b = Vector((x, CHAO + 0.9, fim))
        peca("wood", a, b, 0.06, 0.1, (1, 0, 0), 0.9)


def lenha():
    """A pilha de lenha encostada na parede sul, embaixo do beiral: duas toras
    de apoio e achas em fiadas (a ponta cortada, clara, virada para fora)."""
    x0, x1 = LENHA_X
    zp = EIXO_Z + R + 0.02
    fundo = 0.44
    for z in (zp + 0.1, zp + fundo - 0.1):
        tora((x0 - 0.05, CHAO + 0.06, z), (x1 + 0.05, CHAO + 0.06, z), 0.065, passo=5.0, lados=8, tom=0.6)
    y = CHAO + 0.12
    fiada = 0
    pecas = 0
    while y < CHAO + 1.25:
        r_med = rnd.uniform(0.065, 0.085)
        x = x0 + (r_med if fiada % 2 == 0 else r_med * 1.9)
        topo = 0.0
        while x < x1 - r_med:
            r = r_med * rnd.uniform(0.82, 1.18)
            cy = y + r
            frente = zp + fundo + rnd.uniform(-0.04, 0.05)
            bm = comum.tronco(fundo + rnd.uniform(-0.03, 0.03), r, rnd.randint(0, 99999), lados=6, passo=5.0,
                              chanfro=0.0, rugas=0.1, entorta=0.006)
            comum.orientar(bm, G(0, 0, 1), None, G(x, cy, frente - fundo / 2.0))
            esconder(bm, lambda c, n: n.z < -0.75)
            guardar("wood", bm, rnd.uniform(0.5, 0.7), (G(0, 0, 1), rnd.uniform(1.25, 1.5)))
            x += 2 * r + rnd.uniform(0.0, 0.015)
            topo = max(topo, 2 * r)
            pecas += 1
        y += topo * 0.86
        fiada += 1
    return {"lenha_achas": pecas, "lenha_topo": y}


# --- Montagem ----------------------------------------------------------------------

def main():
    caminho = comum.saida("cabin_exterior", "home")
    comum.iniciar()
    medidas = {}
    # Quantos triângulos cada parte custa (para caber no orçamento).
    custo = {}

    def parte(nome, funcao):
        antes = sum(sum(len(p.vertices) - 2 for p in ob.data.polygons) for g in grupos.values() for ob in g)
        resultado = funcao()
        depois = sum(sum(len(p.vertices) - 2 for p in ob.data.polygons) for g in grupos.values() for ob in g)
        custo[nome] = depois - antes
        if isinstance(resultado, dict):
            medidas.update(resultado)
        elif resultado is not None:
            medidas[nome] = resultado

    parte("paredes", paredes)
    parte("vaos", vaos)
    parte("fundacao", fundacao)
    parte("telhado", telhado)
    parte("pingentes", pingentes)
    parte("chamine", chamine)
    parte("varanda", varanda)
    parte("lenha", lenha)
    print("Triângulos por parte: %s" % custo)
    objetos = [comum.juntar(pecas, nome) for nome, pecas in grupos.items()]
    piso = comum.chao(16.0, CHAO)
    comum.assar_oclusao(objetos, forca=0.75, distancia=0.4, amostras=48)
    bpy.data.objects.remove(piso)
    cores = {"wood": (0.42, 0.3, 0.2), "stone": (0.55, 0.53, 0.5), "roof": (0.3, 0.25, 0.2),
             "snow": (0.92, 0.94, 0.97), "chinking": (0.75, 0.72, 0.66)}
    for ob in objetos:
        ob.data.materials.append(comum.material_simples(ob.name, cores[ob.name], 0.9))
    comum.exportar(objetos, caminho)
    # As medidas para o README e o teste (no referencial da Godot).
    minimo = Vector((1e9, 1e9, 1e9))
    maximo = Vector((-1e9, -1e9, -1e9))
    for ob in objetos:
        for v in ob.data.vertices:
            p = godot(v.co)
            for k in range(3):
                minimo[k] = min(minimo[k], p[k])
                maximo[k] = max(maximo[k], p[k])
    print("AABB (Godot): %s -> %s" % (tuple(round(c, 4) for c in minimo), tuple(round(c, 4) for c in maximo)))
    for chave in sorted(medidas):
        valor = medidas[chave]
        print("  %-22s %s" % (chave, round(valor, 4) if isinstance(valor, float) else valor))


if __name__ == "__main__":
    main()
