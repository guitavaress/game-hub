# As peças do CENTRO que o kit da vila não tem (Fase 28.2): a arcada, os cinco
# arcos e o portão deles, a fonte, o banco, o lampião, o toldo, a mesa e a cadeira
# do café, a floreira e a boca do metrô.
#
#   blender --background --factory-startup --python tools/blender/gerar_centro.py
#   ... -- arch_vila fountain          (só estas)
#   ... -- --saida C:/temp/x bench     (noutra pasta, para comparar)
#
# Sai um .glb por peça em assets/models/center/. Dentro dele há UM nó com o nome da
# peça e uma superfície por material, com o nome do material ("stone", "iron"...):
# assim ela entra num lote (MultiMesh) com um nó só. O vidro que acende vai num nó à
# parte, "<peça>_glass", como no kit da vila. Quem põe os materiais é o CenterKit.
#
# O referencial é o do kit: a origem no chão, no meio da peça, e o +Z da Godot para
# a frente (nos arcos, a frente é o lado do centro). Aqui, no Blender, a frente é o -y.
#
# O UV sai na medida das paredes do kit (KIT_UV voltas por metro): a mesma textura fica
# do mesmo tamanho nas duas origens. A cor do vértice leva o tom de cada pedra e os
# cantos escuros; o ALFA dela diz quanto o tom da cópia pinta (a lona, a flor, a placa).

import math
import os
import random
import re
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

sys.path.append(os.path.dirname(__file__))
import comum  # noqa: E402

KIT_UV = 0.5


def constante(arquivo, nome):
    """Os números de uma constante de um .gd: a medida mora no hub, e não aqui."""
    texto = open(os.path.join(comum.REPO, arquivo), encoding="utf-8").read()
    valor = re.search(r"^const %s\b[^=]*=\s*(.+)$" % nome, texto, re.M).group(1)
    return [float(n) for n in re.findall(r"-?\d+\.?\d*", valor.replace("Vector2", "").replace("Vector3", ""))]


# A altura do assento é a da pose de sentar dos amigos.
ASSENTO = constante("worlds/city/village/village_stops.gd", "BENCH_SEAT")[0]
METRO = "worlds/city/metro_entrance.gd"
ESCADA = constante(METRO, "OPENING")
GUARDA = constante(METRO, "RAIL_HEIGHT")[0]

# --- As medidas comuns dos cinco arcos -----------------------------------------
RAIO = 2.75                   # meia largura do vão: 5,5 m livres
MOLA = 2.95                   # onde a curva começa: 2,95 + 2,75 = 5,7 m livres
PILAR = 1.2                   # a largura do pilar
FORA = RAIO + PILAR           # a face de fora do pilar
MEIO = 0.55                   # meia espessura do arco
PLACA = (3.35, 1.6, 0.92, 0.46)   # x, altura, largura e altura da placa, no pilar
PLACA_Y = -0.66               # a face da placa, a mesma nos cinco


# --- O básico ------------------------------------------------------------------

def malha(bm, uv=None, rnd=None):
    """Garante o UV: uma caixa projetada nas coordenadas da peça, com um desvio por
    peça (cada pedra mostra outro pedaço da textura). O x corre ao longo do veio."""
    if bm.loops.layers.uv.get("UVMap"):
        return bm
    camada = bm.loops.layers.uv.new("UVMap")
    bm.normal_update()
    du, dv = (rnd.random(), rnd.random()) if rnd else (0.0, 0.0)
    for f in bm.faces:
        a = [abs(k) for k in f.normal]
        eixo = a.index(max(a))
        for canto in f.loops:
            p = canto.vert.co
            q = (p.y, p.z) if eixo == 0 else ((p.x, p.z) if eixo == 1 else (p.x, p.y))
            canto[camada].uv = (q[0] * KIT_UV + du, q[1] * KIT_UV + dv)
    return bm


class Peca:
    """Uma peça em construção: junta os pedaços de cada material e exporta no fim."""

    def __init__(self, nome, semente):
        self.nome = nome
        self.rnd = random.Random(semente)
        self.partes = {}
        self.oclusao = 0.75     # a força dos cantos escuros

    def por(self, material, bm, tom=1.0, pinta=0.0, lugar=None):
        """tom: um número, uma cor ou uma função (posição, normal) -> cor."""
        if material == "leaves":
            pinta = 1.0     # na folha o alfa é o recorte, e não o tom
        malha(bm, rnd=self.rnd)
        if lugar is not None:
            bmesh.ops.transform(bm, matrix=lugar, verts=bm.verts[:])
        bm.normal_update()
        ob = comum.objeto("%s_%s" % (self.nome, material), bm)
        cor = tom if callable(tom) else (lambda p, n, t=tom: t)
        def tripla(p, n):
            c = cor(p, n)
            return (c, c, c) if isinstance(c, (int, float)) else c
        comum.pintar(ob, tripla)
        alfa = ob.data.attributes.new("pinta", 'FLOAT', 'POINT')
        alfa.data.foreach_set("value", [pinta] * len(ob.data.vertices))
        self.partes.setdefault(material, []).append(ob)
        return ob

    def vario(self, centro=1.0, quanto=0.12, quente=0.03):
        """Um tom de pedra: claro ou escuro, e um pouco mais quente ou frio."""
        c = centro * (1.0 + self.rnd.uniform(-quanto, quanto))
        q = self.rnd.uniform(-quente, quente)
        return (c * (1.0 + q), c, c * (1.0 - q))

    def reduzir(self, material, razao):
        """Menos triângulos nas pedras e nos montes, que nascem densos."""
        for ob in self.partes[material]:
            comum.reduzir(ob, razao)

    def abrir_vao(self, raio=RAIO, mola=MOLA):
        """Empurra para fora tudo o que entrou no vão do arco (a pedra torta, a raiz)."""
        for obs in self.partes.values():
            for ob in obs:
                for v in ob.data.vertices:
                    if v.co.z <= mola:
                        if abs(v.co.x) < raio:
                            v.co.x = math.copysign(raio, v.co.x)
                    else:
                        d = Vector((v.co.x, v.co.z - mola))
                        if d.length < raio:
                            d = d.normalized() * raio if d.length > 1e-5 else Vector((0.0, raio))
                            v.co.x, v.co.z = d.x, d.y + mola

    def exportar(self, pasta, distancia=0.35, liso=50.0):
        chao = comum.chao(12.0)
        prontos, vidro, foscos = [], [], []
        for material, obs in self.partes.items():
            mat = comum.material_simples(material)
            for ob in obs:
                ob.data.materials.clear()
                ob.data.materials.append(mat)
            ob = comum.juntar(obs, "%s_%s" % (self.nome, material))
            if material == "glass":
                vidro.append(ob)
                ob.hide_render = True
            elif material == "leaves":
                foscos.append(ob)     # o cartão da folha é um retângulo: não faz sombra aqui
                ob.hide_render = True
            else:
                prontos.append(ob)
        if prontos:
            comum.assar_oclusao(prontos, self.oclusao, distancia, 48)
        for ob in foscos + vidro:
            tinta = ob.data.color_attributes["tinta"]
            final = ob.data.color_attributes.new("Color", 'BYTE_COLOR', 'POINT')
            for i in range(len(ob.data.vertices)):
                final.data[i].color = [min(1.0, c / comum.GANHO) for c in tinta.data[i].color[:3]] + [1.0]
            ob.data.color_attributes.remove(ob.data.color_attributes["tinta"])
        for ob in prontos + foscos + vidro:
            cor = ob.data.color_attributes["Color"]
            pinta = ob.data.attributes["pinta"]
            for i in range(len(ob.data.vertices)):
                c = cor.data[i].color
                cor.data[i].color = (c[0], c[1], c[2], pinta.data[i].value)
            ob.data.attributes.remove(ob.data.attributes["pinta"])
        bpy.data.objects.remove(chao)
        saem = []
        if prontos + foscos:
            saem.append(comum.juntar(prontos + foscos, self.nome))
        if vidro:
            saem.append(comum.juntar(vidro, self.nome + "_glass"))
        for ob in saem:
            ob.hide_render = False
            m = ob.data
            m.shade_smooth()
            m.set_sharp_from_angle(angle=math.radians(liso))
            cor = m.color_attributes["Color"]
            m.color_attributes.active_color = cor
            m.attributes.active_color = cor
            m.color_attributes.render_color_index = m.color_attributes.active_color_index
            comum.selecionar([ob])
            # A face grande manda na normal: a pedra fica plana, e só a quina é redonda.
            peso = ob.modifiers.new("peso", 'WEIGHTED_NORMAL')
            peso.keep_sharp = True
            bpy.ops.object.modifier_apply(modifier=peso.name)
        comum.exportar(saem, os.path.join(pasta, self.nome + ".glb"))


# --- As formas -----------------------------------------------------------------

def chanfrar(bm, tamanho, angulo=30.0, partes=1):
    if tamanho > 0.0:
        quinas = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(angulo)]
        bmesh.ops.bevel(bm, geom=quinas, offset=tamanho, offset_type='OFFSET', segments=partes,
                        profile=0.5, affect='EDGES', clamp_overlap=True)
    return bm


