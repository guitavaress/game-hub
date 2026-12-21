# A cabana por fora (Fase 23.7): a casca de troncos que mora em volta da sala
# que a Home já monta por dentro, no pé da trilha do RPG, na neve.
# 23.7.1, "mais rústica": troncos mais tortos e variados (as pontas dos cantos
# de comprimentos diferentes), a massa mais larga e irregular, a chaminé de
# seixos de rio, mais neve e pingentes, e um cepo com o machado cravado.
#
#   blender --background --factory-startup --python tools/blender/gerar_cabana_fora.py [-- saida.glb]
#
# Sai em assets/models/home/cabin_exterior.glb, uma malha por material:
#   "wood"     troncos, tábuas, caibros, varanda e lenha (a Wood049, pelo UV)
#   "stone"    a base, a chaminé e os degraus (a Rock058, projetada pelo mundo)
#   "roof"     as telhas de madeira (tabuinhas) e a capa do telhado (pelo UV)
#   "snow"     a neve do telhado, da varanda, os montes do pé das paredes e os
#              pingentes de gelo (a Snow010A)
#   "chinking" a massa clara entre os troncos (fosca, sem textura); também a
#              cabeça do machado (a cor dos vértices escura, o fio claro)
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
from mathutils import Matrix, Vector, noise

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
SOBRA = (0.18, 0.5)                   # quanto o tronco passa do canto (sorteado por ponta)
TORTO = 0.065                         # quanto um tronco de parede entorta (para cima/baixo), no máximo
FUNDO_TORTO = 0.022                   # e para fora/dentro (pouco: as molduras dos vãos)
RUGAS = 0.075                         # a casca ondulada dos troncos (fração do raio)
PASSO_ANEL = 1.4                      # um anel a cada 1,4 m (para o tronco poder entortar)
FIADAS = 12                         # fiadas das paredes norte/sul (até o beiral)
TOPO_PAREDE = Y0 + (FIADAS - 1) * PASSO + R   # 3,43: em cima do último tronco

# --- O telhado (duas águas, a cumeeira de leste a oeste, sobre o x) -------------
INCLINACAO = math.radians(36.0)
TAN = math.tan(INCLINACAO)
CAIBRO = 0.18                         # a altura dos caibros
FORRO = 0.05                          # as tábuas sobre os caibros
CAPA = 0.03                           # a capa do telhado (material "roof")
BEIRAL_Z = 4.75                       # a borda do telhado no norte e no sul
BEIRAL_X = 5.75                       # a borda do telhado no leste e no oeste
NEVE = 0.3                            # a espessura da neve no telhado (23.7: 0,2)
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
CEPO = (-0.55, 4.62)                  # o cepo de rachar lenha (x, z), a oeste da pilha

rnd = random.Random(2307)
grupos = {nome: [] for nome in ("wood", "stone", "roof", "snow", "chinking")}


# --- Peças ------------------------------------------------------------------------

def guardar(nome, bm, tom=None, pontas=None, matiz=0.0):
    """Guarda a peça no grupo do material, com o tom dela na cor dos vértices.
    "pontas": o tom das faces de topo (o corte do tronco), mais claras.
    "matiz": quanto a peça pode puxar para o quente (pardo) ou o frio
    (azulado) além do normal: os seixos de rio, cada um de uma cor."""
    ob = comum.objeto("peca", bm)
    t = tom if tom is not None else 1.0
    quente = rnd.uniform(-0.02 - matiz, 0.04 + matiz)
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


def entortar(bm, comprimento, vertical, fundo, semente):
    """Entorta um tronco deitado (x = comprimento, y = para os lados, z = para
    cima, como o comum.tronco o faz): o eixo sobe e desce até "vertical" e vai
    para os lados até "fundo", devagar (umas duas curvas em 10 m). Só funciona
    com anéis ao longo (o "passo" do tronco)."""
    r = random.Random(semente)
    desvio = Vector((r.uniform(-90, 90), r.uniform(-90, 90), 0.0))
    for v in bm.verts:
        x = v.co.x
        # O ruído fica entre uns -0,7 e 0,7: o 1,6 leva o tronco ao máximo com
        # frequência, e o teto garante a medida (os vãos da porta e da janela).
        sobe = vertical * 1.6 * noise.noise(Vector((x * 0.33, 0.5, 0.0)) + desvio)
        v.co.z += max(-vertical, min(vertical, sobe))
        v.co.y += fundo * 1.4 * noise.noise(Vector((x * 0.33, 7.5, 0.0)) + desvio)
    bm.normal_update()
    return bm


