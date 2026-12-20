extends SceneTree
## Gera o LUT de cor da cidade (Fase 22.3): assets/generated/lut_cidade.png.
##
## Rodar à mão (pela fila da Godot):
##   godot --headless --path . -s res://tools/gerar_lut.gd
##   godot --headless --path . -s res://tools/gerar_lut.gd -- --identidade
##   godot --headless --path . -s res://tools/gerar_lut.gd -- --perfil
##
## Sem argumento, grava o PNG com a gradação. --identidade grava um LUT que
## não muda nada (cada cor vira ela mesma): serve só para provar, por captura,
## que a orientação está certa, e não vai para o commit. --perfil põe o LUT
## (já importado) no perfil do mundo, profiles/world_profile.tres, pelo
## ResourceSaver (rode depois do --import, quando o PNG já é uma Texture3D).
##
## O que é um LUT: uma tabela de cores 33 x 33 x 33. Para cada cor que a
## câmera vê (vermelho, verde, azul), a tabela diz que cor mostrar. A Godot lê
## a tabela como uma Texture3D (Environment.adjustment_color_correction).
##
## O formato do PNG: uma faixa de 33 fatias lado a lado (1089 x 33 pixels).
## A fatia i é o azul b = i / 32; dentro dela, o pixel (x, y) é o vermelho
## r = x / 32 e o verde g = y / 32. O .import corta a faixa em 33 fatias
## (slices/horizontal=33) e monta a Texture3D, sem perda e sem mipmaps.
##
## A gradação é a do mock da Fase 22 (o "combo2"): curva em S leve, sombra um
## pouco fria e luz alta um pouco quente. Nada é sorteado: rodar de novo dá a
## mesma imagem, e o check_luz_de_cinema confere que o PNG é o deste gerador.
## O dono pode retocar o PNG num editor de imagem; aí o teste avisa que o
## arquivo não é mais o do gerador, e a conta daqui deve ser atualizada junto.

const CAMINHO: String = "res://assets/generated/lut_cidade.png"
const PERFIL: String = "res://profiles/world_profile.tres"
## O tamanho da tabela: 33 valores por canal (0, 1/32, 2/32 ... 1).
const N: int = 33
## Quanto da curva em S entra (0 = nenhuma, 1 = o smoothstep inteiro).
const CURVA_S: float = 0.35
## Sombra fria e luz quente: quanto cada canal muda na sombra (s) e na luz (a).
const SOMBRA_R: float = -0.06
const LUZ_R: float = 0.05
const SOMBRA_G: float = -0.01
const LUZ_G: float = 0.01
const SOMBRA_B: float = 0.08
const LUZ_B: float = -0.07


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--perfil"):
		quit(_por_no_perfil())
		return
	var identidade: bool = args.has("--identidade")
	var erro: Error = imagem(identidade).save_png(CAMINHO)
	print("%s: %s (%s)" % ["LUT identidade" if identidade else "LUT da cidade", CAMINHO, error_string(erro)])
	quit(erro)


## A faixa inteira (1089 x 33, RGB de 8 bits). Com identidade = true, a tabela
## que não muda nada. As contas seguem as do mock, na mesma ordem, e o
## arredondamento para 8 bits é o do Image.set_pixel no formato RGB8.
static func imagem(identidade: bool = false) -> Image:
	var faixa := Image.create_empty(N * N, N, false, Image.FORMAT_RGB8)
	for b: int in N:
		for g: int in N:
			for r: int in N:
				var cor := Color(r / (N - 1.0), g / (N - 1.0), b / (N - 1.0))
				faixa.set_pixel(b * N + r, g, cor if identidade else gradacao(cor))
	return faixa


## A gradação de uma cor (de 0 a 1 em cada canal), igual à do mock.
static func gradacao(c: Color) -> Color:
	var saida := Color(c)
	# Curva em S leve (contraste nos meios-tons): v*v*(3-2v) é o smoothstep(0, 1, v).
	for i: int in 3:
		var v: float = c[i]
		saida[i] = lerpf(v, v * v * (3.0 - 2.0 * v), CURVA_S)
	# Sombra fria, luz quente, pela luminância da cor de entrada.
	var luz: float = c.get_luminance()
	var sombra: float = (1.0 - luz) * (1.0 - luz)
	var alta: float = luz * luz
	saida.r *= 1.0 + SOMBRA_R * sombra + LUZ_R * alta
	saida.g *= 1.0 + SOMBRA_G * sombra + LUZ_G * alta
	saida.b *= 1.0 + SOMBRA_B * sombra + LUZ_B * alta
	return Color(clampf(saida.r, 0.0, 1.0), clampf(saida.g, 0.0, 1.0), clampf(saida.b, 0.0, 1.0))


## Põe o LUT importado no perfil do mundo (o campo color_lut) e salva o .tres
## pelo ResourceSaver, sem editar o arquivo à mão.
func _por_no_perfil() -> int:
	var lut := load(CAMINHO) as Texture3D
	if lut == null:
		push_error("%s ainda não é uma Texture3D: rode o --import antes." % CAMINHO)
		return 1
	var perfil := load(PERFIL) as WorldProfile
	if perfil == null:
		push_error("Não achei o perfil do mundo em %s." % PERFIL)
		return 1
	perfil.color_lut = lut
	var erro: Error = ResourceSaver.save(perfil, PERFIL)
	print("color_lut no perfil do mundo: %s (%s)" % [CAMINHO, error_string(erro)])
	return erro
