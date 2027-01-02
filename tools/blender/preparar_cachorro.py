# O CACHORRO DA PRAÇA (Fase 28.10). Roda no Blender, sem janela, e escreve
# assets/quaternius/animated_animals/shiba.glb a partir do "Shiba Inu" da Quaternius (CC0):
#   - em metros (42 cm na cernelha), virado para +Z, uma malha só, com a cor nos vértices
#     (o original tem seis materiais, que seriam seis desenhos por quadro);
#   - só os clipes usados do original, e deles só o CORPO: walk, run, idle, eat e head_low;
#   - os feitos aqui: sit_down, sitting, sit_up, lie_down, lying e get_up, inteiros.
#
# Uso, da raiz do repositório. O modelo original fica fora dele (https://poly.pizza/m/y4wdQpg767):
#   blender --background --factory-startup --disable-autoexec \
#     --python tools/blender/preparar_cachorro.py -- <shiba.glb original> [saída .glb]
#
# AS PATAS. No original elas são ossos soltos, fora da perna. Andando, a da frente percorre 1,03 e a
# de trás 1,74 no mesmo passo: não há velocidade em que as quatro fiquem firmes. Por isso o andar e o
# correr daqui não têm patas: quem as finca no chão e dobra as pernas é a Godot (components/critters/
# dog_body.gd). No sentar e no deitar o corpo não sai do lugar, e as patas são as do clipe.
#
# AS POSES NOVAS são uma tabela (POSES): onde o corpo e as patas estão, e quanto a coluna, o pescoço e
# o rabo se dobram. Entre uma e outra tudo anda junto, e a perna é resolvida quadro a quadro: a pata
# que apoia não sai do lugar.
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

ESCALA = 0.18
FPS = 24
CLIPES = {"walk": "Walk", "run": "Gallop", "idle": "Idle", "eat": "AnimalArmature|Eating", "head_low": "Idle_2_HeadLow"}
# Os ossos que só ajudavam a animar no Blender do autor.
SOBRAS = ("PoleTarget", "Icosphere")
PATAS = ("IKFrontLeg", "FF", "IKBackLeg", "FFB")
PERNAS = ("FrontUpperLeg", "FrontLowerLeg", "BackLeg", "BackUpperLeg", "BackLowerLeg")

# As poses: metros e graus. "corpo" = (para trás, para cima) do quadril; "tronco" = o peito para cima,
# em volta do quadril; "costas", "pescoco" e "cabeca" = para cima; "rabo" = para cima, por osso.
# "frente" = (para fora, para trás, para cima) da pata, e "tras" = idem. "canela" = a inclinação da canela de trás
# sobre o chão (63 = de pé); "abre" = quanto o joelho de trás vai para fora.
EM_PE = dict(corpo=(0, 0), tronco=0, costas=0, pescoco=0, cabeca=0, rabo=0, frente=(0, 0, 0), tras=(0, 0, 0), canela=63, abre=0)
SENTADO = dict(corpo=(-0.045, -0.212), tronco=43, costas=-4, pescoco=-22, cabeca=-14, rabo=-30,
               frente=(0, 0.012, 0), tras=(0.014, -0.118, 0), canela=8, abre=30)
DEITADO = dict(corpo=(-0.052, -0.237), tronco=9, costas=-3, pescoco=4, cabeca=-10, rabo=-40,
               frente=(0.004, -0.156, 0), tras=(0.014, -0.118, 0), canela=-8, abre=55)


def gira_x(graus):
    """Um giro no plano do lado do corpo: positivo = a frente (-Y) sobe."""
    return Quaternion((1, 0, 0), math.radians(-graus))


def em_volta(ponto, giro):
    return Matrix.Translation(ponto) @ giro.to_matrix().to_4x4() @ Matrix.Translation(-ponto)