def tora(a, b, raio, tom=None, escondida=None, lados=10, passo=2.2, torto=None, **opcoes):
    """Um tronco de "a" até "b" (Godot). "torto" = (vertical, fundo): entorta
    o tronco além do pouco que o comum.tronco já entorta (só nos deitados)."""
    a, b = Vector(a), Vector(b)
    comprimento = (b - a).length
    bm = comum.tronco(comprimento, raio, rnd.randint(0, 99999), lados=lados, passo=passo, **opcoes)
    if torto is not None:
        entortar(bm, comprimento, torto[0], torto[1], rnd.randint(0, 99999))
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


def manta(comprimento, largura, espessura, semente, **opcoes):
    """O comum.manta_de_neve com as medidas arredondadas no milímetro: ele
    arredonda as amostras da beirada em 5 casas e joga fora a que sai um
    nada da medida (a manta acabava num degrau aberto, sem a beirada)."""
    return comum.manta_de_neve(round(comprimento, 3), round(largura, 3), espessura, semente, **opcoes)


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


def tora_de_parede(a, b, primeira, **opcoes):
    """Um tronco de parede rústico: mais torto, com a casca mais ondulada, o
    raio e o afinamento sorteados. A primeira fiada (em cima da base de pedra,
    e embaixo da soleira da porta) não sobe nem desce: só vai para os lados."""
    if primeira:
        raio, torto = R * rnd.uniform(0.96, 1.02), (0.0, FUNDO_TORTO)
    else:
        raio, torto = R * rnd.uniform(0.92, 1.08), (TORTO * rnd.uniform(0.6, 1.0), FUNDO_TORTO)
    tora(a, b, raio, passo=PASSO_ANEL, torto=torto, rugas=RUGAS if not primeira else RUGAS * 0.6,
         afina=rnd.uniform(0.86, 0.96), tom=rnd.uniform(0.74, 1.1), **opcoes)


