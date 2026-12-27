# A equipe da luz (Fase 26.11): o robô lampião, o que distingue cada um dos
# três, a escada, a caixa de ferramentas e a lâmpada.
#
#   blender --background --factory-startup --python tools/blender/gerar_robo_lampiao.py [-- pasta]
#
# Gera em assets/models/light_crew/ (ou na pasta dada):
#   robot.glb    o robô, igual para os três (75 cm)
#   hat.glb      o gorro vermelho         (pendurar em "head")
#   scarf.glb    o cachecol azul          (pendurar em "body")
#   shovel.glb   a pá de neve amarela     (pendurar em "body")
#   ladder.glb   a escada de madeira
#   toolbox.glb  a caixa de ferramentas
#   bulb.glb     a lâmpada que um deles segura
#
# Sem esqueleto: cada peça que se mexe é uma malha, com a origem no lugar da
# junta e a peça de cima como mãe. O movimento é só girar (ou deslizar) o nó na
# Godot. Os nomes e os pivôs são o contrato com components/light_crew/ e estão
# em assets/models/light_crew/README.md; o tests/check_light_crew_model.gd os
# confere.
#
# As posições aqui são da Godot (Y para cima), em metros, com o robô montado e
# parado: a FRENTE é o +Z (como o corpo do avatar), e a ESQUERDA dele, o +X.
#
# A cor de tudo vai pronta na cor dos vértices (sem o GANHO dos modelos da
# trilha): o .glb já sai certo da Godot, sem código de material.

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

sys.path.append(os.path.dirname(__file__))
import comum  # noqa: E402

G = comum.G

# --- As medidas que os outros usam ---------------------------------------------
QUADRIL = (0.082, 0.150, 0.0)
TORNOZELO = (0.082, 0.062, 0.0)
CORPO = (0.0, 0.150, 0.0)
VIDRO_BAIXO, VIDRO_ALTO = 0.200, 0.428
CORDA = (0.0, 0.312, -0.190)
PESCOCO = (0.0, 0.472, 0.0)
OLHOS_Y = 0.558
OMBRO = (0.214, 0.447, 0.0)
BRACO, ANTEBRACO = 0.130, 0.135
COTOVELO = (OMBRO[0], OMBRO[1] - BRACO, 0.0)
MAO = (OMBRO[0], COTOVELO[1] - ANTEBRACO, 0.0)

# --- As cores (lineares) ---------------------------------------------------------
CREME = (0.78, 0.70, 0.56)
FERRO = (0.050, 0.050, 0.056)
BORRACHA = (0.026, 0.026, 0.030)
LATAO = (0.74, 0.47, 0.17)
VISOR = (0.010, 0.011, 0.015)
BRASA = (1.0, 0.62, 0.24)
VERMELHO = (0.56, 0.045, 0.035)
VERMELHO_CLARO = (0.80, 0.30, 0.16)
AZUL = (0.025, 0.20, 0.50)
AZUL_CLARO = (0.42, 0.62, 0.78)
AMARELO = (1.0, 0.47, 0.02)
VERDE = (0.045, 0.17, 0.11)
CABO = (0.23, 0.115, 0.05)

# Só estes três levam o material de dentro do .glb. Os outros (enamel, iron,
# brass, wool, paint, wood, glass) viram, na importação, o <nome>_material.tres
# da pasta: a Godot não liga sozinha a cor dos vértices de um .glb.
MATERIAIS = {
    # nome: (cor, aspereza, força do brilho)
    "visor": (VISOR, 0.10, 0.0),
    "eyes": ((0.30, 0.18, 0.08), 0.40, 1.7),
    "bulb": ((1.0, 0.82, 0.55), 0.25, 1.8),
}


# --- Peças de base -----------------------------------------------------------------

