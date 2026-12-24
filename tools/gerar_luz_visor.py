# A MÁSCARA DO VISOR DO ASTRONAUTA (Fase 25.6): o astronauta não tem boca, e o visor acende
# com a voz. O modelo é uma malha só, sem peça para o visor; a máscara diz onde ele está na
# pintura. Sai do próprio modelo (CC0): os triângulos da frente da cabeça cuja pintura é de
# metal liso (o vidro). Python puro (numpy e Pillow):
#
#   python -I tools/gerar_luz_visor.py assets/models/avatar/personagens
#
# Rode de novo se o astronauta.glb ou as imagens dele mudarem.
import json
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

LADO = 512
# A frente da cabeça (m, na pose de descanso): acima do pescoço, virada para +Z.
ALTURA, FRENTE, LARGURA = 1.2, 0.05, 0.35
# O vidro na textura de metal e aspereza: azul (metal) alto e verde (áspero) baixo.
METAL, ASPERO = 0.4, 0.45


def main(pasta):
    dados = open(os.path.join(pasta, "astronauta.glb"), "rb").read()
    tamanho = struct.unpack("<I", dados[12:16])[0]
    gltf = json.loads(dados[20:20 + tamanho])
    binario = dados[20 + tamanho + 8:]

    def ler(indice):
        acesso = gltf["accessors"][indice]
        visao = gltf["bufferViews"][acesso["bufferView"]]
        tipo = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[acesso["componentType"]]
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[acesso["type"]]
        largura = n * tipo().itemsize
        passo = visao.get("byteStride", largura)
        inicio = visao.get("byteOffset", 0) + acesso.get("byteOffset", 0)
        cru = np.frombuffer(binario, np.uint8, passo * acesso["count"], inicio).reshape(acesso["count"], passo)
        return cru[:, :largura].copy().view(tipo).reshape(acesso["count"], n)

    parte = gltf["meshes"][0]["primitives"][0]
    pontos = ler(parte["attributes"]["POSITION"])
    uv = ler(parte["attributes"]["TEXCOORD_0"])
    faces = ler(parte["indices"]).reshape(-1, 3)
    pintura = np.array(Image.open(os.path.join(pasta, "astronauta_metal.png")).convert("RGB"), float) / 255
    lado = pintura.shape[0]
    centro = pontos[faces].mean(1)
    meio = np.clip((uv[faces].mean(1) * lado).astype(int), 0, lado - 1)
    cor = pintura[meio[:, 1], meio[:, 0]]
    vidro = (centro[:, 1] > ALTURA) & (centro[:, 2] > FRENTE) & (np.abs(centro[:, 0]) < LARGURA) \
        & (cor[:, 2] > METAL) & (cor[:, 1] < ASPERO)
    mascara = Image.new("L", (lado, lado), 0)
    desenho = ImageDraw.Draw(mascara)
    for triangulo in uv[faces][vidro]:
        desenho.polygon([tuple(p) for p in triangulo * lado], fill=255, outline=255)
    # Um pixel a mais em volta, para a borda não aparecer quando a imagem encolhe.
    mascara = mascara.filter(ImageFilter.MaxFilter(3)).resize((LADO, LADO), Image.LANCZOS)
    mascara.save(os.path.join(pasta, "astronauta_luz.png"), optimize=True)
    print("visor: %d triângulos" % vidro.sum())


if __name__ == "__main__":
    main(sys.argv[1])
