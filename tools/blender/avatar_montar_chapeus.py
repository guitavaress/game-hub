# OS CHAPÉUS DO HUB (Fase 25.13): o gorro e o boné, feitos por conta em cima da cabeça do corpo
# médio. São nossos (CC0, como a cabeça de que saem). Só o avatar_montar.py usa este módulo.
#
# Cada ponto se apoia no triângulo mais perto do couro cabeludo; por isso o chapéu serve a todo
# rosto e às quatro formas. A barra mora num PLANO inclinado: ela sai reta, sem subir e descer com
# o relevo da cabeça.
import numpy as np

from avatar_montar_molde import BODY

ROUND = 64            # quantos lados tem a volta da cabeça
CENTER_Z = 0.052      # o meio da cabeça, de frente para trás (m), no homem médio
# A barra de cada um: a altura (m) no meio da cabeça e o quanto sobe para a testa.
LINES = {"beanie": (1.7135, 0.23), "cap": (1.7205, 0.205), "fedora": (1.7345, 0.03)}
# O quanto (m) acima da barra o cabelo some. No boné e no chapéu, um pouco abaixo: a aba encobre o
# corte, e um cabelo comprido passava por cima dela.
HAIR_ABOVE = {"beanie": 0.004, "cap": 0.001, "fedora": -0.008}


def line_height(name, z):
    height, slope = LINES[name]
    return height + slope * (z - CENTER_Z)


# --- A cabeça lisa -------------------------------------------------------------------------

def _basis(d):
    """Uma forma lisa e igual dos dois lados: polinômios até o grau 4 na direção."""
    x2, y, z = d[..., 0] ** 2, d[..., 1], d[..., 2]
    return np.stack([np.ones_like(y), y, z, x2, y * y, z * z, y * z, y * x2, z * x2, y ** 3, z ** 3, y * y * z, y * z * z, x2 * x2, x2 * y * y, x2 * z * z], -1)


class Skull:
    """O raio da cabeça em cada direção, a partir do meio da barra, sem as orelhas."""
    def __init__(self, name, points, skin):
        self.center = np.array([0, line_height(name, CENTER_Z), CENTER_Z])
        slope = LINES[name][1]
        self.front = np.array([0, slope, 1]) / np.hypot(1, slope)   # a frente e o alto do plano da barra
        self.up = np.array([0, 1, -slope]) / np.hypot(1, slope)
        near = np.unique(skin[(points[skin][..., 1] > self.center[1] - 0.05).all(1)])
        p = points[near] - self.center
        side = np.linalg.norm(p, axis=1)
        d = p / side[:, None]
        q = (d @ self.up > -0.10) & ~((np.abs(points[near][:, 0]) > 0.0755) & (points[near][:, 1] < 1.712))
        self.fit = np.linalg.lstsq(_basis(d[q]), side[q], rcond=None)[0]
        # O quanto a forma lisa fica por dentro da cabeça de verdade, no pior ponto.
        self.lack = max(0.0, float((side[q] - _basis(d[q]) @ self.fit).max()))

    def at(self, around, rise, clear):
        """O ponto na volta "around" (0 = a testa) e na subida "rise" (0 = a barra, pi/2 = o alto),
        a "clear" metros da cabeça."""
        around, rise = np.broadcast_arrays(around, rise)
        d = (np.sin(around)[..., None] * [1, 0, 0] + np.cos(around)[..., None] * self.front) * np.cos(rise)[..., None] + np.sin(rise)[..., None] * self.up
        return self.center + d * (_basis(d) @ self.fit + self.lack + clear)[..., None]


def _grid(rings, columns, first=0, closed=True):
    """Os quadrados entre anéis vizinhos."""
    faces = []
    for r in range(rings - 1):
        for c in range(columns if closed else columns - 1):
            a, b = first + r * columns + c, first + r * columns + (c + 1) % columns
            faces.append([a, b, b + columns, a + columns])
    return faces