def acabar(bm, graus=38.0):
    """Superfície lisa, com quina viva só onde as faces dobram de verdade."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0.0) < math.radians(graus)
    bm.normal_update()
    return bm


def mover(bm, x, y, z):
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=G(x, y, z))
    return bm


def girar(bm, eixo, graus, centro):
    """Gira em volta de um eixo da Godot ('X', 'Y' ou 'Z') que passa em "centro"."""
    direcao = {'X': G(1, 0, 0), 'Y': G(0, 1, 0), 'Z': G(0, 0, 1)}[eixo]
    bmesh.ops.rotate(bm, verts=bm.verts[:], cent=G(*centro),
                     matrix=Matrix.Rotation(math.radians(graus), 3, direcao))
    return bm


def torno(perfil, lados=40, gomos=0, fundo=0.0, graus=38.0):
    """Peça redonda em volta do eixo vertical: [(y, raio), ...]. Com "gomos", o
    raio sobe e desce em volta (as canelas do tricô)."""
    bm = comum.tubo(perfil, lados)
    if gomos:
        for v in bm.verts:
            a = math.atan2(v.co.y, v.co.x)
            k = 1.0 + fundo * math.cos(a * gomos)
            v.co.x *= k
            v.co.y *= k
    return acabar(bm, graus)


def bola(centro, raio, escala=(1, 1, 1), lados=14, aneis=8):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=lados, v_segments=aneis, radius=raio)
    bmesh.ops.scale(bm, vec=(escala[0], escala[2], escala[1]), verts=bm.verts[:])
    return acabar(mover(bm, *centro))


def curva(pontos, passos):
    """Pontos lisos passando por todos os "pontos" (Catmull-Rom)."""
    p = [Vector(q) for q in pontos]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    saida = []
    for i in range(1, len(p) - 2):
        for k in range(passos):
            t = k / passos
            saida.append(0.5 * ((2 * p[i]) + (p[i + 1] - p[i - 1]) * t
                                + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t
                                + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    saida.append(p[-2])
    return saida


def cano(pontos, raio, lados=10, passos=4, canela=0.0, graus=38.0):
    """Um cano por uma linha curva (pontos da Godot), com as pontas redondas.
    "canela": anéis em relevo, como uma mangueira."""
    linha = [G(*q) for q in (curva(pontos, passos) if len(pontos) > 2 else pontos)]
    raios = [raio * (1.0 + (canela if i % 2 else 0.0)) for i in range(len(linha))]
    # As pontas: dois anéis a mais que fecham em meia bola.
    ini = (linha[0] - linha[1]).normalized()
    fim = (linha[-1] - linha[-2]).normalized()
    linha = [linha[0] + ini * raio * 0.9, linha[0] + ini * raio * 0.55] + linha \
        + [linha[-1] + fim * raio * 0.55, linha[-1] + fim * raio * 0.9]
    raios = [raio * 0.42, raio * 0.83] + raios + [raio * 0.83, raio * 0.42]
    bm = bmesh.new()
    aneis = []
    lado = None
    for i, p in enumerate(linha):
        t = (linha[min(i + 1, len(linha) - 1)] - linha[max(i - 1, 0)]).normalized()
        if lado is None:
            base = Vector((1, 0, 0)) if abs(t.x) < 0.9 else Vector((0, 1, 0))
            lado = t.cross(base).normalized()
        lado = (lado - t * lado.dot(t)).normalized()  # sem torcer pelo caminho
        outro = t.cross(lado)
        aneis.append([bm.verts.new(p + raios[i] * (lado * math.cos(a) + outro * math.sin(a)))
                      for a in (math.tau * k / lados for k in range(lados))])
    for a, b in zip(aneis, aneis[1:]):
        for k in range(lados):
            bm.faces.new((a[k], a[(k + 1) % lados], b[(k + 1) % lados], b[k]))
    bm.faces.new(list(reversed(aneis[0])))
    bm.faces.new(aneis[-1])
    return acabar(bm, graus)


def argola(centro, raio, fio, eixo='Z', voltas=24, lados=8, achata=1.0):
    """Um anel de fio redondo, com o furo virado para o "eixo" da Godot."""
    pontos = []
    for i in range(voltas):
        a = math.tau * i / voltas
        c, s = math.cos(a) * raio, math.sin(a) * raio * achata
        x, y, z = {'Z': (c, s, 0.0), 'Y': (c, 0.0, -s), 'X': (0.0, s, c)}[eixo]
        pontos.append(G(centro[0] + x, centro[1] + y, centro[2] + z))
    return acabar(comum.cordao(pontos, fio, lados))


def bloco(tamanho, centro, raio, segmentos=3):
    """Caixa macia (tamanho e centro da Godot)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(tamanho[0], tamanho[2], tamanho[1]), verts=bm.verts[:])
    if raio > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=raio, offset_type='OFFSET', segments=segmentos,
                        profile=0.5, affect='EDGES', clamp_overlap=True)
    return acabar(mover(bm, *centro), 50.0)


# --- As peças do modelo (uma malha, um material, um pivô) ------------------------------

class Peca:
    """Junta pedaços com a cor de cada um; vira uma malha só com o pivô dado."""

    def __init__(self, nome, material, pivo=(0.0, 0.0, 0.0), mae=None):
        self.nome, self.material, self.pivo, self.mae = nome, material, pivo, mae
        self.pedacos = []
        self.ob = None
        self.igual_a = None  # a peça do outro lado, que divide a mesma malha

    def por(self, bm, cor=(1.0, 1.0, 1.0), gasto=0.18):
        """Soma um pedaço. "gasto": quanto a cor varia em manchas."""
        ob = comum.objeto("%s_%d" % (self.nome, len(self.pedacos)), bm)
        def tinta(p, n):
            m = noise.noise(p * 21.0 + Vector((3.1, 0.0, 0.0))) * 0.65 + noise.noise(p * 55.0) * 0.35
            k = 1.0 + gasto * m
            c = cor(p, n) if callable(cor) else cor
            return tuple(max(0.0, min(1.0, v * k)) for v in c)
        comum.pintar(ob, tinta)
        self.pedacos.append(ob)
        return self

    def fechar(self):
        self.ob = comum.juntar(self.pedacos, self.nome)
        # Corta em triângulos e os põe numa ordem fixa: a do Blender muda de uma
        # rodada para outra, e a sombra assada muda um tiquinho junto. Assim o
        # script dá sempre o mesmo arquivo.
        bm = bmesh.new()
        bm.from_mesh(self.ob.data)
        bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method='BEAUTY', ngon_method='BEAUTY')
        n = len(bm.verts)
        def lugar(f):
            a, b, c = sorted(v.index for v in f.verts)
            return (a * n + b) * n + c
        bm.faces.sort(key=lugar)
        bm.to_mesh(self.ob.data)
        bm.free()


    def espelho(self, nome, mae):
        """A mesma peça do outro lado do corpo: outro nó, a mesma malha (as
        peças dos lados são simétricas), e o arquivo não a guarda duas vezes."""
        outra = Peca(nome, self.material, (-self.pivo[0], self.pivo[1], self.pivo[2]), mae)
        outra.igual_a = self
        return outra


def assar(grupos, forca=0.75, distancia=0.045):
    """Os cantos escuros, um grupo rígido de cada vez: o que se mexe não deixa
    sombra pintada no vizinho (uma perna que sai do corpo sairia preta)."""
    todas = [p for grupo in grupos for p in grupo]
    for grupo in grupos:
        for p in todas:
            p.ob.hide_render = p not in grupo
        comum.assar_oclusao([p.ob for p in grupo], forca=forca, distancia=distancia)
    for p in todas:
        p.ob.hide_render = False
        # O comum divide a cor por GANHO (as pedras passam de 1). Aqui nada
        # passa de 1: devolve a cor cheia, e a Godot usa o .glb como ele vem.
        for item in p.ob.data.color_attributes["Color"].data:
            item.color = tuple(min(1.0, c * comum.GANHO) for c in item.color[:3]) + (1.0,)


