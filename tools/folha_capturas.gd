extends SceneTree
## Junta várias capturas numa folha só, em grade, para o agente ler uma imagem
## pequena em vez de várias grandes.
##
## Uso (pela fila da Godot):
##   bash tools/com_trava.sh <godot> --headless --path . -s tools/folha_capturas.gd -- saida.png a.png b.png ...
##
## A largura da folha é de no máximo 1600 px. Cada captura é reduzida por igual
## (mesma escala para todas, pela maior delas). A saída NUNCA pode ficar dentro
## do repositório: capturas (com capas de jogos) não vão para o git.

const LARGURA_MAX := 1600
const MARGEM := 4


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		print("Uso: -s tools/folha_capturas.gd -- saida.png a.png b.png ...")
		quit(2)
		return

	var saida: String = _caminho_absoluto(args[0])
	var raiz: String = ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	if saida.to_lower().begins_with(raiz.to_lower() + "/"):
		printerr("ERRO: a saída não pode ficar dentro do repositório (%s)." % raiz)
		quit(2)
		return

	var imagens: Array[Image] = []
	for i in range(1, args.size()):
		var img := Image.load_from_file(_caminho_absoluto(args[i]))
		if img == null or img.is_empty():
			printerr("ERRO: não consegui abrir %s" % args[i])
			quit(1)
			return
		img.convert(Image.FORMAT_RGBA8)
		imagens.append(img)

	var folha: Image = montar(imagens)
	var erro: int = folha.save_png(saida)
	if erro != OK:
		printerr("ERRO: não consegui gravar %s (código %d)" % [saida, erro])
		quit(1)
		return
	print("Folha com %d captura(s): %dx%d -> %s" % [imagens.size(), folha.get_width(), folha.get_height(), saida])
	quit(0)


## Monta a grade. Escolhe o número de colunas que dá a maior escala dentro dos 1600 px.
func montar(imagens: Array[Image]) -> Image:
	var maior_l := 1
	var maior_a := 1
	for img in imagens:
		maior_l = maxi(maior_l, img.get_width())
		maior_a = maxi(maior_a, img.get_height())

	var melhor_col := 1
	var melhor_escala := 0.0
	for col in range(1, imagens.size() + 1):
		var disponivel: float = float(LARGURA_MAX - MARGEM * (col + 1))
		var escala: float = minf(1.0, disponivel / float(col * maior_l))
		# Prefere a grade que deixa as capturas maiores; no empate, a mais larga que quadrada.
		var linhas: int = ceili(float(imagens.size()) / float(col))
		var altura_total: float = linhas * maior_a * escala
		var pontos: float = escala - altura_total * 0.00001
		if pontos > melhor_escala:
			melhor_escala = pontos
			melhor_col = col
	var colunas: int = melhor_col
	var linhas_n: int = ceili(float(imagens.size()) / float(colunas))
	var escala_final: float = minf(1.0, float(LARGURA_MAX - MARGEM * (colunas + 1)) / float(colunas * maior_l))
	var cel_l: int = maxi(1, int(maior_l * escala_final))
	var cel_a: int = maxi(1, int(maior_a * escala_final))

	var folha := Image.create(
		colunas * cel_l + MARGEM * (colunas + 1),
		linhas_n * cel_a + MARGEM * (linhas_n + 1),
		false,
		Image.FORMAT_RGBA8
	)
	folha.fill(Color(0.1, 0.1, 0.1, 1.0))
	for i in imagens.size():
		var img: Image = imagens[i].duplicate()
		img.resize(
			maxi(1, int(img.get_width() * escala_final)),
			maxi(1, int(img.get_height() * escala_final)),
			Image.INTERPOLATE_LANCZOS
		)
		var c: int = i % colunas
		var l: int = i / colunas
		folha.blit_rect(
			img,
			Rect2i(0, 0, img.get_width(), img.get_height()),
			Vector2i(MARGEM + c * (cel_l + MARGEM), MARGEM + l * (cel_a + MARGEM))
		)
	return folha


func _caminho_absoluto(caminho: String) -> String:
	if caminho.begins_with("res://") or caminho.begins_with("user://"):
		return ProjectSettings.globalize_path(caminho).simplify_path()
	if caminho.is_absolute_path():
		return caminho.replace("\\", "/").simplify_path()
	# Relativo: conta a partir da pasta do projeto (o --path .).
	return ProjectSettings.globalize_path("res://").path_join(caminho).simplify_path()
