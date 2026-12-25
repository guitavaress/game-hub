class_name GraphicsQuality
extends RefCounted
## As três qualidades do 3D (ajudante estático, NÃO é autoload):
##
##   alta:  tudo ligado (reflexos na tela, sombreamento extra nos cantos,
##          névoa volumétrica); bordas lisas com MSAA 2x + SMAA.
##   media: sem os reflexos na tela (SSR), que são o efeito mais caro; bordas
##          com SMAA.
##   leve:  sem reflexos, sem sombreamento extra (SSAO) e sem névoa
##          volumétrica; o 3D é desenhado em 50% da resolução e ampliado com
##          FSR; bordas com FXAA (o mais barato); sombra do sol mais curta e
##          com menos detalhe. Para PCs fracos.
##
## A neblina e o brilho (glow) ficam em todas: são baratos e fazem o clima.
## Dentro de casa vale o mesmo ambiente do mundo (Fase 23.5): a luz rebatida
## própria da casa (SSIL, Fase 17.2) saiu com o ambiente dela.
## O AppConfig aplica a parte da janela (resolução do 3D, anti-aliasing e o
## tamanho da sombra do sol); cada mundo aplica a parte do seu Environment e
## do seu sol (e escuta AppConfig.settings_changed).

const LOW_3D_SCALE: float = 0.5
## Até onde (m) o sol faz sombra, e o tamanho (px) da imagem da sombra do sol.
const SUN_SHADOW_DISTANCE: float = 120.0
const LOW_SUN_SHADOW_DISTANCE: float = 70.0
const SUN_SHADOW_ATLAS: int = 4096
const LOW_SUN_SHADOW_ATLAS: int = 2048


## Liga e desliga os efeitos do Environment de um mundo.
static func apply_to_environment(environment: Environment, level: String) -> void:
	environment.ssr_enabled = level == "alta"
	environment.ssao_enabled = level != "leve"
	# Névoa volumétrica: só onde o mundo pôs um FogVolume (ex.: névoa baixa do
	# bairro Terror). Na Leve fica desligada.
	environment.volumetric_fog_enabled = level != "leve"


## Na janela: resolução do 3D (o HUD continua nítido: ele não é 3D), o
## anti-aliasing (tira os "degraus" das bordas) e o tamanho da imagem da
## sombra do sol (vale para todos os mundos).
static func apply_to_viewport(viewport: Viewport, level: String) -> void:
	match level:
		"leve":
			viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			viewport.scaling_3d_scale = LOW_3D_SCALE
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		"media":
			viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			viewport.scaling_3d_scale = 1.0
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
		_:
			viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			viewport.scaling_3d_scale = 1.0
			viewport.msaa_3d = Viewport.MSAA_2X
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	RenderingServer.directional_shadow_atlas_set_size(
			LOW_SUN_SHADOW_ATLAS if level == "leve" else SUN_SHADOW_ATLAS, true)
	# Fase 22.4: o debanding tira as "faixas" dos degradês (o céu escuro, a
	# neblina). Acompanha a qualidade (Alta e Média), e não a opção "Efeito de
	# câmera"; na Leve fica desligado, como antes da fase.
	viewport.use_debanding = cinema_light(level)


## O sol de um mundo: na Leve, a sombra vai só até LOW_SUN_SHADOW_DISTANCE.
static func apply_to_sun(light: DirectionalLight3D, level: String) -> void:
	light.directional_shadow_max_distance = LOW_SUN_SHADOW_DISTANCE if level == "leve" else SUN_SHADOW_DISTANCE


## A "luz de cinema" (Fase 22) está ligada nesta qualidade? Verdadeiro na
## Alta e na Média, falso na Leve. É a única trava da fase: o glow que se
## alarga com a noite, a exposição automática, o LUT e o acabamento de câmera
## perguntam a ela, e a Leve segue o caminho de antes, sem desvio.
static func cinema_light(level: String) -> bool:
	return level == "alta" or level == "media"


## Quanto do clima (chuva, por exemplo) fica ligado: 100% na Alta, 60% na
## Média, 25% na Leve (partículas transparentes pesam em PCs fracos).
static func weather_amount(level: String) -> float:
	match level:
		"leve":
			return 0.25
		"media":
			return 0.6
	return 1.0