class Esqueleto:
    """Os ossos no descanso, em metros: o nome, o pai, a cabeça, e a matriz do osso novo."""

    def __init__(self, armadura):
        mundo = Matrix.Scale(ESCALA, 4) @ armadura.matrix_world
        self.antigo = armadura
        self.mundo = mundo
        self.ossos = [b for b in armadura.data.bones if not b.name.startswith(SOBRAS)]
        self.pai = {b.name: b.parent.name if b.parent else None for b in self.ossos}
        self.cabeca = {b.name: mundo @ b.head_local for b in self.ossos}
        self.ordem = [b.name for b in self.ossos]  # o Blender já lista o pai antes do filho

    def deformacao(self):
        """A pose de agora do original: quanto cada osso saiu do descanso, no mundo em metros."""
        volta = self.mundo.inverted()
        return {b.name: (self.mundo @ self.antigo.pose.bones[b.name].matrix @ b.matrix_local.inverted() @ volta)
                for b in self.ossos}


def frame(ao_longo, lado):
    """A base de um trecho da perna: ao longo dele, e o lado para onde o joelho não dobra."""
    y = ao_longo.normalized()
    x = (lado - y * lado.dot(y)).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


def dobra(deformacoes, cabeca, osso, de, ate, lado_antes, lado):
    """Leva o osso, que no descanso ia de "de" a "ate", para o trecho novo."""
    a, b = de[0], ate[0]
    giro = frame(ate[1] - de[1], lado) @ frame(b - a, lado_antes).transposed()
    deformacoes[osso] = Matrix.Translation(de[1]) @ giro.to_4x4() @ Matrix.Translation(-a)


def joelho(quadril, alvo, um, dois, rumo):
    """Onde a junta do meio fica: a "um" do quadril e a "dois" do alvo, para o lado de "rumo"."""
    reta = alvo - quadril
    longe = min(max(reta.length, abs(um - dois) * 1.001), (um + dois) * 0.9995)
    ao_longo = reta.normalized()
    perto = (um * um - dois * dois + longe * longe) / (2 * longe)
    fora = (rumo - ao_longo * rumo.dot(ao_longo)).normalized()
    return quadril + ao_longo * perto + fora * math.sqrt(max(um * um - perto * perto, 0)), quadril + ao_longo * longe


def resolve(esq, base, pose, lados):
    """A pose da tabela, a partir do parado. "lados" = o que muda em cada pata (o passo)."""
    c = esq.cabeca
    d = {}
    quadril = (c["BackLeg.L"] + c["BackLeg.R"]) / 2
    corpo = Matrix.Translation(Vector((0, *pose["corpo"]))) @ em_volta(quadril, gira_x(pose["tronco"]))
    giros = {"Torso2": pose["costas"], "Neck1": pose["pescoco"] * 0.4, "Neck2": pose["pescoco"] * 0.3,
             "Neck3": pose["pescoco"] * 0.3, "Head": pose["cabeca"], "Tail1": -pose["rabo"] * 0.6, "Tail2": -pose["rabo"] * 0.25,
             "Tail3": -pose["rabo"] * 0.15}
    for nome in esq.ordem:
        pai = esq.pai[nome]
        if nome.startswith(PATAS):
            continue
        no_parado = base[pai].inverted() @ base[nome] if pai else base[nome]
        antes = d[pai] if pai else corpo
        d[nome] = antes @ em_volta(c[nome], gira_x(giros.get(nome, 0))) @ no_parado
    for lado in "LR":
        x = Vector((1, 0, 0))
        fora = 1 if lado == "L" else -1
        # A frente: ombro, cotovelo, punho. O cotovelo dobra para trás.
        punho, ombro, cotovelo = "IKFrontLeg." + lado, "FrontUpperLeg." + lado, "FrontLowerLeg." + lado
        anda = Matrix.Translation(Vector(lados["frente", lado]) * Vector((fora, 1, 1)))
        d[punho] = d["FF." + lado] = anda
        de = d[ombro] @ c[ombro]
        meio, fim = joelho(de, anda @ c[punho], (c[cotovelo] - c[ombro]).length, (c[punho] - c[cotovelo]).length,
                           Vector((0.12 * fora, 1, 0)))
        dobra(d, c, ombro, (c[ombro], de), (c[cotovelo], meio), x, x)
        dobra(d, c, cotovelo, (c[cotovelo], meio), (c[punho], fim), x, x)
        # Atrás: quadril, joelho, jarrete, e a canela, que gira em volta do tornozelo.
        pata, coxa, perna, canela = "IKBackLeg." + lado, "BackLeg." + lado, "BackUpperLeg." + lado, "BackLowerLeg." + lado
        anda = Matrix.Translation(Vector(lados["tras", lado]) * Vector((fora, 1, 1)))
        d[pata] = d["FFB." + lado] = anda
        tornozelo = anda @ c[pata]
        reta = c[canela] - c[pata]
        angulo = math.radians(pose["canela"])
        jarrete = tornozelo + Vector((0, math.cos(angulo), math.sin(angulo))) * reta.length
        de = d[coxa] @ c[coxa]
        abre = math.radians(pose["abre"])
        rumo = Vector((math.sin(abre) * fora, -math.cos(abre), 0.35))
        meio, fim = joelho(de, jarrete, (c[perna] - c[coxa]).length, (c[canela] - c[perna]).length, rumo)
        dobra(d, c, coxa, (c[coxa], de), (c[perna], meio), x, x)
        dobra(d, c, perna, (c[perna], meio), (c[canela], fim), x, x)
        dobra(d, c, canela, (c[canela], fim), (c[pata], tornozelo), x, x)
    return d


