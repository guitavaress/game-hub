# As duas camas de casal da casa (Fase 23.11), GPL-3.0; os GLB gerados são nossos (MIT).
#
#   blender --background --factory-startup --python tools/blender/gerar_cama.py [-- qual [saida.glb]]
#
# "qual" é "loft" (assets/models/home/bed_loft.glb), "cabana"
# (assets/models/home/bed_cabin.glb) ou nada (as duas, nos lugares de sempre).
#
# O referencial é o mesmo das duas (o contrato está em assets/models/home/README.md):
# coordenadas da Godot, em metros; a origem no chão, no meio do PÉ da cama; a
# cama deita para -z (a cabeceira fica no -z, o pé no z = 0). Medidas de gente
# de verdade (Pronto para VR): colchão de casal de 1,40 x 1,90 m, o tampo a
# 0,45 m no loft e a 0,55 m na cabana, a cabeceira a cerca de 1 m.
#
# Uma malha por material, com o nome dele:
#   "wood"     a madeira (a Wood049 pelo UV, em metros, U ao longo da peça)
#   "fabric"   o estofado da cabeceira do loft (o tecido da casa)
#   "mattress" o colchão
#   "sheet"    o lençol (na cabana, também a dobra dele por cima da colcha)
#   "pillow"   os dois travesseiros
#   "blanket"  o cobertor dobrado no pé (no loft) / a manta de lã xadrez (na cabana)
#   "quilt"    a colcha de retalhos (só na cabana)
# O colchão, o travesseiro e a roupa de cama ficam em malhas próprias para a
# 23.12 deitar o corpo no lugar certo e para a casa escolher os tons.
#
# A cor dos vértices segue o contrato da casa: tom x oclusão / 1,6, linear. Nas
# peças lisas o tom é cinza (perto de 1): a cor é a que a casa der. Na colcha e
# na manta xadrez a cor de cada retalho vai na própria cor dos vértices: a casa
# usa um tom neutro (branco) nelas.

import math
import os
import random
import sys

import bpy

sys.path.append(os.path.dirname(__file__))
import comum  # noqa: E402

G = comum.G

COLCHAO = (1.40, 1.90)   # largura (x) e comprimento (z) do colchão
RAIO_COLCHAO = 0.05      # o raio das quinas do colchão
BARRIGA = 0.009          # o colchão é 9 mm mais alto no meio (comum.almofada)
FOLGA = 0.003            # o lençol fica a 3 mm do colchão


def borda(meia, raio, queda):
    """O u (ou w) do pano aberto em que a barra fica "queda" m abaixo do topo,
    num tampo de meia largura "meia" (com a folga) e quina de raio "raio"."""
    return (meia - raio) + math.pi * raio / 2.0 + max(0.0, queda - raio)


