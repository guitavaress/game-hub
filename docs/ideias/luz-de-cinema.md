---
status: virou-fase
versao: V1
custo: P
data: "2026-12-15"
---

<!-- status: crua | madura | virou-fase | descartada · versao: V1 a V6 · custo: P | M | G -->

## O que é
A cidade com **luz de cinema na Alta**, só com o que a Godot 4.7.2 comum já tem (Forward+), sem fork e sem shader novo:
1. **SDFGI** (luz rebatida de verdade): o sol, os postes e os néons batem nas paredes e no chão e pintam o que está perto com a cor deles.
2. **SSIL na cidade** (hoje só a casa usa, desde a 17.2).
3. **Glow mais largo e mais forte**, com um *bloom* leve em tudo: o halo grande nos néons e nos postes que dá o "ar de filme".
4. **Névoa no ar** (a volumétrica, que hoje só existe dentro dos `FogVolume`): raios de sol entre os prédios e um cone de luz em cada poste à noite.
5. **Neblina que brilha do lado do sol** (`fog_sun_scatter`): a contraluz dourada no fim da tarde.

Veio de 2026-12-15: o dono viu um vídeo ("GPT-6.3 Astra + Persistent Mode") com um jogo gótico na Godot 4.7.2 de luz muito bonita e perguntou se era o [fork da NVIDIA](godot-fork-nvidia.md). Quase certamente não: a imagem tem cara de rasterização (as velas brilham, mas não iluminam o chão; o fundo some numa névoa com o sol espalhado). O "uau" dela vem de três coisas, nesta ordem: **arte densa** (modelos detalhados com textura PBR), **direção de arte** (poucas cores, contraluz, corredor simétrico) e **ajustes do `Environment`** (AgX, glow forte, névoa volumétrica). O hub já tem quase todo o terceiro item; esta ideia fecha o que falta dele. O primeiro item é a ideia dos [prédios no Blender](predios-no-blender.md).

## Para quem / por que importa
O norte do hub é o "uau" (AGENTS.md), e a meta de desempenho é o desktop na Alta (RTX 4070), que hoje sobra. É o jeito mais barato de mudar o visual da cidade inteira de uma vez: são propriedades do `Environment` e das luzes, sem asset novo. Também responde à pergunta da ideia dos prédios ("os testes do SSR, da névoa volumétrica e do SDFGI na Alta podem vir antes").

## Menor versão que já dá para testar
- Só na **Alta**: o `GraphicsQuality` liga SDFGI, SSIL e a névoa no ar; a Média e a Leve não mudam (o notebook fica igual).
- O quanto de glow, névoa e espalhamento do sol **por momento do dia** vira dado no `profiles/day_cycle.tres` (`DayMoment`), lido pelo `DayNight`, e não número no código (regra 4).
- Captura de antes e depois às 13h, 17h30 e 22h e a medida no desktop (`tools/medir_desempenho.gd`, caminhada na Alta).

## O mock de 2026-12-15
Script descartável fora do repositório (estende o `tools/capturar_pontos.gd`, como as amostras da 19.2), com os cinco efeitos acima em valores fixos e um ponto novo, o "sol" (da praça, olhando para o lado do sol). Bairro RPG, 200 jogos falsos, Alta, céu de fotos, às 13h, 17h30 e 22h, no desktop (RTX 4070). Duas variantes:
- **uau:** névoa no ar com densidade 0,006 (e a luz do céu entrando nela em 0,8, como hoje). **Reprovada:** o meio-dia fica leitoso, a noite perde as estrelas e o céu fica cinza, e o mirante mostra retângulos escuros no horizonte (a cidade de longe não recebe a névoa igual à de perto).
- **uau2:** a mesma coisa com a névoa no ar quatro vezes mais fina (0,0015), quase sem a luz do céu (0,2) e mais "para a frente" (0,75). **A melhor:** à noite o néon do pórtico, as luzes de festa e os postes ganham halo largo e cone no chão, e as estrelas ficam; às 17h30 o sol atrás dos prédios vira um brilho dourado (a contraluz do vídeo). Ao meio-dia ainda tira um pouco de contraste.

O que ficou claro: **o glow largo com bloom é o maior ganho**, sobretudo à noite; **a névoa no ar só serve fina** e varia com a hora (pouca ao meio-dia, mais no fim da tarde e à noite), o que pede o valor por momento no `day_cycle.tres`; **o SDFGI não aparece** nas fotos (a cidade é aberta, e a luz rebatida some no meio do resto) e precisa de um teste isolado antes de entrar.

- **semfog** (pedido do dono): só glow largo com bloom, SDFGI e SSIL, sem névoa nova e sem o brilho da neblina do lado do sol. **Ficou quase igual à uau2:** o meio-dia continua esbranquiçado, o brilho dourado do sol às 17h30 continua, e a noite fica um pouco mais limpa (estrelas e contraste). Ou seja, quem esbranquiça o dia e faz o brilho do sol **não é a névoa**: é o bloom/glow novo ou o SDFGI (que lê a luz do céu). A névoa fina quase não soma; dá para deixar de fora. Falta separar os dois num teste "só glow" x "só SDFGI".

