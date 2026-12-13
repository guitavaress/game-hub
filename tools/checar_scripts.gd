extends SceneTree
## Confere se cada .gd passado compila (sintaxe e tipos), com os autoloads e os
## class_name do projeto no lugar. Chamado pelo tools/checar_scripts.sh, que
## cuida da lista, da fila da Godot e da saída. Os erros de verdade saem da
## própria Godot ("SCRIPT ERROR ... at: arquivo:linha"); aqui só se conta quem
## falhou e se imprime a linha final "CONFERIDOS n ERROS m".
##
## Uso: godot --headless --path . -s res://tools/checar_scripts.gd -- a.gd b.gd


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var erros := 0
	var total := 0
	for arg in OS.get_cmdline_user_args():
		var caminho := String(arg)
		if not caminho.begins_with("res://"):
			caminho = "res://" + caminho
		total += 1
		# CACHE_MODE_IGNORE compila uma cópia nova (serve também para os
		# autoloads, que não podem ser recarregados); com erro, devolve null e
		# o texto do erro, com arquivo e linha, já saiu no log.
		var script := ResourceLoader.load(caminho, "GDScript", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
		# can_instantiate() força a compilação da cópia (null só vem de falha
		# de carga; o erro de tipo só aparece ao compilar).
		if script == null or not script.can_instantiate():
			erros += 1
			print("FALHOU: ", caminho)
	print("CONFERIDOS %d ERROS %d" % [total, erros])
	quit(1 if erros > 0 else 0)