def material(nome):
    cor, aspereza, brilho = MATERIAIS.get(nome, ((1.0, 1.0, 1.0), 0.8, 0.0))
    mat = comum.material_simples(nome, cor, aspereza)
    mat.use_backface_culling = True  # desenha só o lado de fora
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    if brilho > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*BRASA, 1.0)
        bsdf.inputs["Emission Strength"].default_value = brilho
    return mat


def gravar(pecas, arquivo, pasta, origem=(0.0, 0.0, 0.0)):
    """Põe a origem de cada malha no pivô, liga mãe e filha e exporta.
    "origem": o ponto do robô que vira o zero do arquivo (a junta onde o gorro,
    o cachecol e a pá se penduram: a Godot só os põe como filhos dela)."""
    mats = {}
    for p in pecas:
        if p.igual_a is not None:
            p.ob = bpy.data.objects.new(p.nome, p.igual_a.ob.data)
            bpy.context.scene.collection.objects.link(p.ob)
            continue
        if p.material not in mats:
            mats[p.material] = material(p.material)
        p.ob.data.materials.clear()
        p.ob.data.materials.append(mats[p.material])
        p.ob.data.transform(Matrix.Translation(-G(*p.pivo)))
    for p in pecas:
        base = G(*origem)
        if p.mae is not None:
            p.ob.parent = p.mae.ob
            base = G(*p.mae.pivo)
        p.ob.location = G(*p.pivo) - base
    bpy.context.view_layer.update()
    comum.exportar([p.ob for p in pecas], os.path.join(pasta, arquivo + ".glb"))


# --- O robô --------------------------------------------------------------------------

def raio_cabeca(y):
    """A cabeça é uma bola achatada em cima e embaixo; o visor e os olhos seguem
    esta mesma curva."""
    t = min(1.0, abs((y - 0.555) / 0.095))
    return 0.168 * (1.0 - t ** 2.6) ** (1.0 / 2.6)


def na_cabeca(angulo, y, fora):
    r = raio_cabeca(y) + fora
    return (math.sin(angulo) * r, y, math.cos(angulo) * r)


def oval(a, meia_l, meia_a, quadrado):
    c, s = math.cos(a), math.sin(a)
    e = 2.0 / quadrado
    return (math.copysign(abs(c) ** e, c) * meia_l, math.copysign(abs(s) ** e, s) * meia_a)


def remendo(angulo, y, meia_l, meia_a, quadrado, borda, meio, aneis=5, lados=28):
    """Um oval assentado na curva da cabeça (o visor, um olho): "meia_l" em
    radianos, "meia_a" em metros; sai "borda" na beira e "meio" no centro."""
    bm = bmesh.new()
    centro = bm.verts.new(G(*na_cabeca(angulo, y, meio)))
    antes = None
    for i in range(1, aneis + 2):
        saia = i == aneis + 1
        s = 1.0 if saia else i / aneis
        fora = borda - 0.006 if saia else borda + (meio - borda) * (1.0 - s ** 3)
        anel = []
        for k in range(lados):
            dl, da = oval(math.tau * k / lados, meia_l * s, meia_a * s, quadrado)
            anel.append(bm.verts.new(G(*na_cabeca(angulo + dl, y + da, fora))))
        for k in range(lados):
            k2 = (k + 1) % lados
            if antes is None:
                bm.faces.new((centro, anel[k], anel[k2]))
            else:
                bm.faces.new((antes[k], anel[k], anel[k2], antes[k2]))
        antes = anel
    for f in bm.faces:
        f.smooth = True
    bm.normal_update()
    # A frente tem de olhar para fora (a peça é aberta por trás).
    fora = G(math.sin(angulo), 0.0, math.cos(angulo))
    if sum(f.normal.dot(fora) for f in bm.faces) < 0.0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.normal_update()
    return bm


def vidro_da_barriga():
    """O globo do lampião. O UV diz a altura: na Godot, UV.y = 0 embaixo e 1 em
    cima (em linha reta com a altura), e UV.x dá a volta."""
    lados, aneis = 36, 10
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("altura")
    grade = []
    for i in range(aneis + 1):
        h = i / aneis
        y = VIDRO_BAIXO + (VIDRO_ALTO - VIDRO_BAIXO) * h
        r = 0.138 + 0.020 * math.sin(math.pi * h) ** 0.8
        # A emenda do UV fica nas costas (-Z).
        grade.append([bm.verts.new(G(-math.sin(math.tau * k / lados) * r, y,
                                     -math.cos(math.tau * k / lados) * r)) for k in range(lados)])
    for i in range(aneis):
        for k in range(lados):
            k2 = (k + 1) % lados
            f = bm.faces.new((grade[i][k], grade[i][k2], grade[i + 1][k2], grade[i + 1][k]))
            f.smooth = True
            for canto, (u, h) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                # O glTF guarda o V de cabeça para baixo: 1 - h aqui é h na Godot.
                canto[uv].uv = (u / lados, 1.0 - h / aneis)
    bm.normal_update()
    if sum(f.normal.dot(Vector((f.calc_center_median().x, f.calc_center_median().y, 0.0))) for f in bm.faces) < 0.0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.normal_update()
    return bm


def creme(p, n):
    """O esmalte: encardido embaixo e perto do capuz, limpo no meio."""
    y = p.z
    sujo = max(0.0, (0.515 - y) / 0.05) * 0.30 + max(0.0, (y - 0.606) / 0.03) * 0.25
    return tuple(c * (1.0 - min(0.5, sujo)) for c in CREME)