class Cama:
    """Junta as peças de uma cama por material e exporta."""

    def __init__(self):
        self.grupos = {}

    def por(self, nome, bm, cor=(1.0, 1.0, 1.0), reduzir=None, de_baixo=None):
        """Guarda a peça no grupo do material, com a cor das faces. "reduzir"
        (0 a 1) tira triângulos das peças lisas e fechadas (o Decimate);
        "de_baixo" é a cor do lado de baixo dos panos grossos."""
        ob = comum.objeto('peca', bm)
        if reduzir is not None:
            comum.reduzir(ob, reduzir)
        comum.pintar_cantos(ob, cor, de_baixo)
        self.grupos.setdefault(nome, []).append(ob)
        return ob

    def madeira(self, a, b, largura, espessura, lado, semente, tom=1.0, **opcoes):
        """Uma tábua ou viga de "a" até "b" (Godot), com a largura para "lado"."""
        opcoes.setdefault('torto', 0.0)
        opcoes.setdefault('chanfro', 0.006)
        opcoes.setdefault('passo', 3.0)
        self.por('wood', comum.tabua_casa_entre(G(*a), G(*b), largura, espessura,
                 semente, G(*lado), **opcoes), (tom, tom, tom))

    def ripa(self, a, b, largura, espessura, lado, tom=0.6):
        """Uma peça reta e leve, sem chanfro (as do estrado, que não aparecem)."""
        a, b = G(*a), G(*b)
        bm = comum.viga((b - a).length, largura, espessura)
        comum.orientar(bm, b - a, G(*lado), (a + b) / 2.0)
        self.por('wood', bm, (tom, tom, tom))

    def tora(self, a, b, raio, semente, tom=1.0, **opcoes):
        """Uma tora (tronco descascado) de "a" até "b" (Godot)."""
        a, b = G(*a), G(*b)
        bm = comum.tronco((b - a).length, raio, semente, **opcoes)
        comum.orientar(bm, b - a, None, (a + b) / 2.0)
        self.por('wood', bm, (tom, tom, tom))

    def colchao(self, base, pe):
        """O colchão: a base (y de baixo) e o pé (z da ponta do pé)."""
        largura, comprimento = COLCHAO
        altura = 0.20 if base < 0.3 else 0.22
        centro = (0.0, base + altura / 2.0, pe - comprimento / 2.0)
        self.por('mattress', comum.almofada((largura, altura, comprimento), centro,
                 RAIO_COLCHAO, 2311), (0.95, 0.95, 0.95), reduzir=0.35)
        return base + altura, centro[2]

    def travesseiros(self, y, cabeca):
        """Os dois travesseiros, encostados na cabeceira ("cabeca": o z da
        ponta de cima do colchão). Volta os lugares das cabeças (Godot)."""
        lugares = []
        for k, x in enumerate((-0.335, 0.335)):
            z = cabeca + 0.02 + 0.22
            self.por('pillow', comum.travesseiro(0.66, 0.44, 0.14, (x, y, z), 2400 + k,
                     inclina=0.07), (1.0, 1.0, 1.0))
            lugares.append((x, y + 0.14, z))
        return lugares

    def exportar(self, caminho, cores):
        ordem = [n for n in ('wood', 'fabric', 'mattress', 'sheet', 'quilt', 'blanket', 'pillow')
                 if n in self.grupos]
        objetos = [comum.juntar(self.grupos[n], n) for n in ordem]
        piso = comum.chao(2.5)
        comum.assar_oclusao_cantos(objetos, forca=0.7, distancia=0.16, amostras=32)
        bpy.data.objects.remove(piso)
        for ob in objetos:
            ob.data.materials.append(comum.material_simples(ob.name, cores[ob.name],
                                     0.6 if ob.name == 'wood' else 1.0))
        comum.exportar(objetos, caminho)