# --- O tempo entre as poses ------------------------------------------------------------

def suave(t, de=0.0, ate=1.0):
    t = min(max((t - de) / (ate - de), 0), 1)
    return t * t * t * (t * (6 * t - 15) + 10)


def mistura(a, b, t):
    if isinstance(a, tuple):
        return tuple(mistura(x, y, t) for x, y in zip(a, b))
    return a + (b - a) * t


def entre(a, b, t):
    return {chave: mistura(a[chave], b[chave], t) for chave in a}


def passo(a, b, t, de, ate, altura):
    """A pata sai de "a" e pousa em "b" entre dois instantes, com um arco."""
    anda = suave(t, de, ate)
    x, y, z = mistura(a, b, anda)
    return x, y, z + altura * math.sin(math.pi * anda)


def descer(t, deita):
    """De pé até sentado (e deitado), t de 0 a 1. As patas de trás vêm para baixo do corpo, uma de
    cada vez; a garupa desce; e, para deitar, as da frente escorregam no ar para a frente."""
    fim = DEITADO if deita else SENTADO
    if deita:
        # A garupa e o peito têm tempos próprios: ele passa pelo sentado sem parar nele.
        pose = entre(EM_PE, SENTADO, suave(t, 0.0, 0.62))
        pose = entre(pose, DEITADO, suave(t, 0.36, 1.0))
        meio = 0.5
    else:
        pose = entre(EM_PE, SENTADO, suave(t))
        meio = 0.85
    # Quem vai descer olha para o chão antes.
    pose["cabeca"] -= 16 * math.sin(math.pi * suave(t, 0.0, 0.8))
    lados = {("tras", "L"): passo(EM_PE["tras"], fim["tras"], t, 0.02, meio * 0.6, 0.03),
             ("tras", "R"): passo(EM_PE["tras"], fim["tras"], t, meio * 0.4, meio, 0.03),
             ("frente", "L"): passo(EM_PE["frente"], fim["frente"], t, *((0.45, 0.8) if deita else (0.2, 0.6)), 0.018),
             ("frente", "R"): passo(EM_PE["frente"], fim["frente"], t, *((0.6, 0.95) if deita else (0.5, 0.9)), 0.018)}
    return pose, lados


def subir(t, deitado):
    """O contrário, no jeito do cachorro: primeiro as patas da frente e o peito, depois a garupa."""
    if deitado:
        pose = entre(DEITADO, SENTADO, suave(t, 0.0, 0.6))
        pose = entre(pose, EM_PE, suave(t, 0.38, 1.0))
        meio = 0.45
    else:
        pose = entre(SENTADO, EM_PE, suave(t))
        meio = 0.15
    inicio = DEITADO if deitado else SENTADO
    pose["cabeca"] -= 10 * math.sin(math.pi * suave(t, 0.1, 1.0))
    lados = {("frente", "L"): passo(inicio["frente"], EM_PE["frente"], t, *((0.02, 0.36) if deitado else (0.1, 0.5)), 0.02),
             ("frente", "R"): passo(inicio["frente"], EM_PE["frente"], t, *((0.18, 0.52) if deitado else (0.4, 0.8)), 0.02),
             ("tras", "L"): passo(inicio["tras"], EM_PE["tras"], t, meio, meio + 0.35, 0.03),
             ("tras", "R"): passo(inicio["tras"], EM_PE["tras"], t, meio + 0.2, 0.98, 0.03)}
    return pose, lados