def latao_do_capuz(p, n):
    """A fuligem em volta da chaminé e a beirada polida pelo uso."""
    y = p.z
    k = 1.0 - 0.40 * max(0.0, min(1.0, (y - 0.655) / 0.045)) if y < 0.712 else 0.9
    return tuple(c * k for c in LATAO)


def robo(pasta):
    comum.iniciar()
    corpo = Peca("body", "iron", CORPO)
    metais = Peca("body_brass", "brass", CORPO, corpo)
    barriga = Peca("belly", "glass", (0.0, VIDRO_BAIXO, 0.0), corpo)
    corda = Peca("key", "brass", CORDA, corpo)
    cabeca = Peca("head", "enamel", PESCOCO, corpo)
    visor = Peca("visor", "visor", PESCOCO, cabeca)
    capuz = Peca("hood", "brass", PESCOCO, cabeca)
    # O pivô dos olhos está no eixo da cabeça, na altura deles: girar em Y
    # desliza o olhar pela curva do visor, e encolher em Y é piscar.
    olhos = Peca("eyes", "eyes", (0.0, OLHOS_Y, 0.0), cabeca)

    # O corpo: as duas rodas de ferro, as quatro hastes, a espinha das costas.
    corpo.por(torno([(0.128, 0.060), (0.130, 0.100), (0.148, 0.128), (0.150, 0.160), (0.155, 0.176),
                     (0.166, 0.187), (0.182, 0.187), (0.193, 0.178), (0.198, 0.164), (0.200, 0.130)], 32), FERRO)
    corpo.por(torno([(0.424, 0.130), (0.426, 0.164), (0.431, 0.177), (0.440, 0.186), (0.452, 0.186),
                     (0.463, 0.176), (0.469, 0.158), (0.471, 0.100)], 32), FERRO)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        s, c = math.sin(a), math.cos(a)
        corpo.por(cano([(s * r, y, c * r) for y, r in ((0.190, 0.166), (0.250, 0.176), (0.314, 0.179),
                                                       (0.378, 0.176), (0.436, 0.166))], 0.0085, 7, 1), FERRO)
    corpo.por(bloco((0.052, 0.250, 0.016), (0.0, 0.314, -0.172), 0.005, 2), FERRO)
    for s in (-1, 1):
        corpo.por(cano([(s * 0.176, 0.447, 0.0), (s * 0.196, 0.447, 0.0)], 0.0135, 10), FERRO)
    # Os latões do corpo: os aros do vidro, os rebites e a boca da corda.
    metais.por(torno([(0.197, 0.142), (0.197, 0.150), (0.206, 0.152), (0.212, 0.148), (0.212, 0.142)], 26), LATAO)
    metais.por(torno([(0.416, 0.142), (0.416, 0.148), (0.422, 0.152), (0.430, 0.150), (0.430, 0.142)], 26), LATAO)
    metais.por(torno([(0.468, 0.120), (0.470, 0.128), (0.478, 0.126), (0.484, 0.112), (0.484, 0.090)], 24), LATAO)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        metais.por(bola((math.sin(a) * 0.186, 0.174, math.cos(a) * 0.186), 0.0085, lados=7, aneis=4), LATAO)
    metais.por(girar(mover(torno([(0.0, 0.020), (0.010, 0.020), (0.014, 0.015), (0.014, 0.008)], 18),
                           CORDA[0], CORDA[1], -0.178), 'X', -90, (0.0, CORDA[1], -0.178)), LATAO)
    # A corda das costas, como a de um brinquedo antigo. Gira em volta do Z.
    corda.por(cano([(0.0, CORDA[1], -0.182), (0.0, CORDA[1], -0.226)], 0.0065, 10), LATAO)
    for s in (-1, 1):
        corda.por(argola((s * 0.030, CORDA[1], -0.234), 0.023, 0.0072, 'Z', 14, 6, 0.82), LATAO)
    corda.por(bola((0.0, CORDA[1], -0.234), 0.012, (1, 1, 0.8), 10, 6), LATAO)
    barriga.por(vidro_da_barriga())

    # A cabeça, o visor com o aro de latão e os olhos.
    ys = [0.472, 0.478, 0.488, 0.502, 0.520, 0.540, 0.560, 0.580, 0.598, 0.612, 0.624, 0.634]
    cabeca.por(torno([(y, raio_cabeca(y)) for y in ys], 40), creme, 0.10)
    visor.por(remendo(0.0, 0.556, 0.80, 0.047, 2.7, 0.0025, 0.0060, 4, 36))
    aro = []
    for k in range(36):
        dl, da = oval(math.tau * k / 36, 0.825, 0.0500, 2.7)
        aro.append(G(*na_cabeca(dl, 0.556 + da, 0.0015)))
    capuz.por(acabar(comum.cordao(aro, 0.0060, 5)), LATAO)
    for s in (-1, 1):
        olhos.por(remendo(s * 0.285, OLHOS_Y, 0.135, 0.032, 2.3, 0.0062, 0.0098, 3, 20))
    # O capuz de lampião: a aba, o cone, a chaminezinha com tampa e a argola.
    capuz.por(torno([(0.626, 0.110), (0.620, 0.143), (0.622, 0.150), (0.628, 0.149), (0.637, 0.133),
                     (0.650, 0.106), (0.664, 0.080), (0.678, 0.058), (0.688, 0.047), (0.692, 0.038),
                     (0.702, 0.037)], 32, graus=50), latao_do_capuz)
    capuz.por(torno([(0.700, 0.030), (0.701, 0.049), (0.705, 0.052), (0.711, 0.046), (0.717, 0.028),
                     (0.719, 0.010)], 22), latao_do_capuz)
    capuz.por(argola((0.0, 0.7285, 0.0), 0.0175, 0.0048, 'Z', 18, 6), LATAO)

    grupos = [[corpo, metais], [cabeca, visor, capuz, olhos], [corda]]
    pecas = [corpo, metais, barriga, cabeca, visor, capuz, olhos, corda]
    # O braço e a perna da ESQUERDA (o +X); os da direita dividem a malha deles.
    braco = Peca("arm_left", "iron", OMBRO, corpo)
    ante = Peca("forearm_left", "iron", COTOVELO, braco)
    mao = Peca("hand_left", "brass", MAO, ante)
    perna = Peca("leg_left", "brass", QUADRIL)
    pe = Peca("foot_left", "iron", TORNOZELO, perna)

    def em(p, dx=0.0, dy=0.0, dz=0.0):
        return (p[0] + dx, p[1] + dy, p[2] + dz)
    # Em repouso o braço cai reto (-Y): girar o ombro e o cotovelo é a conta
    # mais simples. Os anéis são de mangueira, para dobrar sem emenda feia.
    braco.por(bola(OMBRO, 0.0225, lados=12, aneis=7), FERRO)
    braco.por(cano([em(OMBRO, dy=-0.012 - k * 0.0105) for k in range(11)], 0.0132, 8, 1, 0.14, 80), FERRO)
    ante.por(bola(COTOVELO, 0.0185, lados=12, aneis=6), FERRO)
    ante.por(cano([em(COTOVELO, dy=-0.008 - k * 0.0098) for k in range(9)], 0.0124, 8, 1, 0.14, 80), FERRO)
    # A mão: o punho, a palma, dois dedos por trás e o polegar na frente,
    # fechados em volta do pivô. O que ela segura passa ali, ao longo do X.
    mao.por(mover(torno([(0.036, 0.012), (0.037, 0.0185), (0.044, 0.0195), (0.050, 0.0175), (0.051, 0.011)], 14),
                  *MAO), LATAO)
    mao.por(bola(em(MAO, dy=0.027), 0.0205, (1.08, 0.80, 1.0), 12, 7), LATAO)

    def dedo(dx, de, ate, raio):
        angulos = [math.radians(de + (ate - de) * k / 7) for k in range(8)]
        return cano([em(MAO, dx, math.sin(a) * 0.0205, math.cos(a) * 0.0205) for a in angulos], raio, 6, 1)
    for dx in (-0.0105, 0.0105):
        mao.por(dedo(dx, 118, 262, 0.0082), LATAO)
    mao.por(dedo(0.0, 62, -48, 0.0088), LATAO)
    # A perna é um pistão: 5 cm a mais ficam escondidos dentro do corpo.
    perna.por(mover(torno([(0.056, 0.020), (0.060, 0.0215), (0.198, 0.0215), (0.200, 0.019)], 16),
                    QUADRIL[0], 0.0, 0.0), LATAO)
    # A bota: a sola, o peito do pé com a ponta redonda e o cano.
    sola = torno([(0.0, 0.93), (0.003, 1.0), (0.013, 1.0), (0.016, 0.94)], 24)
    for v in sola.verts:  # de roda para o contorno do pé
        dx, dz = oval(math.atan2(v.co.y, v.co.x), 0.054, 0.082, 3.0)
        k = math.hypot(v.co.x, v.co.y)
        v.co.x, v.co.y = TORNOZELO[0] + dx * k, dz * k - 0.020
    pe.por(acabar(sola), BORRACHA, 0.1)
    bota = bloco((0.106, 0.070, 0.160), (TORNOZELO[0], 0.043, 0.020), 0.033, 3)
    for v in bota.verts:  # o bico mais alto que o calcanhar, e mais largo
        frente = max(0.0, min(1.0, (-v.co.y + 0.04) / 0.14))
        v.co.z = 0.010 + (v.co.z - 0.010) * (0.84 + 0.30 * math.sin(frente * math.pi * 0.62))
        v.co.x = TORNOZELO[0] + (v.co.x - TORNOZELO[0]) * (0.90 + 0.12 * frente)
    pe.por(acabar(bota, 50), FERRO)
    pe.por(mover(torno([(0.052, 0.028), (0.056, 0.034), (0.070, 0.036), (0.078, 0.033), (0.079, 0.024)], 18),
                 TORNOZELO[0], 0.0, 0.0), FERRO)
    lado = [braco, ante, mao, perna, pe]
    pecas += lado
    grupos += [[p] for p in lado]
    for p in pecas:
        p.fechar()
    barriga.ob.data.color_attributes.remove(barriga.ob.data.color_attributes["tinta"])
    assar(grupos)
    braco_d = braco.espelho("arm_right", corpo)
    ante_d = ante.espelho("forearm_right", braco_d)
    perna_d = perna.espelho("leg_right", None)
    pecas += [braco_d, ante_d, mao.espelho("hand_right", ante_d), perna_d, pe.espelho("foot_right", perna_d)]
    gravar(pecas, "robot", pasta)