def loft(caminho):
    """A do loft: baixa, de plataforma, linhas retas, cabeceira estofada em
    gomos verticais; lençol liso e um cobertor dobrado no pé."""
    comum.iniciar()
    cama = Cama()
    # A plataforma: o tampo de 1,64 x 2,13 m (5 cm) a 0,20-0,25 m, sobre um
    # rodapé recuado e escuro (a cama parece flutuar). Vai até embaixo da cabeceira.
    cama.madeira((0, 0.225, 0.0), (0, 0.225, -2.13), 1.64, 0.05, (1, 0, 0), 2301, 0.95, chanfro=0.008)
    cama.madeira((0, 0.10, -0.14), (0, 0.10, -1.99), 1.36, 0.20, (1, 0, 0), 2302, 0.55, chanfro=0.004)
    # A cabeceira: a tábua de trás (até 1,02 m) com um friso por cima, e os
    # cinco gomos estofados na frente.
    cama.madeira((-0.85, 0.635, -2.11), (0.85, 0.635, -2.11), 0.77, 0.04, (0, 1, 0), 2303, 0.9)
    cama.madeira((-0.86, 1.0325, -2.085), (0.86, 1.0325, -2.085), 0.13, 0.025, (0, 0, 1), 2304, 1.0,
                 chanfro=0.005)
    for k in range(5):
        x = -0.636 + k * 0.318
        cama.por('fabric', comum.almofada((0.314, 0.595, 0.07), (x, 0.6975, -2.055), 0.03, 2310 + k),
                 (0.97, 0.97, 0.97), reduzir=0.3)
    # O colchão no tampo: o pé a 10 cm da ponta, a cabeça a 2 cm do estofado.
    topo, cz = cama.colchao(0.25, -0.10)
    meia_x, meia_z = COLCHAO[0] / 2.0 + FOLGA, COLCHAO[1] / 2.0 + FOLGA
    raio = RAIO_COLCHAO + FOLGA
    # O lençol, liso, cai até uns 4 cm acima da plataforma; na cabeceira, pouco.
    base = topo - BARRIGA + FOLGA
    lados = borda(meia_x, raio, base - 0.29)
    cama.por('sheet', comum.pano((0, cz, meia_x, meia_z),
             (-lados, lados, -borda(meia_z, raio, 0.06), borda(meia_z, raio, base - 0.29)),
             base, raio, 0.004, 2320, passo=0.1, abaulado=BARRIGA, rugas=0.002, dobras=0.008,
             ponta=0.35), (1.0, 1.0, 1.0))
    # O cobertor dobrado no pé: 4,5 cm de altura e 50 cm de fundo, de um lado
    # ao outro, caindo 12 cm pelos lados.
    grosso = 0.045
    meia_x2, meia_z2 = meia_x + 0.004 + grosso / 2.0, meia_z + 0.004 + grosso / 2.0
    raio2 = raio + 0.004 + grosso / 2.0
    perto_do_pe = meia_z2 - raio2 + 0.012
    cama.por('blanket', comum.pano((0, cz, meia_x2, meia_z2),
             (-borda(meia_x2, raio2, 0.12), borda(meia_x2, raio2, 0.12), perto_do_pe - 0.50, perto_do_pe),
             base + 0.006 + grosso / 2.0, raio2, grosso, 2330, passo=0.06, grosso=True,
             abaulado=BARRIGA, rugas=0.003, dobras=0.006, ponta=0.2), (1.0, 1.0, 1.0))
    cabeca = cz - COLCHAO[1] / 2.0
    lugares = cama.travesseiros(base + 0.003, cabeca)
    cama.exportar(caminho, {'wood': (0.42, 0.30, 0.20), 'fabric': (0.30, 0.30, 0.29),
                            'mattress': (0.75, 0.74, 0.72), 'sheet': (0.80, 0.79, 0.76),
                            'blanket': (0.32, 0.24, 0.18), 'pillow': (0.82, 0.81, 0.78)})
    _relatar('loft', topo, cz, lugares)


def linear(hexa):
    """Uma cor escrita como na tela ("#RRGGBB", sRGB) em cor linear, a da
    cor dos vértices."""
    return tuple(((int(hexa[k:k + 2], 16) / 255.0 + 0.055) / 1.055) ** 2.4 for k in (1, 3, 5))


# A colcha de retalhos: tons de terra desbotados (a cor final; a casa usa branco no tom).
RETALHOS = [linear(c) for c in ('#8C3B22', '#A87A2E', '#2E3F5C', '#55613A',
                                '#C9B99A', '#5A3A26', '#7E4A3C', '#4F6670')]
# A manta de lã: xadrez de quadros grandes, vermelho e quase preto.
XADREZ = [linear(c) for c in ('#8E1F1A', '#4A1412', '#1E1A1A')]
QUADRO = 0.09


