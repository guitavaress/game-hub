# AS PINTURAS DO AVATAR MONTADO (Fase 25.13). Só o avatar_montar.py usa este módulo.
#
#   - A PELE é só o DESENHO: a pintura do MakeHuman dividida pela cor média e sem as manchas
#     largas dela. A cor vem de fora, e por isso qualquer rosto aceita qualquer pele. O lábio e o
#     corado saem da pintura e viram um mapa (skin_zones), que o shader pinta conforme a pele.
#   - Cada rosto tem uma imagem só do rosto (FACE_TILE). O resto da cabeça, as mãos e as pernas
#     são da pele do corpo, a mesma para todos; na borda, as duas são iguais.
#   - A ROUPA traz a sombra das dobras por cima e o TETO DA PINTURA da galeria (25.3).
#   - O CABELO e a sobrancelha guardam só a luz do fio e onde há fio.
import glob
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

import avatar_montar_chapeus as hats
import avatar_montar_lista as parts
from avatar_montar_molde import BASE, PACKS, dress, islands, read_piece, triangles
from avatar_vrm import TETO, esticar

LIGHT = np.array([0.2126, 0.7152, 0.0722])
MIDDLE = 0.45                                   # a cor média da pele vira 0,45; o shader divide de volta
FACE_TILE = (0.770, 0.350, 1.0, 0.700)          # onde o rosto mora na pele (x0, y0, x1, y1)
FACE_SIZE = (352, 544)                          # comparado na tela com 448x704: a diferença não se vê
RELIEF_SIZE = (256, 384)
ZONES_SIZE = (128, 192)
OUTFIT_SIZE = {"suit": 512}                     # um pano liso; os outros têm 1024

# As MARCAS estampadas (frações da imagem): saem, e fica só o pano em volta. O do MakeHuman nas
# camisetas, o nome na etiqueta do jeans e as marcas de verdade nos tênis.
_JEANS_LABEL = {"male_casualsuit06": (0.487, 0.447, 0.553, 0.482), "male_casualsuit03": (0.487, 0.447, 0.553, 0.482),
                "male_casualsuit02": (0.487, 0.422, 0.553, 0.458), "male_casualsuit05": (0.360, 0.565, 0.425, 0.597)}
MARKS = {
    "male_casualsuit02": [(0.485, 0.09, 0.63, 0.24)],
    "female_casualsuit02": [(0.70, 0.145, 0.88, 0.315)],
    "male_casualsuit06": [(0.19, 0.10, 0.31, 0.17), (0.43, 0.10, 0.64, 0.21)],
}


def linear(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def srgb(a):
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * np.clip(a, 0, None) ** (1 / 2.4) - 0.055)


def blur(a, r):
    return gaussian_filter(a, (r, r, 0) if a.ndim == 3 else r)


def blur_inside(a, inside, r):
    """O borrão só com o que está "inside": o resto não puxa a cor."""
    share = np.maximum(blur(inside, r), 1e-4)
    return blur(a * inside[..., None], r) / share[..., None] if a.ndim == 3 else blur(a * inside, r) / share


def smooth(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


def read(path, size=None, mode="RGB"):
    im = Image.open(path).convert(mode)
    if size is not None and im.size != tuple(size):
        im = im.resize(size, Image.LANCZOS)
    return np.asarray(im) / 255.0


def write(folder, name, a, kind="color"):
    """kind: color (BC7), plain (BC1: a metade do peso), normal (relevo) ou mask (um valor só)."""
    if kind == "mask":      # só no vermelho: a Godot usa o formato de um canal, mais fino
        a = np.dstack([a, np.zeros_like(a), np.zeros_like(a)])
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype("u1"))
    path = os.path.join(folder, name + ".webp")
    im.save(path, lossless=kind in ("normal", "mask"), quality=96, method=6, exact=True)
    if not os.path.exists(path + ".import"):    # o que está lá tem o uid
        with open(path + ".import", "w", encoding="utf-8", newline="\n") as f:
            f.write(IMPORT % {"bc7": "true" if kind == "color" else "false", "normal": 1 if kind == "normal" else 2})


IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=%(bc7)s
compress/normal_map=%(normal)d
mipmaps/generate=true
detect_3d/compress_to=0
"""


# --- A pele --------------------------------------------------------------------------------

def _skin_file(name):
    return glob.glob("%sskins/%s/*.png" % (PACKS, name))[0]


def _tile(a):
    h, w = a.shape[:2]
    x0, y0, x1, y1 = FACE_TILE
    return a[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)]


def _uv_grid(h, w):
    """As coordenadas (na pele inteira) de cada ponto do recorte do rosto."""
    y, x = np.mgrid[0:h, 0:w]
    x0, y0, x1, y1 = FACE_TILE
    return x0 + (x + 0.5) / w * (x1 - x0), y0 + (y + 0.5) / h * (y1 - y0)


def _lips():
    """Onde está o lábio: o que é bem mais vermelho que a pele em volta nas pinturas claras. O
    desenho do molde é o mesmo em todas."""
    found = []
    for name in ("young_caucasian_female", "young_caucasian_male"):
        a = _tile(linear(read(_skin_file(name))))
        u, v = _uv_grid(*a.shape[:2])
        red = np.log(np.maximum(a[..., 0], 0.01) / np.maximum(a[..., 1], 0.01))
        box = smooth(0.888, 0.895, u) * (1 - smooth(0.945, 0.955, u)) * smooth(0.435, 0.455, v) * (1 - smooth(0.585, 0.605, v))
        low, high = np.median(red[box > 0.5]), np.percentile(red[box > 0.5], 96)
        found.append(smooth(0.35, 0.75, (red - low) / (high - low)) * box)
    return blur(np.maximum(found[0], found[1]), 1.5)


def _flat(a, inside, wide, light=0.85, color=0.95):
    """Tira a mancha larga: a luz de estúdio, a testa clara, o cinza em volta da boca."""
    tone = np.log(np.clip(a, 0.003, 1))
    middle = np.median(tone[inside > 0.5].reshape(-1, 3), 0)
    broad = blur_inside(tone, inside, wide) - middle
    gray = broad.mean(2, keepdims=True)
    left = tone - middle - gray * light - (broad - gray) * color
    # da cor do detalhe fica só um pouco: numa pele escura, o resto dela era um azulado
    gray = left.mean(2, keepdims=True)
    return np.exp(gray + (left - gray) * 0.45)


def body_skin():
    """A pele do corpo, em 1024: vale para os dois corpos. O tronco, que nenhuma roupa mostra, fica
    liso."""
    a = linear(read(_skin_file("young_caucasian_male"), (1024, 1024)))
    y, x = np.mgrid[0:1024, 0:1024] / 1024.0
    trunk = smooth(0.12, 0.16, x) * (1 - smooth(0.62, 0.65, x)) * smooth(0.20, 0.25, y) * (1 - smooth(0.58, 0.64, y))
    flat = _flat(a, 1 - trunk, 60, 0.75, 0.80)
    # a palma, a sola e a unha não passam muito da cor média: na pele clara ficariam brancas
    flat = np.where(flat > 1, 1 + (flat - 1) * 0.6, flat)
    trunk = np.maximum(trunk, (x > 0.955) & (y > 0.74))     # e o rodapé da imagem
    return flat * (1 - trunk[..., None]) + trunk[..., None]


def _face(name, body, lips):
    a = _tile(linear(read(_skin_file(name))))
    h, w = a.shape[:2]
    u, v = _uv_grid(h, w)
    # o cabelo pintado na têmpora e no couro cabeludo (as pinturas africanas) sai
    lum = np.log(np.maximum(a @ LIGHT, 0.002))
    skin = np.median(lum[(u > 0.80) & (np.abs(v - 0.52) < 0.05)])
    hair = smooth(-0.18, -0.50, blur(lum, 7) - skin) * (1 - smooth(0.84, 0.90, u)) * smooth(0.055, 0.10, np.abs(v - 0.52) + 0.10 * (1 - smooth(0.785, 0.80, u)))
    hair = np.clip(blur((hair > 0.25) * 1.0, 9) * 2.2, 0, 1)
    inside = (1 - lips) * (1 - hair) + 1e-3
    out = _flat(a, inside, 26, 0.92)     # também a sombra da barba, que na pele clara ficava cinza
    if "african" in name:       # pintadas com mais contraste: numa pele clara, a sombra virava barba
        out = out ** 0.7
    # o lábio: só o desenho dele, em volta da própria cor média
    mouth = lips > 0.6
    own = np.log(np.clip(a, 0.003, 1))
    own = own - np.median(own[mouth], 0)
    own = np.exp(own.mean(2, keepdims=True) * 0.8 + (own - own.mean(2, keepdims=True)) * 0.35)
    out = out * (1 - lips[..., None]) + own * lips[..., None]
    # a borda da imagem é igual à pele do corpo
    edge = smooth(0.770, 0.800, u) * smooth(0.352, 0.385, v) * (1 - smooth(0.660, 0.698, v)) * (1 - hair)
    around = _resize(_tile(body), (w, h))
    return out * edge[..., None] + around * (1 - edge[..., None]), edge


def _resize(a, size):
    return np.dstack([np.asarray(Image.fromarray(a[..., k].astype("f4")).resize(size, Image.LANCZOS)) for k in range(a.shape[2])]) if a.ndim == 3 \
        else np.asarray(Image.fromarray(a.astype("f4")).resize(size, Image.LANCZOS))


def skins(folder):
    body, lips = body_skin(), _lips()
    write(folder, "skin_body", srgb(body * MIDDLE), "plain")
    # o corado: onde a pele clara é mais vermelha (bochecha, nariz, orelha), bem borrado
    a = _tile(linear(read(_skin_file("young_caucasian_male"))))
    red = np.log(np.maximum(a[..., 0], 0.01) / np.maximum(a[..., 1], 0.01))
    red = blur_inside(red, 1 - lips + 1e-3, 14)
    blush = smooth(np.percentile(red, 55), np.percentile(red, 97), red)
    u, v = _uv_grid(*red.shape)
    blush = blur(blush * smooth(0.80, 0.83, u) * smooth(0.36, 0.40, v) * (1 - smooth(0.64, 0.69, v)), 6)
    write(folder, "skin_zones", np.dstack([_resize(lips, ZONES_SIZE), _resize(blush, ZONES_SIZE), np.zeros(ZONES_SIZE[::-1])]))
    for faces in parts.FACES.values():
        for name, _, _, _, source in faces:
            face, edge = _face(source, body, lips)
            write(folder, "face_" + name, srgb(_resize(face, FACE_SIZE) * MIDDLE))
            fine = np.log(np.clip(face.mean(2), 0.05, 4))
            fine = np.clip(fine - blur(fine, 3.5), -0.25, 0.25) * edge
            bump = hats.relief(np.pad(_resize(fine, (512, 768)), 0), 2.6)
            write(folder, "face_%s_n" % name, (bump[::2, ::2] + bump[1::2, 1::2] + bump[::2, 1::2] + bump[1::2, ::2]) / 4, "normal")


def pores(folder):
    """Os poros: um grão pequeno que se repete, com furinhos."""
    n = 256
    noise = np.fft.fft2(np.random.default_rng(7).normal(size=(n, n)))
    far = np.hypot(*np.meshgrid(np.fft.fftfreq(n), np.fft.fftfreq(n)))
    grain = np.real(np.fft.ifft2(noise * np.exp(-((far - 0.11) / 0.05) ** 2)))
    write(folder, "pores", hats.relief(np.minimum(grain / grain.std(), 0.4), 0.35), "normal")


# --- Os panos ------------------------------------------------------------------------------

def _erase(color, box):
    """Apaga uma marca: o que destoa da cor da borda da caixa vira o pano em volta."""
    h, w = color.shape[:2]
    m = int(0.02 * w)
    x0, y0, x1, y1 = (int(k * s) for k, s in zip(box, (w, h, w, h)))
    r = color[max(0, y0 - m):y1 + m, max(0, x0 - m):x1 + m].copy()
    ref = np.median(r[:m].reshape(-1, 3), 0)
    odd = (np.abs(r - ref).max(2) > 0.10) & (np.abs((r - r.mean(2, keepdims=True)) - (ref - ref.mean())).max(2) > 0.035)
    odd |= np.abs(r - blur(r, 14)).max(2) > 0.030       # o anel cinza no pano branco
    mark = blur(odd * 1.0, 2.5) > 0.05
    keep = np.zeros(mark.shape, bool)
    keep[m // 2:-(m // 2), m // 2:-(m // 2)] = True
    return _fill(color, mark & keep, (max(0, y0 - m), max(0, x0 - m)))


def _fill(color, mark, at=(0, 0)):
    """Preenche o que está marcado com a cor em volta, do largo para o fino, e um grão de pano."""
    y, x = at
    r = color[y:y + mark.shape[0], x:x + mark.shape[1]].copy()
    inside = (~mark) * 1.0
    base = np.broadcast_to(np.median(r[~mark], 0), r.shape)
    for size in (40, 18, 9, 4):
        k = np.clip(blur(inside, size) / 0.15, 0, 1)[..., None]
        base = base * (1 - k) + k * blur_inside(r, inside, size)
    base = base + np.random.default_rng(3).normal(size=mark.shape)[..., None] * 0.008
    p = blur(mark * 1.0, 1.2)[..., None]
    color[y:y + mark.shape[0], x:x + mark.shape[1]] = r * (1 - p) + base * p
    return color


def _box(shape, box):
    h, w = shape[:2]
    m = np.zeros((h, w), bool)
    m[int(box[1] * h):int(box[3] * h), int(box[0] * w):int(box[2] * w)] = True
    return m


def _clean_shoes(name, color):
    """As marcas de verdade na foto dos tênis."""
    light = color.mean(2)
    if name == "shoes05":        # as três barras dos dois lados e o símbolo na sola
        white = blur(light, 1.0)
        for box in ((0.225, 0.520, 0.385, 0.735), (0.585, 0.535, 0.785, 0.735)):
            color = _fill(color, blur(((white < 0.52) & _box(color.shape, box)) * 1.0, 1.6) > 0.10)
        color = _fill(color, _box(color.shape, (0.258, 0.150, 0.325, 0.225)))
        color = _fill(color, _box(color.shape, (0.450, 0.500, 0.525, 0.560)) & (color[..., 1] > color[..., 0] * 1.02))
    if name == "shoes06":        # o símbolo no bico e as letras da etiqueta
        color = _fill(color, _box(color.shape, (0.462, 0.795, 0.528, 0.828)))
        color = _fill(color, blur((_box(color.shape, (0.450, 0.375, 0.575, 0.445)) & (light < 0.62)) * 1.0, 1.5) > 0.08)
    return color


def _textures(piece):
    path = glob.glob(piece["folder"] + "/*.mhmat")[0]
    found = {}
    for line in open(path, encoding="utf8", errors="replace"):
        w = line.split()
        if len(w) > 1 and w[0].endswith("Texture"):
            found[w[0]] = os.path.join(piece["folder"], w[1])
    return found


def _brightness(color, uv_tri, area):
    """A luz (linear) que 98% da área não passa: a conta da galeria (avatar_vrm.claridade)."""
    h, w = color.shape[:2]
    middle = uv_tri.mean(1) % 1.0
    light = linear(color[((1 - middle[:, 1]) * (h - 1)).astype(int), (middle[:, 0] * (w - 1)).astype(int)]) @ LIGHT
    order = np.argsort(light)
    return light, light[order][np.searchsorted(np.cumsum(area[order]) / area.sum(), 0.98)]


def cloth(folder, kind, name):
    """A pintura e o relevo de um pano, e a luz média da parte que recebe a cor."""
    pack, source, _, plain = parts.KINDS[kind][name]
    piece = read_piece(pack, source)
    files = _textures(piece)
    size = OUTFIT_SIZE.get(name, 1024) if kind == "outfit" else 512
    color = read(files["diffuseTexture"], (1024, 1024))
    for box in MARKS.get(source, []):
        color = _erase(color, box)
    if source in _JEANS_LABEL:
        color = _label(color, _JEANS_LABEL[source])
    color = _clean_shoes(source, color)
    if "aomapTexture" in files:
        shade = read(files["aomapTexture"], (1024, 1024), "L")
        color = srgb(linear(color) * (0.25 + 0.75 * shade[..., None]))
    # estica a pintura para fora do desenho: o fundo não aparece nas emendas de longe
    uv_tri = piece["uv"][triangles(piece["faces"], piece["uv_faces"])[1]]
    drawn = Image.new("L", (1024, 1024))
    pen = ImageDraw.Draw(drawn)
    for t in (uv_tri % 1.0001) * [1023, -1023] + [0, 1023]:
        pen.polygon([tuple(p) for p in t], fill=255, outline=255)
    color = np.asarray(esticar(Image.fromarray((np.clip(color, 0, 1) * 255).astype("u1")), np.asarray(drawn) > 0)) / 255.0

    tri = triangles(piece["faces"], piece["uv_faces"])[0]
    spots = dress(piece, BASE)
    area = np.linalg.norm(np.cross(spots[tri[:, 1]] - spots[tri[:, 0]], spots[tri[:, 2]] - spots[tri[:, 0]]), axis=1)
    light, top = _brightness(color, uv_tri, area)
    fit = min(1.0, TETO / top)
    color = srgb(linear(color) * fit)
    island = islands(piece["faces"], len(piece["refs"]))
    tinted = ~np.isin(np.bincount(island)[island[tri[:, 0]]], plain)
    main = float(np.median(light[tinted]) * fit)
    if size != 1024:
        color = np.asarray(Image.fromarray((np.clip(color, 0, 1) * 255).astype("u1")).resize((size, size), Image.LANCZOS)) / 255.0
    write(folder, name, color, "plain")
    if "normalmapTexture" in files:
        n = 384 if kind == "outfit" else 256
        write(folder, name + "_n", read(files["normalmapTexture"], (n, n)), "normal")
    # a cor de fábrica: a mediana do que recebe a cor, para o catálogo
    h, w = color.shape[:2]
    middle = uv_tri[tinted].mean(1) % 1.0
    own = np.median(linear(color[((1 - middle[:, 1]) * (h - 1)).astype(int), (middle[:, 0] * (w - 1)).astype(int)]), 0)
    return name, {"light": round(main, 4), "ceiling": round(float(top * fit), 3), "relief": "normalmapTexture" in files, "color": [round(float(c), 4) for c in srgb(own)]}


def _label(color, box):
    """O couro da etiqueta fica; o nome nela sai."""
    h, w = color.shape[:2]
    x0, y0, x1, y1 = (int(k * s) for k, s in zip(box, (w, h, w, h)))
    r = color[y0:y1, x0:x1]
    leather = (r[..., 0] > r[..., 2] + 0.06)
    if leather.sum() > 50:
        dark = blur((leather & (r.mean(2) < np.median(r.mean(2)[leather]) - 0.03)) * 1.0, 1.0) > 0.12
        mark = np.zeros((h, w), bool)
        mark[y0:y1, x0:x1] = dark
        at = (max(0, y0 - 30), max(0, x0 - 30))
        inner = mark[at[0]:y1 + 30, at[1]:x1 + 30]
        r = color[at[0]:y1 + 30, at[1]:x1 + 30]
        warm = np.median(color[y0:y1, x0:x1][leather], 0)
        p = blur(inner * 1.0, 0.8)[..., None]
        color[at[0]:y1 + 30, at[1]:x1 + 30] = r * (1 - p) + warm * p
    return color


# --- Os fios, os olhos e a boca ------------------------------------------------------------

def hair(folder, name):
    im = read(glob.glob("%shair/%s/*diffuse.png" % (PACKS, parts.HAIR[name][1]))[0], (1024, 1024), "RGBA")
    light, inside = linear(im[..., :3]).mean(2), im[..., 3] > 0.6
    light = np.clip(light / np.median(light[inside]), 0, 6) ** 0.75
    # fora do fio vai a luz de dentro, para a borda não puxar para o preto
    light = np.where(inside, light, np.clip(blur_inside(light, inside * 1.0, 12), 0.2, 3))
    if name == "long":
        im = im * (1 - _box(im.shape, (0.60, 0.94, 1.0, 1.0)))[..., None]       # o rodapé da imagem
    both = _resize(np.dstack([srgb(np.clip(light * 0.3, 0, 1))] * 3 + [im[..., 3]]), (512, 512))
    write(folder, "hair_" + name, both)


def brows(folder):
    x0, y0, x1, y1 = (int(k * 512) for k in parts.BROW_CROP)
    for name, (_, source, _, _) in parts.EYEBROWS.items():
        a = read("%seyebrows/%s/%s.png" % (PACKS, source, source), None, "RGBA")[y0:y1, x0:x1, 3]
        write(folder, "brow_" + name, a, "mask")
    source = parts.FACE_PARTS["lashes"][1]
    write(folder, "lashes", read("%seyelashes/%s/%s.png" % (PACKS, source, source), (256, 256), "RGBA")[..., 3], "mask")


def small(folder):
    """O olho, com a íris em cinza (a cor vem de fora), os dentes e a língua."""
    a = read(PACKS + "eyes/materials/grey_eye.png", (512, 512))
    y, x = np.mgrid[0:512, 0:512] / 512.0
    far = np.minimum(np.hypot(x - 0.288, y - 0.709), np.hypot(x - 0.702, y - 0.296))
    iris = 1 - smooth(0.106, 0.120, far)
    gray = linear(a) @ LIGHT
    ring = (far > 0.045) & (far < 0.10)
    gray = np.clip(gray / np.median(gray[ring]), 0, 2.2) * 0.45
    a = srgb(linear(a) * (1 - iris[..., None]) + gray[..., None] * iris[..., None])
    write(folder, "eye", a, "plain")
    write(folder, "teeth", read(PACKS + "teeth/teeth_base/teeth.png", (256, 256)), "plain")
    write(folder, "tongue", read(glob.glob(PACKS + "tongue/tongue01/*.png")[0], (128, 128)), "plain")
    pores(folder)


def our_hats(folder, name):
    color, bump = hats.MAKERS[name][1]()
    write(folder, name, color, "plain")
    bump = _resize(bump, (256, 256))
    write(folder, name + "_n", bump, "normal")
    light = float(np.median(linear(color) @ LIGHT))
    return name, {"light": round(light, 4), "ceiling": round(float(np.percentile(linear(color) @ LIGHT, 98)), 3), "relief": True, "color": [1, 1, 1]}


def jobs():
    """Todas as pinturas, em pedaços que não dependem um do outro: (função, argumentos)."""
    todo = [(skins, ()), (brows, ()), (small, ())] + [(hair, (n,)) for n in parts.HAIR] + [(our_hats, (n,)) for n in hats.MAKERS]
    return todo + [(cloth, (kind, n)) for kind in ("outfit", "shoes", "hat") for n in parts.KINDS[kind]]