# --- O que distingue cada um -------------------------------------------------------------

def gorro(pasta):
    """O gorro de lã, alto e com pompom, enfiado por cima do capuz."""
    comum.iniciar()
    gorro_ = Peca("hat", "wool", PESCOCO)
    gomos, lados = 26, 78
    dobra = torno([(0.618, 0.146), (0.606, 0.160), (0.605, 0.172), (0.611, 0.182), (0.624, 0.187),
                   (0.639, 0.184), (0.648, 0.173), (0.650, 0.158)], lados, gomos, 0.018, 70)
    copa = torno([(0.640, 0.164), (0.662, 0.165), (0.688, 0.160), (0.714, 0.147), (0.738, 0.126),
                  (0.758, 0.098), (0.772, 0.066), (0.780, 0.034), (0.782, 0.010)], lados, gomos, 0.022, 70)
    pompom = bola((0.0, 0.800, 0.0), 0.036, lados=16, aneis=10)
    for v in pompom.verts:  # fofo, e não uma bola de bilhar
        n = (v.co - G(0.0, 0.800, 0.0)).normalized()
        v.co += n * 0.007 * noise.noise(v.co * 95.0)
    gorro_.por(acabar(pompom, 80), VERMELHO_CLARO, 0.35)
    # Caído para um lado, como gorro usado.
    for v in copa.verts:
        v.co.x += 0.5 * max(0.0, v.co.z - 0.69) ** 1.5
    gorro_.pedacos[0].data.transform(Matrix.Translation(G(0.5 * 0.092 ** 1.5, 0.0, 0.0)))
    gorro_.por(dobra, VERMELHO_CLARO, 0.22)
    gorro_.por(copa, VERMELHO, 0.22)
    gorro_.fechar()
    assar([[gorro_]], 0.8, 0.03)
    gravar([gorro_], "hat", pasta, PESCOCO)