Custo na placa (o quadro das fotos, 1600 x 900; sem a névoa, 0,1 a 0,2 ms a menos): 1,5 a 1,8 ms hoje, 2,2 a 2,9 ms com tudo ligado; no mirante, 3,2 a 3,3 ms viram 3,7 a 4,3 ms. Cerca de 1 ms a mais, barato para a 4070.

## A segunda leva (2026-12-15, depois da pesquisa)
Três pesquisas em paralelo (pós-processamento online, luz e sombra online, as skills e o histórico do hub) deram ~20 candidatos. Os que dão para testar só com `Environment`, câmera, luz e um shader de tela entraram no mock, cada um sozinho contra o "antes" (RPG, Alta, céu de fotos, 13h, 17h30 e 22h, quadro 1600 x 900 na 4070; "antes" = 2,26 ms):

| Efeito | O que se viu | Custo |
|---|---|---|
| **Separação glow x SDFGI** | Quem lava o meio-dia é o **glow largo** (mesmo sem bloom: espalha a neve e o céu); o SDFGI quase não muda nada | glow ~0; SDFGI +0,4 a 0,7 ms |
| Glow largo com limiar alto de dia (`glowhora`) | Ainda lava o dia: limiar alto não basta | +0,1 ms |
| **Glow que se alarga com a noite** (`glowhora2`: níveis 4 e 6, força e bloom sobem com o "quanto é noite") | Dia limpo como hoje; à noite halo largo nos néons, postes e luzes de festa | ~0 |
| **Exposição automática** (`CameraAttributesPractical`, escala 0,25) | **A surpresa:** de dia a neve não estoura, o céu fica mais azul e as cores mais ricas; à noite clareia a cidade (branda a 0,08, quase some) | ~0 |
| **LUT por código** (curva em S, sombra fria, luz quente; `ImageTexture3D` 33³) | Tom dourado no fim da tarde, levemente amarelo ao meio-dia | 0 |
| **Vinheta + grão + franja de cor** (shader de tela) | Acabamento "de câmera" visível; a franja de 0,006 é forte, 0,003 fica melhor | +0,1 ms |
| Sombra suave do sol (PCSS, filtro alto, cascatas) | Não aparece nas fotos | **+0,4 ms** |
| Sol a ~48° ao meio-dia, SSAO firme, ambiente frio, bruma de altura, AgX branco 10, *debanding* | Quase nada nas fotos destes pontos | 0 a +0,15 ms |

**O "combo2"** (glow que se alarga com a noite + exposição automática branda à noite + LUT + vinheta leve + *debanding*) custou **+0,17 ms** e é o melhor de dia e no fim da tarde. À noite, o primeiro "combo" (que também tinha bruma e ambiente frio, e exposição sem freio) teve o halo mais forte. Fica o ajuste fino: o glow do fim da tarde (o combo2 perdeu parte da contraluz das 17h30, porque às 17h30 ainda conta como dia) e se a exposição automática briga com a exposição por momento do `DayNight` (o efeito do dia talvez saia igual baixando a exposição do meio-dia no `day_cycle.tres`).

**Para uma próxima leva** (pedem mais código, por isso ficaram de fora): halos falsos nos postes e néons (cartões aditivos, valem na Leve), "interior falso" nas janelas acesas (`building_facade.gdshader`), névoa volumétrica **local** (`FogVolume` só nos postes da praça), luz de néon de verdade (`OmniLight3D` sem sombra perto dos letreiros), asfalto molhado com `clearcoat` e SSR em resolução cheia, e raios de sol/lens flare (pedem um addon MIT, o `compositor-effect-lens-effects`; só com permissão).

## Dúvidas
- O SDFGI enxerga só malha estática: as árvores em `MultiMesh` e o que se mexe ficam de fora da luz rebatida. Isso aparece?
- O SDFGI "rola" as cascatas quando o jogador anda rápido (metrô, teleporte do mapa): dá para ver a luz se refazendo?
- A névoa volumétrica no ar briga com a névoa baixa do bairro Terror (o `FogVolume`) e com o tempo nublado e a chuva do `WeatherDirector`?
- O céu Sky3D e o céu de fotos dão o mesmo resultado? O mock usou o de fotos (o padrão).

## Caminhos descartados
- O fork RTX da NVIDIA para este fim: é outra Godot, só RTX, experimental, e não abre no notebook ([nota própria](godot-fork-nvidia.md)).

## Virou fase
Virou a [Fase 22](../plans/fase-22.md) em 2026-12-19, com o "combo2": glow que se alarga com a noite, exposição automática, LUT, vinheta com grão e franja, e *debanding*, na Alta e na Média.