def cabana(caminho):
    """A da cabana: de toras, rústica; colcha de retalhos, a dobra do lençol
    por cima dela e uma manta de lã xadrez dobrada no pé."""
    comum.iniciar()
    cama = Cama()
    rnd = random.Random(2350)
    pe = -0.165                       # a ponta do pé do colchão
    cabeca = pe - COLCHAO[1]          # -2,065: a ponta da cabeça
    z_pe, z_cab = pe + 0.09, cabeca - 0.075  # o eixo dos pés e o dos postes da cabeceira
    x_poste = 0.75
    # Os quatro postes: toras de 15 cm, com as pontas chanfradas.
    for x in (-x_poste, x_poste):
        for z, alto in ((z_cab, 1.08), (z_pe, 0.80)):
            cama.tora((x, 0.0, z), (x, alto, z), 0.075, rnd.randint(0, 99999), rnd.uniform(0.85, 1.0),
                      lados=10, passo=0.4, entorta=0.012, afina=0.94, chanfro=0.02, rugas=0.06)
    # A cabeceira: cinco toras deitadas, uma em cima da outra, até 1 m (cada
    # uma de uma grossura, um pouco torta).
    for k in range(5):
        y = 0.46 + k * 0.12
        cama.tora((-x_poste, y, z_cab), (x_poste, y, z_cab), 0.06 * rnd.uniform(0.92, 1.0), rnd.randint(0, 99999),
                  rnd.uniform(0.8, 1.05), lados=10, passo=0.5, entorta=0.014, afina=0.92,
                  chanfro=0.012, rugas=0.06)
    # O pé: três toras, a de cima a 0,745 m (acima do colchão, que fica por dentro).
    for k in range(3):
        y = 0.42 + k * 0.13
        cama.tora((-x_poste, y, z_pe), (x_poste, y, z_pe), 0.065, rnd.randint(0, 99999),
                  rnd.uniform(0.8, 1.05), lados=10, passo=0.5, entorta=0.008, afina=0.92,
                  chanfro=0.012, rugas=0.06)
    # As laterais: tábuas grossas lavradas (20 x 8 cm), de poste a poste, com o
    # alto a 0,37 m (o colchão afunda 4 cm entre elas).
    for x in (-x_poste, x_poste):
        cama.madeira((x, 0.27, z_cab), (x, 0.27, z_pe), 0.20, 0.08, (0, 1, 0), rnd.randint(0, 99999),
                     rnd.uniform(0.85, 1.0), torto=0.006, chanfro=0.012, passo=0.4)
    # O estrado (não aparece): dois sarrafos nas laterais e cinco ripas.
    for x in (-0.695, 0.695):
        cama.ripa((x, 0.29, z_cab + 0.08), (x, 0.29, z_pe - 0.08), 0.04, 0.03, (0, 1, 0))
    for k in range(5):
        z = pe - 0.15 - k * 0.4
        cama.ripa((-0.705, 0.3175, z), (0.705, 0.3175, z), 0.09, 0.025, (0, 0, 1))
    topo, cz = cama.colchao(0.33, pe)
    meia_x, meia_z = COLCHAO[0] / 2.0 + FOLGA, COLCHAO[1] / 2.0 + FOLGA
    raio = RAIO_COLCHAO + FOLGA
    base = topo - BARRIGA + FOLGA
    # Até onde a colcha vai: deixa 55 cm de lençol na cabeceira (os travesseiros).
    beira = -COLCHAO[1] / 2.0 + 0.55
    # O lençol: só na cabeceira (embaixo da colcha ninguém vê), caindo até as laterais.
    cama.por('sheet', comum.pano((0, cz, meia_x, meia_z),
             (-borda(meia_x, raio, 0.15), borda(meia_x, raio, 0.15), -borda(meia_z, raio, 0.05), beira + 0.12),
             base, raio, 0.004, 2380, passo=0.1, abaulado=BARRIGA, rugas=0.002, dobras=0.006,
             ponta=0.35), (1.0, 1.0, 1.0))
    # A colcha de retalhos (quadrados de ~22 cm, acolchoados), caindo pelos
    # lados até pousar nas laterais e só dobrando a quina no pé.
    raio_c = raio + 0.006
    meia_xc, meia_zc = meia_x + 0.006, meia_z + 0.006
    base_c = base + 0.006
    a_c, b_c = meia_xc - raio_c, meia_zc - raio_c
    lado_c = 2.0 * a_c / 6.0
    fixas_u = [-a_c + k * lado_c for k in range(-3, 10)]
    fixas_w = [b_c - k * lado_c for k in range(-2, 10)]
    cores = {}

    def retalho(u, w):
        i, j = math.floor((u + a_c) / lado_c), math.floor((b_c - w) / lado_c)
        if (i, j) not in cores:
            vizinhos = {cores.get((i - 1, j)), cores.get((i, j - 1)), cores.get((i - 1, j - 1))}
            escolha = random.Random(i * 97 + j * 31 + 7).choice(
                [c for c in RETALHOS if c not in vizinhos])
            cores[i, j] = escolha
        return cores[i, j]

    def acolchoado(u, w):
        fu, fw = ((u + a_c) / lado_c) % 1.0, ((b_c - w) / lado_c) % 1.0
        return 0.006 * math.sin(math.pi * fu) * math.sin(math.pi * fw)

    cama.por('quilt', comum.pano((0, cz, meia_xc, meia_zc),
             (-borda(meia_xc, raio_c, base_c - 0.385), borda(meia_xc, raio_c, base_c - 0.385),
              beira, borda(meia_zc, raio_c, 0.075)),
             base_c, raio_c, 0.012, 2390, passo=lado_c / 3.0, abaulado=BARRIGA, rugas=0.003,
             dobras=0.012, ponta=0.5, fixas=(fixas_u, fixas_w), inchaco=acolchoado), retalho)
    # A dobra do lençol por cima da beira da colcha (22 cm, 1,2 cm de altura).
    dobra = 0.012
    raio_d = raio_c + 0.006 + dobra / 2.0
    meia_xd, meia_zd = meia_xc + 0.006 + dobra / 2.0, meia_zc + 0.006 + dobra / 2.0
    cama.por('sheet', comum.pano((0, cz, meia_xd, meia_zd),
             (-borda(meia_xd, raio_d, 0.12), borda(meia_xd, raio_d, 0.12), beira - 0.02, beira + 0.20),
             base_c + 0.007 + dobra / 2.0, raio_d, dobra, 2391, passo=0.1, grosso=True,
             abaulado=BARRIGA, rugas=0.002, dobras=0.008, ponta=0.3), (1.0, 1.0, 1.0))
    # A manta de lã xadrez, dobrada (4 cm) atravessada no pé, mais para um lado.
    grosso = 0.04
    raio_m = raio_c + 0.008 + grosso / 2.0
    meia_xm, meia_zm = meia_xc + 0.008 + grosso / 2.0, meia_zc + 0.008 + grosso / 2.0
    perto_do_pe = meia_zm - raio_m - 0.03

    def xadrez(u, w):
        listras = (math.floor(u / QUADRO) % 2) + (math.floor(w / QUADRO) % 2)
        return XADREZ[listras]

    fixas_xu = [k * QUADRO for k in range(-12, 13)]
    cama.por('blanket', comum.pano((0, cz, meia_xm, meia_zm),
             (-borda(meia_xm, raio_m, 0.17), 0.42, perto_do_pe - 0.45, perto_do_pe),
             base_c + 0.008 + grosso / 2.0, raio_m, grosso, 2395, passo=QUADRO, grosso=True,
             abaulado=BARRIGA, rugas=0.004, dobras=0.01, ponta=0.25, fixas=(fixas_xu, fixas_xu)),
             xadrez, de_baixo=XADREZ[1])
    lugares = cama.travesseiros(base + 0.003, cabeca)
    cama.exportar(caminho, {'wood': (0.56, 0.43, 0.30), 'mattress': (0.75, 0.74, 0.72),
                            'sheet': (0.80, 0.78, 0.72), 'quilt': (1.0, 1.0, 1.0),
                            'blanket': (1.0, 1.0, 1.0), 'pillow': (0.80, 0.78, 0.72)})
    _relatar('cabana', topo, cz, lugares)


def _relatar(nome, topo, cz, lugares):
    print("CAMA %s: tampo do colchão em y = %.3f, meio do colchão em z = %.3f" % (nome, topo, cz))
    for x, y, z in lugares:
        print("  travesseiro: topo em (%.3f, %.3f, %.3f)" % (x, y, z))


def main():
    args = comum.argumentos()
    qual = args[0] if args else 'ambas'
    pasta = os.path.join(comum.PASTA_GRUPOS, 'home')
    if qual in ('loft', 'ambas'):
        loft(os.path.abspath(args[1]) if len(args) > 1 else os.path.join(pasta, 'bed_loft.glb'))
    if qual in ('cabana', 'ambas'):
        cabana(os.path.abspath(args[1]) if len(args) > 1 else os.path.join(pasta, 'bed_cabin.glb'))


if __name__ == '__main__':
    main()
