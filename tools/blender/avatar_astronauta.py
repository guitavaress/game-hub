# O ESQUELETO DO ASTRONAUTA (Fase 25.3), GPL-3.0. A malha da Stuffin3D vem sem nenhum osso e com
# os braços caídos: aqui ela ganha os ossos do hub, os pesos e o descanso em T. Quem faz o resto
# (o centro, o teto da pintura, a malha sem cabeça, as imagens) é o avatar_vrm.py:
#
#   blender --background --factory-startup --disable-autoexec \
#     --python tools/blender/avatar_astronauta.py -- <astronaut-white-suit.glb> <pasta de fora>/astronauta.glb
#   python -I tools/blender/avatar_vrm.py assets/models/avatar/personagens <pasta de fora>/astronauta.glb
#
# O traje é duro: cada região (capacete, mochila, tronco, mangas, luvas, calças e botas) segue um
# osso só, e a mistura fica nas juntas. As medidas são as do modelo, em metros, com z para cima
# e a frente em -y.
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

EIXO = -0.10  # o meio do corpo, sem contar a mochila
JUNTAS = {"Hips": (0, EIXO, 0.56), "Spine": (0, EIXO, 0.66), "Chest": (0, EIXO, 0.78), "UpperChest": (0, EIXO, 0.92),
          "Neck": (0, EIXO, 1.10), "Head": (0, EIXO, 1.17)}
PAIS = {"Spine": "Hips", "Chest": "Spine", "UpperChest": "Chest", "Neck": "UpperChest", "Head": "Neck"}
# O lado esquerdo; o direito é o espelho. Cada osso: o pai (sem o lado = um dos de cima) e a posição.
LADO = {"Shoulder": ("UpperChest", (0.10, EIXO, 1.05)), "UpperArm": ("Shoulder", (0.27, EIXO - 0.01, 1.03)),
        "LowerArm": ("UpperArm", (0.40, EIXO - 0.02, 0.87)), "Hand": ("LowerArm", (0.495, EIXO - 0.03, 0.69)),
        "IndexProximal": ("Hand", (0.51, EIXO - 0.07, 0.60)), "IndexIntermediate": ("IndexProximal", (0.51, EIXO - 0.08, 0.56)),
        "IndexDistal": ("IndexIntermediate", (0.51, EIXO - 0.08, 0.52)), "UpperLeg": ("Hips", (0.19, EIXO, 0.52)),
        "LowerLeg": ("UpperLeg", (0.205, EIXO - 0.01, 0.31)), "Foot": ("LowerLeg", (0.21, EIXO + 0.01, 0.12)),
        "Toes": ("Foot", (0.21, EIXO - 0.11, 0.035))}
for lado, sinal in (("Left", 1), ("Right", -1)):
    for osso, (pai, (x, y, z)) in LADO.items():
        JUNTAS[lado + osso] = (sinal * x, y, z)
        PAIS[lado + osso] = pai if pai in JUNTAS else lado + pai