def paredes():
    """As quatro paredes de troncos empilhados, com os cantos cruzados: os
    troncos norte/sul e os leste/oeste se alternam meia fiada, e cada ponta
    passa do canto um tanto sorteado (SOBRA). Entre uma fiada e outra, a massa
    clara (chinking)."""
    medidas = {}
    for s in (-1.0, 1.0):  # norte (-1) e sul (+1): as paredes do beiral
        z = s * EIXO_Z
        fiadas = []
        for i in range(FIADAS):
            y = Y0 + i * PASSO
            buracos = buracos_norte(y) if s < 0 else buracos_sul(y)
            cantos = (-EIXO_X - rnd.uniform(*SOBRA), EIXO_X + rnd.uniform(*SOBRA))
            partes = menos(cantos, buracos)
            for a, b in partes:
                # As pontas cortadas no vão (ou dentro da chaminé) ficam
                # cobertas pelo forro: sem o topo nem o chanfro.
                cobertas = [p for p in (a, b) if min(abs(p - c) for c in cantos) > 0.01]
                tora_de_parede((a, y, z), (b, y, z), i == 0,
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
            norte, sul = EIXO_Z + rnd.uniform(*SOBRA), EIXO_Z + rnd.uniform(*SOBRA)
            if y + R * 0.75 > TOPO_PAREDE:
                # Na empena, o tronco acaba onde encontra o caibro.
                corte = EIXO_Z - (y + R * 0.75 - TOPO_PAREDE) / TAN
                norte, sul = min(norte, corte), min(sul, corte)
            if min(norte, sul) < 0.3:
                break
            tora_de_parede((x, y, -norte), (x, y, sul), i == 0,
                           escondida=escondida_na_parede(Vector((s, 0.0, 0.0)), Vector((0.0, 0.0, 1.0)),
                                                         i == 0, y + R * 0.75 + PASSO > TOPO_PAREDE))
            fiadas.append((y, [(-norte, sul)]))
            i += 1
        medidas["empena_fiadas"] = len(fiadas)
        massa(fiadas, eixo="z", fixo=x, lado=s, limite=EIXO_Z - R * 0.6)
    return medidas


def massa(fiadas, eixo, fixo, lado, limite):
    """A massa entre duas fiadas seguidas da mesma parede, só onde as duas
    existem: um cordão abaulado (três linhas ao longo), com a frente bem
    perto da face dos troncos e entrando nos dois de cada lado. A frente
    avança e recua devagar, e os troncos tortos abrem e fecham o vão: a massa
    aparece larga e irregular (uns 7 a 11 cm), como a passada à mão."""
    for (y1, p1), (y2, p2) in zip(fiadas, fiadas[1:]):
        y = (y1 + y2) / 2.0
        for a1, b1 in p1:
            for a2, b2 in p2:
                a, b = max(a1, a2, -limite), min(b1, b2, limite)
                if b - a < 0.1:
                    continue
                desvio = Vector((rnd.uniform(-90, 90), rnd.uniform(-90, 90), 0.0))
                n = max(1, int(round((b - a) / 0.7)))
                bm = bmesh.new()
                colunas = []
                for k in range(n + 1):
                    u = a + (b - a) * k / n
                    # A frente avança e recua devagar e cada coluna puxa um
                    # pouco a mais (a mão do pedreiro); as linhas de cima e de
                    # baixo, mais ou menos fundas, ondulam a beirada da massa.
                    frente = 0.142 + 0.018 * 1.4 * noise.noise(Vector((u * 1.1, 0.0, 0.0)) + desvio) \
                        + rnd.uniform(-0.01, 0.012)
                    meio = y + rnd.uniform(-0.015, 0.015)
                    linhas = ((y - 0.13, rnd.uniform(0.06, 0.11)), (meio, min(frente, 0.165)),
                              (y + 0.13, rnd.uniform(0.06, 0.11)))
                    coluna = []
                    for yy, fundo in linhas:
                        p = (u, yy, fixo + lado * fundo) if eixo == "x" else (fixo + lado * fundo, yy, u)
                        coluna.append(bm.verts.new(G(*p)))
                    colunas.append(coluna)
                fora = G(0, 0, lado) if eixo == "x" else G(lado, 0, 0)
                for k in range(n):
                    for j in range(2):
                        f = bm.faces.new((colunas[k][j], colunas[k + 1][j], colunas[k + 1][j + 1], colunas[k][j + 1]))
                        f.normal_update()
                        if f.normal.dot(fora) < 0:
                            f.normal_flip()
                        f.smooth = True
                bm.normal_update()
                guardar("chinking", bm, rnd.uniform(0.84, 1.08))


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
        # 23.7.1: mais grossa, mais ondulada e chegando mais perto da beira
        # (a beirada mais curta deixa a neve "gorda" até perto da ponta).
        u0, u1 = -0.14, U_BORDA - 0.14
        comp = 2 * BEIRAL_X - 0.1
        bm = manta(comp, u1 - u0, NEVE, 700 + int(s), passo=0.6, redondas=(True, True, s > 0, s < 0),
                                 ondas=0.3, raio=NEVE * 0.9)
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
    rolo = [(-BEIRAL_X + 0.06, 0.17)]
    for k in range(1, 12):
        # O rolo engorda e afina ao longo (a neve assentada não é um cano).
        rolo.append((-BEIRAL_X + 0.06 + (2 * BEIRAL_X - 0.12) * k / 12.0,
                     0.27 + 0.035 * noise.noise(Vector((k * 0.45, 3.3, 0.0)))))
    rolo.append((BEIRAL_X - 0.06, 0.17))
    bm = comum.tubo([(x, r) for x, r in rolo], lados=10, eixo=G(1, 0, 0), centro=G(0.0, topo + 0.2, 0.0))
    guardar("snow", bm, 1.0)
    medidas["cumeeira_capa"] = topo
    medidas["cumeeira_neve"] = topo + 0.2 + max(r for _, r in rolo)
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


def pingente(x, y, z, maximo):
    """Um pingente de gelo com a raiz em (x, y, z): curtos, médios e alguns
    compridos (até "maximo"), mais grossos em cima quanto mais compridos, e
    um pouco tortos (o gelo escorre para um lado)."""
    sorte = rnd.random()
    if sorte < 0.45:
        comp = rnd.uniform(0.05, 0.18)
    elif sorte < 0.85:
        comp = rnd.uniform(0.18, 0.4)
    else:
        comp = rnd.uniform(0.4, 0.65)
    comp = min(comp, maximo)
    raio = 0.011 + comp * rnd.uniform(0.04, 0.075)
    bm = comum.cilindro(0.0015, raio, comp, lados=6, suave=True)
    # Sem as tampas: a de cima fica dentro da testeira e a de baixo é um ponto.
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if abs(f.normal.z) > 0.9], context='FACES_ONLY')
    # A ponta escorre um pouco para um lado.
    lado = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.0)) * 0.012 * comp / 0.3
    for v in bm.verts:
        t = 0.5 - v.co.z / comp          # 0 na raiz, 1 na ponta
        v.co += lado * t * t
    bm.normal_update()
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=G(x, y - comp / 2.0 + 0.01, z))
    guardar("snow", bm, rnd.uniform(0.95, 1.05))


