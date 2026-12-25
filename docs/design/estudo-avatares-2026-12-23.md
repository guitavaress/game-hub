# Estudo: que avatares trazer para o hub (2026-12-23)

Pedido do dono no começo da Fase 25, o [item 12 da ROADMAP](../ROADMAP.md#12-avatares-sem-limite): uma pesquisa larga de avatares, nos estilos mais variados. Ele alimenta o plano da fase e não decide nada sozinho.

**Como foi feito:** cada licença foi lida na página ou no repositório de quem fez o pacote, em 2026-12-23. Os números dos VRMs vêm do cabeçalho de 21 arquivos, lido pela internet.

**O que este estudo não fez:** nenhum modelo foi baixado e nada rodou na Godot. "Serve no hub" abaixo é uma leitura, e a prova é a amostra da fase.

**As folhas de imagens** (prévias oficiais, fora do repositório): `C:\Projetos\game-hub-referencias\fase-25\pesquisa-avatares\`, com `folha_1_fontes.jpg` (as fontes por estilo) e `folha_2_100avatars.jpg` (32 dos 300 avatares CC0).

## Resumo
1. **Há três jeitos de ter variedade, e eles se somam:** montar (um corpo com editor), escolher (personagens prontos) e trazer (o seu VRM). Cada um cobre estilos que os outros não cobrem.
2. **O achado maior são os [100Avatars](https://github.com/ToxSam/open-source-avatars):** 300 personagens CC0, já em VRM e com expressão no rosto: bicho, robô, comida, monstro, gente. Os 14 medidos são leves.
3. **Personagem pronto passa pela rede sem mudar a regra.** Todo hub já tem os arquivos, então o amigo só recebe o número do personagem, como já acontece com o gesto.
4. **Para o corpo do editor há dois candidatos CC0:** o MPFB (gente semi-realista, com muita roupa comum) e a Quaternius (estilizado, do mesmo autor das animações do hub). A amostra deve mostrar os dois.
5. **Nem todo "grátis" serve.** As raças da Quaternius e os robôs da GDQuest ficam fora pela licença.

## 1. O mapa dos estilos

| Estilo | Melhor fonte | Licença | Serve para | Observação |
|---|---|---|---|---|
| Gente semi-realista | [MPFB / MakeHuman](https://static.makehumancommunity.org/assets/assetpacks.html) | CC0 (só os pacotes marcados) | montar | rosto e corpo com controles; roupa comum; a qualidade varia de peça para peça |
| Gente estilizada | [Quaternius, bases](https://quaternius.itch.io/universal-base-characters) | CC0 | montar | 2 corpos, 5 cabelos e 1 barba na versão grátis (conferido na amostra, seção 9) |
| Fantasia (cavaleiro, mago, nobre) | [Quaternius, roupas](https://quaternius.itch.io/modular-character-outfits-fantasy) | CC0 | montar | 12 roupas em 62 peças, 3 cores cada, com controle de músculo |
| Bicho, robô, comida, monstro, objeto | [100Avatars](https://github.com/ToxSam/open-source-avatars) | CC0 | escolher | 300 personagens; a 3ª série é a mais bonita |
| Voxel | [100Avatars, versão voxel](https://github.com/PolygonalMind/100Avatars/releases) | CC0 | escolher | existe para todos os 200 das séries 1 e 2; ~800 a 1.600 triângulos |
| Blocos | [Kenney Blocky](https://kenney.nl/assets/blocky-characters) | CC0 | escolher | 20 itens; esqueleto simples |
| Brinquedo, cabeçudo | [KayKit](https://kaylousberg.itch.io/kaykit-adventurers), [Kenney Mini](https://kenney.nl/assets/mini-characters-1) | CC0 | escolher | perna e braço curtos: a mão não chega à maçaneta |
| Jogo antigo (32 bits) | [55 pessoas, de Kayque Rotondo](https://github.com/kayquer/low-poly-characters-rigged-animated) | CC0 | escolher | 1.058 a 1.806 triângulos; 19 ossos, sem dedos; 31 têm expressão |
| Anime | [VRoid Studio](https://vroid.com/en/studio) e as [amostras CC0 dele](https://opengameart.org/content/vroid-studio-cc0-models) | a de cada arquivo | trazer | o jeito mais fácil de fazer o próprio avatar; é grátis |
| Bicho rabiscado, desenho | [wlily](https://opengameart.org/content/wlilys-characters) | CC0 na página | escolher ou trazer | 10 personagens; o texto dentro de alguns arquivos não bate com a página |
| Furry | [100Avatars](https://github.com/ToxSam/open-source-avatars); as [deformações do MakeHuman](https://static.makehumancommunity.org/assets/assetpacks.html) | CC0 (no MakeHuman, só o pacote Animal 01) | escolher ou montar | os pacotes Animal 02 a 04 são CC-BY |
| Matéria (holograma, neon, ouro, argila, contorno) | shader nosso | nossa | vale em qualquer corpo | não baixa nada: o holograma já existe no hub |

A última linha multiplica as outras: um acabamento aplicado a todos os corpos rende muito mais combinações do que modelos novos.

## 2. Os números dos avatares prontos

Medidos no cabeçalho dos arquivos (`medir.py`, na pasta das folhas). O corpo de hoje, para comparar, tem 1.578 triângulos, 41 ossos e nenhuma expressão.

| Coleção | Amostra | Triângulos | Ossos | Materiais | Expressões | Tamanho |
|---|---|---|---|---|---|---|
| 100Avatars, séries 1 e 2 | 9 | 3.278 a 5.366 | 65 | 1 | 16 a 19 | 1,1 a 2,4 MB |
| 100Avatars, série 3 | 5 | 4.120 a 14.566 | 46 a 56 | 1 ou 2 | 9 a 12 | 1,5 a 8,2 MB |
| 100Avatars, voxel | 3 | 792 a 1.640 | 51 a 64 | 1 | 18 a 26 | 1,8 a 4,0 MB |

- Para comparar, o nível "Excelente" do [VRChat no PC](https://creators.vrchat.com/avatars/avatar-performance-ranking-system/) vai até 32.000 triângulos, 1 malha e 4 materiais. Os 17 da tabela cabem nele por esses três números.
- **Tudo é VRM 0.x**, o formato antigo. O leitor precisa aceitar as duas versões.
- **O autor faz um pedido:** no [repositório antigo](https://github.com/PolygonalMind/100Avatars), ele pede que ninguém venda os avatares sem mudar nada. A licença dentro dos arquivos é CC0, e o hub não vende avatar.
- As outras coleções da mesma lista (Grifters, Halloween, Xmas, VIPE) não responderam à medida. A VIPE é CC-BY.
- **O pacote do hub hoje tem 93 MB.** Dezesseis personagens somariam de 20 a 60 MB antes de comprimir. O número certo sai da amostra.

## 3. Os dois candidatos a corpo do editor

| | MPFB / MakeHuman | Quaternius |
|---|---|---|
| Aparência | pessoa de verdade, como no trailer do Home | pessoa de animação, como na arte de conceito deste item |
| Rosto e corpo | muitos controles, do bebê ao idoso | 6 corpos prontos e o músculo; o rosto quase não muda |
| Roupa comum (camiseta, calça, tênis) | pronta e CC0, em pacotes separados | **falta:** as roupas novas são de fantasia |
| Esqueleto | precisa ser passado para o humanoide | compatível com a biblioteca de animações que o hub já usa |
| Trabalho até ficar bonito | maior: pele, olho e cabelo pedem cuidado | menor: já vem com um estilo só |
| Risco | rosto "quase real" parecer estranho | todo mundo ficar parecido |

A decisão de 2026-12-19 foi pelo semi-realista, com uma amostra antes. Os dois pacotes da Quaternius (agosto e novembro de 2025) não entraram naquela conversa, e a arte de conceito aprovada tem cara de animação. Por isso a recomendação é pôr **os dois na amostra**, no mesmo espelho e na mesma luz.

A vida do MPFB: 57 commits em 2025 e 344 em 2026, com a versão 2.0.18 em outubro de 2026. O programa é GPL e fica só na máquina de quem desenvolve; o que ele exporta é [livre](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.md).

## 4. Trazer o seu VRM

- **Formato:** o VRM guarda o corpo, o cabelo com balanço, as expressões e a licença, tudo num arquivo.
- **Peça candidata:** o [godot-vrm](https://github.com/V-Sekai/godot-vrm) (MIT). Tem 5 commits em 2025 e 5 em 2026, estes para a Godot 4.7: está mantido, mas devagar.
- **Dois problemas conhecidos, os dois com saída:**
  - na 4.7.2, um VRM aberto com o programa rodando aparece torto. O próprio [relato](https://github.com/V-Sekai/godot-vrm/issues/157) traz uma correção de uma linha;
  - o balanço do cabelo dele é lento: um usuário mediu [65 FPS com 10 personagens, contra 260 sem o balanço](https://github.com/V-Sekai/godot-vrm/issues/154). A Godot já traz um balanço próprio (`SpringBoneSimulator3D`), e trocar levou o mesmo caso a [250 FPS](https://github.com/V-Sekai/godot-vrm/pull/155).
- **Abrir em segundo plano** ainda dá erro em [alguns modelos](https://github.com/V-Sekai/godot-vrm/issues/99). A tela pode travar por um instante ao importar.
- **A licença é a do arquivo, e não a da vitrine.** Um dos 21 arquivos medidos dizia "redistribuição proibida" por dentro, numa coleção anunciada como CC0. O hub lê e mostra o que está no arquivo.

## 5. O que fica fora, e por quê

| Fonte | Motivo |
|---|---|
| [Quaternius, raças de fantasia](https://quaternius.itch.io/characters-fantasy-races) e o bestiário | licença [QAL](https://quaternius.com/license.html), de 2026-08-28: proíbe redistribuir os arquivos, e o nosso repositório é público |
| [GDQuest](https://github.com/gdquest-demos/godot-4-3D-Characters) (robôs, Sophia) | a arte é CC-BY-NC-SA: não permite uso comercial |
| [MetaHuman](https://www.metahuman.com/license) | pode ser usado em outros motores, mas não é CC0 e é pesado demais para um launcher |
| [Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) (115 pessoas) | MIT, e não CC0; repositório arquivado, de 4 GB, com visual datado |
| [Humanizer](https://github.com/NitroxNova/humanizer) (MakeHuman dentro da Godot) | AGPL; nenhum commit em 2026 |
| Ready Player Me | [fechou em janeiro de 2026](https://streamoji.com/blog/ready-player-me-closed-what-now) |
| [Hunyuan3D](https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1/blob/main/LICENSE) (IA) | a licença não vale na União Europeia, no Reino Unido nem na Coreia do Sul |
| KayKit, séries mensais | pagas; as grátis bastam para o estilo |

**IA para criar personagens:** o [TRELLIS.2](https://github.com/microsoft/TRELLIS.2) (imagem para 3D) e o [SkinTokens](https://github.com/VAST-AI-Research/SkinTokens) (esqueleto automático, 14 GB de memória de vídeo) são MIT. Serviriam para criar personagens nossos no desenvolvimento, nunca dentro do hub. Fica como experiência futura, porque o que é CC0 e feito à mão já cobre os estilos.

## 6. O que cada estilo exige do hub

- **Proporção:** o corpo de hoje mede 1,80 m, e a mão, a cama e a câmera contam com isso. Personagem de braço curto não alcança a maçaneta; cabeça grande atrapalha a câmera. O hub já abre a porta quando a mão não chega, então a falta é só visual.
- **Primeira pessoa:** esconder a cabeça depende de um pescoço. Num abacate, a cabeça é o corpo.
- **Expressões:** o corpo de hoje não tem nenhuma. Com elas, piscar e mexer a boca com a voz do amigo ficam possíveis.
- **Holograma:** continua sendo o mesmo corpo com outro material, então o estilo novo vale para ele também.

## 7. Recomendação

1. **Montar, escolher e trazer entram na fase, nesta ordem de entrega:** escolher (mudança visível logo), montar (o editor) e trazer (o VRM).
2. **A amostra é o portão:** no espelho da casa, o corpo do MPFB, o da Quaternius e quatro personagens dos 100Avatars, andando com as animações de hoje.
3. **A galeria começa com cerca de 16 personagens**, escolhidos pelo dono na folha.
4. **Os acabamentos** (neon, ouro, argila, contorno) entram como opção de qualquer corpo.

### O que a amostra pediria para baixar

| O quê | Origem | Versão | Tamanho |
|---|---|---|---|
| Universal Base Characters, Standard | quaternius.itch.io | agosto de 2025 | 122 MB |
| Modular Character Outfits, Standard | quaternius.itch.io | 3.1 | 256 MB |
| MPFB | extensions.blender.org | 2.0.18 | 46 MB |
| Pacotes CC0 do MakeHuman: sistema, camisetas, calças e calçados | files.makehumancommunity.org | sem número | 280 + 24 + 21 + 82 MB |
| 4 personagens dos 100Avatars | arweave.net | séries 1 a 3 | cerca de 15 MB |

Tudo fica fora do repositório; só entra o que o hub usar, com o crédito no README. O arquivo de licença de cada pacote é conferido depois de baixar.

## 8. Os astronautas e os candidatos da galeria

O dono escolheu dois astronautas em 2026-12-23, e a regra de só CC0 continua sem exceção (o que é CC-BY ficou fora):

- **[Astronauta de traje branco](https://stuffin3d.com/product/astronaut-white-suit), da Stuffin3D:** CC0, 29.807 triângulos, três texturas de 2048 px, 8,6 MB. Foi feito com IA (Z-Image e TRELLIS.2) e retocado no Blender. **Não tem esqueleto nem animação:** o esqueleto é feito por nós no Blender.
- **AstroNacho, dos 100Avatars:** CC0, já com esqueleto e rosto.

Os candidatos dos 100Avatars, medidos no cabeçalho de cada arquivo (sem baixar o modelo). Todos dizem CC0 no próprio arquivo e têm dedos e boca que mexe. Dos 15 escolhidos, três não têm piscada própria (Cyberpal, MushroomFairy e UrbanTV):

| Nome | Triângulos | MB | Altura (m) |
|---|---|---|---|
| CoolTiger | 14.338 | 8,2 | 1,78 |
| BotBunny | 14.506 | 4,5 | 1,70 |
| GoodKnight | 11.182 | 6,1 | 1,89 |
| UrbanTV | 14.566 | 7,8 | 1,85 |
| MushroomFairy | 10.576 | 4,6 | 2,04 |
| YetiDude | 8.240 | 3,2 | 1,63 |
| MeganTheFox | 10.426 | 5,8 | 1,59 |
| Cyberpal | 14.547 | 5,2 | 1,74 |
| SportMecha | 9.964 | 8,5 | 1,78 |
| GhostPumpking | 14.190 | 8,1 | 1,74 |
| CuteSaurus | 6.188 | 3,9 | 1,50 |
| AstroNacho | 4.476 | 1,3 | 1,77 |
| ChillPenguin | 3.958 | 1,7 | 1,60 |
| Avocado | 3.904 | 1,3 | 1,87 |
| Skelly | 2.880 | 1,2 | 1,73 |
| LadyKoi | 11.078 | 5,1 | 1,64 |
| CuteMoth | 5.316 | 1,8 | 0,89 |
| DinoKid | 4.576 | 1,7 | 1,24 |
| Polybot | 2.130 | 1,0 | 1,06 |
| Teddy | 3.068 | 1,7 | 1,65 |
| CoolStickman | 3.268 | 1,5 | 1,99 |
| SunflowerPerson | 4.962 | 2,9 | 1,61 |

## 9. O que a amostra já mostrou (2026-12-23)

O protótipo descartável está na branch `prototipo/fase-25`, e as fotos ficam fora do repositório, em `game-hub-referencias/fase-25/amostra/`.

- **As animações de hoje servem em todos.** Os 16 personagens e os 2 corpos da Quaternius param, andam e acenam com os clipes da Fase 24, sem mudar nenhum clipe. O conversor vira o VRM 0.x para a frente do hub, dá os nomes humanoides aos ossos e cria os que faltam (o alto do peito, os dedos do pé e as pontas).
- **O tamanho cabe.** Com as imagens a 1024 px, os 15 personagens dos 100Avatars caem de 71 para 45 MB. Depois de importados pela Godot, os 16 da galeria somam 40 MB no pacote.
- **A licença foi lida duas vezes.** Doze personagens apontam para uma segunda ficha: uso para todos, modificação permitida e crédito dispensado. Ela só pede que não se use em conteúdo discriminatório.
- **A Quaternius grátis tem menos do que o anunciado:** 2 corpos (e não 6), 5 cabelos, 1 barba e 2 roupas, todas de fantasia. O rosto não pisca nem mexe a boca; as formas teriam de ser feitas por nós.
- **O MakeHuman barra robôs de IA**, por excesso de tráfego. Os pacotes dele são baixados pelo dono, no navegador.
- **O MakeHuman entrega a gente comum.** O homem e a mulher da amostra usam roupa do dia a dia, piscam, abrem a boca e andam com os clipes de hoje. Cada um tem de 30 a 41 mil triângulos e pesa de 6 a 7 MB no pacote. Falta capricho: a sobrancelha sai preta e fina, a borda do cabelo é serrilhada, a boca aberta no máximo exagera e não há dentes.
- **A roupa acompanha o corpo.** O mesmo corpo em quatro formas (magro, médio, forte e pesado) mantém o número de pontos no corpo e nas roupas, e por isso a forma pode virar um controle. O esqueleto muda junto: a cabeça sobe ou desce até 13 cm, quase tudo por causa da altura.
- **Peça solta atravessa a outra.** A blusa e a calça de pacotes diferentes se cruzam na cintura, e a pele aparece pela blusa. O conjunto inteiro da amostra (jaqueta, camisa e calça numa peça só) não mostrou isso; os outros ainda serão conferidos.
- **A licença do MakeHuman é por peça, e não por pacote.** No pacote de calçados marcado como CC0, a `culturalibre_heroine_boots_4` é CC-BY e fica fora. Toda peça que entrar no hub tem a ficha lida antes.
- **O brilho exagerado tem três causas:** a pintura quase branca de alguns personagens, o filme do espelho, que corta os claros, e o halo da barra de luz sobre o vidro à noite. Os números e o que foi testado estão no [plano](../plans/fase-25.md#o-brilho-exagerado).
- **O godot-vrm não é preciso.** O `GLTFDocument` da Godot 4.7.2 abriu três VRM da galeria com o hub rodando, em 25 a 97 ms, com os dados do VRM à mão.
- **O que o plano tem de tratar:** a pose dos dedos (os clipes só mexem o polegar e o indicador), a câmera do provador (o astronauta tapa o espelho), o branco que estoura dentro de casa, e o corpo do yeti, que fica 0,3 m para trás do centro.
- **A plaquinha dos amigos:** foto da Steam ao lado do nome, com **metade do tamanho** do texto de antes da Fase 25 (pedido do dono ao ver a primeira foto).