def suave(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def pesos(ponto):
    """Quanto cada osso puxa este ponto da malha (a soma é 1)."""
    x, y, z = abs(ponto.x), ponto.y, ponto.z
    lado = "Left" if ponto.x > 0 else "Right"
    if y > 0.155 and 0.5 < z < 1.49:
        return {"UpperChest": 1.0}  # a mochila
    if z > 1.14:
        return {"Head": 1.0}  # o capacete
    r = {}
    braco = suave(0.24, 0.31, x) if z > 0.66 else float(x > 0.36)
    if braco > 0:
        ombro, cotovelo, pulso = (Vector(JUNTAS[lado + n]) for n in ("UpperArm", "LowerArm", "Hand"))
        eixo = (pulso - ombro).normalized()
        ao_longo, no_cotovelo, no_pulso = ((p - ombro).dot(eixo) for p in (ponto, cotovelo, pulso))
        antebraco = suave(no_cotovelo - 0.05, no_cotovelo + 0.05, ao_longo)
        luva = suave(no_pulso - 0.025, no_pulso + 0.015, ao_longo)
        r[lado + "UpperArm"] = (1 - antebraco) * braco
        r[lado + "LowerArm"] = antebraco * (1 - luva) * braco
        r[lado + "Hand"] = antebraco * luva * braco
    resto = 1 - braco
    perna = 1 - suave(0.44, 0.56, z) if x > 0.03 else 0.0
    canela, pe, peito = 1 - suave(0.25, 0.36, z), 1 - suave(0.10, 0.16, z), suave(0.60, 0.74, z)
    dedos = suave(0.17, 0.25, -y) * pe
    r["Hips"] = (1 - perna) * (1 - peito) * resto
    r["Chest"] = (1 - perna) * peito * resto
    r[lado + "UpperLeg"] = perna * (1 - canela) * resto
    r[lado + "LowerLeg"] = perna * canela * (1 - pe) * resto
    r[lado + "Foot"] = perna * canela * (pe - dedos) * resto
    r[lado + "Toes"] = perna * canela * dedos * resto
    return {n: p for n, p in r.items() if p > 0.001}


def so_este(objeto, modo="OBJECT"):
    if bpy.context.object is not None:
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    objeto.select_set(True)
    bpy.context.view_layer.objects.active = objeto
    bpy.ops.object.mode_set(mode=modo)


def prender(malha, esqueleto):
    m = malha.modifiers.new("Armature", "ARMATURE")
    m.object = esqueleto


def apontar(esqueleto, osso, filho, direcao):
    """Gira o osso, na pose, até o filho ficar nesta direção."""
    p = esqueleto.pose.bones[osso]
    giro = (esqueleto.pose.bones[filho].head - p.head).normalized().rotation_difference(Vector(direcao))
    centro = Matrix.Translation(p.head)
    p.matrix = centro @ giro.to_matrix().to_4x4() @ centro.inverted() @ p.matrix
    bpy.context.view_layer.update()


def limpar_visor(malha):
    """A pintura do visor vem em pedaços, e as emendas viram riscos claros no vidro escuro. Os
    triângulos dele passam a ler um pedaço só, pequeno e limpo: a pintura do maior de todos."""
    d = malha.data
    nos = d.materials[0].node_tree.nodes
    imagem = next(e.links[0].from_node for n in nos if n.type == "SEPARATE_COLOR" for e in n.inputs if e.is_linked).image
    larg, alt = imagem.size
    pontos = np.empty(larg * alt * 4, "f4")
    imagem.pixels.foreach_get(pontos)
    pontos = pontos.reshape(alt, larg, 4)
    uv = d.uv_layers.active.data
    visor, maior, onde = [], 0.0, None
    for p in d.polygons:
        q = [uv[i].uv.copy() for i in p.loop_indices]
        u = sum(q, Vector((0, 0))) / len(q)
        _, aspereza, metal, _ = pontos[int(u.y % 1 * (alt - 1)), int(u.x % 1 * (larg - 1))]
        if p.center.z > 1.14 and p.normal.y < 0 and metal > 0.7 and aspereza < 0.45:
            visor.append(p)
            area = abs((q[1] - q[0]).cross(q[2] - q[0]))
            if area > maior:
                maior, onde = area, u
    for p in visor:
        for i, v in zip(p.loop_indices, p.vertices):
            uv[i].uv = onde + Vector((d.vertices[v].co.x, d.vertices[v].co.z - 1.4)) * 0.004
    print("visor: %d triângulos limpos" % len(visor))


def main():
    entrada, saida = sys.argv[sys.argv.index("--") + 1:][:2]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=entrada)
    malha = next(o for o in bpy.data.objects if o.type == "MESH")
    malha.parent = None
    so_este(malha)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    limpar_visor(malha)

    esqueleto = bpy.data.objects.new("Armature", bpy.data.armatures.new("Armature"))
    bpy.context.scene.collection.objects.link(esqueleto)
    so_este(esqueleto, "EDIT")
    for nome, posicao in JUNTAS.items():
        osso = esqueleto.data.edit_bones.new(nome)
        osso.head = posicao
        osso.tail = osso.head + Vector((0, 0, 0.04))
    for nome, pai in PAIS.items():
        esqueleto.data.edit_bones[nome].parent = esqueleto.data.edit_bones[pai]
    bpy.ops.object.mode_set(mode="OBJECT")

    grupos = {nome: malha.vertex_groups.new(name=nome) for nome in JUNTAS}
    for v in malha.data.vertices:
        for nome, peso in pesos(v.co).items():
            grupos[nome].add([v.index], peso, "REPLACE")
    malha.parent = esqueleto
    prender(malha, esqueleto)

    # O descanso em T: braços na horizontal e pernas retas. A malha fica nesta pose, e ela vira
    # o descanso dos ossos.
    so_este(esqueleto, "POSE")
    for lado, sinal in (("Left", 1), ("Right", -1)):
        for osso, filho in (("UpperArm", "LowerArm"), ("LowerArm", "Hand"), ("Hand", "IndexDistal")):
            apontar(esqueleto, lado + osso, lado + filho, (sinal, 0, 0))
        for osso, filho in (("UpperLeg", "LowerLeg"), ("LowerLeg", "Foot")):
            apontar(esqueleto, lado + osso, lado + filho, (0, 0, -1))
    so_este(malha)
    bpy.ops.object.modifier_apply(modifier="Armature")
    so_este(esqueleto, "POSE")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    prender(malha, esqueleto)
    bpy.ops.export_scene.gltf(filepath=saida, export_format="GLB", export_animations=False, export_yup=True)


main()