def pingentes():
    """Os pingentes de gelo pendurados nas testeiras do telhado (muitos, em
    grupos, com falhas) e na beira do telhadinho da varanda (curtos em cima da
    escada: o vão livre de quem desce fica acima de 2,1 m)."""
    total = 0
    for s in (-1.0, 1.0):
        y = na_agua(s, 0.0, U_BORDA, -0.02).y
        z = s * (BEIRAL_Z + 0.03)
        x = -BEIRAL_X + rnd.uniform(0.08, 0.3)
        while x < BEIRAL_X - 0.08:
            pula = (s > 0 and VARANDA_X[0] - 0.3 < x < VARANDA_X[1] + 0.4) or \
                   (s < 0 and CANO[0] - 0.2 < x < CANO[1] + 0.2)
            if not pula:
                pingente(x, y, z + rnd.uniform(-0.01, 0.01), 0.65)
                total += 1
            # Em grupos: quase sempre perto, de vez em quando uma falha.
            x += rnd.uniform(0.07, 0.3) if rnd.random() > 0.12 else rnd.uniform(0.5, 0.9)
    # A beira do telhadinho da varanda.
    y = TELHADINHO_PAREDE - (TELHADINHO_Z - VARANDA_Z[0]) * TELHADINHO_QUEDA + 0.11   # dentro do forro
    x = VARANDA_X[0] - 0.12
    while x < VARANDA_X[1] + 0.02:
        em_cima_da_escada = ESCADA_X[0] - 0.15 < x < ESCADA_X[1] + 0.15
        pingente(x, y, TELHADINHO_Z + 0.015, 0.22 if em_cima_da_escada else 0.38)
        total += 1
        x += rnd.uniform(0.08, 0.3)
    return total


# --- A chaminé ---------------------------------------------------------------------

def seixo(centro, normal, largura, altura, saliencia):
    """Um seixo de rio na face de pé da chaminé: a base no plano da face
    (Godot "centro"), a cúpula para fora ("normal", horizontal)."""
    bm = comum.seixo(largura, altura, saliencia, rnd.randint(0, 99999))
    n = G(*normal)
    cima = Vector((0.0, 0.0, 1.0))
    # O x da peça corre na face; o y sobe; o z (para fora) vira a normal.
    comum.orientar(bm, cima.cross(n), cima, G(*centro))
    return guardar("stone", bm, rnd.uniform(0.62, 1.4), matiz=0.14)