## As camadas da chuva (Fase 19.5) que cada qualidade liga:
##   riscos   quanto dos riscos que caem (a mesma conta do weather_amount);
##   respingo quanto dos respingos no chão perto do jogador (0 = desligado);
##   chao     o asfalto fica mais liso e escuro e as poças crescem (quase
##            de graça: só muda o material e as poças que já existem);
##   som      o som da chuva;
##   ceu      o céu fecha (menos sol, mais névoa).
## Nenhuma camada acende luz nova.
static func rain_layers(level: String) -> Dictionary:
	match level:
		"leve":
			return {"riscos": 0.25, "respingo": 0.0, "chao": true, "som": true, "ceu": true}
		"media":
			return {"riscos": 0.6, "respingo": 0.5, "chao": true, "som": true, "ceu": true}
	return {"riscos": 1.0, "respingo": 1.0, "chao": true, "som": true, "ceu": true}


## Tamanho do quadrado da grade da montanha (m): 4 na Leve, 3 na Média, 2 na
## Alta (quanto menor, mais fina a encosta e mais triângulos). Fase 15.14.
static func terrain_cell_meters(level: String) -> float:
	match level:
		"leve":
			return 4.0
		"media":
			return 3.0
	return 2.0


## Quanto da densidade dos pinheiros e rochas do bioma fica: 50% na Leve, 75%
## na Média, 100% na Alta (multiplica a densidade do perfil).
static func scatter_amount(level: String) -> float:
	match level:
		"leve":
			return 0.5
		"media":
			return 0.75
	return 1.0


## A montanha faz sombra? Só fora da Leve (a sombra do terreno é cara e,
## com o sol curto da Leve, quase não aparece).
static func terrain_casts_shadow(level: String) -> bool:
	return level != "leve"


## Tamanho (px) da imagem do espelho da casa (Fase 13.10). Mesma proporção do
## vidro (8:15). De perto, o vidro ocupa a tela quase inteira: por isso a Alta tem 1800 de altura.
static func mirror_resolution(level: String) -> Vector2i:
	match level:
		"leve":
			return Vector2i(240, 450)
		"media":
			return Vector2i(640, 1200)
	return Vector2i(960, 1800)


## As bordas do reflexo.
static func mirror_msaa(level: String) -> Viewport.MSAA:
	match level:
		"leve":
			return Viewport.MSAA_DISABLED
		"media":
			return Viewport.MSAA_2X
	return Viewport.MSAA_4X


## O espaço (px) das sombras no reflexo. 0 = o espelho não vê as luzes da sala, só a do ambiente
## e a do rosto: sem sombra, a do sol atravessaria a parede.
static func mirror_shadows(level: String) -> int:
	match level:
		"leve":
			return 0
		"media":
			return 1024
	return 2048


## O retrato da vista da janela (Fase 17.3, WindowView): o tamanho (px, 2:1) e
## as bordas. As bordas são as mesmas da janela do jogo (apply_to_viewport):
## com o mesmo MSAA, os shaders que o retrato compila servem também para a
## tela, e a cidade não paga a compilação duas vezes. Na Leve, menor e sem FSR.
## Fase 19.6.1: a lente passou de 100° a 130° (WindowView.FOV_X_DEGREES), e a
## largura cresceu 1,75 vez (era 1024, 1536 e 2048), para o meio da vista ter
## quase os mesmos pixels por grau de antes (97%). Na Alta, 6,4 milhões de pixels (26 MB
## na placa por retrato; dois durante a fusão), desenhados só na troca do
## momento do dia ou do tempo.
static func apply_to_window_view(viewport: SubViewport, level: String) -> void:
	match level:
		"leve":
			viewport.size = Vector2i(1792, 896)
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		"media":
			viewport.size = Vector2i(2688, 1344)
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
		_:
			viewport.size = Vector2i(3584, 1792)
			viewport.msaa_3d = Viewport.MSAA_2X
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = 1.0


## Na Leve, o espelho desenha um quadro sim, um não (30 vezes por segundo).
static func mirror_every_other_frame(level: String) -> bool:
	return level == "leve"


## Nome para mostrar ("Média") e uma frase explicando.
static func describe(level: String) -> String:
	match level:
		"leve":
			return "Sem reflexos nem sombreamento extra; 3D em 50%, bordas com FXAA e sombra curta. Para PCs fracos."
		"media":
			return "Sem os reflexos na tela; bordas lisas com SMAA. Mais leve, quase igual."
	return "Tudo ligado: reflexos, sombreamento, neblina e bordas lisas (MSAA 2x + SMAA)."