def fita(a, b, largura, grossura, cor, peca, normal):
    """Um pedaço da ponta do cachecol, de "a" até "b", virado para "normal"."""
    a, b = Vector(a), Vector(b)
    eixo = (b - a).normalized()
    n = Vector(normal).normalized()
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(largura, (b - a).length, grossura), verts=bm.verts[:])
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=grossura * 0.42, offset_type='OFFSET', segments=2,
                    profile=0.5, affect='EDGES', clamp_overlap=True)
    x = eixo.cross(n).normalized()
    m = Matrix((G(*x), G(*eixo), G(*n))).transposed().to_4x4()
    m.translation = G(*((a + b) / 2))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts[:])
    peca.por(acabar(bm, 60), cor, 0.22)


def cachecol(pasta):
    """Duas voltas no pescoço e uma ponta solta, que balança pelo nó."""
    comum.iniciar()
    angulo = math.radians(46.0)  # na frente da haste, sem tapar o meio da barriga
    no = (math.sin(angulo) * 0.186, 0.478, math.cos(angulo) * 0.186)
    volta = Peca("scarf", "wool", CORPO)
    ponta = Peca("scarf_tail", "wool", no, volta)
    for raio, y, fio, onda, cor in ((0.158, 0.482, 0.030, 0.006, AZUL), (0.150, 0.503, 0.023, 0.004, AZUL)):
        pontos = []
        for k in range(44):
            a = math.tau * k / 44
            pontos.append(G(math.sin(a) * raio, y + onda * math.sin(a * 2.0 + raio * 40.0) - 0.012 * math.cos(a),
                            math.cos(a) * raio))
        bm = comum.cordao(pontos, fio, 14)
        # As canelas do tricô, ao longo da volta.
        for i, v in enumerate(bm.verts):
            meio = pontos[i // 14]
            v.co = meio + (v.co - meio) * (1.0 if i % 2 else 0.90)
        volta.por(acabar(bm, 80), cor, 0.22)
    volta.por(bola((no[0], no[1] + 0.004, no[2]), 0.034, (1.0, 0.95, 0.85), 14, 8), AZUL, 0.22)
    fora = (math.sin(angulo), 0.0, math.cos(angulo))
    def desce(y, r):
        return (fora[0] * r, y, fora[2] * r)
    alturas = [(0.470, 0.200), (0.420, 0.206), (0.372, 0.205), (0.348, 0.204), (0.324, 0.204), (0.300, 0.205), (0.276, 0.207)]
    cores = [AZUL, AZUL, AZUL_CLARO, AZUL, AZUL_CLARO, AZUL]
    for (a, b, cor) in zip(alturas, alturas[1:], cores):
        fita(desce(a[0] + 0.002, a[1]), desce(b[0] - 0.002, b[1]), 0.074, 0.017, cor, ponta, fora)
    lado = (math.cos(angulo), 0.0, -math.sin(angulo))
    for k in range(5):  # a franja
        d = (k - 2) * 0.0145
        a, b = desce(0.280, 0.207), desce(0.248 - 0.004 * (k % 2), 0.208)
        fita((a[0] + lado[0] * d, a[1], a[2] + lado[2] * d), (b[0] + lado[0] * d, b[1], b[2] + lado[2] * d),
             0.010, 0.010, AZUL_CLARO, ponta, fora)
    for p in (volta, ponta):
        p.fechar()
    assar([[volta], [ponta]], 0.8, 0.03)
    gravar([volta, ponta], "scarf", pasta, CORPO)


def pa(pasta):
    """A pá de neve nas costas, com a lâmina para cima, atrás do ombro direito."""
    comum.iniciar()
    presilha = (-0.128, 0.400, -0.208)
    peca = Peca("shovel", "paint", presilha)
    # Montada de pé, no meio; depois inclina e vai para o lugar.
    pedacos = [(cano([(0, -0.215, 0), (0, 0.170, 0)], 0.0105, 10), CABO),
               (cano([(-0.036, -0.262, 0), (-0.030, -0.232, 0), (0.0, -0.214, 0), (0.030, -0.232, 0),
                      (0.036, -0.262, 0)], 0.0085, 8, 3), FERRO),
               (cano([(-0.037, -0.264, 0), (0.037, -0.264, 0)], 0.0095, 10), CABO),
               (cano([(0, 0.150, 0), (0, 0.205, 0.004)], 0.0145, 10), FERRO),
               (bloco((0.040, 0.034, 0.036), (0, 0, 0.006), 0.006, 2), FERRO)]
    # A lâmina: uma chapa curva, com a boca reta e os cantos de baixo redondos.
    bm = bmesh.new()
    nx, ny = 12, 9
    camadas = []
    for espessura in (0.0, -0.006):
        grade = []
        for j in range(ny + 1):
            t = j / ny
            meia = 0.092 * min(1.0, (0.45 + 0.55 * math.sin(min(1.0, t / 0.34) * math.pi / 2)))
            linha = []
            for i in range(nx + 1):
                u = i / nx * 2 - 1
                z = 0.030 * u * u + 0.020 * (t - 0.4) ** 2 + espessura
                linha.append(bm.verts.new(G(u * meia, 0.180 + 0.205 * t, z)))
            grade.append(linha)
        camadas.append(grade)
    a, b = camadas
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((a[j][i], a[j][i + 1], a[j + 1][i + 1], a[j + 1][i]))
            bm.faces.new((b[j][i], b[j + 1][i], b[j + 1][i + 1], b[j][i + 1]))
    beira = [(j, 0) for j in range(ny + 1)] + [(ny, i) for i in range(1, nx + 1)] \
        + [(j, nx) for j in range(ny - 1, -1, -1)] + [(0, i) for i in range(nx - 1, 0, -1)]
    for (j, i), (j2, i2) in zip(beira, beira[1:] + beira[:1]):
        bm.faces.new((a[j][i], a[j2][i2], b[j2][i2], b[j][i]))
    def amarelo(p, n):  # a boca gasta até o metal
        return (0.42, 0.42, 0.44) if p.z > 0.376 else AMARELO
    ob_lamina = acabar(bm, 45)
    peca.por(ob_lamina, amarelo, 0.14)
    for bm2, cor in pedacos:
        peca.por(bm2, cor)
    m = Matrix.Translation(G(*presilha)) @ Matrix.Rotation(math.radians(11.0), 4, G(0, 0, 1))
    for ob in peca.pedacos:
        ob.data.transform(m)
    peca.fechar()
    assar([[peca]], 0.7, 0.04)
    gravar([peca], "shovel", pasta, CORPO)


# --- As ferramentas -----------------------------------------------------------------------

DEGRAU, DEGRAUS, ESCADA_ALTA = 0.16, 12, 2.10


def escada(pasta):
    """Em pé, com a origem no chão, entre os dois montantes: girar em X a
    encosta na parede. Doze degraus, de 16 em 16 cm."""
    comum.iniciar()
    pau = Peca("wood", "wood")
    ferragem = Peca("iron", "iron")
    def tom(k):
        return tuple(c * (0.86 + 0.14 * ((k * 7) % 5) / 4) for c in (0.92, 0.86, 0.80))
    for i, s in enumerate((-1, 1)):
        pau.por(comum.tabua_entre(G(s * 0.206, 0.012, 0), G(s * 0.196, ESCADA_ALTA, 0), 0.050, 0.028, 31 + i,
                                  lado=G(0, 0, 1), chanfro=0.005, torto=0.003), tom(i), 0.12)
        ferragem.por(bloco((0.040, 0.050, 0.060), (s * 0.206, 0.025, 0), 0.006, 2), FERRO)
        ferragem.por(bloco((0.036, 0.030, 0.058), (s * 0.196, ESCADA_ALTA - 0.012, 0), 0.006, 2), FERRO)
    for k in range(DEGRAUS):
        y = DEGRAU * (k + 1)
        meia = 0.206 - 0.010 * y / ESCADA_ALTA
        bm = comum.cilindro(0.0125, 0.0125, meia * 2.0 - 0.020, 10)
        ga, gb = bm.loops.layers.uv.new("gA"), bm.loops.layers.uv.new("gB")
        for f in bm.faces:
            for canto in f.loops:
                p = canto.vert.co
                canto[ga].uv = (p.z + k * 0.37, math.atan2(p.y, p.x) * 0.0125)
                canto[gb].uv = (0.0, 0.0)
        bmesh.ops.rotate(bm, verts=bm.verts[:], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'Y'))
        pau.por(mover(bm, 0, y, 0), tom(k + 2), 0.12)
        for s in (-1, 1):  # a cabeça do parafuso, do lado de fora
            ferragem.por(bola((s * (meia + 0.0145), y, 0), 0.0085, (0.6, 1, 1), 8, 4), FERRO)
    pau.fechar()
    ferragem.fechar()
    assar([[pau, ferragem]], 0.7, 0.05)
    gravar([pau, ferragem], "ladder", pasta)