def chamine():
    """A chaminé de pedra encostada na parede norte, em cima da lareira de
    dentro: a base larga, um degrau, e o cano que passa do beiral até acima
    da cumeeira. 23.7.1: de seixos de rio, grandes e redondos, em fiadas
    soltas sobre um miolo de argamassa (a junta funda aparece entre eles). Nas
    quinas, uma pedra redonda inteira que dobra a esquina, alternando o lado
    comprido de uma fiada para a outra (como as pedras de canto de verdade)."""
    k = [0]
    SAI = 0.03            # quanto a pedra de canto passa da face

    def canto(xc, zc, nx, nz, y0, y1, longo_em_x):
        """A pedra de canto da quina (xc, zc), com as faces para nx e nz."""
        lx, lz = (rnd.uniform(0.34, 0.44), rnd.uniform(0.2, 0.26))
        if not longo_em_x:
            lx, lz = lz, lx
        xs = sorted((xc - nx * lx, xc + nx * SAI))
        zs = sorted((zc - nz * lz, zc + nz * SAI))
        mn, mx = (xs[0], y0, zs[0]), (xs[1], y1, zs[1])
        t = [mx[i] - mn[i] for i in range(3)]
        c = [(mn[i] + mx[i]) / 2.0 for i in range(3)]
        bm = comum.pedra((t[0], t[2], t[1]), 5000 + k[0], redondeza=0.85, ondulacao=0.12, cortes=0,
                         divisoes=1, base=-0.5, chanfro=0.0)
        comum.ajustar_caixa(bm, (t[0], t[2], t[1]), G(*c))
        esconder(bm, lambda cc, n: n.x * nx < -0.5 or n.z * nz < -0.5)
        guardar("stone", bm, rnd.uniform(0.62, 1.4), matiz=0.14)
        k[0] += 1
        return lx, lz

    def fiada_na_face(a, b, y0, y1, plano, eixo, sinal):
        """Os seixos de uma fiada numa face, de "a" a "b" ao longo dela."""
        pos = a
        while pos < b - 0.12:
            larg = rnd.uniform(0.3, 0.56)
            fim = b if b - (pos + larg) < 0.2 else pos + larg
            junta = rnd.uniform(0.025, 0.045)
            alto = (y1 - y0) * rnd.uniform(0.8, 0.96)
            cy = (y0 + y1) / 2.0 + rnd.uniform(-0.025, 0.025)
            meio = (pos + fim) / 2.0 + rnd.uniform(-0.01, 0.01)
            # A base fica na face do miolo, 2 cm para dentro da quina.
            base = plano - 0.02 * sinal
            centro = (meio, cy, base) if eixo == 2 else (base, cy, meio)
            normal = (0.0, 0.0, sinal) if eixo == 2 else (sinal, 0.0, 0.0)
            seixo(centro, normal, fim - pos - junta, alto, rnd.uniform(0.07, 0.11))
            k[0] += 1
            pos = fim

    def bloco(caixa_, y0, atras_desde):
        """Uma caixa da chaminé: o miolo de argamassa, as fiadas de seixos nas
        faces norte, oeste e leste (e na de trás, acima do telhado: "atras_desde")
        e as pedras de canto nas quinas que aparecem."""
        x0, x1, z0, z1, y1 = caixa_
        # A argamassa: mais clara que as pedras (a junta funda e larga dos seixos;
        # a oclusão assada escurece o fundo entre eles, por isso o tom alto).
        caixa("stone", (x0 + 0.02, y0, z1 + 0.02), (x1 - 0.02, y1, z0), 1.7)
        y = y0
        fiada = 0
        while y < y1 - 0.06:
            alto = min(rnd.uniform(0.24, 0.36), y1 - y)
            if y1 - (y + alto) < 0.12:
                alto = y1 - y
            ya, yb = y + 0.015, y + alto - 0.015
            atras = atras_desde is not None and y >= atras_desde - 0.15
            # As quinas do norte (sempre) e as de trás (acima do telhado).
            lx0, lz0 = canto(x0, z1, -1.0, -1.0, ya, yb, fiada % 2 == 0)
            lx1, lz1 = canto(x1, z1, 1.0, -1.0, ya, yb, fiada % 2 == 1)
            fiada_na_face(x0 + lx0 + 0.02, x1 - lx1 - 0.02, ya, yb, z1, 2, -1.0)
            if atras:
                bx0, bz0 = canto(x0, z0, -1.0, 1.0, ya, yb, fiada % 2 == 1)
                bx1, bz1 = canto(x1, z0, 1.0, 1.0, ya, yb, fiada % 2 == 0)
                fiada_na_face(x0 + bx0 + 0.02, x1 - bx1 - 0.02, ya, yb, z0, 2, 1.0)
            else:
                bz0 = bz1 = -0.02     # contra a parede/o telhado: os seixos vão até lá
            fiada_na_face(z1 + lz0 + 0.02, z0 - bz0 - 0.02, ya, yb, x0, 0, -1.0)
            fiada_na_face(z1 + lz1 + 0.02, z0 - bz1 - 0.02, ya, yb, x1, 0, 1.0)
            y += alto
            fiada += 1

    bloco(BASE_CHAMINE, CHAO - 0.1, None)
    bloco(MEIO_CHAMINE, BASE_CHAMINE[4], None)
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
    bm = manta(x1 - x0 + 0.1, (zb - za) / math.cos(queda), 0.2, 777, ondas=0.3, raio=0.17)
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


