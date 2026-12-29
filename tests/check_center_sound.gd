extends SceneTree
## Fase 28.12 (1ª parte): os sons do centro, conferidos por número (sem ouvir).
## Os arquivos saem de tools/gerar_sons_centro.py. As amostras são lidas do
## próprio .wav (o que a Godot importa é comprimido).

const DIR: String = "res://assets/generated/"
## O formato dos sons do hub: WAV mono de 16 bits a 22050 Hz.
const RATE: int = 22050
## Duração aceita de cada som, em segundos (mínima, máxima).
const DURATIONS: Dictionary = {
	"fountain_loop": Vector2(6.0, 12.0),
	"pigeon_takeoff": Vector2(1.8, 3.5),
	"pigeon_coo_1": Vector2(0.8, 2.0),
	"pigeon_coo_2": Vector2(0.8, 2.0),
	"pigeon_coo_3": Vector2(0.8, 2.0),
	"tower_bell": Vector2(4.0, 6.0),
}
const LOOP: String = "fountain_loop"

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var all: Dictionary = {}
	for sound: String in DURATIONS:
		print("\n== %s ==" % sound)
		var samples := _read(sound)
		if samples.is_empty():
			continue
		all[sound] = samples
		var seconds: float = float(samples.size()) / RATE
		var span: Vector2 = DURATIONS[sound]
		_check("dura %.2f s (de %.1f a %.1f)" % [seconds, span.x, span.y], seconds >= span.x and seconds <= span.y)
		var peak := 0.0
		var at_peak := 0
		for value in samples:
			peak = maxf(peak, absf(value))
		for value in samples:
			if absf(value) >= peak - 0.00002:
				at_peak += 1
		var peak_db := linear_to_db(peak)
		_check("pico %.2f dBFS (abaixo de -3, acima de -6)" % peak_db, peak_db < -3.0 and peak_db > -6.0)
		_check("sem corte (%d amostras no pico)" % at_peak, at_peak <= 3)
		var loudest := _loudest(samples)
		_check("volume parecido com os do hub: o trecho mais forte a %.1f dB" % linear_to_db(loudest),
				linear_to_db(loudest) > -20.0 and linear_to_db(loudest) < -6.0)
		var stream := load(DIR + sound + ".wav") as AudioStreamWAV
		_check("a Godot carrega, mono a 22050 Hz", stream != null and not stream.stereo and stream.mix_rate == RATE
				and absf(stream.get_length() - seconds) < 0.01)
		if sound != LOOP:
			_check("começa e termina no silêncio", absf(samples[0]) < 0.01 and absf(samples[samples.size() - 1]) < 0.01)

	if all.has(LOOP):
		_check_drops(all[LOOP])
		_check_seam(all[LOOP])
	if all.has("tower_bell"):
		var bell: PackedFloat32Array = all["tower_bell"]
		var start := _rms(bell, 0, RATE / 2)
		var late := _rms(bell, int(3.5 * RATE), RATE / 2)
		var drop := linear_to_db(late) - linear_to_db(start)
		print("\n== a cauda da badalada ==")
		_check("aos 3,5-4 s ainda se ouve, e bem mais baixa (%.1f dB)" % drop, drop < -15.0 and drop > -40.0)
	if all.size() == DURATIONS.size():
		_check("os três arrulhos são diferentes", all["pigeon_coo_1"] != all["pigeon_coo_2"]
				and all["pigeon_coo_2"] != all["pigeon_coo_3"] and all["pigeon_coo_1"] != all["pigeon_coo_3"])

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(mini(failures, 1))


## Água é feita de gotas, e não de um ruído liso (que soa como rádio fora do
## ar, mesmo com o volume certo). Duas contas que não mudam com o volume: a
## curtose das amostras (um chiado liso dá perto de 3; picos soltos, muito mais)
## e quanto o volume de quatro faixas muda de um trecho de 20 ms para outro (no
## chiado, pouco mais de 1 dB).
func _check_drops(samples: PackedFloat32Array) -> void:
	print("\n== a água é de gotas ==")
	var square := 0.0
	var fourth := 0.0
	for value in samples:
		square += value * value
		fourth += value * value * value * value
	var kurtosis := (fourth / samples.size()) / pow(square / samples.size(), 2.0)
	_check("curtose %.1f (o chiado liso fica perto de 3)" % kurtosis, kurtosis > 6.0)
	var total := 0.0
	for tone: float in [600.0, 1200.0, 2400.0, 3800.0]:
		total += _spread(samples, tone)
	var spread := total / 4.0
	_check("o espectro muda de 20 em 20 ms: %.1f dB (o chiado liso, 1,3)" % spread, spread > 3.5)


