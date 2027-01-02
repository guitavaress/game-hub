extends SceneTree
## Teste da ferramenta de desempenho (Fase 13.9): roda tools/medir_desempenho.gd
## sem janela, com 7 jogos falsos, e confere que saem MEDIDA_AMBIENTE, MEDIDA_MONTAGEM
## e as cinco linhas (MEDIDA, MEDIDA_CASA, MEDIDA_ESPELHO, MEDIDA_MONTANHA e MEDIDA_CENTRO) no formato de sempre. Os números
## sem janela não valem nada: só o formato e a presença das linhas.

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var app = root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string("user://config.cfg")
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "res://tools/medir_desempenho.gd", "--", "7", "leve", "22"], output, true)
	var text := "\n".join(PackedStringArray(output))
	_check("a ferramenta terminou sem erro (código %d)" % code, code == 0 and not text.contains("SCRIPT ERROR"))
	var pattern := RegEx.create_from_string("(MEDIDA(?:_CASA|_ESPELHO|_MONTANHA|_CENTRO)?) jogos=\\d+ qualidade=leve hora=22 \\| montagem=\\d+ ms \\| fps_medio=[\\d.]+ \\| quadro_p99=\\d+ ms \\| pior=\\d+ ms \\| desenhos=\\d+ \\| textura=\\d+ MB \\| memoria=\\d+ MB \\| quadros=\\d+")
	var found := {}
	for match in pattern.search_all(text):
		found[match.get_string(1)] = true
	if RegEx.create_from_string("(?m)^MEDIDA_MONTANHA jogos=\\d+ qualidade=leve hora=22 \\| sem montanha\\r?$").search(text) != null:
		found["MEDIDA_MONTANHA"] = true
	_check("sai a linha MEDIDA_AMBIENTE", RegEx.create_from_string("MEDIDA_AMBIENTE janela=\\d+x\\d+ \\| tela_hz=-?\\d+ \\| vsync=(sim|nao) \\| gpu=.* \\| cpu=.* \\| godot=\\S+").search(text) != null)
	_check("sai a linha MEDIDA_MONTAGEM", RegEx.create_from_string("MEDIDA_MONTAGEM jogos=\\d+ qualidade=leve hora=22 \\| montagem=\\d+ ms \\| add_child=\\d+ ms \\| primeiro_quadro=\\d+ ms \\| pior=\\d+ ms \\| acima_50ms=\\d+ \\| quadros=\\d+").search(text) != null)
	for label in ["MEDIDA", "MEDIDA_CASA", "MEDIDA_ESPELHO", "MEDIDA_MONTANHA", "MEDIDA_CENTRO"]:
		_check("sai a linha %s" % label, found.has(label))
	var center := RegEx.create_from_string("MEDIDA_CENTRO_TRECHO uma volta ao lado da fonte e (\\d+) m andados, de (\\d+) m").search(text)
	_check("o trecho do centro diz quanto andou, e andou a maior parte de um rumo", center != null
			and int(center.get_string(1)) >= 50 and int(center.get_string(1)) <= int(center.get_string(2)))
	_check("a qualidade do usuário foi devolvida", FileAccess.get_file_as_string("user://config.cfg").contains('quality="%s"' % app.get_quality()))
	var file := FileAccess.open("user://config.cfg", FileAccess.WRITE)
	file.store_string(backup)
	file.close()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
