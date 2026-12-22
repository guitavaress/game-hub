"""Gera os sons ambientes que não existem nos pacotes da Kenney.

Rode com:  python assets/generated/make_sounds.py
Cria, nesta mesma pasta:
  - wind_loop.wav      vento (8 s, emenda sem "pulo" quando repete)
  - bird_chirp_1..4    piados curtos de passarinho
  - metro_ride.wav     viagem de metrô (3 s): ronco grave + "tac-tac" dos trilhos
  - city_bed.wav       fundo da cidade (12 s, emenda sem "pulo"): vento grave +
                       rumor de trânsito distante que sobe e desce
  - fire_crackle.wav   lareira da cabana (6 s, emenda sem "pulo"): chiado
                       baixo do fogo + estalos da lenha (Fase 13.12)
  - rain_loop.wav      chuva (10 s, emenda sem "pulo"): chiado da chuva +
                       milhares de pingos no chão + rajadas (Fase 19.5)
  - elevator_hum.wav   viagem de elevador (4,2 s): motor grave que sobe e
                       desce de tom com a cabine (Fase 23.3)
  - elevator_chime.wav o "plim" da chegada do elevador (Fase 23.3)

Para gerar só alguns:  python assets/generated/make_sounds.py fire_crackle.wav

Só usa a biblioteca padrão do Python (wave, math, random).
Estes sons foram feitos para o Game Hub e são CC0 (domínio público).
"""

import math
import os
import random
import struct
import sys
import wave

RATE = 22050
HERE = os.path.dirname(os.path.abspath(__file__))


def save_wav(name, samples):
    """Salva uma lista de números entre -1 e 1 como WAV mono de 16 bits."""
    path = os.path.join(HERE, name)
    with wave.open(path, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples))
    print("gerado:", name)


def wind(seconds=8.0):
    """Ruído "marrom" (grave, como vento) com rajadas lentas."""
    random.seed(7)
    count = int(seconds * RATE)
    samples = []
    value = 0.0
    smooth = 0.0
    for i in range(count):
        value = (value + random.uniform(-0.02, 0.02)) * 0.998  # ruído marrom
        smooth += (value - smooth) * 0.08                      # tira o chiado agudo
        t = i / RATE
        # rajadas: soma de ondas lentas, que fecham um ciclo inteiro em 8 s
        gust = 0.55 + 0.25 * math.sin(2 * math.pi * t / seconds) \
            + 0.2 * math.sin(2 * math.pi * 3 * t / seconds + 1.3)
        samples.append(smooth * gust * 6.0)
    # Emenda: mistura o fim com o começo para o loop não dar "clique".
    fade = int(0.5 * RATE)
    for i in range(fade):
        w = i / fade
        samples[i] = samples[i] * w + samples[count - fade + i] * (1 - w)
    samples = samples[: count - fade]
    # Ajusta o volume: o pico fica em 70% (sem distorcer).
    peak = max(abs(s) for s in samples)
    return [s * 0.7 / peak for s in samples]


def chirp(seed):
    """Um piado: 2 a 4 notas curtas que sobem e descem de tom."""
    rng = random.Random(seed)
    samples = []
    for _ in range(rng.randint(2, 4)):
        start = rng.uniform(2500, 3500)
        end = start + rng.uniform(-1200, 1800)
        length = rng.uniform(0.05, 0.12)
        count = int(length * RATE)
        phase = 0.0
        for i in range(count):
            k = i / count
            frequency = start + (end - start) * k
            phase += 2 * math.pi * frequency / RATE
            envelope = math.sin(math.pi * k) ** 2
            samples.append(0.5 * envelope * (math.sin(phase) + 0.25 * math.sin(2 * phase)))
        samples.extend([0.0] * int(rng.uniform(0.03, 0.08) * RATE))
    return samples


def metro_ride(seconds=3.0):
    """Viagem de metrô: ronco grave que cresce e some, com o "tac-tac" das
    rodas passando nas emendas dos trilhos (dois toques a cada 0,45 s)."""
    random.seed(11)
    count = int(seconds * RATE)
    samples = []
    value = 0.0
    smooth = 0.0
    hum_phase = 0.0
    for i in range(count):
        t = i / RATE
        value = (value + random.uniform(-0.03, 0.03)) * 0.997  # ruído grave (motor e ar)
        smooth += (value - smooth) * 0.05
        hum_phase += 2 * math.pi * (55 + 8 * math.sin(t * 1.3)) / RATE  # zumbido do motor
        envelope = min(1.0, t / 0.5) * min(1.0, (seconds - t) / 0.8)  # cresce e some
        rumble = smooth * 5.0 + 0.18 * math.sin(hum_phase)
        # "Tac-tac": dois estalos curtos e graves a cada 0,45 s.
        click = 0.0
        for start in (0.0, 0.11):
            k = (t - start) % 0.45
            if k < 0.03:
                click += math.exp(-k * 160) * math.sin(2 * math.pi * 140 * k) * 0.9
        samples.append((rumble + click) * envelope)
    peak = max(abs(s) for s in samples)
    return [s * 0.7 / peak for s in samples]