def caixa_de_ferramentas(pasta):
    """Aberta em cima de verdade: a tampa gira na dobradiça de trás."""
    comum.iniciar()
    larg, fundo, alto, chapa = 0.38, 0.19, 0.150, 0.010
    dobradica = (0.0, alto, -fundo / 2)
    alca_y = alto + 0.036
    caixa = Peca("box", "paint")
    metais = Peca("box_brass", "brass", mae=caixa)
    ferros = Peca("tools", "iron", mae=caixa)
    chave = Peca("wrench", "iron", (0.055, 0.112, 0.030), caixa)
    tampa = Peca("lid", "paint", dobradica, caixa)
    fecho = Peca("lid_brass", "brass", dobradica, tampa)
    alca = Peca("handle", "iron", (0.0, alca_y, 0.0), tampa)
    def verde(p, n):  # a tinta gasta embaixo
        k = 0.72 + 0.28 * min(1.0, p.z / 0.05)
        return tuple(c * k for c in VERDE)
    caixa.por(bloco((larg, chapa, fundo), (0, 0.012, 0), 0.003, 1), verde)
    for s in (-1, 1):
        caixa.por(bloco((larg, alto - 0.008, chapa), (0, 0.004 + alto / 2, s * (fundo - chapa) / 2), 0.003, 1), verde)
        caixa.por(bloco((chapa, alto - 0.008, fundo - chapa), (s * (larg - chapa) / 2, 0.004 + alto / 2, 0), 0.003, 1), verde)
        for z in (-1, 1):  # as cantoneiras, que são também os pés
            metais.por(bloco((0.034, 0.040, 0.034), (s * (larg / 2 - 0.0135), 0.020, z * (fundo / 2 - 0.0135)), 0.006, 2), LATAO)
        metais.por(cano([(s * 0.12 - 0.022, alto, -fundo / 2 - 0.004), (s * 0.12 + 0.022, alto, -fundo / 2 - 0.004)], 0.007, 10), LATAO)
    metais.por(bloco((0.044, 0.030, 0.008), (0, alto - 0.032, fundo / 2 + 0.002), 0.003, 2), LATAO)
    # Lá dentro: a bandeja, um martelo, duas chaves de fenda e a chave inglesa.
    ferros.por(bloco((larg - 0.026, 0.006, fundo - 0.026), (0, 0.078, 0), 0.0, 1), FERRO)
    ferros.por(cano([(-0.150, 0.094, -0.045), (0.040, 0.094, -0.052)], 0.009, 8), CABO)
    ferros.por(bloco((0.030, 0.026, 0.082), (0.052, 0.096, -0.050), 0.007, 2), (0.30, 0.30, 0.32))
    for k, cor in enumerate((VERMELHO, AMARELO)):
        x, z = -0.105 + k * 0.012, 0.004 + k * 0.034
        ferros.por(cano([(x - 0.050, 0.094, z), (x + 0.012, 0.094, z)], 0.0115, 8), cor)
        ferros.por(cano([(x + 0.012, 0.094, z), (x + 0.100, 0.094, z)], 0.0038, 6), (0.42, 0.42, 0.44))
    # A chave inglesa solta: o pivô no meio do cabo, ao longo do X.
    cx, cy, cz = chave.pivo
    aco = (0.40, 0.40, 0.43)
    chave.por(bloco((0.130, 0.010, 0.019), (cx, cy, cz), 0.004, 2), aco)
    for s, r in ((-1, 0.015), (1, 0.019)):
        cabeca = []
        for k in range(9):  # um "C" aberto para fora
            a = math.radians(48 + 264 * k / 8)
            cabeca.append((cx + s * (0.076 + math.cos(a) * r), cy, cz + math.sin(a) * r))
        chave.por(cano(cabeca, 0.0068, 8, 1), aco)
    # A tampa abaulada, oca por baixo.
    bm = bmesh.new()
    n = 12
    def arco(meia_z, sobe, y0):
        return [(math.cos(math.pi * i / n) * meia_z, y0 + math.sin(math.pi * i / n) ** 0.75 * sobe) for i in range(n + 1)]
    fora, dentro = arco(fundo / 2, 0.036, alto), arco(fundo / 2 - chapa, 0.036 - 0.007, alto)
    linhas = [[bm.verts.new(G(x, y, z)) for z, y in perfil]
              for x, perfil in ((-larg / 2, fora), (larg / 2, fora), (larg / 2 - chapa, dentro), (-larg / 2 + chapa, dentro))]
    for de, para in ((0, 1), (2, 3)):  # o lado de fora e o de dentro
        for i in range(n):
            bm.faces.new((linhas[de][i], linhas[para][i], linhas[para][i + 1], linhas[de][i + 1]))
    for linha in linhas:  # as testas, por fora e por dentro
        bm.faces.new(linha)
    # A borda de baixo, em volta.
    for i in (0, n):
        bm.faces.new((linhas[0][i], linhas[1][i], linhas[2][i], linhas[3][i]))
    for a, b in ((1, 2), (3, 0)):
        bm.faces.new((linhas[a][0], linhas[b][0], linhas[b][n], linhas[a][n]))
    tampa.por(acabar(bm, 35), VERDE)
    fecho.por(bloco((0.030, 0.046, 0.009), (0, alto - 0.004, fundo / 2 + 0.008), 0.003, 2), LATAO)
    for s in (-1, 1):
        fecho.por(bola((s * 0.062, alca_y, 0), 0.0135, (0.9, 0.8, 1), 12, 6), LATAO)
    alca.por(cano([(-0.062, alca_y, 0), (-0.060, alca_y + 0.030, 0), (-0.040, alca_y + 0.044, 0), (0.040, alca_y + 0.044, 0),
                   (0.060, alca_y + 0.030, 0), (0.062, alca_y, 0)], 0.0078, 10, 3), FERRO)
    pecas = [caixa, metais, ferros, chave, tampa, fecho, alca]
    for p in pecas:
        p.fechar()
    assar([[caixa, metais, ferros], [chave], [tampa, fecho], [alca]], 0.75, 0.05)
    gravar(pecas, "toolbox", pasta)


