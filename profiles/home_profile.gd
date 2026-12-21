class_name HomeProfile
extends Resource
## O PERFIL de um tema da casa (Fase 13): tudo o que muda de um tema para outro
## (loft, cabana...), como dado. Um arquivo .tres por tema em profiles/homes/.
## A lista dos temas é o profiles/home_catalog.tres; o primeiro é o padrão.
##
## Ninguém lê isto direto: a casa (worlds/home/) pede o perfil ao Profiles.
##
## Tema novo: no editor, botão direito num .tres de profiles/homes/ > Duplicar;
## troque os campos no inspetor e acrescente o arquivo na lista "Homes" do
## profiles/home_catalog.tres. A sala tem o mesmo tamanho em todos os temas.

## Identificador: minúsculas, sem espaços nem acentos (vai para o config.cfg).
@export var id: String = ""
## Nome para mostrar (ex.: "Loft").
@export var display_name: String = ""
## O ENDEREÇO (Fase 23.2): o tipo de lugar onde a casa mora no mundo. Quem
## sabe onde cada tipo fica é o mundo (a cidade tem a tabela): "torre" (o alto
## da torre na beira da praça) e "trilha" (o pé da trilha da montanha). Um tipo
## que o mundo não conhece, ou um lugar que não existe na cidade de agora (a
## trilha sem montanha), cai na torre. Vazio = a torre.
@export var address: String = ""

@export_group("Superfícies")
@export var floor: HomeSurface
@export var ceiling: HomeSurface
## A parede da janela (norte).
@export var feature_wall: HomeSurface
## As outras três paredes.
@export var walls: HomeSurface
@export var skirting: HomeSurface
## Vigas do teto. Vazio = sem vigas.
@export var beams: HomeSurface

@export_group("Luz")
## Cor e força das lâmpadas dos pendentes.
@export var lamp_color: Color = Color(1.0, 0.74, 0.48)
@export var lamp_energy: float = 1.5
## Cor do fundo (o que se vê além das paredes).
@export var background_color: Color = Color(0.015, 0.015, 0.02)
## Luz ambiente de noite e de dia (cor e força).
@export var ambient_night_color: Color = Color(0.45, 0.4, 0.36)
@export var ambient_night_energy: float = 0.3
@export var ambient_day_color: Color = Color(0.55, 0.6, 0.68)
@export var ambient_day_energy: float = 0.7
## A luz do céu que entra pela janela de dia (sem sombra, espalhada).
@export var daylight_color: Color = Color(0.82, 0.88, 1.0)
@export var daylight_energy: float = 2.2
## O SOL de dia (Fase 17.9.1): entra pela janela com sombra e desenha a janela
## (e os quadros dela) no chão. Cor e força.
@export var sun_color: Color = Color(1.0, 0.95, 0.86)
@export var sun_energy: float = 5.0
## Quanto do sol volta da mancha clara do chão para o teto e as paredes (a luz
## rebatida, sem sombra), de 0 a 1.
@export_range(0.0, 1.0) var sun_bounce: float = 0.2
## Quanto das luminárias fica aceso de dia (1 = como à noite). De dia quem
## manda é a janela; as luminárias ficam de apoio quente. À noite é sempre 1.
@export_range(0.0, 1.0) var lamp_day_scale: float = 0.4

@export_group("Janela")
## Shader da vista (recebe o "night" de 0 a 1).
@export_file("*.gdshader") var window_shader: String = ""
## O enquadramento da vista de verdade (Fase 17.9.2; só vale num shader que
## usa o retrato do mundo): quanto a janela aproxima, além do que o mundo
## oferece (1 = igual), e quantos graus ela levanta o olhar. A cabana fica no
## nível do chão: mais montanha e céu, menos cidade vista de cima.
@export_range(1.0, 3.0, 0.05) var window_view_zoom: float = 1.0
@export_range(-30.0, 30.0, 0.5) var window_view_pitch_degrees: float = 0.0
## Moldura da janela e peitoril.
@export var window_frame: HomeSurface
@export var window_sill: HomeSurface

@export_group("Porta")
## A folha da porta da rua, o batente e a maçaneta.
@export var door: HomeSurface
@export var door_frame: HomeSurface
@export var door_handle: HomeSurface

@export_group("Néon")
## Cor padrão da faixa de néon (o usuário pode trocar) e quanto ela brilha.
@export var neon_color: Color = Color(0.95, 0.25, 0.8)
## 0 = sem néon.
@export var neon_energy: float = 4.0
## Força da luz que sai da faixa.
@export var neon_light_energy: float = 0.45

@export_group("Decoração")
## Script do enfeite do tema (móveis de enfeite e luminárias), ex.:
## res://worlds/home/themes/loft_decor.gd. Vazio = nenhum.
@export_file("*.gd") var decor_script: String = ""

@export_group("Som")
## Marca de passos do piso (a "footstep" lida pelo jogador).
@export var footstep: String = "wood"