def _seam_uv(faces, uv, columns):
    """A emenda da volta: na última coluna, o u continua em vez de voltar ao começo."""
    out, uv = [], [list(p) for p in uv]
    for f in faces:
        row = list(f)
        if max(uv[i][0] for i in f) - min(uv[i][0] for i in f) > 0.5 * max(p[0] for p in uv[:columns]):
            wide = max(p[0] for p in uv[:columns]) * columns / (columns - 1)
            for k, i in enumerate(row):
                if uv[i][0] < wide / 2:
                    uv.append([uv[i][0] + wide, uv[i][1]])
                    row[k] = len(uv) - 1
        out.append(row)
    return out, np.array(uv)


def _anchor(points, body, skin):
    """O apoio de cada ponto: o triângulo mais perto da cabeça e o peso de cada canto dele."""
    from scipy.spatial import cKDTree
    tri = body[skin]
    near = cKDTree(tri.mean(1)).query(points, k=12)[1]
    refs, weights, best = np.zeros((len(points), 3), int), np.zeros((len(points), 3)), np.full(len(points), np.inf)
    for k in range(near.shape[1]):
        a, b, c = (tri[near[:, k], i] for i in range(3))
        ab, ac, ap = b - a, c - a, points - a
        d00, d01, d11, d20, d21 = ((m * n).sum(1) for m, n in ((ab, ab), (ab, ac), (ac, ac), (ap, ab), (ap, ac)))
        det = np.maximum(d00 * d11 - d01 * d01, 1e-14)
        v, w = (d11 * d20 - d01 * d21) / det, (d00 * d21 - d01 * d20) / det
        bary = np.clip(np.stack([1 - v - w, v, w], 1), 0, None)
        bary /= bary.sum(1, keepdims=True)
        away = np.linalg.norm((np.stack([a, b, c], 1) * bary[..., None]).sum(1) - points, axis=1)
        q = away < best
        refs[q], weights[q], best[q] = skin[near[q, k]], bary[q], away[q]
    return refs, weights


def hair_line(name, body, skin):
    """O PLANO acima do qual o cabelo some: três pontos do couro cabeludo e quanto somar a cada um."""
    ids = np.unique(skin)
    ids = ids[ids < BODY]
    refs, offsets = [], []
    for x, z in ((0.0, 0.150), (0.066, 0.030), (-0.066, 0.030)):
        spot = np.array([x, line_height(name, z) + HAIR_ABOVE[name], z])
        ref = ids[np.linalg.norm(body[ids] - spot, axis=1).argmin()]
        refs.append(ref)
        offsets.append(spot - body[ref])
    return np.array(refs), np.array(offsets)


def _piece(name, points, faces, uv_faces, uv, body, skin, rigid=None):
    refs, weights = _anchor(points, body, skin)
    if rigid is not None:   # a aba não segue a testa: ela se apoia em três pontos da barra
        three = hair_line(name, body, skin)[0]
        refs[rigid] = three
        weights[rigid] = [0.5, 0.25, 0.25]
    solid = points - (body[refs] * weights[..., None]).sum(1)
    return {"name": name, "refs": refs, "ref_weights": weights, "solid": solid, "hides": np.array([], int), "scales": {},
            "uv": uv, "faces": faces, "uv_faces": uv_faces}


# --- O gorro -------------------------------------------------------------------------------

def beanie(body, skin):
    skull = Skull("beanie", body, skin)
    around = np.arange(ROUND) * 2 * np.pi / ROUND
    size = 0.095                        # o raio médio: transforma altura (m) em subida (rad)
    rows = [(0.16, 0.000), (0.03, 0.000), (0.0, 0.0022)]                       # o forro
    cuff, tall, fat = [], 0.040, 0.0062                                        # a dobra: arredondada em cima e embaixo
    for t in np.linspace(0, 1, 11):
        cuff.append((tall * t / size, 0.0045 + fat * (1 - abs(2 * t - 1) ** 6) ** 0.5))
    rows += cuff + [(tall / size + 0.012, 0.0040)]
    top = [(r, 0.0040 + 0.0125 * np.sin((r - 0.44) / (np.pi / 2 - 0.44) * np.pi / 2) ** 1.5) for r in np.linspace(0.50, np.pi / 2 - 0.03, 13)]
    rows += top
    p = np.concatenate([skull.at(around, rise, clear) for rise, clear in rows])
    # o alto cai um pouco para trás, como lã de verdade
    high = np.clip((p - skull.center) @ skull.up / 0.10, 0, 1) ** 3
    p = p - skull.front * (0.010 * high)[:, None]
    p = np.vstack([p, p[-ROUND:].mean(0) + skull.up * 0.0004])
    faces = _grid(len(rows), ROUND)
    last = len(p) - 1
    faces += [[last - ROUND + c, last - ROUND + (c + 1) % ROUND, last] for c in range(ROUND)]
    # a trama: 5 vezes em volta, e a altura pelo comprimento do pano
    step = np.concatenate([[0], np.cumsum([np.linalg.norm(p[(r + 1) * ROUND] - p[r * ROUND]) for r in range(len(rows) - 1)])])
    uv = np.array([[c / ROUND * 5, step[r] / 0.115] for r in range(len(rows)) for c in range(ROUND)] + [[2.5, (step[-1] + 0.003) / 0.115]])
    uv_faces, uv = _seam_uv(faces, uv, ROUND)
    return _piece("beanie", p, faces, uv_faces, uv, body, skin)


