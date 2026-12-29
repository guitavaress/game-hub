"""Gera os sons do centro (Fase 28.12), no mesmo jeito do
assets/generated/make_sounds.py: só a biblioteca padrão, nada baixado.

Rode com:  python tools/gerar_sons_centro.py
Cria, em assets/generated/:
  - fountain_loop.wav   a água da fonte: gotas e bolhas (8 s, laço sem emenda)
  - pigeon_takeoff.wav  a revoada: muitas asas batendo e se afastando
  - pigeon_coo_1..3     três arrulhos
  - tower_bell.wav      uma badalada do sino da torre, com a cauda

Para gerar só alguns:  python tools/gerar_sons_centro.py tower_bell.wav

Cada som tem a sua semente: rodar de novo dá os mesmos arquivos. Feitos para o
Game Hub, CC0 (domínio público). Todos saem com o pico em 70% (-3,1 dBFS), como
os outros sons gerados; quão alto cada um toca se decide no hub (volume_db).
"""

import math
import os
import random
import struct
import sys
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "generated")


def save_wav(name, samples):
    """Tira o desvio do zero, põe o pico em 70% e salva em WAV mono de 16 bits."""
    mean = sum(samples) / len(samples)
    samples = [s - mean for s in samples]
    gain = 0.7 / max(abs(s) for s in samples)
    with wave.open(os.path.join(OUT, name), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(b"".join(struct.pack("<h", int(s * gain * 32767)) for s in samples))
    print("gerado:", name)


def low_pass(samples, cutoff, circular=False):
    """Passa-baixa suave. Com "circular", o filtro dá uma volta antes, para o
    começo continuar do fim (é o que um laço precisa)."""
    k = 1.0 - math.exp(-2 * math.pi * cutoff / RATE)
    value = 0.0
    if circular:
        for s in samples:
            value += (s - value) * k
    out = []
    for s in samples:
        value += (s - value) * k
        out.append(value)
    return out


def band(samples, low, high, circular=False):
    """Só o que está entre "low" e "high" Hz."""
    top = low_pass(low_pass(samples, high, circular), high, circular)
    bottom = low_pass(top, low, circular)
    return [a - b for a, b in zip(top, bottom)]


def rms(samples):
    return math.sqrt(sum(s * s for s in samples) / len(samples))


def add_drop(samples, start, tone, length, strength, rise):
    """Uma gota ou bolha: uma senoide curta que decai depressa e sobe um pouco
    de tom. O que passa do fim entra no começo (o laço não tem emenda)."""
    count = len(samples)
    size = int(length * RATE)
    for k in range(size):
        kt = k / RATE
        # Ataque de meio milésimo, queda rápida e o fim chega a zero.
        envelope = min(1.0, kt / 0.0005) * math.exp(-4.5 * kt / length) * (1.0 - k / size)
        phase = 2 * math.pi * tone * (kt + rise * kt * kt / (2 * length))
        samples[(start + k) % count] += math.sin(phase) * envelope * strength


def times(rng, per_second, count):
    """Momentos de Poisson: cada gota cai quando quer, sem ritmo."""
    t = rng.expovariate(per_second) * RATE
    while t < count:
        yield int(t)
        t += rng.expovariate(per_second) * RATE


def drift(rng, count, low, high):
    """Um valor que passeia devagar e sem ritmo entre "low" e "high", e termina
    onde começou."""
    marks = [0]
    while marks[-1] < count:
        marks.append(marks[-1] + int(rng.uniform(0.2, 0.9) * RATE))
    scale = count / marks[-1]
    marks = [int(m * scale) for m in marks]
    values = [rng.uniform(low, high) for _ in marks[:-1]]
    values.append(values[0])
    out = []
    for i in range(len(marks) - 1):
        size = marks[i + 1] - marks[i]
        for k in range(size):
            mix = 0.5 - 0.5 * math.cos(math.pi * k / size)
            out.append(values[i] + (values[i + 1] - values[i]) * mix)
    return out


def fountain(seconds=8.0):
    """Água caindo de uma taça para o tanque. O que faz soar como água são os
    acontecimentos: gotas e bolhas, cada uma com o seu tom, a sua força e o seu
    momento. Por baixo, um chiado bem mais baixo, que ondula sem ritmo, e o
    "glu" grave da água que cai no tanque. Nada é emendado depois: o que passa
    do fim volta ao começo, e os filtros e as ondas lentas fecham a volta."""
    rng = random.Random(61)
    count = int(seconds * RATE)
    drops = [0.0] * count
    # (quantas por segundo, força menor, cauda, força maior): o fundo é uma
    # multidão de gotas fracas; na frente, poucas dezenas que se ouvem uma a uma.
    for per_second, weakest, tail, strongest in ((320, 0.010, 1.7, 0.10), (34, 0.09, 1.5, 0.50)):
        for start in times(rng, per_second, count):
            height = rng.random() ** 0.9                 # 0 = grave, 1 = aguda
            tone = 400.0 * 10.0 ** height                # de 400 Hz a 4 kHz
            length = (0.060 - 0.052 * height) * rng.uniform(0.65, 1.0)
            strength = min(strongest, weakest * rng.paretovariate(tail))
            add_drop(drops, start, tone, max(0.005, length), strength, rng.uniform(0.10, 0.45))
    # O "glu": bolhas grandes, em grupinhos, onde a água entra no tanque.
    for start in times(rng, 4.5, count):
        at = start
        for _ in range(rng.randint(1, 3)):
            tone = rng.uniform(150, 420)
            add_drop(drops, at, tone, rng.uniform(0.045, 0.11), rng.uniform(0.10, 0.30),
                     rng.uniform(0.15, 0.40))
            at += int(rng.uniform(0.03, 0.09) * RATE)
    # O chiado de base: três faixas, cada uma com o seu volume e o seu filtro.
    noise = [0.0] * count
    for low, high, weight in ((250, 800, 0.8), (800, 2000, 1.0), (2000, 3600, 0.6)):
        white = [rng.uniform(-1.0, 1.0) for _ in range(count)]
        piece = band(white, low, high, circular=True)
        cutoff = drift(rng, count, low * 1.3, high * 1.2)
        gain = drift(rng, count, 0.35, 1.0)
        value = 0.0
        for turn in range(2):                            # a 1ª volta só acerta o filtro
            for i in range(count):
                value += (piece[i] - value) * (1.0 - math.exp(-2 * math.pi * cutoff[i] / RATE))
                if turn:
                    piece[i] = value * gain[i]
        scale = weight / rms(piece)
        for i in range(count):
            noise[i] += piece[i] * scale
    # O chiado fica 12 dB abaixo das gotas.
    level = rms(drops) * 10.0 ** (-12.0 / 20.0) / rms(noise)
    return [drops[i] + noise[i] * level for i in range(count)]


def takeoff(seconds=2.6):
    """A revoada: onze pombos saem quase juntos. Cada batida de asa é um sopro
    curto de ar com um estalo na ponta; com o tempo, elas ficam mais fracas,
    mais abafadas (o bando se afasta) e um pouco mais espaçadas."""
    rng = random.Random(71)
    count = int(seconds * RATE)
    near = [0.0] * count
    far = [0.0] * count
    for bird in range(11):
        t = rng.uniform(0.0, 0.22) if bird else 0.0
        period = rng.uniform(0.085, 0.12)
        loud = rng.uniform(0.55, 1.0)
        leaves = rng.uniform(1.4, seconds - 0.15)
        while t < leaves:
            away = t / seconds
            fade = (1.0 - t / leaves) ** 1.3
            flap = [rng.uniform(-1.0, 1.0) for _ in range(int(0.055 * RATE))]
            whoosh = band(flap, 220, 1500)
            slap = band(flap, 1400, 5000)
            first = int(t * RATE)
            for k in range(len(flap)):
                if first + k >= count:
                    break
                kt = k / RATE
                # O sopro cresce e some; o estalo é no começo da batida.
                air = math.sin(math.pi * k / len(flap)) ** 2
                clap = math.exp(-kt * 300) * min(1.0, kt / 0.001)
                value = (whoosh[k] * air * 2.0 + slap[k] * clap * 1.1) * loud * fade
                near[first + k] += value * (1.0 - away)
                far[first + k] += value * away
            t += period * rng.uniform(0.9, 1.12) * (1.0 + 0.25 * away)
    far = low_pass(low_pass(far, 900), 900)
    edge = int(0.08 * RATE)
    return [(near[i] + far[i]) * min(1.0, (count - 1 - i) / edge) for i in range(count)]


# Cada arrulho é uma lista de notas: (começo, duração, tom no começo, no meio,
# no fim, força, quanto "rola" o erre).
COOS = {
    1: [(0.00, 0.22, 330, 390, 370, 0.6, 0.2), (0.28, 0.62, 360, 470, 340, 1.0, 0.75),
        (0.98, 0.34, 340, 370, 290, 0.7, 0.25)],
    2: [(0.00, 0.50, 320, 440, 350, 0.9, 0.7), (0.60, 0.55, 350, 450, 300, 1.0, 0.6)],
    3: [(0.00, 0.18, 370, 410, 390, 0.55, 0.15), (0.24, 0.18, 370, 420, 390, 0.65, 0.15),
        (0.50, 0.70, 380, 490, 310, 1.0, 0.8)],
}


def coo(number):
    """Um arrulho: uma voz grave e redonda (poucos harmônicos) que sobe e desce
    de tom, com o volume tremendo depressa (o "rrru" da garganta) e um pouco de
    sopro."""
    rng = random.Random(80 + number)
    notes = COOS[number]
    count = int((max(n[0] + n[1] for n in notes) + 0.08) * RATE)
    samples = [0.0] * count
    breath = band([rng.uniform(-1.0, 1.0) for _ in range(count)], 250, 700)
    for start, length, low, high, end, strength, roll in notes:
        first = int(start * RATE)
        size = int(length * RATE)
        phase = 0.0
        flutter = 0.0
        rate = rng.uniform(25, 30)
        depth = 1.0
        cycle = 0
        for i in range(size):
            k = i / size
            if k < 0.5:
                tone = low + (high - low) * math.sin(math.pi * k)
            else:
                tone = end + (high - end) * math.sin(math.pi * k)
            flutter += 2 * math.pi * rate / RATE
            if int(flutter / (2 * math.pi)) != cycle:   # cada "r" sai um pouco diferente
                cycle = int(flutter / (2 * math.pi))
                rate = rng.uniform(25, 30)
                depth = rng.uniform(0.55, 1.0)
            # O "ruu": o tremor é forte no meio da nota e quase nada nas pontas.
            middle = math.sin(math.pi * k) ** 2
            shake = min(0.85, roll + 0.35) * depth * middle
            tremble = 1.0 - shake * (0.5 - 0.5 * math.cos(flutter))
            phase += 2 * math.pi * tone * (1.0 + 0.045 * shake * math.sin(flutter)) / RATE
            envelope = math.sin(math.pi * k) ** 0.9
            voice = math.sin(phase) + 0.22 * math.sin(2 * phase) + 0.06 * math.sin(3 * phase)
            samples[first + i] += (voice + breath[first + i] * 0.9) * envelope * tremble * strength
    return samples


def bell(seconds=5.0):
    """Uma badalada de um sino de torre médio (mi 4). Os parciais são os de um
    sino de igreja: o zumbido (uma oitava abaixo), a nota, a terça menor, a
    quinta, a oitava e os de cima, que somem antes. Os graves vêm em par, um
    pouco desafinados entre si, e daí o "uóu-uóu" da cauda."""
    rng = random.Random(91)
    count = int(seconds * RATE)
    note = 329.6
    # (múltiplo da nota, força, quão rápido some, batimento em Hz)
    partials = [(0.5, 0.45, 0.65, 0.5), (1.0, 0.80, 0.95, 0.9), (1.2, 0.70, 1.15, 1.3),
                (1.5, 0.35, 1.5, 0.0), (2.0, 1.00, 1.35, 1.7), (2.5, 0.35, 2.4, 0.0),
                (2.67, 0.30, 2.8, 0.0), (3.0, 0.28, 3.2, 0.0), (4.07, 0.25, 4.5, 0.0),
                (5.33, 0.14, 6.5, 0.0), (6.67, 0.09, 9.0, 0.0)]
    samples = [0.0] * count
    for ratio, strength, decay, beat in partials:
        twins = [(0.0, 1.0)] if beat == 0.0 else [(0.0, 0.75), (beat, 0.25)]
        for offset, part in twins:
            step = 2 * math.pi * (note * ratio + offset) / RATE
            for i in range(count):
                samples[i] += strength * part * math.exp(-i / RATE * decay) * math.sin(step * i)
    # O toque do badalo: um estalo curtíssimo no começo.
    clang = band([rng.uniform(-1.0, 1.0) for _ in range(int(0.06 * RATE))], 900, 5000)
    for i, value in enumerate(clang):
        samples[i] += value * math.exp(-i / RATE * 90) * 2.2
    attack = int(0.004 * RATE)
    tail = int(0.6 * RATE)
    return [samples[i] * min(1.0, i / attack) * min(1.0, (count - 1 - i) / tail) for i in range(count)]


SOUNDS = {
    "fountain_loop.wav": fountain,
    "pigeon_takeoff.wav": takeoff,
    "tower_bell.wav": bell,
}
for _n in COOS:
    SOUNDS["pigeon_coo_%d.wav" % _n] = (lambda n: lambda: coo(n))(_n)


if __name__ == "__main__":
    for name in (sys.argv[1:] or SOUNDS.keys()):
        save_wav(name, SOUNDS[name]())