def montes():
    """Os montes de neve no pé da casa: a neve que escorrega do telhado faz um
    cordão na linha do beiral (norte e sul), e o vento empilha neve contra as
    empenas (leste e oeste). Ficam fora da varanda, da escada, da pilha de
    lenha e do cepo (o caminho limpo), e param na chaminé."""
    def monte(x0, x1, z0, z1, alto):
        comp, larg = round(x1 - x0, 3), round(z1 - z0, 3)
        raio = min(comp, larg) / 2.0 * 0.98
        bm = manta(comp, larg, alto, rnd.randint(0, 99999), passo=0.5, ondas=0.45, raio=raio)
        # A beirada da manta é um quarto de círculo (de pé na ponta: parece um
        # colchão). No monte, a subida é suave: a mesma altura, com a curva
        # "smoothstep" (deitada na ponta e no alto) no lugar do círculo.
        for v in bm.verts:
            borda = min(comp / 2.0 - abs(v.co.x), larg / 2.0 - abs(v.co.y))
            t = min(max(borda, 0.0) / raio, 1.0)
            circulo = math.sqrt(max(0.0, 1.0 - (1.0 - t) ** 2))
            if v.co.z > 0.0 and circulo > 0.01:
                v.co.z = max(v.co.z * t * t * (3.0 - 2.0 * t) / circulo, 0.004)
        bm.normal_update()
        bmesh.ops.translate(bm, verts=bm.verts[:], vec=G((x0 + x1) / 2.0, CHAO - 0.03, (z0 + z1) / 2.0))
        guardar("snow", bm, 1.0)

    zn = BEIRAL_Z + 0.25              # o meio do cordão, um pouco fora do beiral
    for xa, xb in ((-BEIRAL_X + 0.05, BASE_CHAMINE[0] + 0.15), (BASE_CHAMINE[1] - 0.15, BEIRAL_X - 0.05)):
        monte(xa, xb, -zn - 0.6, -zn + 0.6, 0.36)
    monte(-BEIRAL_X + 0.05, CEPO[0] - 0.75, zn - 0.6, zn + 0.6, 0.32)
    for s in (-1.0, 1.0):
        xa, xb = sorted((s * (EIXO_X + R - 0.05), s * (BEIRAL_X - 0.04)))
        monte(xa, xb, -EIXO_Z + 0.35, EIXO_Z - 0.35, 0.3)
    return {"monte_norte_z": -zn - 0.6}