def bloco(x0, x1, y0, y1, z0, z1, rnd=None, chanfro=0.02, torto=0.0, lasca=0.0):
    """Uma pedra aparelhada: os cantos tortos, uma lasca de vez em quando e as quinas gastas."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((x0 if v.co.x < 0 else x1, y0 if v.co.y < 0 else y1, z0 if v.co.z < 0 else z1))
        if torto:
            v.co += Vector([rnd.uniform(-torto, torto) for _ in range(3)])
    if lasca and rnd.random() < lasca:
        meio = Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
        canto = Vector((rnd.choice((x0, x1)), rnd.choice((y0, y1)), rnd.choice((z0, z1))))
        fora = Vector([math.copysign(rnd.uniform(0.5, 1.0), k) for k in canto - meio]).normalized()
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=0.0005,
                               plane_co=canto - fora * rnd.uniform(0.05, 0.11), plane_no=fora, clear_outer=True)
        bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return chanfrar(bm, chanfro, 20.0 if lasca else 30.0)


def prisma(pontos, y0, y1, chanfro=0.0, rnd=None, torto=0.0, passo=0.0):
    """Um contorno no plano xz (de frente) com a espessura de y0 a y1. Com "passo", as
    faces grandes ganham cortes, para a cor do vértice ter onde morar."""
    bm = bmesh.new()
    frente = []
    fundo = []
    for x, z in pontos:
        dx, dz = (rnd.uniform(-torto, torto), rnd.uniform(-torto, torto)) if torto else (0.0, 0.0)
        frente.append(bm.verts.new((x + dx, y0, z + dz)))
        fundo.append(bm.verts.new((x + dx, y1, z + dz)))
    bm.faces.new(frente)
    bm.faces.new(list(reversed(fundo)))
    n = len(pontos)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((frente[j], frente[i], fundo[i], fundo[j]))
    if passo:   # com a normal de cada face já certa: sem ela, o corte tapa o vão do arco
        bm.normal_update()
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    chanfrar(bm, chanfro)
    if passo:
        cortar(bm, passo)
    return bm


def cortar(bm, passo):
    """Divide as faces grandes em quadros de "passo" m."""
    for eixo in (0, 2):
        lados = [v.co[eixo] for v in bm.verts]
        k = math.floor(min(lados) / passo) + 1
        while k * passo < max(lados):
            em = Vector((0, 0, 0))
            em[eixo] = k * passo
            para = Vector((0, 0, 0))
            para[eixo] = 1.0
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=0.004,
                                   plane_co=em, plane_no=para)
            k += 1
    for y in (-0.18, 0.18):   # a lateral também: na beira dela há molduras, que a deixariam toda escura
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=0.004,
                               plane_co=Vector((0, y, 0)), plane_no=Vector((0, 1, 0)))
    return bm


def arco(raio, a0, a1, n, cx=0.0, cz=0.0):
    return [(cx + raio * math.cos(a0 + (a1 - a0) * i / n), cz + raio * math.sin(a0 + (a1 - a0) * i / n))
            for i in range(n + 1)]


def cunha(ri, ro, a0, a1, y0, y1, n=2, cx=0.0, cz=MOLA, **opcoes):
    """Uma pedra do anel de um arco. O lado de dentro passa por fora do raio: o vão fica livre."""
    folga = ri / math.cos((a1 - a0) / n / 2.0)
    return prisma(arco(folga, a0, a1, n, cx, cz) + arco(ro, a1, a0, n, cx, cz), y0, y1, **opcoes)


def deitada(bm):
    """Uma cunha feita em pé (xz) vira uma pedra deitada, em volta do z: y vira a altura."""
    bmesh.ops.transform(bm, matrix=Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1))),
                        verts=bm.verts[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def girado(perfil, lados=32, volta=None, desvio=0.0):
    """Uma peça torneada em volta do z: "perfil" = [(raio, z), ...] de baixo para cima.
    "volta"(ângulo, i) muda o raio (gomos). Abre e fecha sozinha onde o raio é zero."""
    bm = bmesh.new()
    camada = bm.loops.layers.uv.new("UVMap")
    aneis = []
    for i, (r, z) in enumerate(perfil):
        if r < 1e-6:
            aneis.append([bm.verts.new((0, 0, z))])
            continue
        anel = []
        for k in range(lados):
            a = math.tau * (k + desvio) / lados
            s = r * (volta(a, i) if volta else 1.0)
            anel.append(bm.verts.new((math.cos(a) * s, math.sin(a) * s, z)))
        aneis.append(anel)
    longe = max(r for r, _ in perfil)
    sobe = 0.0
    for i in range(len(aneis) - 1):
        a, b = aneis[i], aneis[i + 1]
        passo = math.dist(perfil[i], perfil[i + 1])
        for k in range(lados):
            j = (k + 1) % lados
            cantos = [(a[k % len(a)], k, 0), (a[j % len(a)], k + 1, 0), (b[j % len(b)], k + 1, 1), (b[k % len(b)], k, 1)]
            vistos, limpos = set(), []
            for c in cantos:
                if c[0] not in vistos:
                    vistos.add(c[0])
                    limpos.append(c)
            if len(limpos) < 3:
                continue
            f = bm.faces.new([c[0] for c in limpos])
            for canto, c in zip(f.loops, limpos):
                canto[camada].uv = (c[1] / lados * math.tau * longe * KIT_UV, (sobe + c[2] * passo) * KIT_UV)
        sobe += passo
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def varrer(perfil, caminho, fechado=False):
    """Uma moldura: "perfil" = [(para fora, y), ...] levado por "caminho" = [(x, z, nx, nz), ...],
    onde (nx, nz) é o lado de fora em cada ponto. O UV corre ao longo da moldura."""
    bm = bmesh.new()
    camada = bm.loops.layers.uv.new("UVMap")
    secoes = [[bm.verts.new((x + nx * f, y, z + nz * f)) for f, y in perfil] for x, z, nx, nz in caminho]
    n = len(perfil)
    corre = [0.0]
    for (xa, za, _, _), (xb, zb, _, _) in zip(caminho, caminho[1:]):
        corre.append(corre[-1] + math.dist((xa, za), (xb, zb)))
    volta = [0.0]
    for i in range(n):
        volta.append(volta[-1] + math.dist(perfil[i], perfil[(i + 1) % n]))
    for i in range(len(secoes) - 1):
        for k in range(n):
            j = (k + 1) % n
            f = bm.faces.new((secoes[i][k], secoes[i][j], secoes[i + 1][j], secoes[i + 1][k]))
            for canto, (u, v) in zip(f.loops, ((corre[i], volta[k]), (corre[i], volta[k + 1]),
                                               (corre[i + 1], volta[k + 1]), (corre[i + 1], volta[k]))):
                canto[camada].uv = (u * KIT_UV, v * KIT_UV)
    if not fechado:
        for secao in (secoes[0], secoes[-1]):
            f = bm.faces.new(secao)
            for canto in f.loops:
                canto[camada].uv = (canto.vert.co.y * KIT_UV, canto.vert.co.z * KIT_UV)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def reto(x0, x1, z):
    """O caminho de uma moldura reta, com o lado de fora para cima."""
    return [(x0, z, 0.0, 1.0), (x1, z, 0.0, 1.0)]


def em_volta(raio, a0, a1, n, cx=0.0, cz=MOLA):
    """O caminho de uma moldura em arco, com o lado de fora para longe do centro."""
    passos = [a0 + (a1 - a0) * i / n for i in range(n + 1)]
    return [(cx + raio * math.cos(a), cz + raio * math.sin(a), math.cos(a), math.sin(a)) for a in passos]


def suave(pontos, passos=4):
    """Uma curva que passa pelos pontos (Catmull-Rom)."""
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


def cano(pontos, raio, lados=6, achata=1.0):
    """Um cano (ferro, raiz) pelos pontos. "raio": um número ou uma função de 0 a 1."""
    pontos = [Vector(p) for p in pontos]
    bm = bmesh.new()
    camada = bm.loops.layers.uv.new("UVMap")
    r = raio if callable(raio) else (lambda t: raio)
    rumo = (pontos[1] - pontos[0]).normalized()
    lado = rumo.orthogonal().normalized()
    aneis, corre = [], 0.0
    alturas = []
    for i, p in enumerate(pontos):
        novo = (pontos[min(i + 1, len(pontos) - 1)] - pontos[max(i - 1, 0)]).normalized()
        lado = (rumo.rotation_difference(novo) @ lado)
        lado = (lado - novo * lado.dot(novo)).normalized()
        rumo = novo
        outro = rumo.cross(lado)
        if i:
            corre += (p - pontos[i - 1]).length
        alturas.append(corre)
        t = i / (len(pontos) - 1)
        aneis.append([bm.verts.new(p + (lado * math.cos(math.tau * k / lados)
                                        + outro * math.sin(math.tau * k / lados) * achata) * r(t)) for k in range(lados)])
    cheio = math.tau * r(0.0)
    for i in range(len(aneis) - 1):
        for k in range(lados):
            j = (k + 1) % lados
            f = bm.faces.new((aneis[i][k], aneis[i][j], aneis[i + 1][j], aneis[i + 1][k]))
            for canto, (u, v) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                canto[camada].uv = (u / lados * cheio * KIT_UV, alturas[v] * KIT_UV)
    for anel in (aneis[0], aneis[-1]):
        bm.faces.new(anel)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def barra(a, b, larg, esp=None, chanfro=0.004):
    """Uma barra de ferro (ou ripa de madeira, com o veio ao longo) de a até b."""
    a, b = Vector(a), Vector(b)
    bm = comum.caixa(((b - a).length, larg, esp or larg), chanfro=chanfro)
    malha(bm)
    return comum.orientar(bm, b - a, None, (a + b) / 2.0)


def voluta(cx, cz, raio, y, giro=1.0, comeco=0.0, voltas=1.35, grosso=0.014, lados=5):
    """Um arabesco de ferro: um cano em espiral, de frente."""
    n = max(8, int(14 * voltas))
    pts = []
    for i in range(n + 1):
        t = i / n
        a = comeco + giro * math.tau * voltas * t
        r = raio * (1.0 - 0.8 * t)
        pts.append((cx + r * math.cos(a), y, cz + r * math.sin(a)))
    return cano(pts, lambda t: grosso * (1.0 - 0.3 * t), lados)


def rebite(x, y, z, raio=0.03, para=-1.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=7, radius1=raio, radius2=raio * 0.55, depth=raio * 0.8)
    m = Matrix.Translation((x, y + para * raio * 0.35, z)) @ Matrix.Rotation(math.pi / 2 * (1 if para < 0 else -1), 4, 'X')
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts[:])
    return bm


def fofo(tamanho, centro, semente, redondeza=0.55, ondas=0.16, divisoes=3, base=-0.28, giro=0.0):
    """Um monte macio (neve, musgo): a pedra do comum, sem lascas."""
    bm = comum.pedra(tamanho, semente, redondeza=redondeza, ondulacao=ondas, cortes=0, divisoes=divisoes, base=base)
    # A base fica no "centro": o monte pousa.
    return comum.colocar(bm, Vector(centro) + Vector((0, 0, -base * tamanho[2])), giro)


def folha(centro, normal, tamanho, rnd, dobra=0.25):
    """Um cartão de folhas (a textura inteira), dobrado no meio, virado para "normal"."""
    n = Vector(normal).normalized()
    baixo = Vector((0, 0, -1)) - n * -n.z
    baixo = baixo.normalized() if baixo.length > 0.05 else n.orthogonal().normalized()
    baixo = Matrix.Rotation(rnd.uniform(-0.7, 0.7), 3, n) @ baixo
    lado = n.cross(baixo)
    bm = bmesh.new()
    camada = bm.loops.layers.uv.new("UVMap")
    c = Vector(centro)
    m = tamanho / 2.0
    esq, meio, dir_ = [], [], []
    for v in (0, 1):
        p = c + baixo * (m if v == 0 else -m)
        esq.append(bm.verts.new(p - lado * m - n * dobra * m))
        meio.append(bm.verts.new(p))
        dir_.append(bm.verts.new(p + lado * m - n * dobra * m))
    for (a, b), (u0, u1) in (((esq, meio), (0.0, 0.5)), ((meio, dir_), (0.5, 1.0))):
        f = bm.faces.new((a[0], b[0], b[1], a[1]))
        for canto, uv in zip(f.loops, ((u0, 0.0), (u1, 0.0), (u1, 1.0), (u0, 1.0))):
            canto[camada].uv = uv
    return bm


VERDES = [(0.34, 0.46, 0.16), (0.26, 0.38, 0.13), (0.44, 0.54, 0.20), (0.22, 0.33, 0.12)]


def moita(p, centro, raio, quantas, tamanho, chato=1.0, verdes=VERDES):
    """Uma copa de cartões virados para fora; o miolo e o lado de baixo mais escuros."""
    centro = Vector(centro)
    for i in range(quantas):
        z = 1.0 - 2.0 * (i + 0.5) / quantas
        a = i * 2.399963 + p.rnd.uniform(-0.3, 0.3)
        r = math.sqrt(max(0.0, 1.0 - z * z))
        d = Vector((math.cos(a) * r, math.sin(a) * r, z * chato))
        fundo = p.rnd.uniform(0.55, 1.0)
        cor = p.rnd.choice(verdes)
        luz = (0.45 + 0.55 * fundo) * (0.75 + 0.25 * z)
        p.por("leaves", folha(centro + d * raio * fundo, d + Vector((0, 0, 0.35)), tamanho * p.rnd.uniform(0.75, 1.15), p.rnd),
              tuple(c * luz for c in cor))


# --- Alvenaria -----------------------------------------------------------------

# A pedra clara e quente do centro, a cinza da vila e a do metrô: a textura é neutra.
AREIA = [(1.12, 0.98, 0.78), (1.02, 0.88, 0.69), (1.20, 1.07, 0.87), (0.94, 0.80, 0.63), (1.05, 0.95, 0.80)]
CINZA = [(0.78, 0.76, 0.72), (0.66, 0.66, 0.65), (0.88, 0.84, 0.77), (0.60, 0.59, 0.57), (0.80, 0.72, 0.63)]


def pedra_tom(p, cores, quanto=0.08):
    c = p.rnd.choice(cores)
    k = 1.0 + p.rnd.uniform(-quanto, quanto)
    return tuple(v * k for v in c)


def fiadas(z0, z1, alta, rnd):
    """As alturas das fiadas entre z0 e z1, perto de "alta", nunca iguais."""
    n = max(1, round((z1 - z0) / alta))
    pesos = [rnd.uniform(0.8, 1.2) for _ in range(n)]
    z = z0
    saida = []
    for w in pesos:
        h = (z1 - z0) * w / sum(pesos)
        saida.append((z, z + h))
        z += h
    return saida


def cortes(a, b, larga, rnd):
    n = max(1, round((b - a) / larga))
    pesos = [rnd.uniform(0.7, 1.3) for _ in range(n)]
    x = a
    saida = []
    for w in pesos:
        d = (b - a) * w / sum(pesos)
        saida.append((x, x + d))
        x += d
    return saida


JUNTA = 0.011


def assentar(p, x0, x1, y0, y1, z0, z1, cores, material="stone", torto=0.007, chanfro=0.02, salta=0.014, lasca=0.2):
    """Uma pedra no lugar dela, com a junta em volta e um pouco mais para fora ou para dentro."""
    s0, s1 = p.rnd.uniform(-salta, salta), p.rnd.uniform(-salta, salta)
    p.por(material, bloco(x0 + JUNTA, x1 - JUNTA, y0 + s0, y1 + s1, z0 + JUNTA, z1 - JUNTA, p.rnd,
                          chanfro * p.rnd.uniform(0.8, 1.5), torto, lasca), pedra_tom(p, cores))


def pilar(p, x0, x1, y0, y1, z0, z1, alta, cores, **opcoes):
    """Um pilar de pedras: numa fiada a pedra comprida fica de frente, na outra, de lado."""
    for i, (a, b) in enumerate(fiadas(z0, z1, alta, p.rnd)):
        if i % 2 == 0:
            corte = x0 + (x1 - x0) * p.rnd.uniform(0.38, 0.62)
            for c0, c1 in ((x0, corte), (corte, x1)):
                assentar(p, c0, c1, y0, y1, a, b, cores, **opcoes)
        else:
            corte = y0 + (y1 - y0) * p.rnd.uniform(0.4, 0.6)
            for c0, c1 in ((y0, corte), (corte, y1)):
                assentar(p, x0, x1, c0, c1, a, b, cores, **opcoes)


def contorno_do_arco(raio, fora, topo, mola=MOLA, n=24, cx=0.0):
    """O desenho de frente de um arco cheio: dois pés e o vão no meio."""
    return [(cx + raio, 0.0), (cx + fora, 0.0), (cx + fora, topo), (cx - fora, topo), (cx - fora, 0.0), (cx - raio, 0.0)] \
        + arco(raio, math.pi, 0.0, n, cx, mola)


def anel(p, ri, ro, quantas, y0, y1, cores, chave=0.12, material="stone", cx=0.0, cz=MOLA, torto=0.006, n=2, chanfro=0.02):
    """As pedras do arco; a do meio (a chave) é maior e sai para a frente."""
    for k in range(quantas):
        a0, a1 = math.pi * k / quantas, math.pi * (k + 1) / quantas
        folga = JUNTA * 0.8 / ri
        fecho = k == quantas // 2 and chave > 0.0
        s = p.rnd.uniform(0.0, 0.02)
        p.por(material, cunha(ri, ro + (chave if fecho else p.rnd.uniform(-0.03, 0.03)), a0 + folga, a1 - folga,
                              y0 - s - (0.06 if fecho else 0.0), y1 + s + (0.06 if fecho else 0.0), n, cx, cz,
                              chanfro=chanfro, rnd=p.rnd, torto=0.0), pedra_tom(p, cores))


def timpano(p, ro, x1, z0, z1, y0, y1, alta, larga, cores, material="stone", cz=MOLA, cx=0.0, **opcoes):
    """As fiadas em volta do anel: a pedra que encosta nele some por trás."""
    for a, b in fiadas(z0, z1, alta, p.rnd):
        d = ro * ro - (b - cz) ** 2
        dentro = math.sqrt(d) if d > 0 else 0.0
        if dentro > 0.05:
            for lado in (-1, 1):
                for c0, c1 in cortes(dentro, x1, larga, p.rnd):
                    q = sorted((cx + lado * c0, cx + lado * c1))
                    assentar(p, q[0], q[1], y0, y1, a, b, cores, material, **opcoes)
        else:
            for c0, c1 in cortes(cx - x1, cx + x1, larga, p.rnd):
                assentar(p, c0, c1, y0, y1, a, b, cores, material, **opcoes)


def lugar_da_placa(p, material, tom, moldura=None, tom_moldura=0.8):
    """O quadro onde a 28.5 escreve o nome do lugar: a face fica em PLACA_Y nos cinco."""
    x, z, l, a = PLACA
    p.por(material, bloco(x - l / 2, x + l / 2, PLACA_Y, -MEIO + 0.1, z - a / 2, z + a / 2, chanfro=0.008), tom)
    m = 0.05
    for x0, x1, z0, z1 in ((x - l / 2 - m, x + l / 2 + m, z + a / 2, z + a / 2 + m), (x - l / 2 - m, x + l / 2 + m, z - a / 2 - m, z - a / 2),
                           (x - l / 2 - m, x - l / 2, z - a / 2, z + a / 2), (x + l / 2, x + l / 2 + m, z - a / 2, z + a / 2)):
        p.por(moldura or material, bloco(x0, x1, PLACA_Y - 0.025, -MEIO + 0.1, z0, z1, chanfro=0.01), tom_moldura)


# --- Os cinco arcos --------------------------------------------------------------

def arch_vila():
    """Pedra cinza com ameias e dois torreões de telha, tudo com neve por cima."""
    p = Peca("arch_vila", 11)
    topo = 6.3
    p.por("stone", prisma(contorno_do_arco(RAIO + 0.04, FORA - 0.04, topo), -MEIO + 0.04, MEIO - 0.04), 0.34)
    for lado in (-1, 1):
        x0, x1 = sorted((lado * RAIO, lado * FORA))
        fora = lado * (FORA + 0.09)
        base = sorted((lado * RAIO, fora))
        pilar(p, base[0], base[1], -MEIO - 0.09, MEIO + 0.09, 0.0, 0.5, 0.5, CINZA, chanfro=0.035)
        pilar(p, x0, x1, -MEIO, MEIO, 0.5, MOLA - 0.16, 0.38, CINZA)
        assentar(p, base[0], base[1], -MEIO - 0.09, MEIO + 0.09, MOLA - 0.16, MOLA + 0.02, CINZA, chanfro=0.03)
    anel(p, RAIO, RAIO + 0.58, 19, -MEIO - 0.05, MEIO + 0.05, CINZA, 0.16)
    timpano(p, RAIO + 0.5, FORA, MOLA + 0.02, topo, -MEIO, MEIO, 0.38, 0.6, CINZA)
    for a, b in cortes(-FORA - 0.1, FORA + 0.1, 0.75, p.rnd):
        assentar(p, a, b, -MEIO - 0.1, MEIO + 0.1, topo, topo + 0.2, CINZA, chanfro=0.03)
    for x in (-1.9, -0.95, 0.0, 0.95, 1.9):   # as ameias
        assentar(p, x - 0.27, x + 0.27, -0.42, 0.42, topo + 0.2, topo + 0.62, CINZA, chanfro=0.03)
        p.por("snow", fofo((0.62, 0.95, 0.24), (x, 0.0, topo + 0.59), 40 + int(x * 10), 0.5))
    for i, (a, b) in enumerate(cortes(-2.6, 2.6, 0.95, p.rnd)):   # a neve entre elas
        for y in (-0.5, 0.5):
            p.por("snow", fofo((b - a + 0.22, 0.42, 0.20), ((a + b) / 2, y * 0.98, topo + 0.17), 60 + i * 3 + int(y > 0), 0.55, divisoes=2))
    for lado in (-1, 1):   # os torreões
        x = lado * 3.35
        for z0, z1 in fiadas(topo + 0.2, topo + 1.02, 0.4, p.rnd):
            pilar(p, x - 0.62, x + 0.62, -0.62, 0.62, z0, z1, 0.6, CINZA)
        p.por("stone", bloco(x - 0.58, x + 0.58, -0.58, 0.58, topo + 0.2, topo + 1.0, chanfro=0.0), 0.34)
        p.por("wood", girado([(0.0, 0), (0.96, 0), (0.98, 0.05), (0.98, 0.1), (0.0, 0.12)], 8, desvio=0.5), (0.7, 0.55, 0.45),
              lugar=Matrix.Translation((x, 0, topo + 1.0)))
        cone(p, x, topo + 1.06)
    # As pedras que seguram a cornija, e o gelo pendurado entre elas.
    for x in (-3.2, -2.1, 2.1, 3.2):
        for y in (-1, 1):
            q = sorted((y * MEIO, y * (MEIO + 0.13)))
            assentar(p, x - 0.13, x + 0.13, q[0], q[1], topo - 0.26, topo, CINZA, chanfro=0.03)
    for i in range(22):
        x = p.rnd.uniform(-3.9, 3.9)
        h = p.rnd.uniform(0.10, 0.34)
        y = p.rnd.choice((-1, 1)) * (MEIO + 0.12)
        p.por("snow", girado([(0.0, -h), (0.012, -h * 0.6), (0.03, 0.0), (0.0, 0.03)], 5), lugar=Matrix.Translation((x, y, topo + 0.03)))
    lugar_da_placa(p, "wood", (0.85, 0.66, 0.5), "iron", 1.0)
    p.abrir_vao()
    # A neve juntada no pé, do lado de fora.
    for lado in (-1, 1):
        p.por("snow", fofo((0.7, 1.7, 0.42), (lado * (FORA + 0.12), 0.0, -0.02), 90 + lado, 0.7))
        p.por("snow", fofo((1.0, 0.5, 0.26), (lado * 3.45, MEIO + 0.2, -0.02), 95 + lado, 0.7))
    return p


def cone(p, x, z, raio=1.0, alto=1.75):
    """O telhado de um torreão: fiadas de telha, com a neve escorrendo do alto."""
    lados, filas = 20, 7
    for i in range(filas):
        t0, t1 = i / filas, (i + 1) / filas
        r0, r1 = raio * (1 - t0) + 0.03, raio * (1 - t1) + 0.03
        z0, z1 = alto * t0, alto * t1
        p.por("tiles", girado([(r0 * 0.9, z0 - 0.03), (r0 + 0.03, z0 - 0.035), (r0 + 0.035, z0 + 0.0), (r1, z1 + 0.01)], lados,
                              (lambda a, k, s=i: 1.0 + 0.035 * math.cos(a * 10 + math.pi * s))), p.vario(1.0, 0.08), lugar=Matrix.Translation((x, 0, z)))
    desvio = Vector((x * 7.3, 1.0, 0.0))
    ondas = lambda a: 0.42 + 0.22 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, 0)) + desvio) + 0.07 * math.sin(a * 5)
    bm = bmesh.new()
    n = 30
    aneis = []
    for t, gordo in ((0.0, 0.0), (0.06, 0.07), (0.45, 0.095), (0.8, 0.09), (0.95, 0.065), (1.0, -0.02)):
        fila = []
        for k in range(n):
            a = math.tau * k / n
            desce = 1.0 - (1.0 - ondas(a) * 0.9) * t
            r = raio * (1 - desce) + 0.03 + gordo
            fila.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, alto * desce + gordo * 0.6 + (0.1 if t == 0 else 0))))
        aneis.append(fila)
    for a, b in zip(aneis, aneis[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bmesh.ops.remove_doubles(bm, verts=aneis[0], dist=0.05)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    p.por("snow", bm, lugar=Matrix.Translation((x, 0, z)))
    p.por("iron", girado([(0.05, 0), (0.035, 0.16), (0.075, 0.24), (0.075, 0.3), (0.02, 0.38), (0.0, 0.72)], 8),
          lugar=Matrix.Translation((x, 0, z + alto - 0.02)))


MUSGO = [(0.95, 1.05, 0.62), (0.75, 0.9, 0.5), (1.1, 1.1, 0.7)]
ROCHA = [(1.0, 1.0, 0.92), (0.82, 0.86, 0.78), (1.15, 1.1, 0.98), (0.7, 0.75, 0.68)]


def rocha(p, x0, x1, y0, y1, z0, z1, semente, redondo=0.28):
    """Uma pedra bruta que enche a caixa pedida."""
    bm = comum.pedra((x1 - x0, y1 - y0, z1 - z0), semente, redondeza=redondo, ondulacao=0.2, cortes=3,
                     funda=(0.03, 0.13), divisoes=3, base=-0.5, chanfro=0.02)
    comum.ajustar_caixa(bm, (x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
    p.por("rock", bm, pedra_tom(p, ROCHA, 0.12))


def arch_mata():
    """Pedra bruta com musgo, raízes que descem até o chão e a mata nascendo em cima."""
    p = Peca("arch_mata", 23)
    miolo = contorno_do_arco(RAIO + 0.1, FORA - 0.12, 6.2)
    p.por("rock", prisma(miolo, -MEIO + 0.14, MEIO - 0.14), 0.3)
    s = 100      # a semente da próxima pedra
    for lado in (-1, 1):
        for i, (z0, z1) in enumerate(fiadas(0.0, MOLA, 0.62, p.rnd)):
            cheio = 0.14 if i == 0 else p.rnd.uniform(-0.02, 0.08)
            x0, x1 = sorted((lado * RAIO, lado * (FORA + cheio)))
            meio = p.rnd.uniform(0.35, 0.65)
            y0, y1 = -MEIO - cheio * 0.6, MEIO + cheio * 0.6
            if i % 2:
                c = x0 + (x1 - x0) * meio
                partes = ((x0, c, y0, y1), (c, x1, y0, y1))
            else:
                c = y0 + (y1 - y0) * meio
                partes = ((x0, x1, y0, c), (x0, x1, c, y1))
            for a, b, c0, c1 in partes:
                s += 1
                rocha(p, a - 0.03, b + 0.03, c0 - 0.03, c1 + 0.03, z0 - 0.03, z1 + 0.05, s)
    quantas = 13
    for k in range(quantas):   # o anel, de pedras compridas e tortas
        a0, a1 = math.pi * k / quantas, math.pi * (k + 1) / quantas
        a = (a0 + a1) / 2
        ro = RAIO + p.rnd.uniform(0.55, 0.85)
        s += 1
        bm = comum.pedra((ro - RAIO, 2 * MEIO + p.rnd.uniform(0.08, 0.24), RAIO * 1.12 * (a1 - a0) + 0.05), s, redondeza=0.26,
                         ondulacao=0.18, cortes=3, funda=(0.03, 0.12), divisoes=3, base=-0.5, chanfro=0.02)
        r = (RAIO + ro) / 2
        m = Matrix.Translation((math.cos(a) * r, 0, MOLA + math.sin(a) * r)) @ Matrix.Rotation(-a, 4, 'Y')
        p.por("rock", bm, pedra_tom(p, ROCHA, 0.12), lugar=m)
    alto = lambda x: 6.35 + 0.55 * math.exp(-(x + 1.0) ** 2 / 2.2) + 0.25 * noise.noise(Vector((x * 0.9, 3.3, 0)))
    for z0, z1 in fiadas(MOLA, 6.9, 0.56, p.rnd):   # as costas do arco, com o alto irregular
        d = (RAIO + 0.55) ** 2 - (z1 - MOLA) ** 2
        dentro = math.sqrt(d) if d > 0 else 0.0
        lados = ((dentro, FORA), (-FORA, -dentro)) if dentro > 0.05 else ((-FORA, FORA),)
        for a, b in lados:
            for c0, c1 in cortes(a, b, 0.85, p.rnd):
                if z0 + 0.25 > alto((c0 + c1) / 2):
                    continue
                s += 1
                g = p.rnd.uniform(-0.02, 0.07)
                rocha(p, c0 - 0.04, c1 + 0.04, -MEIO - g, MEIO + g, z0 - 0.04, min(z1 + 0.05, alto((c0 + c1) / 2) + 0.2), s)
    # O musgo: um tapete fofo que segue o alto e escorre pelas beiradas, e almofadas nas juntas.
    for i in range(17):
        x = -3.85 + 7.7 * i / 16 + p.rnd.uniform(-0.12, 0.12)
        h = p.rnd.uniform(0.5, 0.75)
        p.por("moss", fofo((p.rnd.uniform(0.75, 1.15), p.rnd.uniform(1.3, 1.5), h), (x, p.rnd.uniform(-0.08, 0.08), alto(x) + 0.14 - h * 0.5),
                           200 + i, 0.72, 0.35, 4, -0.5), p.rnd.choice(MUSGO))
    for i in range(34):
        lado = p.rnd.choice((-1, 1))
        frente = p.rnd.choice((-1, 1))
        if i % 2:
            a = p.rnd.uniform(0.25, 2.9)
            r = RAIO + p.rnd.uniform(0.45, 0.9)
            c = (math.cos(a) * r, frente * (MEIO + 0.03), MOLA + math.sin(a) * r)
        else:
            c = (lado * p.rnd.uniform(3.0, 3.95), frente * (MEIO + 0.04), p.rnd.uniform(0.0, 2.9))
        if abs(c[0] - PLACA[0]) < 0.7 and abs(c[2] - PLACA[1]) < 0.55 and frente < 0:
            continue
        h = p.rnd.uniform(0.2, 0.45)
        p.por("moss", fofo((p.rnd.uniform(0.3, 0.75), 0.2, h), (c[0], c[1], c[2] - h * 0.5), 230 + i, 0.95, 0.3, 3, -0.5), p.rnd.choice(MUSGO))
    # As raízes: saem do tronco, no alto, abraçam a pedra e entram no chão.
    f = MEIO + 0.1
    caminhos = [
        [(-1.0, -0.2, 7.3), (-1.7, -0.62, 6.75), (-2.6, -0.76, 5.9), (-3.25, -0.74, 4.7), (-3.05, -0.76, 3.3), (-3.5, -0.78, 1.9), (-3.3, -0.86, 0.7), (-3.55, -1.15, -0.05)],
        [(-0.8, -0.25, 7.2), (0.1, -0.68, 6.6), (1.3, -0.76, 6.15), (2.45, -0.78, 5.4), (3.2, -0.74, 4.2), (3.75, -0.76, 2.9), (3.95, -0.8, 1.5), (4.0, -1.1, -0.05)],
        [(-1.2, 0.2, 7.2), (-2.1, 0.66, 6.6), (-3.0, 0.76, 5.4), (-3.5, 0.74, 3.8), (-3.2, 0.78, 2.2), (-3.6, 1.05, -0.05)],
        [(-0.7, 0.25, 7.2), (0.7, 0.7, 6.5), (2.2, 0.78, 5.7), (3.1, 0.74, 4.4), (3.3, 0.78, 2.6), (3.7, 0.84, 1.1), (3.5, 1.1, -0.05)],
        [(-1.3, 0.0, 7.3), (-2.6, 0.05, 6.95), (-3.8, -0.1, 6.1), (-4.12, 0.1, 4.5), (-4.05, -0.05, 2.6), (-4.15, 0.1, 1.0), (-4.35, -0.15, -0.05)],
    ]
    for i, c in enumerate(caminhos):
        grosso = 0.2 - 0.016 * i
        pts = suave(c, 4)
        d = Vector((i * 9.1, 4.2, 0))
        pts = [q + Vector((noise.noise(q * 1.3 + d), 0.25 * noise.noise(q * 1.7 - d), 0)) * 0.12 for q in pts]
        p.por("bark", cano(pts, lambda t, g=grosso: g * (1.0 - 0.55 * t) * (1.0 + 0.16 * math.sin(t * 23)) + 0.03 * max(0.0, t - 0.88) * 8, 8), p.vario(1.0, 0.1))
        meio = len(pts) // 2   # um ramo mais fino se solta de cada uma
        q = pts[meio]
        fino = [q, q + Vector((0.25, 0, -0.45)), q + Vector((0.18, 0, -1.0)), q + Vector((0.42, 0, -1.6))]
        p.por("bark", cano(suave(fino, 3), lambda t, g=grosso: g * 0.45 * (1.0 - 0.8 * t), 5), p.vario(0.9, 0.1))
    # A árvore baixa e torta em cima, e os arbustos: de longe é uma copa.
    tronco = suave([(-1.0, 0, 6.5), (-0.95, 0.05, 7.2), (-0.6, 0.0, 7.8), (-0.75, -0.05, 8.4)], 4)
    p.por("bark", cano(tronco, lambda t: 0.42 * (1 - 0.5 * t) + 0.3 * max(0.0, 0.3 - t), 10), 0.95)
    for a, b, c in (((-0.7, 0, 7.75), (-1.35, 0.15, 8.2), (-1.8, 0.1, 8.65)), ((-0.65, 0, 7.8), (0.1, -0.15, 8.15), (0.6, -0.1, 8.55))):
        p.por("bark", cano(suave([a, b, c], 3), lambda t: 0.17 * (1 - 0.5 * t), 7), 0.9)
    for c, r, n in (((-0.75, 0, 8.95), 1.15, 95), ((-2.05, 0.1, 8.65), 0.95, 65), ((0.75, -0.1, 8.55), 1.0, 70),
                    ((2.4, 0.05, 6.95), 0.72, 40), ((3.45, 0.0, 6.75), 0.6, 30), ((-3.3, 0.1, 6.85), 0.68, 36)):
        moita(p, c, r, n, 0.85 if r > 0.8 else 0.62, 0.8)
    for i in range(18):   # a hera caída pela face
        lado = p.rnd.choice((-1, 1))
        a = p.rnd.uniform(0.15, 1.2)
        x = lado * (RAIO + 0.75) * math.cos(a)
        z = MOLA + (RAIO + 0.75) * math.sin(a)
        frente = p.rnd.choice((-1, 1))
        for k in range(p.rnd.randint(2, 4)):
            if frente < 0 and lado > 0 and z - k * 0.36 < PLACA[1] + 0.7:
                break
            p.por("leaves", folha((x + p.rnd.uniform(-0.1, 0.1), frente * (f + 0.12), z - k * 0.36), (0, frente, 0.25), 0.5, p.rnd, 0.35),
                  tuple(v * p.rnd.uniform(0.7, 1.05) for v in p.rnd.choice(VERDES)))
    lugar_da_placa(p, "wood", (0.8, 0.62, 0.45), "bark", 1.0)
    p.reduzir("rock", 0.6)
    p.reduzir("moss", 0.35)
    p.abrir_vao()
    return p


TIJOLO = [(1.0, 1.0, 1.0), (1.12, 1.05, 1.0), (0.85, 0.82, 0.82), (1.05, 0.95, 0.88), (0.94, 0.98, 1.0)]


def viga_i(p, x0, x1, y, z0, alto, larga, material="iron", tom=1.0):
    """Uma viga de aço em I: as duas abas, a alma e as chapas em pé, com rebites."""
    aba = 0.045
    p.por(material, bloco(x0, x1, y - larga / 2, y + larga / 2, z0, z0 + aba, chanfro=0.006), tom)
    p.por(material, bloco(x0, x1, y - larga / 2, y + larga / 2, z0 + alto - aba, z0 + alto, chanfro=0.006), tom)
    p.por(material, bloco(x0, x1, y - 0.018, y + 0.018, z0 + aba, z0 + alto - aba, chanfro=0.0), tom)
    n = max(2, round((x1 - x0) / 1.05))
    for i in range(n + 1):
        x = x0 + 0.05 + (x1 - x0 - 0.1) * i / n
        p.por(material, bloco(x - 0.018, x + 0.018, y - larga / 2 + 0.015, y + larga / 2 - 0.015, z0 + aba, z0 + alto - aba, chanfro=0.0), tom)


def arch_galpoes():
    """Tijolo com a empena em degraus, vigas de aço rebitadas, o óculo de ferro e a roldana."""
    p = Peca("arch_galpoes", 31)
    topo = 6.2
    tom_tijolo = lambda q, n: tuple(v * (0.72 + 0.28 * min(1.0, q.z / 1.4)) for v in (1.0, 1.0, 1.0))
    p.por("brick", prisma(contorno_do_arco(RAIO + 0.06, FORA, topo + 0.45), -MEIO, MEIO, 0.012, passo=0.6), tom_tijolo)
    for lado in (-1, 1):
        x0, x1 = sorted((lado * RAIO, lado * (FORA + 0.08)))
        pilar(p, x0, x1, -MEIO - 0.08, MEIO + 0.08, 0.0, 0.62, 0.62, CINZA, chanfro=0.03)
        assentar(p, x0, x1, -MEIO - 0.1, MEIO + 0.1, 0.62, 0.74, CINZA, chanfro=0.03)
        # A pilastra de fora e as três fiadas que abrem embaixo da viga.
        a, b = sorted((lado * (FORA - 0.3), lado * (FORA + 0.05)))
        for f in (-1, 1):
            c0, c1 = sorted((f * (MEIO - 0.05), f * (MEIO + 0.06)))
            p.por("brick", bloco(a, b, c0, c1, 0.74, topo, chanfro=0.01), 0.96)
            c0, c1 = sorted((lado * RAIO, lado * (RAIO + 0.26)))
            d0, d1 = sorted((f * (MEIO - 0.05), f * (MEIO + 0.06)))
            p.por("brick", bloco(c0, c1, d0, d1, 0.74, MOLA - 0.1, chanfro=0.01), 0.98)
        for i in range(3):
            c0, c1 = sorted((lado * (RAIO + 0.95), lado * (FORA + 0.05 + 0.05 * (i + 1))))
            p.por("brick", bloco(c0, c1, -MEIO - 0.06 - 0.045 * (i + 1), MEIO + 0.06 + 0.045 * (i + 1), topo - 0.42 + i * 0.14, topo - 0.28 + i * 0.14, chanfro=0.008), p.vario(1.0, 0.08))
        assentar(p, *sorted((lado * RAIO, lado * (RAIO + 0.36))), -MEIO - 0.1, MEIO + 0.1, MOLA - 0.1, MOLA + 0.04, CINZA, chanfro=0.025)
    # O anel: duas voltas de tijolo em pé, um por um.
    for volta, (ri, ro, n) in enumerate(((RAIO, RAIO + 0.24, 43), (RAIO + 0.25, RAIO + 0.47, 47))):
        for k in range(n):
            a0, a1 = math.pi * k / n, math.pi * (k + 1) / n
            g = 0.004 / ri
            y = MEIO + (0.07 if volta == 0 else 0.045) + p.rnd.uniform(-0.006, 0.006)
            tom = tuple(v * p.rnd.uniform(0.8, 1.1) for v in ((0.74, 0.36, 0.26) if (k + volta) % 5 else (0.55, 0.3, 0.25)))
            p.por("stone", cunha(ri, ro, a0 + g, a1 - g, -y, y, 1, chanfro=0.007), tom)
    # As vigas, uma de cada lado, mais compridas que o muro.
    for y in (-MEIO - 0.13, MEIO + 0.13):
        viga_i(p, -4.42, 4.42, y, topo + 0.02, 0.4, 0.26)
        for i in range(21):
            x = -4.2 + 8.4 * i / 20
            for z in (topo + 0.105, topo + 0.335):
                p.por("iron", rebite(x, y + math.copysign(0.018, y), z, 0.024, math.copysign(1.0, y)), 1.15)
    # A empena em degraus, com capa de pedra.
    z = topo + 0.42
    for i, (x, h) in enumerate(((3.45, 0.42), (2.55, 0.42), (1.65, 0.45), (0.8, 0.42))):
        p.por("brick", bloco(-x, x, -0.4, 0.4, z, z + h, chanfro=0.01), 0.97)
        z += h
        dentro = (2.55, 1.65, 0.8, 0.0)[i]
        for lado in (-1, 1):
            c = sorted((lado * (dentro - 0.04 if dentro else 0.0), lado * (x + 0.07)))
            assentar(p, c[0], c[1], -0.48, 0.48, z, z + 0.1, CINZA, chanfro=0.025, torto=0.004)
    # O óculo: o vidro escuro com a cruz de ferro.
    oz = topo + 1.02
    for f in (-1, 1):
        for k in range(20):
            a0, a1 = math.tau * k / 20, math.tau * (k + 1) / 20
            c = sorted((f * 0.3, f * 0.46))
            p.por("stone", cunha(0.46, 0.62, a0 + 0.012, a1 - 0.012, c[0], c[1], 1, 0.0, oz, chanfro=0.008),
                  tuple(v * p.rnd.uniform(0.85, 1.1) for v in (0.74, 0.36, 0.26)))
        p.por("panel", prisma(arco(0.47, 0, math.tau * 23 / 24, 23, 0, oz), min(f * 0.3, f * 0.405), max(f * 0.3, f * 0.405)), 0.8)
        for a in (0, 1, 2, 3):
            d = Vector((math.cos(a * math.pi / 4), 0, math.sin(a * math.pi / 4))) * 0.46
            c = Vector((0, f * 0.42, oz))
            p.por("iron", barra(c - d, c + d, 0.03), 1.0)
        p.por("iron", girado([(0.0, -0.03), (0.09, -0.03), (0.09, 0.03), (0.0, 0.04)], 12), 1.0,
              lugar=Matrix.Translation((0, f * 0.43, oz)) @ Matrix.Rotation(math.pi / 2, 4, 'X'))
    # As chapas em X dos tirantes, nos pilares.
    for lado in (-1, 1):
        for f in (-1, 1):
            c = Vector((lado * 3.3, f * (MEIO + 0.02), 3.75))
            for a in (0.8, -0.8):
                d = Vector((math.cos(a), 0, math.sin(a))) * 0.3
                p.por("iron", barra(c - d, c + d, 0.05, 0.07), 1.0)
            p.por("iron", rebite(c.x, c.y + f * 0.02, c.z, 0.055, f), 1.2)
    # A roldana, do lado do centro, num braço de viga.
    p.por("iron", bloco(-2.25, -2.05, -1.55, -MEIO, topo + 0.46, topo + 0.62, chanfro=0.008), 1.0)
    p.por("iron", barra((-2.15, -1.35, topo + 0.62), (-2.15, -0.45, topo + 1.35), 0.05), 1.0)
    p.por("iron", girado([(0.0, -0.04), (0.17, -0.04), (0.14, 0.0), (0.17, 0.04), (0.0, 0.04)], 16), 1.1,
          lugar=Matrix.Translation((-2.15, -1.4, topo + 0.28)) @ Matrix.Rotation(math.pi / 2, 4, 'Y'))
    p.por("iron", barra((-2.15, -1.4, topo + 0.46), (-2.15, -1.4, topo + 0.24), 0.05), 1.0)
    gancho = [(-2.15, -1.55, topo + 0.28), (-2.15, -1.55, topo - 0.05), (-2.15, -1.5, topo - 0.2), (-2.15, -1.38, topo - 0.24), (-2.15, -1.32, topo - 0.12)]
    p.por("iron", cano(suave(gancho, 3), lambda t: 0.012 + 0.018 * max(0.0, t - 0.4), 6), 1.0)
    lugar_da_placa(p, "iron", 1.3, "iron", 0.9)
    p.abrir_vao()
    return p


def arch_torres():
    """Vidro e metal claro; em cima, lâminas de alturas diferentes, como os prédios de lá."""
    p = Peca("arch_torres", 47)
    topo = 6.25
    m = 0.05
    # O vidro: um corpo só, atrás da grade de metal.
    p.por("panel", prisma(contorno_do_arco(RAIO + 0.12, FORA - 0.05, topo, n=32), -MEIO + 0.07, MEIO - 0.07, passo=0.9),
          lambda q, n: 0.8 + 0.35 * noise.noise(Vector((math.floor(q.x / 0.9) * 3.1, 0.0, math.floor(q.z / 0.9) * 5.7))))
    for lado in (-1, 1):
        x0, x1 = sorted((lado * RAIO, lado * (FORA + 0.06)))
        p.por("concrete", bloco(x0, x1, -MEIO - 0.06, MEIO + 0.06, 0.0, 0.36, chanfro=0.03), 1.15)
        for x in (RAIO + m, 3.35, FORA - m):
            alto = topo if x > RAIO + 0.2 else MOLA
            for f in (-1, 1):
                if x == 3.35 and f < 0 and lado > 0:
                    p.por("metal", bloco(lado * x - 0.025, lado * x + 0.025, -MEIO, -MEIO + 0.1, PLACA[1] + 0.3, topo, chanfro=0.008), 1.0)
                    continue
                largo = 0.025 if x == 3.35 else m
                c = sorted((f * (MEIO - 0.1), f * MEIO))
                p.por("metal", bloco(lado * x - largo, lado * x + largo, c[0], c[1], 0.36, alto, chanfro=0.008), 1.0)
        p.por("metal", bloco(*sorted((lado * (FORA - 0.1), lado * (FORA - 0.01))), -0.03, 0.03, 0.36, topo, chanfro=0.006), 1.0)   # o montante de fora
        for z in (1.25, 2.1, MOLA, 3.8, 4.65, 5.5):   # as travessas
            d = (RAIO + 0.3) ** 2 - max(0.0, z - MOLA) ** 2
            dentro = math.sqrt(max(d, 0.0)) if z > MOLA else RAIO
            x0, x1 = sorted((lado * dentro, lado * FORA))
            for f in (-1, 1):
                if z == 1.25 and f < 0 and lado > 0:
                    continue
                c = sorted((f * (MEIO - 0.1), f * (MEIO - 0.005)))
                p.por("metal", bloco(x0, x1, c[0], c[1], z - 0.022, z + 0.022, chanfro=0.006), 1.0)
            x0, x1 = sorted((lado * (FORA - 0.1), lado * (FORA - 0.005)))
            p.por("metal", bloco(x0, x1, -MEIO + 0.05, MEIO - 0.05, z - 0.022, z + 0.022, chanfro=0.006), 1.0)
    # O anel: uma aba larga de metal claro, com um rasgo aceso no meio.
    perfil = [(0.0, -MEIO - 0.05), (0.3, -MEIO - 0.05), (0.3, -MEIO + 0.12), (0.12, -MEIO + 0.12), (0.12, MEIO - 0.12), (0.3, MEIO - 0.12), (0.3, MEIO + 0.05),
              (0.0, MEIO + 0.05), (0.0, 0.09), (0.05, 0.07), (0.05, -0.07), (0.0, -0.09)]
    reta = RAIO / math.cos(math.pi / 40 / 2)
    caminho = [(RAIO, 0.36, 1.0, 0.0), (RAIO, MOLA - 0.01, 1.0, 0.0)] + em_volta(reta, 0.0, math.pi, 40) + [(-RAIO, MOLA - 0.01, -1.0, 0.0), (-RAIO, 0.36, -1.0, 0.0)]
    p.por("metal", varrer(perfil, caminho), 1.05)
    luz = [(0.035, -0.06), (0.046, -0.06), (0.046, 0.06), (0.035, 0.06)]
    p.por("glow", varrer(luz, caminho), 1.0)
    # A laje de cima e as lâminas.
    p.por("metal", bloco(-FORA - 0.12, FORA + 0.12, -MEIO - 0.1, MEIO + 0.1, topo, topo + 0.14, chanfro=0.02), 1.08)
    laminas = [(-3.42, 0.92, 2.55, 0.25), (-2.52, 0.7, 1.75, -0.2), (-1.78, 0.6, 1.05, 0.12), (-1.1, 0.56, 0.6, 0.0), (1.02, 0.6, 0.55, 0.0),
               (1.72, 0.62, 1.2, -0.14), (2.45, 0.68, 2.05, 0.2), (3.38, 0.98, 3.3, -0.32)]
    base = topo + 0.14
    for i, (x, l, h, cai) in enumerate(laminas):
        f = 0.44 - 0.05 * (i % 2)
        esq, dir_ = (base + h - max(0.0, cai), base + h - max(0.0, -cai))
        x0, x1 = x - l / 2, x + l / 2
        k = p.rnd.uniform(0.75, 1.2)
        p.por("panel", prisma([(x0 + 0.03, base), (x1 - 0.03, base), (x1 - 0.03, dir_ - 0.03), (x0 + 0.03, esq - 0.03)], -f + 0.03, f - 0.03, passo=0.6), k)
        for px, alto in ((x0, esq), (x1, dir_)):
            for py in (-f, f):
                p.por("metal", bloco(px - 0.028, px + 0.028, py - 0.028, py + 0.028, base, alto, chanfro=0.006), 1.0)
        p.por("metal", prisma([(x0 - 0.05, esq - 0.03), (x1 + 0.05, dir_ - 0.03), (x1 + 0.05, dir_ + 0.05), (x0 - 0.05, esq + 0.05)], -f - 0.05, f + 0.05, 0.01), 1.08)
        z = base + 0.55
        while z < min(esq, dir_) - 0.25:
            for py in (-1, 1):
                c = sorted((py * (f - 0.04), py * (f + 0.01)))
                p.por("metal", bloco(x0, x1, c[0], c[1], z - 0.016, z + 0.016, chanfro=0.0), 0.95)
            for px in (x0, x1):
                p.por("metal", bloco(px - 0.012, px + 0.012, -f, f, z - 0.016, z + 0.016, chanfro=0.0), 0.95)
            z += 0.55
    for x, h in ((3.62, 3.35), (-3.5, 2.5)):   # as antenas
        p.por("metal", girado([(0.035, 0.0), (0.028, 0.5), (0.012, 0.52), (0.008, 1.15), (0.0, 1.17)], 8), 1.0, lugar=Matrix.Translation((x, 0, base + h - 0.15)))
    lugar_da_placa(p, "metal", 1.1, "metal", 0.85)
    p.abrir_vao()
    return p


REBOCO = (1.12, 0.62, 0.44)
CREME = (1.18, 1.06, 0.86)
AZUL = (0.10, 0.24, 0.62)


def arch_sobrados():
    """Reboco colorido, molduras claras, azulejo e a empena de curvas, com as pinhas nos cantos."""
    p = Peca("arch_sobrados", 59)
    topo = 6.2
    sujo = lambda q, n: tuple(v * (0.78 + 0.22 * min(1.0, q.z / 1.6)) * (1.0 + 0.10 * noise.noise(q * 0.9)) for v in REBOCO)
    p.por("plaster", prisma(contorno_do_arco(RAIO + 0.05, FORA, topo), -MEIO, MEIO, 0.02, passo=0.45), sujo)
    creme = lambda q, n: tuple(v * (0.86 + 0.14 * min(1.0, q.z / 1.2)) for v in CREME)
    for lado in (-1, 1):
        x0, x1 = sorted((lado * RAIO, lado * (FORA + 0.07)))
        p.por("plaster", bloco(x0, x1, -MEIO - 0.07, MEIO + 0.07, 0.0, 0.58, chanfro=0.025), creme)
        p.por("plaster", bloco(x0, x1, -MEIO - 0.1, MEIO + 0.1, 0.58, 0.68, chanfro=0.03), creme)
        for f in (-1, 1):   # o cunhal de fora, de pedras claras compridas e curtas
            for i, (z0, z1) in enumerate(fiadas(0.68, topo - 0.35, 0.42, p.rnd)):
                l = 0.42 if i % 2 else 0.28
                a, b = sorted((lado * (FORA - l), lado * (FORA + 0.035)))
                c0, c1 = sorted((f * (MEIO - 0.2), f * (MEIO + 0.035)))
                p.por("plaster", bloco(a, b, c0, c1, z0 + 0.012, z1 - 0.012, chanfro=0.016), tuple(v * p.rnd.uniform(0.93, 1.04) for v in CREME))
        a, b = sorted((lado * RAIO, lado * (RAIO + 0.4)))   # a imposta
        p.por("plaster", bloco(a, b, -MEIO - 0.09, MEIO + 0.09, MOLA - 0.2, MOLA - 0.1, chanfro=0.02), creme)
        p.por("plaster", bloco(a, b, -MEIO - 0.13, MEIO + 0.13, MOLA - 0.1, MOLA + 0.0, chanfro=0.025), creme)
    # A moldura do arco, em degraus, descendo até o chão.
    r = RAIO / math.cos(math.pi / 44 / 2)
    perfil = [(0.0, -MEIO - 0.055), (0.12, -MEIO - 0.055), (0.14, -MEIO - 0.08), (0.27, -MEIO - 0.08), (0.31, -MEIO - 0.03), (0.31, MEIO + 0.03),
              (0.27, MEIO + 0.08), (0.14, MEIO + 0.08), (0.12, MEIO + 0.055), (0.0, MEIO + 0.055)]
    p.por("plaster", varrer(perfil, em_volta(r, 0.0, math.pi, 44)), CREME)
    for lado in (-1, 1):
        a, b = sorted((lado * RAIO, lado * (RAIO + 0.27)))
        p.por("plaster", bloco(a, b, -MEIO - 0.055, MEIO + 0.055, 0.68, MOLA - 0.2, chanfro=0.012), creme)
    p.por("plaster", cunha(RAIO, RAIO + 0.52, math.pi / 2 - 0.075, math.pi / 2 + 0.075, -MEIO - 0.17, MEIO + 0.17, 2, chanfro=0.03), CREME)
    # A cornija.
    perfil = [(0.0, -MEIO), (0.0, -MEIO - 0.05), (0.07, -MEIO - 0.07), (0.12, -MEIO - 0.15), (0.19, -MEIO - 0.17), (0.22, -MEIO - 0.24), (0.3, -MEIO - 0.25),
              (0.3, MEIO + 0.25), (0.22, MEIO + 0.24), (0.19, MEIO + 0.17), (0.12, MEIO + 0.15), (0.07, MEIO + 0.07), (0.0, MEIO + 0.05), (0.0, MEIO)]
    p.por("plaster", varrer(perfil, reto(-FORA - 0.2, FORA + 0.2, topo - 0.04)), CREME)
    # A empena: sobe em duas curvas e fecha num arco pequeno.
    z = topo + 0.24
    direita = [(3.0, z)] + arco(0.95, -math.pi / 2, -math.pi, 10, 3.0, z + 1.13)[1:] \
        + [(1.85, z + 1.15)] + arco(0.75, 0.0, math.pi / 2, 8, 1.1, z + 1.15)[1:] + [(0.82, z + 1.9)] + arco(0.82, 0.0, math.pi / 2, 9, 0.0, z + 1.93)[1:]
    # A primeira curva desce de fora para dentro: da base larga até o degrau.
    direita = [(q[0], max(q[1], z)) for q in direita]
    esquerda = [(-x, h) for x, h in reversed(direita[:-1])]
    contorno = direita + esquerda
    p.por("plaster", prisma(contorno, -0.3, 0.3, 0.0, passo=0.45), sujo)
    caminho = []
    for i, (x, h) in enumerate(contorno):
        a, b = contorno[max(i - 1, 0)], contorno[min(i + 1, len(contorno) - 1)]
        t = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        caminho.append((x, h, t.y, -t.x))
    perfil = [(-0.05, -0.36), (0.05, -0.38), (0.1, -0.33), (0.1, 0.33), (0.05, 0.38), (-0.05, 0.36)]
    p.por("plaster", varrer(perfil, caminho), CREME)
    # O óculo de azulejo.
    oz = z + 1.1
    for f in (-1, 1):
        a, b = sorted((f * 0.28, f * 0.36))
        anel_claro = [(0.0, a), (0.1, a), (0.1, b), (0.0, b)]
        p.por("plaster", varrer(anel_claro, em_volta(0.5, 0.0, math.tau, 32, 0.0, oz), True), CREME)
        for k in range(12):
            a0, a1 = math.tau * k / 12, math.tau * (k + 1) / 12
            for ri, ro, cor in ((0.27, 0.5, AZUL if k % 2 else (1.3, 1.3, 1.25)), (0.12, 0.27, (1.3, 1.3, 1.25) if k % 2 else AZUL)):
                c = sorted((f * 0.29, f * 0.325))
                p.por("glaze", cunha(ri, ro, a0 + 0.008, a1 - 0.008, c[0], c[1], 1, 0.0, oz, chanfro=0.0), cor)
        c = sorted((f * 0.29, f * 0.33))
        p.por("glaze", prisma(arco(0.12, 0, math.tau * 11 / 12, 11, 0, oz), c[0], c[1]), (1.2, 0.85, 0.25))
    # As pinhas nos cantos e no alto.
    pinha = [(0.0, 0.0), (0.2, 0.0), (0.2, 0.06), (0.12, 0.1), (0.09, 0.18), (0.14, 0.24), (0.2, 0.34), (0.22, 0.46), (0.19, 0.6), (0.12, 0.74), (0.05, 0.84), (0.0, 0.9)]
    for lado in (-1, 1):
        x = lado * 3.58
        p.por("plaster", bloco(x - 0.33, x + 0.33, -0.33, 0.33, z - 0.02, z + 0.5, chanfro=0.02), sujo)
        p.por("plaster", bloco(x - 0.4, x + 0.4, -0.4, 0.4, z + 0.5, z + 0.62, chanfro=0.03), CREME)
        p.por("plaster", girado(pinha, 20, lambda a, i: 1.0 + (0.05 * math.cos(a * 10) if 5 <= i <= 9 else 0.0)), CREME, lugar=Matrix.Translation((x, 0, z + 0.62)))
    p.por("plaster", girado([(r * 0.8, h * 0.72) for r, h in pinha], 20), CREME, lugar=Matrix.Translation((0, 0, z + 2.8)))
    # Os azulejos: uma faixa em cada pilar, nas duas faces.
    lado_az = 0.15
    for lado in (-1, 1):
        for f in (-1, 1):
            for i in range(3):
                for k in range(7):
                    x = lado * (3.3 + (i - 1) * lado_az)
                    zc = 3.35 + (k + 0.5) * lado_az
                    c = sorted((f * (MEIO - 0.02), f * (MEIO + 0.016)))
                    claro = (1.3, 1.3, 1.25)
                    escuro = (i + k) % 2 == 0
                    m = lado_az / 2 - 0.005
                    p.por("glaze", bloco(x - m, x + m, c[0], c[1], zc - m, zc + m, chanfro=0.0), AZUL if escuro else claro)
                    c = sorted((f * (MEIO - 0.02), f * (MEIO + 0.021)))
                    d = 0.042
                    p.por("glaze", prisma([(x - d, zc), (x, zc - d), (x + d, zc), (x, zc + d)], c[0], c[1]), claro if escuro else AZUL)
    # As telhas que cobrem a cornija, dos dois lados da empena.
    for lado in (-1, 1):
        for f in (-1, 1):
            for i in range(11):
                x = lado * (0.14 + i * 0.285)
                a = Vector((x, f * 0.34, z + 0.17))
                b = Vector((x, f * (MEIO + 0.3), z + 0.03))
                p.por("tiles", cano([a, b], 0.105, 8, 0.75), p.vario(1.0, 0.12))
    lugar_da_placa(p, "glaze", (1.3, 1.3, 1.25), "glaze", AZUL)
    p.abrir_vao()
    return p


def arch_gate():
    """O portão de ferro fechado: duas folhas que enchem o vão dos cinco arcos."""
    p = Peca("arch_gate", 61)
    r = RAIO - 0.03
    # O quadro, que segue a curva, e o encontro das duas folhas.
    q = 0.032
    perfil = [(-q * 2, -q), (0.0, -q), (0.0, q), (-q * 2, q)]
    n = 32
    caminho = [(r, 0.05, 1.0, 0.0), (r, MOLA, 1.0, 0.0)] + em_volta(r, 0.0, math.pi, n)[1:-1] + [(-r, MOLA, -1.0, 0.0), (-r, 0.05, -1.0, 0.0)]
    p.por("iron", varrer(perfil, caminho))
    alto = lambda x: MOLA + math.sqrt(max(0.0, r * r - x * x))
    for lado in (-1, 1):
        p.por("iron", bloco(lado * 0.045 - 0.03, lado * 0.045 + 0.03, -0.035, 0.035, 0.05, alto(0) - 0.03, chanfro=0.008))
        for z in (0.12, 1.02, 1.24, MOLA - 0.05, MOLA + 0.17):   # as travessas
            d = r * r - max(0.0, z - MOLA) ** 2
            a, b = sorted((lado * 0.05, lado * (math.sqrt(d) - 0.03)))
            p.por("iron", bloco(a, b, -0.03, 0.03, z - 0.022, z + 0.022, chanfro=0.006))
        for i in range(17):   # as barras
            x = lado * (0.20 + i * 0.152)
            p.por("iron", girado([(0.014, 0.12), (0.014, MOLA - 0.05)], 6), lugar=Matrix.Translation((x, 0, 0)))
            p.por("iron", girado([(0.0, -0.03), (0.026, 0.0), (0.0, 0.03)], 6), lugar=Matrix.Translation((x, 0, 2.05)))
            if i < 16:   # os aros entre as duas travessas de baixo, e a barra curta que protege o pé
                meio = x + lado * 0.076
                p.por("iron", varrer([(-0.007, -0.008), (0.007, -0.008), (0.007, 0.008), (-0.007, 0.008)], em_volta(0.066, 0, math.tau, 12, meio, 1.13), True))
                p.por("iron", girado([(0.011, 0.12), (0.011, 0.62), (0.03, 0.66), (0.0, 0.78)], 6), lugar=Matrix.Translation((meio, 0, 0)))
        for i in range(8):   # a meia-lua: raios que saem do meio
            a = math.pi / 2 - lado * (math.pi / 2) * (i + 0.6) / 8.4
            c = Vector((0, 0, MOLA + 0.17))
            d = Vector((math.cos(a), 0, math.sin(a)))
            fim = r - 0.06 - 0.17 * d.z
            p.por("iron", cano([c + d * 0.62, c + d * fim], 0.013, 6))
            if i < 7:
                b = a - lado * math.pi / 2 / 8.4 / 2
                e = Vector((math.cos(b), 0, math.sin(b)))
                m1 = c + e * 1.95
                p.por("iron", voluta(m1.x, m1.z, 0.182, 0.0, lado, b + math.pi, 1.3, 0.013))
                m2 = c + e * 1.25
                p.por("iron", voluta(m2.x, m2.z, 0.116, 0.0, -lado, b, 1.2, 0.011))
        for rr in (0.62, 1.55):
            a0, a1 = (0.03, math.pi / 2) if lado > 0 else (math.pi / 2, math.pi - 0.03)
            p.por("iron", varrer([(-0.014, -0.016), (0.014, -0.016), (0.014, 0.016), (-0.014, 0.016)], em_volta(rr, a0, a1, 14, 0.0, MOLA + 0.17)))
        # A fechadura e a maçaneta, à altura da mão.
        p.por("iron", bloco(*sorted((lado * 0.02, lado * 0.17)), -0.05, 0.05, 1.0, 1.26, chanfro=0.012), 1.2)
        for f in (-1, 1):
            p.por("iron", girado([(0.0, 0.0), (0.035, 0.0), (0.02, 0.03), (0.04, 0.06), (0.03, 0.09), (0.0, 0.1)], 10), 1.4,
                  lugar=Matrix.Translation((lado * 0.1, f * 0.05, 1.16)) @ Matrix.Rotation(math.pi / 2 * -f, 4, 'X'))
        for z in (0.55, 2.45):   # as dobradiças
            p.por("iron", girado([(0.0, -0.09), (0.035, -0.09), (0.035, 0.09), (0.0, 0.1)], 8), 1.1, lugar=Matrix.Translation((lado * (r - 0.01), -0.045, z)))
    return p


# --- A arcada ------------------------------------------------------------------

def arcade():
    """Um módulo de 2 m da arcada: o arco, o forro da galeria e o chão da sacada em cima."""
    p = Peca("arcade", 71)
    vao, mola, meia = 0.7, 1.8, 0.22
    topo = 2.96
    p.por("stone", prisma(contorno_do_arco(vao + 0.03, 0.999, topo, mola, 16), -meia + 0.02, meia - 0.02), 0.42)
    # A junta com o módulo vizinho cai no meio do pilar: a pedra vai até a divisa, sem folga.
    def meia_pedra(lado, z0, z1, mais=0.0, chanfro=0.02):
        a, b = sorted((lado * (vao - mais), lado * 1.0))
        s = p.rnd.uniform(-0.006, 0.006)
        p.por("stone", bloco(a, b, -meia - mais + s, meia + mais, z0 + JUNTA * 0.7, z1 - JUNTA * 0.7, p.rnd, chanfro, 0.0), pedra_tom(p, AREIA))
    for lado in (-1, 1):
        meia_pedra(lado, 0.0, 0.26, 0.05, 0.03)
        for z0, z1 in ((0.26, 0.62), (0.62, 0.92), (0.92, 1.30), (1.30, mola - 0.14)):   # iguais nos dois lados: a fiada continua no vizinho
            meia_pedra(lado, z0, z1)
        meia_pedra(lado, mola - 0.14, mola - 0.05, 0.04, 0.022)
        meia_pedra(lado, mola - 0.05, mola + 0.02, 0.07, 0.022)
    anel(p, vao, vao + 0.27, 11, -meia - 0.025, meia + 0.02, AREIA, 0.07, cz=mola, chanfro=0.014)
    for z0, z1 in ((mola + 0.02, 2.13), (2.13, 2.42), (2.42, 2.72), (2.72, topo)):
        d = (vao + 0.22) ** 2 - (z1 - mola) ** 2
        dentro = math.sqrt(d) if d > 0 else 0.0
        faixas = ((dentro, 1.0), (-1.0, -dentro)) if dentro > 0.03 else ((-1.0, -0.34), (-0.34, 0.34), (0.34, 1.0))
        for a, b in faixas:
            s = p.rnd.uniform(-0.008, 0.008)
            e0, e1 = (0.0 if abs(k) > 0.999 else JUNTA * 0.7 for k in (a, b))
            p.por("stone", bloco(a + e0, b - e1, -meia + s, meia, z0 + JUNTA * 0.7, z1 - JUNTA * 0.7, p.rnd, 0.018, 0.0), pedra_tom(p, AREIA))
    # A sacada: a laje com a borda moldada, em cima de mísulas.
    laje = [(-0.95, 3.05), (-0.93, 3.02), (-0.86, 3.0), (-0.84, topo), (0.22, topo), (0.22, 3.16), (-0.94, 3.16), (-0.95, 3.14)]
    bm = bmesh.new()
    a = [bm.verts.new((-1.0, y, z)) for y, z in laje]
    b = [bm.verts.new((1.0, y, z)) for y, z in laje]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    for i in range(len(laje)):
        j = (i + 1) % len(laje)
        bm.faces.new((a[j], a[i], b[i], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.x - e.verts[1].co.x) > 1.0], cuts=3)
    p.por("stone", bm, (1.1, 0.97, 0.78))
    curva = [(0.0, 0.0), (0.07, 0.02), (0.12, 0.09), (0.16, 0.2), (0.3, 0.27), (0.5, 0.3), (0.58, 0.36), (0.58, 0.46), (0.0, 0.46)]
    for lado in (-1, 1):
        x0, x1 = sorted((lado * 0.87, lado * 0.999))
        bm = bmesh.new()
        a = [bm.verts.new((x0, -meia - y + 0.01, topo - 0.46 + z)) for y, z in curva]
        b = [bm.verts.new((x1, -meia - y + 0.01, topo - 0.46 + z)) for y, z in curva]
        bm.faces.new(a)
        bm.faces.new(list(reversed(b)))
        for i in range(len(curva)):
            j = (i + 1) % len(curva)
            bm.faces.new((a[j], a[i], b[i], b[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        p.por("stone", bm, (1.05, 0.92, 0.73))
    # O forro de madeira da galeria.
    for i in range(6):
        y0 = 0.2 + i * 0.262
        p.por("wood", bloco(-1.0, 1.0, y0 + 0.004, y0 + 0.258, 2.86, 2.9, chanfro=0.006), p.vario(0.8, 0.12))
    for x in (-0.5, 0.5):
        p.por("wood", barra((x, 0.18, 2.79), (x, 1.76, 2.79), 0.12, 0.15, 0.012), (0.72, 0.58, 0.48))
    return p


# --- A fonte ---------------------------------------------------------------------

def fountain():
    """Baixa, para a vila aparecer por cima dela. A beira é um banco em volta."""
    p = Peca("fountain", 83)
    volta = math.tau
    def roda(ri, ro, z0, z1, quantas, cores, torto=0.0, chanfro=0.018, n=3, desvio=0.0, folga=0.008, salta=0.0):
        for k in range(quantas):
            a0, a1 = volta * (k + desvio) / quantas, volta * (k + 1 + desvio) / quantas
            g = folga / ro
            s = p.rnd.uniform(-salta, salta)
            p.por("stone", deitada(prisma(arco(ri, a0 + g, a1 - g, n) + arco(ro + s, a1 - g, a0 + g, n), z0, z1, chanfro)), pedra_tom(p, cores, 0.06))
    beira = 0.1
    roda(2.8, 3.08, 0.0, 0.11, 16, AREIA, chanfro=0.03, desvio=0.5)
    p.por("stone", girado([(2.88, 0.0), (2.88, ASSENTO - beira + 0.02)], 64), 0.4)
    for z0, z1, d in ((0.11, 0.225, 0.0), (0.225, ASSENTO - beira, 0.5)):
        roda(2.7, 2.93, z0 + 0.004, z1 - 0.004, 32, AREIA, desvio=d, n=2, salta=0.012, chanfro=0.012)
    for k in range(8):   # as pilastras
        a = volta * (k + 0.5) / 8
        p.por("stone", bloco(-0.17, 0.17, -0.09, 0.09, 0.02, ASSENTO - beira - 0.002, p.rnd, 0.018), pedra_tom(p, AREIA[:3]),
              lugar=Matrix.Rotation(a, 4, 'Z') @ Matrix.Translation((2.95, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, 'Z'))
    roda(2.56, 3.1, ASSENTO - beira, ASSENTO, 16, [(1.2, 1.07, 0.87), (1.12, 0.99, 0.80), (1.24, 1.12, 0.93)], chanfro=0.022, n=4)
    # O tanque por dentro: a parede e o fundo claro, que se vê pela água.
    p.por("stone", girado([(2.62, ASSENTO - 0.03), (2.6, 0.08), (0.0, 0.07)], 48), (0.66, 0.74, 0.72))
    # O pé, a coluna em gomos e a taça.
    p.por("stone", girado([(0.74, 0.06), (0.74, 0.3), (0.7, 0.34), (0.62, 0.36), (0.58, 0.42), (0.0, 0.42)], 8, desvio=0.5), (1.02, 0.9, 0.72))
    p.por("stone", girado([(0.46, 0.4), (0.46, 0.46), (0.38, 0.49), (0.27, 0.55), (0.24, 0.62), (0.28, 0.69), (0.36, 0.74), (0.36, 0.77)], 40,
                          lambda a, i: 1.0 + (0.035 * math.cos(a * 10) if 3 <= i <= 5 else 0.0)), (1.1, 0.96, 0.77))
    gomos = lambda a, i: 1.0 + (0.0, 0.05, 0.05, 0.035, 0.012, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)[i] * abs(math.cos(a * 8)) ** 0.6
    p.por("stone", girado([(0.3, 0.755), (0.52, 0.78), (0.75, 0.84), (0.88, 0.92), (0.96, 0.955), (1.0, 0.985), (0.99, 1.02), (0.92, 1.025), (0.86, 0.97), (0.5, 0.9), (0.0, 0.89)],
                          80, gomos), (1.16, 1.03, 0.84))
    p.por("stone", girado([(0.2, 0.88), (0.17, 0.94), (0.1, 0.98), (0.09, 1.02), (0.13, 1.045), (0.13, 1.07), (0.06, 1.095), (0.0, 1.1)], 20), (1.1, 0.97, 0.78))
    return p


# --- As miudezas da praça ----------------------------------------------------------

MADEIRA = (0.92, 0.66, 0.46)


def bench():
    """Banco de dois lugares: ripas de madeira e pés de ferro com volutas. O assento é o da pose."""
    p = Peca("bench", 91)
    p.oclusao = 0.6
    meia = 0.88
    # A curva de perfil por onde vão as ripas: (y, z), da frente do assento ao alto do encosto.
    for y, z, giro, larga in ((-0.215, ASSENTO - 0.03, 0.18, 0.08), (-0.115, ASSENTO - 0.0175, 0.0, 0.092), (-0.012, ASSENTO - 0.0175, 0.0, 0.092), (0.09, ASSENTO - 0.0175, 0.0, 0.092),
                              (0.185, ASSENTO + 0.115, 1.36, 0.085), (0.21, ASSENTO + 0.225, 1.33, 0.085), (0.24, ASSENTO + 0.335, 1.30, 0.085), (0.272, ASSENTO + 0.445, 1.27, 0.1)):
        bm = comum.tabua(meia * 2, larga, 0.035, p.rnd.randint(1, 9999), chanfro=0.008, torto=0.0)
        for nome in ("gA", "gB"):
            bm.loops.layers.uv.remove(bm.loops.layers.uv[nome])
        p.por("wood", bm, tuple(v * p.rnd.uniform(0.86, 1.1) for v in MADEIRA), lugar=Matrix.Translation((0, y, z)) @ Matrix.Rotation(giro, 4, 'X'))
    for x in (-0.74, 0.74):
        g = 0.021
        partes = [
            [(-0.25, 0.012), (-0.225, 0.05), (-0.17, 0.16), (-0.185, 0.3), (-0.2, ASSENTO - 0.075)],          # o pé da frente
            [(0.3, 0.012), (0.27, 0.05), (0.17, 0.17), (0.15, 0.3), (0.135, ASSENTO - 0.06), (0.21, ASSENTO + 0.1), (0.275, ASSENTO + 0.33), (0.315, ASSENTO + 0.5)],   # o de trás, que vira encosto
            [(-0.225, ASSENTO - 0.07), (-0.05, ASSENTO - 0.055), (0.14, ASSENTO - 0.055)],
            [(-0.21, ASSENTO - 0.06), (-0.245, ASSENTO + 0.09), (-0.24, ASSENTO + 0.2), (-0.12, ASSENTO + 0.235), (0.08, ASSENTO + 0.21), (0.245, ASSENTO + 0.24)],   # o braço
        ]
        for c in partes:
            p.por("iron", cano(suave([(x, y, z) for y, z in c], 4), g, 8, 0.8))
        em_pe = Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, 'Z')
        p.por("iron", voluta(0.0, 0.24, 0.085, 0.0, 1.0, 0.0, 1.4, 0.014, 6), lugar=em_pe)
        p.por("iron", voluta(-0.265, ASSENTO + 0.165, 0.045, 0.0, -1.0, 1.5, 1.2, 0.015, 6), lugar=em_pe)
        for y in (-0.255, 0.305):   # as sapatas
            p.por("iron", bloco(x - 0.04, x + 0.04, y - 0.045, y + 0.045, 0.0, 0.025, chanfro=0.008))
    p.por("iron", cano([(-0.74, 0.05, 0.2), (0.74, 0.05, 0.2)], 0.011, 6))
    return p


LAMPIAO = 3.35    # a altura da chama


def lampiao(p, z, k=1.0, x=0.0, y=0.0):
    """A cabeça de um lampião de quatro faces: a grade em "iron" e o vidro em "glass"."""
    lugar = Matrix.Translation((x, y, z)) @ Matrix.Scale(k, 4)
    por = lambda mat, bm, tom=1.0: p.por(mat, bm, tom, lugar=lugar)
    q = math.sqrt(2.0)
    b, t = 0.115, 0.205          # a meia largura embaixo e em cima
    por("iron", girado([(0.03, -0.12), (0.05, -0.07), (0.03, -0.03), (b * q, 0.0), ((b + 0.012) * q, 0.012), ((b + 0.012) * q, 0.03), (0.0, 0.03)], 4, desvio=0.5))
    por("glass", girado([(b * q * 0.98, 0.03), (t * q * 0.96, 0.44)], 4, desvio=0.5))
    for sx in (-1, 1):
        for sy in (-1, 1):
            por("iron", barra((sx * b, sy * b, 0.02), (sx * t, sy * t, 0.45), 0.022))
    for a in range(4):   # a travessa fina no meio de cada vidro
        m = Matrix.Rotation(a * math.pi / 2, 4, 'Z')
        d = (b + t) / 2 + 0.03
        bm = barra((-d + 0.02, -d, 0.27), (d - 0.02, -d, 0.27), 0.012)
        p.por("iron", bm, lugar=lugar @ m)
        bm = barra((0, -b, 0.03), (0, -t, 0.45), 0.012)
        p.por("iron", bm, lugar=lugar @ m)
    por("iron", girado([(0.0, 0.43), (t * q, 0.43), ((t + 0.035) * q, 0.445), ((t + 0.035) * q, 0.47), (0.2, 0.55), (0.105, 0.62), (0.0, 0.62)], 4, desvio=0.5))
    por("iron", girado([(0.075, 0.6), (0.085, 0.64), (0.085, 0.69), (0.1, 0.7), (0.05, 0.745), (0.018, 0.76), (0.03, 0.79), (0.0, 0.86)], 12))


def lamp_post():
    """O lampião da praça: coluna de ferro em gomos, braço para a escada e a cabeça de vidro."""
    p = Peca("lamp_post", 97)
    p.por("stone", girado([(0.27, 0.0), (0.27, 0.07), (0.25, 0.1), (0.0, 0.1)], 8, desvio=0.5), pedra_tom(p, CINZA))
    p.por("iron", girado([(0.19, 0.1), (0.19, 0.18), (0.165, 0.22), (0.15, 0.5), (0.165, 0.54), (0.165, 0.58), (0.12, 0.64), (0.09, 0.74), (0.105, 0.78), (0.105, 0.81), (0.07, 0.84)], 8, desvio=0.5))
    p.por("iron", girado([(0.062, 0.8), (0.058, 1.4), (0.048, 2.6)], 24, lambda a, i: 1.0 + 0.08 * math.cos(a * 8)))
    p.por("iron", girado([(0.05, 1.66), (0.072, 1.69), (0.072, 1.72), (0.05, 1.75)], 14))
    p.por("iron", girado([(0.05, 2.56), (0.075, 2.6), (0.075, 2.64), (0.045, 2.69), (0.038, 2.9), (0.06, 2.96), (0.03, 3.02)], 14))
    p.por("iron", cano([(-0.34, 0, 2.76), (0.34, 0, 2.76)], 0.014, 7))
    for lado in (-1, 1):
        p.por("iron", girado([(0.0, -0.028), (0.028, 0.0), (0.0, 0.028)], 8), lugar=Matrix.Translation((lado * 0.35, 0, 2.76)))
        p.por("iron", voluta(lado * 0.115, 2.685, 0.062, 0.0, lado, math.pi / 2, 1.2, 0.01, 5))
        c = suave([(lado * 0.045, 0, 2.86), (lado * 0.16, 0, 2.92), (lado * 0.14, 0, 3.05), (lado * 0.09, 0, 3.12)], 4)
        p.por("iron", cano(c, 0.011, 6))
    lampiao(p, LAMPIAO - 0.23)
    return p


def awning():
    """O toldo de uma janela ou porta (um módulo de 2 m): a lona em listras, com a barra recortada.
    As listras coloridas seguem o tom da cópia; as claras, não."""
    p = Peca("awning", 101)
    p.oclusao = 0.4
    n = 8
    meia = 0.96
    alto, baixo, sai = 2.98, 2.5, 1.12
    passo = meia * 2 / n
    def perfil(t):   # a lona cede um pouco entre a parede e a barra
        return -0.03 - t * sai, alto + (baixo - alto) * t - 0.05 * math.sin(math.pi * t)
    for i in range(n):
        x0 = -meia + i * passo
        cor = i % 2 == 0
        bm = bmesh.new()
        camada = bm.loops.layers.uv.new("UVMap")
        cima, corre = [], 0.0
        cortes_t = [k / 5 for k in range(6)]
        fileiras = [(*perfil(t),) for t in cortes_t]
        fileiras.append((-0.045 - sai, baixo - 0.03))
        for y, z in fileiras:
            cima.append([bm.verts.new((x0 + passo * u / 4, y - 0.004 * math.sin(math.pi * u / 4), z)) for u in range(5)])
        y = -0.05 - sai   # a barra: um recorte redondo por listra
        cima.append([bm.verts.new((x0 + passo * u / 4, y, baixo - 0.11 - 0.075 * math.sin(math.pi * u / 4))) for u in range(5)])
        for a, b in zip(cima, cima[1:]):
            for u in range(4):
                f = bm.faces.new((a[u], b[u], b[u + 1], a[u + 1]))
                for canto in f.loops:
                    q = canto.vert.co
                    canto[camada].uv = (q.x * KIT_UV, (q.z - q.y) * KIT_UV)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        if sum(f.normal.z for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.008)
        p.por("cloth", bm, 1.0 if cor else (1.12, 1.04, 0.88), 1.0 if cor else 0.0)
    g = 0.013
    p.por("iron", cano([(-meia, -0.03, alto - 0.02), (meia, -0.03, alto - 0.02)], g, 6))
    p.por("iron", cano([(-meia, -0.03 - sai, baixo - 0.02), (meia, -0.03 - sai, baixo - 0.02)], g, 6))
    for lado in (-1, 1):
        x = lado * (meia - 0.03)
        p.por("iron", cano([(x, 0.0, baixo - 0.12), (x, -0.03 - sai, baixo - 0.02)], g, 6))
        p.por("iron", cano([(x, -0.03, alto - 0.03), (x, *perfil(0.5)[:1], perfil(0.5)[1] - 0.025), (x, -0.03 - sai, baixo - 0.02)], g * 0.8, 5))
        p.por("iron", bloco(x - 0.03, x + 0.03, -0.02, 0.0, baixo - 0.2, baixo - 0.04, chanfro=0.006))
    return p


def cafe_table():
    p = Peca("cafe_table", 103)
    p.oclusao = 0.35
    for i, (y0, y1) in enumerate(cortes(-0.36, 0.36, 0.12, random.Random(5))):   # o tampo redondo, de tábuas
        pts = []
        for y, volta in ((y0 + 0.002, 1), (y1 - 0.002, -1)):
            m = math.sqrt(max(0.0, 0.355 ** 2 - y * y))
            pts += [(-m * volta, y), (m * volta, y)]
        bm = deitada(prisma(pts, 0.712, 0.74, 0.004))
        p.por("wood", bm, tuple(v * p.rnd.uniform(0.85, 1.1) for v in MADEIRA))
    bm = girado([(0.352, 0.706), (0.372, 0.706), (0.372, 0.743), (0.352, 0.743), (0.352, 0.706)], 28)
    p.por("iron", bm)
    p.por("iron", girado([(0.0, 0.69), (0.14, 0.69), (0.14, 0.71), (0.0, 0.712)], 12))
    p.por("iron", girado([(0.05, 0.1), (0.045, 0.16), (0.026, 0.2), (0.024, 0.4), (0.036, 0.43), (0.024, 0.46), (0.024, 0.62), (0.06, 0.69)], 12))
    for k in range(4):
        m = Matrix.Rotation(math.tau * (k + 0.5) / 4, 4, 'Z')
        c = suave([(0.02, 0, 0.17), (0.1, 0, 0.16), (0.22, 0, 0.05), (0.3, 0, 0.015)], 4)
        p.por("iron", cano(c, lambda t: 0.019 - 0.005 * t, 7), lugar=m)
        p.por("iron", girado([(0.0, 0.0), (0.028, 0.0), (0.024, 0.02), (0.0, 0.024)], 8), lugar=m @ Matrix.Translation((0.3, 0, 0)))
        c = suave([(0.13, 0, 0.695), (0.1, 0, 0.6), (0.03, 0, 0.53)], 3)
        p.por("iron", cano(c, 0.009, 5), lugar=m)
    # Duas xícaras e um vasinho.
    louca = (1.3, 1.27, 1.2)
    for x, y in ((-0.17, 0.05), (0.15, -0.14)):
        lugar = Matrix.Translation((x, y, 0.74))
        p.por("glaze", girado([(0.0, 0.004), (0.045, 0.004), (0.07, 0.014), (0.045, 0.012), (0.024, 0.012), (0.034, 0.03), (0.04, 0.062), (0.035, 0.062), (0.03, 0.05)], 14), louca, lugar=lugar)
        p.por("glaze", girado([(0.032, 0.05), (0.0, 0.05)], 14), (0.22, 0.12, 0.07), lugar=lugar)
    vaso = Matrix.Translation((0.05, 0.13, 0.74))
    p.por("glaze", girado([(0.0, 0.0), (0.03, 0.0), (0.042, 0.03), (0.03, 0.075), (0.018, 0.1), (0.024, 0.115), (0.0, 0.11)], 12), (0.35, 0.55, 0.75), lugar=vaso)
    for k in range(5):
        a = k * 2.4
        alto = 0.17 + 0.02 * (k % 3)
        d = Vector((math.cos(a), math.sin(a), 0)) * 0.035
        p.por("petals", cano([(0, 0, 0.1), (d.x, d.y, alto)], 0.003, 4), (0.25, 0.4, 0.14), lugar=vaso)
        flor(p, vaso @ Vector((d.x, d.y, alto)), d + Vector((0, 0, 0.06)), 0.028, 1.0, 1.0)
    return p


def cafe_chair():
    """Cadeira de ferro e ripas; olha para o +Z da Godot (a mesa fica na frente)."""
    p = Peca("cafe_chair", 107)
    p.oclusao = 0.5
    for k in range(5):   # o assento
        y = -0.165 + k * 0.083
        p.por("wood", bloco(-0.2 + 0.004 * k, 0.2 - 0.004 * k, y - 0.037, y + 0.037, ASSENTO - 0.022, ASSENTO, chanfro=0.007), tuple(v * p.rnd.uniform(0.86, 1.1) for v in MADEIRA))
    for z, y in ((0.64, 0.232), (0.74, 0.25), (0.84, 0.268)):   # o encosto
        p.por("wood", bloco(-0.185, 0.185, y - 0.012, y + 0.01, z - 0.038, z + 0.038, chanfro=0.007), tuple(v * p.rnd.uniform(0.86, 1.1) for v in MADEIRA))
    g = 0.0115
    for lado in (-1, 1):
        x = lado * 0.19
        p.por("iron", cano(suave([(x * 1.08, 0.27, 0.0), (x, 0.2, 0.25), (x, 0.195, ASSENTO), (x, 0.235, 0.62), (x, 0.285, 0.87)], 4), g, 7))
        p.por("iron", cano(suave([(x * 1.08, -0.2, 0.0), (x, -0.17, 0.25), (x, -0.175, ASSENTO - 0.03)], 4), g, 7))
        p.por("iron", cano([(x, -0.19, ASSENTO - 0.034), (x, 0.2, ASSENTO - 0.034)], g, 7))
        p.por("iron", cano([(x, -0.172, 0.2), (x, 0.212, 0.2)], g * 0.75, 6))
    for y in (-0.18, 0.197):
        p.por("iron", cano([(-0.19, y, ASSENTO - 0.034), (0.19, y, ASSENTO - 0.034)], g, 7))
    p.por("iron", cano(suave([(-0.19, 0.285, 0.87), (-0.1, 0.292, 0.925), (0.1, 0.292, 0.925), (0.19, 0.285, 0.87)], 4), g, 7))
    p.por("iron", cano([(-0.19, 0.02, 0.2), (0.19, 0.02, 0.2)], g * 0.75, 6))
    return p


def flor(p, onde, normal, raio, tom=1.0, pinta=1.0):
    """Uma flor de cinco pétalas, com o miolo amarelo. A pétala segue o tom da cópia."""
    n = Vector(normal).normalized()
    u = n.orthogonal().normalized()
    v = n.cross(u)
    o = Vector(onde)
    bm = bmesh.new()
    giro = p.rnd.uniform(0, 1.2)
    centro = bm.verts.new(o)
    for k in range(5):
        a = giro + math.tau * k / 5
        ponto = lambda da, r, h: bm.verts.new(o + (u * math.cos(a + da) + v * math.sin(a + da)) * raio * r + n * raio * h)
        a1, a2, a3 = ponto(-0.5, 0.75, 0.22), ponto(0.0, 1.05, 0.12), ponto(0.5, 0.75, 0.22)
        bm.faces.new((centro, a1, a2, a3))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=raio * 0.05)
    p.por("petals", bm, tom, pinta)
    m = Matrix.Translation(o + n * raio * 0.1) @ n.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    p.por("petals", girado([(raio * 0.26, 0.0), (raio * 0.2, raio * 0.16), (0.0, raio * 0.22)], 6), (1.25, 0.85, 0.2), lugar=m)


def flower_box():
    """A floreira da sacada e da janela: a caixa de madeira, a folhagem caída e as flores no tom da cópia."""
    p = Peca("flower_box", 109)
    p.oclusao = 0.45
    l, f, h = 0.58, 0.125, 0.2
    for y in (-f, f):
        for z in (0.055, 0.15):
            p.por("wood", bloco(-l, l, y - 0.012, y + 0.012, z - 0.045, z + 0.045, chanfro=0.006), tuple(v * p.rnd.uniform(0.7, 0.9) for v in MADEIRA))
    for x in (-l, l):
        p.por("wood", bloco(x - 0.012, x + 0.012, -f - 0.012, f + 0.012, 0.01, h, chanfro=0.006), tuple(v * 0.78 for v in MADEIRA))
    p.por("wood", bloco(-l, l, -f, f, 0.0, 0.02, chanfro=0.0), 0.5)
    for x in (-0.4, 0.4):   # as cintas de ferro
        p.por("iron", bloco(x - 0.015, x + 0.015, -f - 0.02, f + 0.02, -0.008, h + 0.004, chanfro=0.004))
    p.por("petals", bloco(-l + 0.01, l - 0.01, -f + 0.01, f - 0.01, h - 0.05, h - 0.03, chanfro=0.0), (0.14, 0.09, 0.06))   # a terra
    for i in range(34):
        x = -l + 0.05 + (2 * l - 0.1) * (i + 0.5) / 34
        t = i % 3
        if t == 2:     # cai pela frente
            c, n = (x, -f - 0.055, h - 0.03 - p.rnd.uniform(0, 0.09)), (p.rnd.uniform(-0.3, 0.3), -1, 0.3)
        else:
            c, n = (x, p.rnd.uniform(-0.08, 0.08), h + p.rnd.uniform(0.02, 0.11)), (p.rnd.uniform(-0.5, 0.5), p.rnd.uniform(-1.0, 0.3), 0.8)
        cor = p.rnd.choice(VERDES)
        p.por("leaves", folha(c, n, p.rnd.uniform(0.2, 0.28), p.rnd, 0.3), tuple(v * p.rnd.uniform(0.75, 1.15) for v in cor))
    for i in range(24):
        x = -l + 0.06 + (2 * l - 0.12) * ((i * 0.618) % 1.0)
        frente = i % 3 == 0
        y = -f - 0.075 if frente else p.rnd.uniform(-0.11, 0.09)
        z = h + (p.rnd.uniform(-0.06, 0.03) if frente else p.rnd.uniform(0.12, 0.2))
        n = (p.rnd.uniform(-0.4, 0.4), -1.0, 0.5) if frente else (p.rnd.uniform(-0.5, 0.5), -0.6, 1.0)
        flor(p, (x, y, z), n, p.rnd.uniform(0.032, 0.046), p.rnd.uniform(0.85, 1.15), 1.0)
    return p


# --- A boca do metrô -------------------------------------------------------------

METRO_PLACA = (0.0, 2.72, 1.46, 0.32)     # x, altura, largura e altura da placa


def metro_mouth():
    """Pedra e ferro em volta da escada de hoje, dentro do MetroEntrance.footprint(). A escada
    é da Godot (o desenho no chão): aqui fica o buraco. Na placa, a faixa segue o tom da linha."""
    p = Peca("metro_mouth", 113)
    meia, fundo = ESCADA[0] / 2.0, ESCADA[1]
    grossa = 0.2
    muro = 0.36
    # O muro baixo: os lados por fora da escada, e o do fundo em cima do último degrau.
    for lado in (-1, 1):
        x0, x1 = sorted((lado * meia, lado * (meia + grossa)))
        p.por("stone", bloco(x0 + 0.02, x1 - 0.02, -0.02, fundo + 0.05, 0.0, muro - 0.02, chanfro=0.0), 0.4)
        for i, (z0, z1) in enumerate(((0.0, 0.19), (0.19, muro))):
            for a, b in cortes(0.0, fundo + 0.06, 0.55, p.rnd):
                assentar(p, x0, x1, a, b, z0, z1, CINZA, torto=0.003, salta=0.0, chanfro=0.014)
        for a, b in cortes(-0.02, fundo + 0.07, 0.85, p.rnd):
            p.por("stone", bloco(*sorted((lado * (meia - 0.02), lado * (meia + grossa + 0.03))), a + 0.006, b - 0.006, muro, muro + 0.08, p.rnd, 0.018), pedra_tom(p, [(0.98, 0.94, 0.86), (0.9, 0.86, 0.79)]))
    for a, b in cortes(-meia, meia, 0.55, p.rnd):
        assentar(p, a, b, fundo - 0.12, fundo + 0.06, 0.0, muro, CINZA, torto=0.003, salta=0.0, chanfro=0.014)
    p.por("stone", bloco(-meia, meia, fundo - 0.14, fundo + 0.075, muro, muro + 0.08, p.rnd, 0.018), (0.94, 0.9, 0.82))
    x = meia + grossa / 2
    base = muro + 0.08
    canto = x + 0.06     # os pilares ficam por fora: a escada é toda livre
    # Os pilares dos cantos; os da frente seguram a placa.
    for lado in (-1, 1):
        for y0, y1, alto in ((-0.17, 0.09, 0.86), (fundo - 0.18, fundo + 0.075, 0.98)):
            p.por("stone", bloco(lado * canto - 0.14, lado * canto + 0.14, y0, y1, 0.0, alto, p.rnd, 0.02), pedra_tom(p, CINZA[:3]))
            p.por("stone", bloco(lado * canto - 0.17, lado * canto + 0.17, y0 - 0.02, y1 + 0.004, alto, alto + 0.09, p.rnd, 0.022), (0.95, 0.91, 0.83))
        p.por("stone", girado([(0.09, 0.0), (0.06, 0.03), (0.1, 0.1), (0.115, 0.16), (0.09, 0.23), (0.0, 0.26)], 16), (0.92, 0.88, 0.8), lugar=Matrix.Translation((lado * canto, fundo - 0.055, 1.06)))
        # A grade dos lados.
        trecho = (0.12, fundo - 0.18)
        p.por("iron", cano([(lado * x, trecho[0] - 0.06, GUARDA - 0.02), (lado * x, trecho[1] + 0.04, GUARDA - 0.02)], 0.026, 8))
        p.por("iron", barra((lado * x, trecho[0] - 0.05, base + 0.07), (lado * x, trecho[1] + 0.04, base + 0.07), 0.024))
        n = 6
        for i in range(n):
            y = trecho[0] + (trecho[1] - trecho[0]) * (i + 0.5) / n
            em_pe = Matrix.Translation((lado * x, y, 0)) @ Matrix.Rotation(math.pi / 2, 4, 'Z')
            meio = (base + 0.08 + GUARDA - 0.04) / 2
            for s in (-1, 1):
                p.por("iron", voluta(s * 0.082, meio + s * 0.07, 0.085, 0.0, s, math.pi / 2 * s, 1.25, 0.012, 5), lugar=em_pe)
            p.por("iron", barra((lado * x, y - (trecho[1] - trecho[0]) / n / 2, base), (lado * x, y - (trecho[1] - trecho[0]) / n / 2, GUARDA - 0.03), 0.022))
        # A haste da frente: sobe, curva para dentro e abre num botão de vidro.
        c = suave([(lado * canto, -0.04, 0.95), (lado * canto, -0.04, 1.6), (lado * (canto + 0.02), -0.04, 2.3), (lado * (canto + 0.16), -0.04, 2.78), (lado * (canto + 0.13), -0.06, 3.02), (lado * (canto - 0.02), -0.1, 3.06)], 5)
        p.por("iron", cano(c, lambda t: 0.05 - 0.028 * t, 9))
        p.por("iron", girado([(0.09, 0.95), (0.085, 1.0), (0.055, 1.06), (0.05, 1.12)], 12), lugar=Matrix.Translation((lado * canto, -0.04, 0)))
        fim = c[-1]
        lugar = Matrix.Translation(fim + Vector((0, -0.01, 0.01))) @ Matrix.Rotation(math.pi, 4, 'X')
        p.por("iron", girado([(0.02, -0.03), (0.06, 0.0), (0.07, 0.04), (0.075, 0.05), (0.0, 0.05)], 12), lugar=lugar)
        p.por("glass", girado([(0.062, 0.05), (0.095, 0.11), (0.085, 0.18), (0.045, 0.25), (0.0, 0.28)], 14), lugar=lugar)
        p.por("iron", voluta(lado * (x - 0.13), 2.44, 0.1, -0.04, -lado, math.pi / 2 - lado * 0.6, 1.3, 0.014, 6))
    # A grade do fundo.
    y = fundo - 0.05
    p.por("iron", cano([(-x, y, GUARDA - 0.02), (x, y, GUARDA - 0.02)], 0.026, 8))
    p.por("iron", barra((-x + 0.1, y, base + 0.07), (x - 0.1, y, base + 0.07), 0.024))
    for i in range(4):
        xc = -meia + (i + 0.5) * meia / 2
        meio = (base + 0.08 + GUARDA - 0.04) / 2
        for s in (-1, 1):
            p.por("iron", voluta(xc + s * 0.082, meio + s * 0.07, 0.085, y, s, math.pi / 2 * s, 1.25, 0.012, 5))
        if i:
            p.por("iron", barra((xc - meia / 4, y, base), (xc - meia / 4, y, GUARDA - 0.03), 0.022))
    # A placa: o esmalte claro, com a faixa da cor da linha e a moldura de ferro.
    _, pz, pl, pa = METRO_PLACA
    p.por("paint", bloco(-pl / 2, pl / 2, -0.065, -0.015, pz - pa / 2, pz + pa / 2, chanfro=0.0), (1.2, 1.14, 0.98))
    for f in (-0.068, -0.012):
        p.por("paint", bloco(-pl / 2 + 0.02, pl / 2 - 0.02, min(f, -0.04), max(f, -0.04), pz - pa / 2 + 0.025, pz - pa / 2 + 0.065, chanfro=0.0), 1.0, 1.0)
        p.por("paint", bloco(-pl / 2 + 0.02, pl / 2 - 0.02, min(f, -0.04), max(f, -0.04), pz + pa / 2 - 0.065, pz + pa / 2 - 0.025, chanfro=0.0), 1.0, 1.0)
    for z, ate in ((pz - pa / 2, canto + 0.1), (pz + pa / 2, canto + 0.17)):   # até as hastes
        p.por("iron", cano([(-ate, -0.04, z), (ate, -0.04, z)], 0.02, 7))
    for lado in (-1, 1):
        p.por("iron", barra((lado * pl / 2, -0.04, pz - pa / 2), (lado * pl / 2, -0.04, pz + pa / 2), 0.03))
        p.por("iron", voluta(lado * 0.2, pz + pa / 2 + 0.11, 0.1, -0.04, -lado, -math.pi / 2, 1.3, 0.013, 6))
    c = suave([(-0.62, -0.04, pz + pa / 2), (-0.32, -0.04, pz + pa / 2 + 0.17), (0.0, -0.04, pz + pa / 2 + 0.25), (0.32, -0.04, pz + pa / 2 + 0.17), (0.62, -0.04, pz + pa / 2)], 4)
    p.por("iron", cano(c, 0.017, 7))
    return p


PECAS = [arcade, arch_vila, arch_mata, arch_galpoes, arch_torres, arch_sobrados, arch_gate, fountain, bench, lamp_post,
         awning, cafe_table, cafe_chair, flower_box, metro_mouth]


def main():
    args = comum.argumentos()
    pasta = os.path.join(comum.PASTA_GRUPOS, "center")
    if "--saida" in args:
        i = args.index("--saida")
        pasta = os.path.abspath(args[i + 1])
        del args[i:i + 2]
    os.makedirs(pasta, exist_ok=True)
    for faz in PECAS:
        if args and faz.__name__ not in args:
            continue
        comum.iniciar()
        faz().exportar(pasta)


main()