def city_bed(seconds=12.0):
    """Fundo da cidade: vento grave (rajadas lentas) e um "rumor" de trânsito
    distante, um ruído um pouco mais agudo que sobe e desce. As ondas lentas
    fecham ciclos inteiros em "seconds", e a emenda é misturada como no vento."""
    random.seed(23)
    count = int(seconds * RATE)
    samples = []
    wind_value = 0.0
    wind_smooth = 0.0
    traffic_value = 0.0
    traffic_smooth = 0.0
    for i in range(count):
        t = i / RATE
        wind_value = (wind_value + random.uniform(-0.02, 0.02)) * 0.998
        wind_smooth += (wind_value - wind_smooth) * 0.06
        gust = 0.6 + 0.25 * math.sin(2 * math.pi * t / seconds) \
            + 0.15 * math.sin(2 * math.pi * 2 * t / seconds + 0.7)
        traffic_value = (traffic_value + random.uniform(-0.03, 0.03)) * 0.99
        traffic_smooth += (traffic_value - traffic_smooth) * 0.18
        # Carros passando ao longe: 3 ondas por ciclo, nunca chega a silêncio.
        swell = 0.55 + 0.45 * math.sin(2 * math.pi * 3 * t / seconds + 2.1)
        samples.append(wind_smooth * gust * 5.0 + traffic_smooth * swell * 2.2)
    fade = int(1.0 * RATE)
    for i in range(fade):
        w = i / fade
        samples[i] = samples[i] * w + samples[count - fade + i] * (1 - w)
    samples = samples[: count - fade]
    peak = max(abs(s) for s in samples)
    return [s * 0.7 / peak for s in samples]


def fire_crackle(seconds=6.0):
    """Lareira: um chiado baixo e abafado (o fogo) e estalos da lenha, curtos
    e secos, em momentos sorteados; de vez em quando um estalo maior. A emenda
    é misturada como no vento, e nenhum estalo cai no trecho da emenda."""
    random.seed(31)
    count = int(seconds * RATE)
    fade = int(0.5 * RATE)
    samples = []
    value = 0.0
    smooth = 0.0
    for i in range(count):
        value = (value + random.uniform(-0.02, 0.02)) * 0.995
        smooth += (value - smooth) * 0.12
        t = i / RATE
        breath = 0.7 + 0.3 * math.sin(2 * math.pi * 2 * t / seconds + 0.5)
        samples.append(smooth * breath * 1.6)
    # Estalos: um ruído agudo que some em poucos milésimos (os grandes, mais longos).
    pops = []
    t = 0.05
    while t < seconds - 0.6:
        pops.append((t, random.random() < 0.15))
        t += random.uniform(0.04, 0.45)
    for start, big in pops:
        length = int((0.05 if big else 0.018) * RATE)
        decay = 90.0 if big else 260.0
        strength = random.uniform(0.6, 1.0) * (1.0 if big else 0.55)
        tone = random.uniform(1800, 3800)
        first = int(start * RATE)
        for k in range(length):
            if first + k >= count:
                break
            kt = k / RATE
            hiss = random.uniform(-1.0, 1.0) * 0.7 + math.sin(2 * math.pi * tone * kt) * 0.3
            samples[first + k] += hiss * math.exp(-kt * decay) * strength
    for i in range(fade):
        w = i / fade
        samples[i] = samples[i] * w + samples[count - fade + i] * (1 - w)
    samples = samples[: count - fade]
    peak = max(abs(s) for s in samples)
    return [s * 0.7 / peak for s in samples]