def lampada(pasta):
    """A lâmpada nova da casa. A origem é o meio da rosca, onde a mão segura."""
    comum.iniciar()
    rosca = Peca("brass", "brass")
    vidro = Peca("bulb", "bulb")
    perfil = [(-0.024, 0.005), (-0.022, 0.009), (-0.017, 0.0125)]
    for k in range(5):
        perfil += [(-0.014 + k * 0.0075, 0.0150), (-0.0105 + k * 0.0075, 0.0130)]
    perfil += [(0.026, 0.0165), (0.030, 0.0165), (0.031, 0.012)]
    rosca.por(torno(perfil, 20, graus=60), LATAO)
    vidro.por(torno([(0.026, 0.013), (0.034, 0.0155), (0.046, 0.024), (0.060, 0.036), (0.075, 0.043), (0.090, 0.044),
                     (0.104, 0.038), (0.114, 0.025), (0.119, 0.008)], 26, graus=80))
    for p in (rosca, vidro):
        p.fechar()
    assar([[rosca], [vidro]], 0.5, 0.02)
    gravar([rosca, vidro], "bulb", pasta)


def main():
    args = comum.argumentos()
    pasta = os.path.abspath(args[0]) if args else os.path.join(comum.PASTA_GRUPOS, "light_crew")
    os.makedirs(pasta, exist_ok=True)
    for gerar in (robo, gorro, cachecol, pa, escada, caixa_de_ferramentas, lampada):
        gerar(pasta)


main()
