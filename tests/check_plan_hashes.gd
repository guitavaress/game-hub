extends SceneTree
## Teste dos hashes dos planos (Fase Ambiente, E.3).
## Em todo docs/plans/*.md, cada linha "[x]" com hash entre crases tem que
## existir no git. Hash que sumiu de verdade (branch apagada antes do merge) vai
## na lista de exceções abaixo, cada um com o motivo.

## hash curto -> motivo. Sem entradas = nenhum hash sumido.
const EXCECOES := {
	"c8ca17e": "spike da voz (21.7), nunca juntada; a branch spike-voz foi apagada em 2026-12-14",
	"5c9e6c0": "protótipo descartável da 24.4: só existe na branch local prototipo/fase-24, que nunca entra na main",
	"d545a3d": "spike da mesa (14.24), descartável; a branch spike-14.24 já não existe",
	"c896258": "protótipo descartável da 23.1: só existe na branch local prototipo/fase-23, que nunca entra na main",
	"e1220c9": "protótipo descartável da 25.12: só existe na branch local prototipo/fase-25, que nunca entra na main",
}

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var raiz: String = ProjectSettings.globalize_path("res://")
	var regex := RegEx.new()
	regex.compile("`([0-9a-f]{7,40})`")

	var planos: PackedStringArray = []
	for nome in DirAccess.get_files_at("res://docs/plans"):
		if nome.ends_with(".md"):
			planos.append(nome)
	planos.sort()
	_check("há planos em docs/plans", planos.size() > 0)

	var ja_vistos := {}
	var total := 0
	for nome in planos:
		var linhas: PackedStringArray = FileAccess.get_file_as_string("res://docs/plans/" + nome).split("\n")
		for n in linhas.size():
			var linha: String = linhas[n]
			if not linha.strip_edges(true, false).begins_with("- [x]"):
				continue
			for m in regex.search_all(linha):
				var hash: String = m.get_string(1)
				var chave: String = hash
				if not ja_vistos.has(chave):
					ja_vistos[chave] = _existe(raiz, hash)
				total += 1
				if ja_vistos[chave]:
					continue
				if EXCECOES.has(hash):
					print("  (exceção) %s:%d %s — %s" % [nome, n + 1, hash, EXCECOES[hash]])
					continue
				_check("%s:%d: o hash %s existe no git" % [nome, n + 1, hash], false)
	_check("os hashes dos planos foram conferidos (%d, %d únicos)" % [total, ja_vistos.size()], total > 0)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


func _existe(raiz: String, hash: String) -> bool:
	var saida: Array = []
	var code: int = OS.execute("git", ["-C", raiz, "cat-file", "-e", hash + "^{commit}"], saida)
	return code == 0


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