def rain_loop(seconds=10.0):
    """Chuva: um chiado largo (o "shhh" da chuva longe), um corpo grave
    (água correndo) e milhares de pingos curtos no chão, uns perto (mais
    graves e fortes) e muitos longe (agudos e fracos). Rajadas lentas sobem e
    descem o volume, fechando ciclos inteiros em "seconds"; a emenda é
    misturada como no vento."""
    rng = random.Random(41)
    count = int(seconds * RATE)
    fade = int(1.0 * RATE)
    samples = []
    low = 0.0
    high_prev = 0.0
    high = 0.0
    hiss = 0.0
    body = 0.0
    body_smooth = 0.0
    for i in range(count):
        t = i / RATE
        white = rng.uniform(-1.0, 1.0)
        # Passa-alta (tira o grave) e passa-baixa leve (tira o chiado de rádio).
        high = 0.97 * (high + white - high_prev)
        high_prev = white
        hiss += (high - hiss) * 0.45
        body = (body + rng.uniform(-0.02, 0.02)) * 0.996
        body_smooth += (body - body_smooth) * 0.05
        gust = 0.8 + 0.12 * math.sin(2 * math.pi * t / seconds + 0.4)             + 0.08 * math.sin(2 * math.pi * 3 * t / seconds + 1.9)
        samples.append((hiss * 0.32 + body_smooth * 2.2) * gust)
    # Pingos: um "tic" que some em poucos milésimos. Nenhum no trecho da emenda.
    drops = int(seconds * 260)
    for _ in range(drops):
        near = rng.random() < 0.06
        start = int(rng.uniform(0.0, seconds - 1.05) * RATE)
        tone = rng.uniform(700, 1900) if near else rng.uniform(1800, 5200)
        decay = rng.uniform(140, 260) if near else rng.uniform(380, 900)
        strength = rng.uniform(0.18, 0.4) if near else rng.uniform(0.02, 0.1)
        length = int(5.0 / decay * RATE)
        phase = rng.uniform(0.0, 2 * math.pi)
        for k in range(length):
            if start + k >= count:
                break
            kt = k / RATE
            # O tom cai um pouco (a gota "afunda"), com um pouco de ruído.
            wave_value = math.sin(phase + 2 * math.pi * tone * kt * (1.0 - kt * 8.0)) * 0.8                 + rng.uniform(-1.0, 1.0) * 0.2
            samples[start + k] += wave_value * math.exp(-kt * decay) * strength
    for i in range(fade):
        w = i / fade
        samples[i] = samples[i] * w + samples[count - fade + i] * (1 - w)
    samples = samples[: count - fade]
    peak = max(abs(s) for s in samples)
    return [s * 0.7 / peak for s in samples]


def elevator_hum(seconds=4.2):
    """Viagem de elevador (Fase 23.3): o zumbido grave do motor, que sobe de
    tom na partida e desce na chegada (a curva da cabine acelerando e
    freando), com um chiado bem baixo de ar no poço. Sem "tac-tac": a cabine
    é lisa. Cresce e some nas pontas, para não dar clique."""
    rng = random.Random(53)
    count = int(seconds * RATE)
    samples = []
    phase = 0.0
    whine_phase = 0.0
    air = 0.0
    air_smooth = 0.0
    for i in range(count):
        t = i / RATE
        k = t / seconds
        # A rapidez da cabine: 0 nas pontas e 1 no meio (sobe e desce suave).
        speed = math.sin(math.pi * min(1.0, max(0.0, k))) ** 2
        phase += 2 * math.pi * (62 + 10 * speed) / RATE           # o motor
        whine_phase += 2 * math.pi * (310 + 140 * speed) / RATE   # o gemido fino
        air = (air + rng.uniform(-0.02, 0.02)) * 0.996
        air_smooth += (air - air_smooth) * 0.07
        motor = 0.5 * math.sin(phase) + 0.22 * math.sin(2 * phase) + 0.1 * math.sin(3 * phase)
        whine = 0.06 * math.sin(whine_phase) * speed
        envelope = min(1.0, t / 0.35) * min(1.0, (seconds - t) / 0.5)
        samples.append((motor * (0.55 + 0.45 * speed) + whine + air_smooth * 3.0 * speed) * envelope)
    peak = max(abs(s) for s in samples)
    return [s * 0.7 / peak for s in samples]


def elevator_chime(seconds=1.6):
    """O "plim" da chegada (Fase 23.3): um sino curto e limpo. Uma nota (sol)
    com os parciais de um sino pequeno, que somem em tempos diferentes (os
    agudos antes), e um ataque macio de 4 ms para não estalar."""
    count = int(seconds * RATE)
    base = 1568.0  # sol 6
    # (múltiplo da nota, força, quão rápido some)
    partials = [(1.0, 1.0, 3.2), (2.0, 0.35, 5.0), (2.76, 0.22, 7.0), (5.4, 0.08, 12.0)]
    samples = []
    for i in range(count):
        t = i / RATE
        attack = min(1.0, t / 0.004)
        value = 0.0
        for ratio, strength, decay in partials:
            value += strength * math.exp(-t * decay) * math.sin(2 * math.pi * base * ratio * t)
        samples.append(value * attack)
    peak = max(abs(s) for s in samples)
    return [s * 0.7 / peak for s in samples]


SOUNDS = {
    "wind_loop.wav": wind,
    "metro_ride.wav": metro_ride,
    "elevator_hum.wav": elevator_hum,
    "elevator_chime.wav": elevator_chime,
    "city_bed.wav": city_bed,
    "fire_crackle.wav": fire_crackle,
    "rain_loop.wav": rain_loop,
}
for _n in range(1, 5):
    SOUNDS["bird_chirp_%d.wav" % _n] = (lambda n: lambda: chirp(n))(_n)


if __name__ == "__main__":
    for name in (sys.argv[1:] or SOUNDS.keys()):
        save_wav(name, SOUNDS[name]())