def quieto(pose, t, folego):
    """Sentado ou deitado, respirando: duas respirações por volta, e a cabeça devagar."""
    sobe = 0.5 - 0.5 * math.cos(4 * math.pi * t)
    volta = math.sin(2 * math.pi * t)
    pose = dict(pose)
    pose["corpo"] = (pose["corpo"][0], pose["corpo"][1] + folego * 0.35 * sobe)
    pose["costas"] += folego * 260 * sobe
    pose["pescoco"] += 1.6 * volta - folego * 160 * sobe
    pose["cabeca"] += 1.4 * math.sin(2 * math.pi * t - 0.8)
    pose["rabo"] += 2.0 * volta
    return pose, {(par, lado): pose[par] for par in ("frente", "tras") for lado in "LR"}


FEITOS = {
    # nome: (segundos, a pose em t de 0 a 1)
    "sit_down": (0.95, lambda t: descer(t, False)),
    "sitting": (4.0, lambda t: quieto(SENTADO, t, 0.008)),
    "sit_up": (0.8, lambda t: subir(t, False)),
    "lie_down": (1.7, lambda t: descer(t, True)),
    "lying": (5.0, lambda t: quieto(DEITADO, t, 0.010)),
    "get_up": (1.3, lambda t: subir(t, True)),
}


# --- O arquivo novo -----------------------------------------------------------------------

def nome_godot(nome):
    return nome.replace(".", "_")


def monta_armadura(esq):
    """O mesmo esqueleto, em metros e com ossos de tamanho normal."""
    dados = bpy.data.armatures.new("Dog")
    objeto = bpy.data.objects.new("Dog", dados)
    bpy.context.scene.collection.objects.link(objeto)
    bpy.context.view_layer.objects.active = objeto
    bpy.ops.object.mode_set(mode="EDIT")
    for nome in esq.ordem:
        osso = dados.edit_bones.new(nome_godot(nome))
        osso.head = esq.cabeca[nome]
        osso.tail = osso.head + Vector((0, 0, 0.03))  # todos iguais: a frente do osso é a do corpo
        osso.roll = 0
        if esq.pai[nome]:
            osso.parent = dados.edit_bones[nome_godot(esq.pai[nome])]
    bpy.ops.object.mode_set(mode="OBJECT")
    for osso in objeto.pose.bones:
        osso.rotation_mode = "QUATERNION"
    return objeto


def monta_malha(esq, antiga, armadura):
    """Os vértices no descanso, em metros, com a cor do material neles."""
    malha = antiga.data
    leva = Matrix.Scale(ESCALA, 4) @ antiga.matrix_world
    nova = bpy.data.meshes.new("Dog")
    nova.from_pydata([leva @ v.co for v in malha.vertices], [], [p.vertices[:] for p in malha.polygons])
    cor = nova.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for face, velha in zip(nova.polygons, malha.polygons):
        tinta = malha.materials[velha.material_index].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value
        for canto in face.loop_indices:
            cor.data[canto].color = (*tinta[:3], 1)
        face.use_smooth = False
    material = bpy.data.materials.new("Dog")
    material.use_nodes = True
    fosco = material.node_tree.nodes["Principled BSDF"]
    fosco.inputs["Base Color"].default_value = (1, 1, 1, 1)  # a cor é a dos vértices
    fosco.inputs["Metallic"].default_value = 0
    fosco.inputs["Roughness"].default_value = 0.85
    nova.materials.append(material)
    objeto = bpy.data.objects.new("Body", nova)
    bpy.context.scene.collection.objects.link(objeto)
    usados = {nome: objeto.vertex_groups.new(name=nome_godot(nome)) for nome in esq.ordem}
    for v in malha.vertices:
        for g in v.groups:
            nome = antiga.vertex_groups[g.group].name
            if g.weight > 0.001:
                usados[nome].add([v.index], g.weight, "REPLACE")
    objeto.parent = armadura
    objeto.modifiers.new("Armature", "ARMATURE").object = armadura
    return objeto