def cepo():
    """O cepo de rachar lenha, perto da pilha, com o machado cravado no topo e
    duas achas rachadas no chão. O cabo é de madeira (o veio pelo UV); a cabeça
    do machado vai na malha "chinking" (fosca, sem textura): escura, com o fio
    afiado claro (a cor dos vértices)."""
    cx, cz = CEPO
    alto, raio = 0.46, 0.25
    topo = CHAO - 0.04 + alto
    # O cepo: um toco de tronco em pé, as faces de cima e de baixo claras (o corte).
    bm = comum.tronco(alto, raio, rnd.randint(0, 99999), lados=12, passo=5.0, entorta=0.004, afina=0.96,
                      chanfro=0.025, rugas=0.12)
    comum.orientar(bm, G(0, 1, 0), None, G(cx, CHAO - 0.04 + alto / 2.0, cz))
    guardar("wood", bm, 0.62, (G(0, 1, 0), 0.95))
    # Duas achas rachadas, caídas na neve ao lado do cepo.
    for dx, dz, giro, r in ((0.42, 0.18, 0.5, 0.07), (0.3, 0.42, 2.1, 0.06)):
        d = Vector((math.cos(giro), 0.0, math.sin(giro)))
        a = Vector((cx + dx, CHAO + r * 0.7, cz + dz)) - d * 0.2
        b = a + d * 0.4
        tora(a, b, r, tom=0.6, lados=5, passo=5.0, chanfro=0.0, rugas=0.12, entorta=0.004)

    # O machado, montado no "referencial do machado": o cabo sobe no +y a
    # partir do olho (na origem), a lâmina sai para +x, a espessura é o z.
    def no_mundo(p):
        """Do referencial do machado para a Godot: a lâmina aponta quase para
        baixo (entra no topo do cepo) e o cabo sobe inclinado, virado para a
        frente-oeste (quem chega pela varanda o vê de lado)."""
        m = Matrix.Rotation(math.radians(-60.0), 3, 'Z')            # a lâmina para baixo
        m = Matrix.Rotation(math.radians(205.0), 3, 'Y') @ m        # o cabo para o sudoeste
        return m @ Vector(p)

    fio = Vector((0.17, -0.012, 0.0))      # o meio do fio, que entra 3,5 cm no cepo
    desloca = Vector((cx, topo - 0.035, cz)) - no_mundo(fio)

    def para_blender(bm):
        for v in bm.verts:
            v.co = G(*(no_mundo(v.co) + desloca))
        bm.normal_update()
        return bm

    # A cabeça: o contorno visto de lado (x, y) com a meia espessura (z) de
    # cada ponto: o olho grosso atrás, a lâmina afinando até o fio, com a
    # "barba" descendo no pé do fio.
    contorno = [(-0.05, -0.04, 0.02), (-0.052, 0.0, 0.021), (-0.05, 0.042, 0.02), (0.0, 0.04, 0.017),
                (0.04, 0.032, 0.013), (0.1, 0.045, 0.007), (0.16, 0.062, 0.002), (0.172, 0.02, 0.0015),
                (0.17, -0.04, 0.0015), (0.15, -0.082, 0.002), (0.1, -0.06, 0.007), (0.04, -0.034, 0.013),
                (0.0, -0.04, 0.017)]
    bm = bmesh.new()
    cima = [bm.verts.new((x, y, e)) for x, y, e in contorno]
    baixo = [bm.verts.new((x, y, -e)) for x, y, e in contorno]
    bm.faces.new(cima)
    bm.faces.new(list(reversed(baixo)))
    n = len(contorno)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((cima[j], cima[i], baixo[i], baixo[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    for f in bm.faces:
        f.smooth = False
    claro = [v.co.x > 0.135 for v in bm.verts]   # o fio afiado (antes de mover)
    para_blender(bm)
    ob = comum.objeto("machado", bm)
    comum.pintar(ob, lambda p, nn: (0.6, 0.6, 0.62))
    tinta = ob.data.color_attributes["tinta"]
    for i, e_claro in enumerate(claro):
        c = (0.62, 0.62, 0.64) if e_claro else (0.13, 0.12, 0.115)
        tinta.data[i].color = (*c, 1.0)
    grupos["chinking"].append(ob)

    # O cabo: um tronco fino e oval, com a curva de cabo de machado (a ponta
    # volta para a frente) e mais grosso no punho.
    comprimento = 0.74
    bm = comum.tronco(comprimento, 0.016, rnd.randint(0, 99999), lados=7, passo=0.12, entorta=0.0,
                      afina=0.9, chanfro=0.006, rugas=0.0)
    for v in bm.verts:
        t = (v.co.x + comprimento / 2.0) / comprimento     # 0 na cabeça, 1 no punho
        if t > 0.93:                                         # o punho engrossa
            v.co.y *= 1.3
            v.co.z *= 1.3
        v.co.y *= 0.72                                       # oval: mais fino dos lados
        v.co.z += -0.03 * math.sin(math.pi * t) + 0.025 * t ** 4
    bm.normal_update()
    # Do tronco (x ao longo, y, z) para o machado: x -> +y (o cabo sobe),
    # y -> z (a espessura), z -> x (a curva vai na direção da lâmina).
    m = Matrix(((0.0, 0.0, 1.0), (1.0, 0.0, 0.0), (0.0, 1.0, 0.0)))
    for v in bm.verts:
        v.co = m @ v.co + Vector((-0.022, comprimento / 2.0 - 0.07, 0.0))
    para_blender(bm)
    guardar("wood", bm, 0.95, (G(*(no_mundo((0.0, 1.0, 0.0)))), 1.1))
    return {"cepo_topo": topo}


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
    parte("cepo", cepo)
    parte("montes", montes)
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