def beanie_paint():
    """Uma malha fina de tricô, que se repete: colunas de 2,8 mm com o ponto em V."""
    n, columns, stitches = 256, 40, 40
    y, x = np.mgrid[0:n, 0:n] / n
    a = (x * columns) % 1
    rib = np.abs(np.sin(a * np.pi)) ** 0.7
    v = np.sin((y * stitches + np.abs(a - 0.5) * 0.9) * 2 * np.pi) * 0.5 + 0.5
    height = rib * (0.72 + 0.28 * v)
    grain = np.random.default_rng(5).normal(size=(n, n)) * 0.012
    return np.dstack([0.56 + 0.20 * height + grain] * 3), relief(height, 0.9)


# --- O boné --------------------------------------------------------------------------------

_CROWN = (0.335, 0.335, 0.325)      # na pintura: o meio e o raio do disco da copa
_VISOR = (0.02, 0.70, 0.96, 0.28)   # e o retângulo da aba (x, y, largura, altura)


def cap(body, skin):
    skull = Skull("cap", body, skin)
    around = np.arange(ROUND) * 2 * np.pi / ROUND

    def clear(rise):       # a copa é armada: mais alta que a cabeça, sobretudo na frente
        lift = np.sin(rise)
        return 0.0050 + 0.0165 * lift ** 1.3 + 0.0060 * np.clip(np.cos(around), 0, 1) * np.sin(2 * rise).clip(0)

    rises = np.concatenate([[0.0, 0.02], np.linspace(0.09, np.pi / 2 - 0.045, 16)])
    rows = [skull.at(around, 0.14, 0.0004), skull.at(around, 0.02, 0.0004), skull.at(around, -0.006, 0.0026)] + [skull.at(around, r, clear(r)) for r in rises]
    # o botão do alto
    top = rows[-1].mean(0)
    for radius, height in ((0.0062, 0.0008), (0.0060, 0.0030), (0.0040, 0.0044)):
        ring = np.sin(around)[:, None] * [1, 0, 0] + np.cos(around)[:, None] * skull.front
        rows.append(top + ring * radius + skull.up * height)
    crown = np.concatenate(rows)
    crown = np.vstack([crown, top + skull.up * 0.0049])
    faces = _grid(len(rows), ROUND)
    last = len(crown) - 1
    faces += [[last - ROUND + c, last - ROUND + (c + 1) % ROUND, last] for c in range(ROUND)]
    far = [1.0, 1.0, 1.0] + [1.0 - 0.94 * i / (len(rises) - 1) for i in range(len(rises))] + [0.05, 0.035, 0.02]
    uv = [[_CROWN[0] + np.sin(a) * _CROWN[2] * f, _CROWN[1] + np.cos(a) * _CROWN[2] * f] for f in far for a in around] + [[_CROWN[0], _CROWN[1]]]

    # A aba: sai de dentro da copa, abaixa um pouco e é arqueada de lado a lado.
    wide, long_, half = 33, 9, np.radians(64)
    a = np.linspace(-1, 1, wide)
    inner = skull.at(a * half, 0.035, 0.0005)
    reach = 0.071 * np.clip(1 - np.abs(a) ** 2.8, 0, 1) ** 0.75
    sheets = []
    for under in (0, 1):
        for b in np.linspace(0, 1, long_):
            edge = max(0.0, (b - 0.93) / 0.07)      # a beirada arredonda
            p = inner + skull.front * (reach * b)[:, None] + np.outer(np.sign(a) * np.abs(a) ** 2 * b, [0.006, 0, 0])
            arch = 0.019 * (np.abs(a) ** 2) * (0.35 + 0.65 * b) - 0.004
            drop = arch + 0.016 * b ** 1.3 * (reach / 0.071)
            sheets.append(p - skull.up * (drop + (0.0032 * under + 0.0016 * edge ** 2 * (1 - 2 * under)))[:, None])
    visor = np.concatenate(sheets)
    first, sheet = len(crown), wide * long_
    top_faces, low_faces = _grid(long_, wide, first, False), _grid(long_, wide, first + sheet, False)
    faces += [f[::-1] for f in top_faces] + low_faces
    front_row = first + (long_ - 1) * wide
    faces += [[front_row + c, front_row + sheet + c, front_row + sheet + c + 1, front_row + c + 1] for c in range(wide - 1)]
    x, y, w, h = _VISOR
    uv += [[x + w * (i + 1) / 2, y + h * b * (0.985 - 0.02 * under)] for under in (0, 1) for b in np.linspace(0, 1, long_) for i in a]
    points = np.vstack([crown, visor])
    uv = np.array(uv) * [1, -1] + [0, 1]            # no MakeHuman o v cresce para cima
    return _piece("cap", points, faces, faces, uv, body, skin, rigid=np.arange(len(points)) >= first)


