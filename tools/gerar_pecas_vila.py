#!/usr/bin/env python3
"""As peças da vila do RPG (Fase 26.3), tiradas do Medieval Village MegaKit.

Rode à mão, com a pasta do kit aberto (ela fica fora do repositório):

    python tools/gerar_pecas_vila.py "<...>/Medieval Village MegaKit[Standard]"

Precisa de Python com numpy e Pillow. Rodar de novo dá os mesmos arquivos. O
kit: https://quaternius.com, edição Standard, CC0. O que o script faz:

  1. MODELOS: junta só as peças de PIECES num arquivo, pieces.glb, com um nó por
     peça (o nome é o do kit). Fica só o que o hub desenha: posição, normal, um
     UV e os índices. As texturas não vão dentro dele: o VillageKit põe os
     materiais do hub pelo nome de cada material.
  2. VIDRO: o vidro de janelas e portas sai num nó à parte ("<peça>_glass"),
     porque é a única parte da peça que muda quando a casa acende. A porta com
     grade tem um buraco sem vidro, por onde se via o outro lado da casa: ela
     ganha um (PEEPHOLES).
  3. NEVE: a cor do vértice fica preta onde a neve não pode pousar, e o shader a
     respeita. São as faces com menos de THIN metros das peças de ripa fina
     (numa ripa de 2 cm, a neve vira um tracejado branco que pisca) e toda a
     madeira que fica abrigada, embaixo do beiral ou da sacada.
  4. TEXTURAS: só as seis que o hub não tem (telha, pedra talhada e a madeira
     entalhada), reduzidas, em JPG. A madeira vai em cinza: a cor vem
     da Wood049 do hub, e do kit fica só o claro e escuro do entalhe.
     O relevo sai de "Normals Godot-Unity": o da pasta glTF tem o verde
     invertido, e na Godot a luz bateria pelo lado errado.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets/quaternius/medieval_village"

PIECES = [
    # O térreo, de pedra.
    "Wall_UnevenBrick_Straight", "Wall_UnevenBrick_Door_Round",
    "Wall_UnevenBrick_Window_Wide_Round", "Wall_UnevenBrick_Window_Thin_Round",
    "Corner_Exterior_Brick", "Corner_ExteriorWide_Brick", "DoorFrame_Round_Brick",
    # Os andares de cima, de madeira e reboco.
    "Wall_Plaster_Straight", "Wall_Plaster_Straight_L", "Wall_Plaster_Straight_R",
    "Wall_Plaster_Window_Wide_Flat", "Wall_Plaster_Door_Flat",
    "Corner_Exterior_Wood", "DoorFrame_Flat_WoodDark",
    # Portas, janelas e venezianas.
    "Door_4_Round", "Door_8_Round", "Door_1_Flat",
    "Window_Wide_Round1", "Window_Wide_Flat1", "Window_Thin_Round1",
    "WindowShutters_Wide_Round_Open", "WindowShutters_Wide_Flat_Open",
    # A sacada.
    "Balcony_Cross_Straight", "Floor_WoodDark", "Prop_Support",
    # Os telhados: um por tamanho de casa (VillagePlan.HOUSE_SIZES) e o da torre.
    "Roof_RoundTiles_4x6", "Roof_RoundTiles_4x8", "Roof_RoundTiles_6x6",
    "Roof_RoundTiles_6x8", "Roof_RoundTiles_6x10", "Roof_RoundTiles_8x10",
    "Roof_RoundTiles_8x12", "Roof_Tower_RoundTiles",
    "Roof_Front_Brick4", "Roof_Front_Brick6", "Roof_Front_Brick8", "Prop_Chimney",
    # As miudezas da rua.
    "Prop_Crate", "Prop_Wagon",
]
# As peças que perdem a neve nas faces finas, e o que é "fina" (m).
THIN_PIECES = ("Window", "Door_", "DoorFrame_Flat", "Balcony")
THIN = 0.06
# As peças em que a madeira fica abrigada, pelo beiral ou pela sacada.
SHELTERED_PIECES = ("Wall_", "Roof_", "Prop_Support")
GLASS = "MI_WindowGlass"
# O vidro atrás da grade: (x de, x até, y de, y até), no meio da folha (z = 0).
PEEPHOLES = {"Door_8_Round": (0.15, 0.88, 1.36, 1.86)}

# (arquivo do kit, arquivo do hub, em cinza?, lado em px). A pedra talhada fica à
# altura dos olhos (os cantos e a moldura da porta): ela guarda os 2048.
TEXTURES = [
    ("Textures/T_RoundTiles_BaseColor.png", "round_tiles_color.jpg", False, 1024),
    ("Textures/Normals Godot-Unity/T_RoundTiles_Normal.png", "round_tiles_normal.jpg", False, 1024),
    ("Textures/T_RockTrim_BaseColor.png", "rock_trim_color.jpg", False, 2048),
    ("Textures/Normals Godot-Unity/T_RockTrim_Normal.png", "rock_trim_normal.jpg", False, 2048),
    ("Textures/T_WoodTrim_BaseColor.png", "wood_trim_shade.jpg", True, 1024),
    ("Textures/Normals Godot-Unity/T_WoodTrim_Normal.png", "wood_trim_normal.jpg", False, 1024),
]
JPG_QUALITY = 88

COMPONENT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read_accessor(gltf, data, index):
    """Um accessor do glTF como matriz (uma linha por item)."""
    accessor = gltf["accessors"][index]
    view = gltf["bufferViews"][accessor["bufferView"]]
    assert "byteStride" not in view, "o kit não intercala os dados"
    width = WIDTH[accessor["type"]]
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    kind = COMPONENT[accessor["componentType"]]
    return np.frombuffer(data, kind, accessor["count"] * width, start).reshape(-1, width)


def snow_mask(points, triangles):
    """1 onde a neve pode pousar; 0 nos vértices das faces finas demais."""
    a, b, c = (points[triangles[:, i]] for i in range(3))
    longest = np.max([np.linalg.norm(b - a, axis=1), np.linalg.norm(c - b, axis=1),
                      np.linalg.norm(a - c, axis=1)], axis=0)
    # A altura do triângulo sobre o lado maior é a largura da ripa.
    height = np.linalg.norm(np.cross(b - a, c - a), axis=1) / np.maximum(longest, 1e-6)
    mask = np.ones(len(points), dtype="u1")
    mask[triangles[height < THIN].ravel()] = 0
    return mask


class Glb:
    """Monta um .glb com várias malhas e nenhum recurso de fora."""

    def __init__(self):
        self.data = bytearray()
        self.json = {"asset": {"version": "2.0", "generator": "gerar_pecas_vila.py"},
                     "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [],
                     "materials": [], "accessors": [], "bufferViews": []}

    def material(self, name):
        names = [m["name"] for m in self.json["materials"]]
        if name not in names:
            self.json["materials"].append({"name": name})
            return len(names)
        return names.index(name)

    def accessor(self, array, kind, component, target, **extra):
        while len(self.data) % 4:
            self.data.append(0)
        self.json["bufferViews"].append({"buffer": 0, "byteOffset": len(self.data),
                                         "byteLength": array.nbytes, "target": target})
        self.data += array.tobytes()
        self.json["accessors"].append({"bufferView": len(self.json["bufferViews"]) - 1,
                                       "componentType": component, "count": len(array), "type": kind, **extra})
        return len(self.json["accessors"]) - 1

    def add(self, name, primitives):
        self.json["meshes"].append({"name": name, "primitives": primitives})
        self.json["scenes"][0]["nodes"].append(len(self.json["nodes"]))
        self.json["nodes"].append({"name": name, "mesh": len(self.json["meshes"]) - 1})

    def save(self, path):
        self.json["buffers"] = [{"byteLength": len(self.data)}]
        text = json.dumps(self.json, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        self.data += b"\0" * (-len(self.data) % 4)
        with open(path, "wb") as out:
            out.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(self.data)))
            out.write(struct.pack("<I4s", len(text), b"JSON") + text)
            out.write(struct.pack("<I4s", len(self.data), b"BIN\0") + bytes(self.data))


def add_piece(glb, folder, name):
    gltf = json.loads((folder / f"{name}.gltf").read_text(encoding="utf-8"))
    data = (folder / f"{name}.bin").read_bytes()
    node = gltf["nodes"][0]
    assert len(gltf["nodes"]) == 1 and not {"translation", "rotation", "scale", "matrix"} & node.keys(), name
    solid, glass = [], []
    for primitive in gltf["meshes"][0]["primitives"]:
        read = lambda key: read_accessor(gltf, data, primitive["attributes"][key])
        points, normals, uvs = read("POSITION"), read("NORMAL"), read("TEXCOORD_0")
        indices = read_accessor(gltf, data, primitive["indices"]).ravel().astype("<u4")
        attributes = {
            "POSITION": glb.accessor(points, "VEC3", 5126, 34962,
                                     min=points.min(0).tolist(), max=points.max(0).tolist()),
            "NORMAL": glb.accessor(normals, "VEC3", 5126, 34962),
            "TEXCOORD_0": glb.accessor(uvs, "VEC2", 5126, 34962),
        }
        material = gltf["materials"][primitive["material"]]["name"]
        sheltered = name.startswith(SHELTERED_PIECES) and "Wood" in material
        if sheltered or name.startswith(THIN_PIECES):
            mask = np.zeros(len(points), "u1") if sheltered else snow_mask(points, indices.reshape(-1, 3))
            color = np.repeat(mask[:, None] * 255, 4, axis=1).astype("u1")
            color[:, 3] = 255
            attributes["COLOR_0"] = glb.accessor(color, "VEC4", 5121, 34962, normalized=True)
        small = len(points) < 65536
        (glass if material == GLASS else solid).append({
            "attributes": attributes, "material": glb.material(material),
            "indices": glb.accessor(indices.astype("<u2") if small else indices, "SCALAR",
                                    5123 if small else 5125, 34963)})
    if name in PEEPHOLES:
        x0, x1, y0, y1 = PEEPHOLES[name]
        points = np.array([[x0, y0, 0], [x1, y0, 0], [x1, y1, 0], [x0, y1, 0]], "<f4")
        glass.append({"material": glb.material(GLASS), "attributes": {
            "POSITION": glb.accessor(points, "VEC3", 5126, 34962,
                                     min=points.min(0).tolist(), max=points.max(0).tolist()),
            "NORMAL": glb.accessor(np.array([[0, 0, 1]] * 4, "<f4"), "VEC3", 5126, 34962),
            "TEXCOORD_0": glb.accessor(np.array([[0, 1], [1, 1], [1, 0], [0, 0]], "<f4"), "VEC2", 5126, 34962)},
            "indices": glb.accessor(np.array([0, 1, 2, 0, 2, 3], "<u2"), "SCALAR", 5123, 34963)})
    glb.add(name, solid)
    if glass:
        glb.add(f"{name}_glass", glass)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    kit = Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    glb = Glb()
    for name in PIECES:
        add_piece(glb, kit / "glTF", name)
    glb.save(OUT / "pieces.glb")
    for source, target, gray, size in TEXTURES:
        image = Image.open(kit / source).convert("L" if gray else "RGB")
        image = image.resize((size, size), Image.LANCZOS)
        image.save(OUT / target, quality=JPG_QUALITY, optimize=True, subsampling=0)
    for path in sorted(OUT.iterdir()):
        print(f"{path.stat().st_size / 1024:8.0f} KB  {path.name}")


if __name__ == "__main__":
    main()