def grava(armadura, esq, nome, quadros, so_corpo):
    """Um clipe: a lista das poses, uma por quadro."""
    acao = bpy.data.actions.new(nome)
    armadura.animation_data_create().action = acao
    descanso = {n: armadura.data.bones[nome_godot(n)].matrix_local for n in esq.ordem}
    # Os lentos (mais de 60 quadros) guardam um quadro sim e um não.
    quais = range(0, len(quadros), 2 if len(quadros) > 60 else 1)
    for n in esq.ordem:
        if so_corpo and n.startswith(PATAS + PERNAS):
            continue
        pai = esq.pai[n]
        osso = armadura.pose.bones[nome_godot(n)]
        solto = descanso[n].inverted() @ (descanso[pai] if pai else Matrix())
        partes = []
        for quadro in quais:
            ali = quadros[quadro][n] @ descanso[n]
            if pai:
                ali = (quadros[quadro][pai] @ descanso[pai]).inverted() @ ali
            partes.append((quadro, *(solto @ ali).decompose()[:2]))
        # Quase todo osso só gira. A garupa, o rabo e as patas também saem do lugar.
        anda = any(lugar.length > 0.0005 for _quadro, lugar, _giro in partes)
        antes = partes[0][2]
        for quadro, lugar, giro in partes:
            if antes.dot(giro) < 0:
                giro.negate()
            antes = giro
            osso.rotation_quaternion = giro
            osso.keyframe_insert("rotation_quaternion", frame=quadro)
            if anda:
                osso.location = lugar
                osso.keyframe_insert("location", frame=quadro)
    for osso in armadura.pose.bones:
        osso.matrix_basis.identity()
    acao.use_fake_user = True
    # Uma reta entre dois quadros: com curvas, o arquivo guarda três valores para cada um.
    for curva in acao.layers[0].strips[0].channelbags[0].fcurves:
        for chave in curva.keyframe_points:
            chave.interpolation = "LINEAR"
    armadura.animation_data.action = None


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    repo = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    saida = args[1] if len(args) > 1 else os.path.join(repo, "assets", "quaternius", "animated_animals", "shiba.glb")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=args[0])
    cena = bpy.context.scene
    cena.render.fps = FPS
    antiga = bpy.data.objects["ShibaInu"]
    original = antiga.parent
    for trilha in original.animation_data.nla_tracks:
        trilha.mute = True

    esq = Esqueleto(original)
    clipes = {}
    for nome, dele in CLIPES.items():
        for osso in original.pose.bones:
            osso.matrix_basis.identity()  # osso sem trilha neste clipe fica no descanso
        acao = bpy.data.actions[dele]
        original.animation_data.action = acao
        original.animation_data.action_slot = acao.slots[0]
        clipes[nome] = []
        for quadro in range(int(acao.frame_range[1]) + 1):
            cena.frame_set(quadro)
            clipes[nome].append({n: m.copy() for n, m in esq.deformacao().items()})
    parado = clipes["idle"][0]

    original.animation_data_clear()
    for acao in list(bpy.data.actions):
        bpy.data.actions.remove(acao)

    armadura = monta_armadura(esq)
    malha = monta_malha(esq, antiga, armadura)
    for nome, quadros in clipes.items():
        grava(armadura, esq, nome, quadros, True)
    for nome, (segundos, quando) in FEITOS.items():
        total = round(segundos * FPS)
        grava(armadura, esq, nome, [resolve(esq, parado, *quando(q / total)) for q in range(total + 1)], False)

    bpy.ops.object.select_all(action="DESELECT")
    armadura.select_set(True)
    malha.select_set(True)
    os.makedirs(os.path.dirname(os.path.abspath(saida)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=saida, export_format="GLB", use_selection=True, export_yup=True, export_normals=True,
        export_texcoords=False, export_tangents=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
        export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=False,
        export_optimize_animation_size=True,
        export_optimize_animation_keep_anim_armature=False, export_skins=True, export_def_bones=False,
        export_cameras=False, export_lights=False)
    print("GRAVADO", saida, os.path.getsize(saida))


main()