## O desvio, em dB, do volume de uma faixa (em volta de "tone") entre trechos de 20 ms.
func _spread(samples: PackedFloat32Array, tone: float) -> float:
	var omega := TAU * tone / RATE
	var alpha := sin(omega) / 6.0
	var b0 := alpha / (1.0 + alpha)
	var a1 := -2.0 * cos(omega) / (1.0 + alpha)
	var a2 := (1.0 - alpha) / (1.0 + alpha)
	var piece := RATE / 50
	var levels := PackedFloat32Array()
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var energy := 0.0
	for i in samples.size():
		var x := samples[i]
		var y := b0 * (x - x2) - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		energy += y * y
		if (i + 1) % piece == 0:
			levels.append(10.0 * log(energy / piece + 1e-12) / log(10.0))
			energy = 0.0
	var mean := 0.0
	for level in levels:
		mean += level / levels.size()
	var variance := 0.0
	for level in levels:
		variance += (level - mean) * (level - mean) / levels.size()
	return sqrt(variance)


## O laço: do fim para o começo não pode haver degrau (estalo) nem buraco.
func _check_seam(samples: PackedFloat32Array) -> void:
	print("\n== a emenda do laço da água ==")
	var count := samples.size()
	var steps := PackedFloat32Array()
	steps.resize(count - 1)
	for i in count - 1:
		steps[i] = absf(samples[i + 1] - samples[i])
	steps.sort()
	var usual: float = steps[int(steps.size() * 0.99)]
	var seam := absf(samples[0] - samples[count - 1])
	_check("o passo na emenda (%.3f) é um passo comum do som (99%% até %.3f)" % [seam, usual], seam <= usual)
	# Trechos de 10 ms: o das duas pontas da emenda soa como os do resto.
	var piece := RATE / 100
	var levels := PackedFloat32Array()
	for first in range(0, count - piece + 1, piece):
		levels.append(_rms(samples, first, piece))
	levels.sort()
	var quietest: float = levels[int(levels.size() * 0.01)]
	var loudest: float = levels[int(levels.size() * 0.99)]
	for side: Array in [["o fim", count - piece], ["o começo", 0]]:
		var level := _rms(samples, side[1], piece)
		_check("%s do laço tem um volume comum do som (%.4f, de %.4f a %.4f)" % [side[0], level, quietest, loudest],
				level >= quietest and level <= loudest)


## As amostras de -1 a 1, lidas do arquivo. Vazio se o formato não é o do hub.
func _read(sound: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var bytes := FileAccess.get_file_as_bytes(DIR + sound + ".wav")
	var ok := bytes.size() > 44 and bytes.slice(0, 4).get_string_from_ascii() == "RIFF" \
			and bytes.slice(36, 40).get_string_from_ascii() == "data" \
			and bytes.decode_u16(20) == 1 and bytes.decode_u16(22) == 1 \
			and bytes.decode_u32(24) == RATE and bytes.decode_u16(34) == 16
	_check("o arquivo existe, no formato dos sons do hub (PCM mono, 16 bits, 22050 Hz)", ok)
	if not ok:
		return out
	out.resize((bytes.size() - 44) / 2)
	for i in out.size():
		out[i] = bytes.decode_s16(44 + i * 2) / 32768.0
	return out


func _rms(samples: PackedFloat32Array, first: int, length: int) -> float:
	var total := 0.0
	for i in range(first, first + length):
		total += samples[i] * samples[i]
	return sqrt(total / length)


## O volume do trecho de 50 ms mais forte.
func _loudest(samples: PackedFloat32Array) -> float:
	var piece := RATE / 20
	var best := 0.0
	for first in range(0, samples.size() - piece + 1, piece):
		best = maxf(best, _rms(samples, first, piece))
	return best


func _check(what: String, ok: bool) -> void:
	print("  %s %s" % ["ok   " if ok else "FALHA", what])
	if not ok:
		failures += 1