def cap_paint():
    n = 512
    y, x = np.mgrid[0:n, 0:n] / n
    height, shade = np.zeros((n, n)), np.ones((n, n))
    cx, cy, radius = _CROWN
    far, angle = np.hypot(x - cx, y - cy) / radius, np.arctan2(x - cx, y - cy)
    inside = far < 1.02
    for k in range(6):                              # seis gomos: o vinco e as duas costuras
        turn = (angle - k * np.pi / 3 + np.pi) % (2 * np.pi) - np.pi
        away = np.abs(np.sin(turn)) * far * radius * n
        ahead = inside & (np.cos(turn) > 0)
        height -= np.where(ahead, np.exp(-(away / 1.6) ** 2), 0) * 1.0
        dash = (np.sin(far * radius * n * 1.25) > -0.35)
        height += np.where(ahead & dash, np.exp(-((away - 5.0) / 1.1) ** 2), 0) * 0.55
        shade -= np.where(ahead, np.exp(-(away / 1.8) ** 2), 0) * 0.28
        # o ilhó no meio de cada gomo
        ex, ey = cx + np.sin((k + 0.5) * np.pi / 3) * radius * 0.52, cy + np.cos((k + 0.5) * np.pi / 3) * radius * 0.52
        hole = np.hypot(x - ex, y - ey) * n
        height += np.exp(-((hole - 3.6) / 1.2) ** 2) * 0.9
        shade -= np.exp(-(hole / 2.0) ** 2) * 0.75
    vx, vy, vw, vh = _VISOR
    b, a = (y - vy) / vh, (x - vx) / vw
    on_visor = (b >= 0) & (b <= 1)
    for row in np.linspace(0.16, 0.93, 6):          # as costuras da aba
        height += np.where(on_visor & (np.sin(a * vw * n * 1.25) > -0.35), np.exp(-(((b - row) * vh * n) / 1.1) ** 2), 0) * 0.6
        shade -= np.where(on_visor, np.exp(-(((b - row) * vh * n) / 1.6) ** 2), 0) * 0.07
    # a sarja: riscos finos na diagonal
    twill = np.sin((x + y) * n * 2 * np.pi / 4.0)
    grain = np.random.default_rng(9).normal(size=(n, n)) * 0.010
    return np.dstack([np.clip((0.66 + 0.018 * twill + grain) * shade, 0, 1)] * 3), relief(height * 1.5 + twill * 0.07, 0.8)


def relief(height, strength):
    """O mapa de relevo de um mapa de altura que se repete."""
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-gx, gy, np.ones_like(gx)])
    return n / np.linalg.norm(n, axis=2, keepdims=True) * 0.5 + 0.5


MAKERS = {"beanie": (beanie, beanie_paint), "cap": (cap, cap_paint)}
