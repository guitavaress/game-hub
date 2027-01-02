# Fase 28: O centro

**Status:** concluída na branch `fase-28-neon` em 2027-01-02 (aguardando revisão do dono para merge na `main` e Release 0.28.0). As decisões saíram da entrevista de 2026-12-29 (duas rodadas, "sim para todas").
**Branch:** `fase-28-neon` (derivada da `fase-28` em `703fdc5`, criada da `main` em `3806e87`).

## Para o dono (até 10 linhas)
- **O que você vai ver:** a praça virou um centro pequeno e fechado, de pedra e tijolo, com uma fonte baixa no meio, toldos, mesas de café, floreiras e hera. De lá saem cinco caminhos, cada um por um arco com o material do lugar para onde vai.
- **A sua casa:** a torre do loft virou a torre do relógio, ao sul, permanente no centro (com a cabana, ela fica acesa com a porta trancada). Da janela se vê a vila inteira e o castelo, e os cantos do loft ganharam luz quente à noite.
- **A cidade antiga:** cada bairro espera na ponta do lugar que vai trocá-lo, em estrela. O asfalto em volta virou campo, colinas e mata fechada, e os letreiros do céu saíram.
- **A vida e o som:** 12 amigos nos bancos e na beira da fonte, um bando de pombos, um cachorro Shiba Inu, dois robozinhos (folhas e milho), água da fonte, revoada e badalada na hora cheia.
- **Agora:** todas as 15 subetapas (28.1 a 28.15) estão concluídas e validadas na branch `fase-28-neon`: bateria completa (`184/184`, `TUDO OK`), `--matriz` (`TUDO OK`), `provar_troca_de_casa.sh` (`PROVA OK`) e medida em Alta 1440p com **170,6–256,2 FPS às 13h** e **147,7–237,9 FPS às 22h** nos 23 pontos (0 quadros > 50 ms na montagem).
- **Fotos, vídeo e som:** folha final em `C:\Projetos\game-hub-referencias\fase-28-neon\28.13\ABRA_PRIMEIRO.jpg`, vídeo de 30 s em `C:\Projetos\game-hub-referencias\fase-28-neon\28.15\centro-30s.mp4`, e os 6 `.wav` em `C:\Projetos\game-hub-referencias\fase-28\28.12\ouvir\`.
- **Para testar:** o [checklist](#checklist-de-teste-manual-fim-da-fase), no fim.
- **Decisões que esperam você:** nenhuma (só a sua revisão para autorizar o merge na `main` e o Release 0.28.0).

## Contexto
É o [item 14 da ROADMAP](../ROADMAP.md#14-o-centro). A vila mostrou o nível que o mundo pode ter, e a primeira coisa que se vê ao abrir o hub ainda é a praça antiga: um quadrado de concreto entre ruas de asfalto. As quatro fases seguintes trocam os bairros por lugares, e cada um precisa de uma direção que não mude mais.

- **O spec** (o que a fase entrega, para quem joga): [fase-28-spec.md](fase-28-spec.md).
- **As palavras** (centro, ponta, arco, fachada, campo): [GLOSSARIO.md](../GLOSSARIO.md#o-centro).
- **Fora do repositório,** em `C:\Projetos\game-hub-referencias\fase-28\`:
  - `comparacao-rodada-2.jpg`: a praça de hoje, o protótipo e o desenho, lado a lado;
  - `prototipo\fotos\final\`: as 28 fotos do protótipo. `conceito\`: os 5 desenhos do acabamento;
  - `prototipo\codigo\`: a receita do protótipo (medidas, cores e pontos das fotos). É ponto de partida e nunca vai para a `main`;
  - `entrevista\planta.png`: a planta em escala. `bichos\shiba\`: o cachorro escolhido.

## Pronto quando
- **Completo com pouco:** com 10 jogos instalados e com nenhum, o centro não tem buraco. Fotos às 13h e às 22h nos nove pontos do protótipo e nos cinco arcos.
- **O caminho da vila:** da porta da torre se vê a vila pelo arco e o castelo por cima dos telhados.
- **A ponta não anda:** com 0, 1, 10, 200 e 400 jogos, os cinco arcos, os cinco portões, a vila, a torre e o metrô ficam no mesmo lugar, até o milímetro. Dar um lugar próprio a uma ponta, num teste, não move nada das outras quatro.
- **O que já valia continua valendo:** a busca, a faixa, o mapa, o minimapa, o metrô e a volta à mesma porta funcionam para todo jogo, nas cinco pontas.
- **Sem o vazio:** de nenhum ponto a pé, da janela da torre nem do mirante se vê quadrado cinza, mureta, fim do chão ou letreiro no céu.
- **A torre:** de pé com o loft e com a cabana. Trocar de tema não deixa a casa sem porta nem o jogador preso.
- **A vida:** em 10 minutos simulados, com 12 amigos, os dois robozinhos, o cachorro e você parado na volta, ninguém se atravessa e ninguém fica preso por mais de 20 s. Os pombos nunca pousam em cima de alguém.
- **A medida:** no desktop, na Alta, em 2560 x 1440, às 13h e às 22h, com 17 amigos online, o centro, as ruas curtas e a vila ficam em 120 FPS ou mais.
- **O vídeo:** 30 segundos, fora do repositório, só com amigos e jogos falsos.
- **Os testes:** a bateria completa, a `--matriz` e a `provar_troca_de_casa.sh` passam, e cada recurso novo tem o seu `check_*`.
- **Só o dono:** uma noite jogando a partir do centro.

## O que as provas mostraram (2026-12-29)
- **A planta cabe.** Com a biblioteca do dono, 5 quarteirões até 105 m da fonte. Com 200 jogos instalados, 45 quarteirões até 213 m, e a única invasão da faixa da vila são 2 m, num trecho só de árvores.
- **Cabem 11 fachadas em volta da fonte,** e não "umas 20": cada vão entre dois arcos tem 14 m. As ruas curtas somam outras 16 casas.
- **O peso** (uma rodada, com 9 amigos, girando a câmera no lugar, 2560 x 1440, Alta):

| Ponto | 13h | 22h | Desenhos por quadro |
|---|---|---|---|
| No meio do centro | 189 FPS | 165 FPS | 1.963 |
| Na porta da torre | 185 FPS | 168 FPS | 2.011 |
| No arco da vila | 181 FPS | 157 FPS | 1.619 |
| Na rua dos Galpões | 187 FPS | **141 FPS** | 2.241 |
| Na janela da torre | 197 FPS | 182 FPS | 1.675 |

- **A folga vai diminuir:** faltam na conta 8 amigos, os bichos, os toldos e as flores. No quadro, a placa de vídeo gasta de 3 a 4,6 ms, e o resto é processador: o primeiro lugar para cortar são os desenhos por quadro.
- **A fonte alta tapa o arco da vila** para quem sai da torre. Com 1,1 m, a vila aparece por cima dela.
- **Telhado com a ponta para a praça parece a vila sem neve.** Com o beiral para a praça, sacada e arcada, vira outro lugar. Fica uma ponta a cada três fachadas, mais ou menos.
- **As fachadas do norte passam o dia na sombra,** porque o sol vem do norte. A luz devolvida pelo chão (o `bounce` do material da vila) resolve, com cor quente.
- **De noite, o meio da praça fica escuro.** Os lampiões estão a 13 m da fonte.
- **As peças da vila já saem sem neve** quando o tom do lote tem alfa 0, e a textura de tijolo já está no repositório.
- **O cachorro serve:** 1.812 triângulos, 46 ossos, 0,85 MB, com andar, correr, comer, parado e cabeça baixa. Falta deitar.

## Decisões de arquitetura
- **A planta do centro é uma conta sem nós (`CenterPlan`), e não recebe a biblioteca.** Dela saem a fonte, as fachadas, os arcos, os portões, os bancos, a torre, a boca do metrô, os lampiões e as árvores. Quem precisa saber onde algo fica pergunta a ela: a construção, o mapa, a rota, as paradas e os testes. É por isso que nada anda quando a biblioteca muda.
- **A ponta é dado (`TipSpec`, um `.tres` por ponta).** Traz o nome, o rumo em graus, as categorias que esperam ali e o arco (materiais e coroa). O `WorldProfile` lista as cinco. O código percorre a lista, e nunca pergunta por "vila" ou "mata".
  - No sentido do relógio: Vila (0°), Mata (72°), Galpões (144°), Torres (216°), Sobrados (288°).
  - Um lugar novo é o `place` do perfil do bairro mais a ponta dele. As outras quatro não são tocadas.
- **A grade continua viva, só que em estrela.** O `SectorLayout` passa a dar a cada ponta os quarteirões da fatia dela (36° para cada lado do rumo, do segundo anel para fora). O quarteirão, o lote, o prédio, o pórtico e o enfeite do bairro não mudam. As vagas e o território que crescia com as horas saem: ali agora é campo.
  - Descartado: refazer os bairros antigos em curva. Eles saem um por fase, da 29 à 32.
- **Os 62 m são fixos.** É a distância da fonte até cada portão e até o começo da vila, a mesma que a conta do dono já tem hoje. O `half` deixa de depender do número de quarteirões.
- **O centro mora em `worlds/city/center/` e se monta aos pedaços (`build_next()`),** como a vila. O `city.gd` perde a praça, a mureta, as marcas de rua, as poças e a torre do relógio, e ganha poucas linhas.
- **O campo é um terreno só (`Field`):** plano até onde há quarteirão, com colinas depois, emendado na neve da vila e na montanha. A mata fecha a borda, com uma parede invisível dentro dela, a pelo menos 45 m do último quarteirão. O horizonte de prédios cinza (`CitySkyline`) sai.
- **As peças têm duas origens.** Parede, janela, porta, telhado e chaminé vêm do kit da vila, com tijolo, três cores de telha e a luz quente do chão. O que o kit não tem (arcada, os cinco arcos, fonte, banco, lampião, toldo, mesa, floreira e a boca do metrô) sai de `tools/blender/gerar_centro.py`. O CSG do protótipo não entra.
- **As fachadas são cenário:** têm colisão, janela acesa e porta que não abre. Só funcionam a porta da torre e o metrô.
- **A torre se separa da casa.** O prédio (`HomeTower`) existe sempre, no lugar que o `CenterPlan` diz, com o relógio. O elevador só trabalha quando o endereço da casa é a torre. Com a cabana, a porta fica fechada, com a plaquinha "A casa está na montanha", e a rota para casa vai até lá.
- **O caminho é uma rede pequena,** e não mais uma grade só: a volta da praça, os cinco arcos, as ruas curtas e, da ponta para fora, as ruas dos quarteirões daquela ponta. O `CityRouteGuide` procura o menor caminho nela. De uma ponta à outra se passa pelo centro. A exceção é a biblioteca grande em que duas pontas se encostam e dividem uma rua: aí a faixa usa essa rua, em vez de dar uma volta de mais de 100 m (decidido na 28.4).
- **As paradas do centro (`CenterStops`) são outro `FriendPlace`:** 5 bancos de dois lugares, 4 lugares na beira da fonte e 2 cantos de dupla, para 12 amigos. Saem as `PlazaStops`. O `FriendCrowd` não muda.
- **Os bichos moram em `components/critters/` e não conhecem o centro.** O lugar entrega os pontos, como nas tarefas dos robozinhos.
  - `PigeonFlock`: um lote só, com a pose por pombo no shader. Ciscam, andam e levantam voo quando alguém corre perto; voltam a um dos três pontos de pouso livres.
  - `Dog`: anda com o `FriendSteps`, a mesma conta dos amigos. Passeia, cheira os bancos, deita perto da fonte e sai da sua frente.
- **As tarefas novas dos robozinhos** são dois tipos em `Caretakers.Kind`: varrer folhas e jogar milho. O monte de onde eles brotam já vem de fora; aqui é de folhas.
- **O som é nosso.** A água, a revoada e a badalada saem de um script em `tools/`, para `assets/generated/`. O sino toca uma vez na hora cheia do relógio da cidade, baixo, e só quando o tempo passa sozinho: mudar a hora no menu e voltar de um jogo não tocam nada.

## As medidas do centro
| O que | Medida |
|---|---|
| Raio da praça, até a linha das fachadas | 17 m |
| Fonte | raio de 3,1 m, 1,1 m de altura |
| Volta por onde se anda | raio de 6 m |
| Arco | a 19,6 m da fonte, vão de 5,5 m x 5,7 m |
| Rua curta | 6,6 m de largura, casas de 24 a 37 m, jardim e muro baixo até o portão |
| Portão da ponta | a 62 m da fonte (18 s andando, 10 s correndo) |
| Torre | ao sul, de frente para o norte, sala a 30 m de altura |
| Boca do metrô | a oeste, a 15 m da fonte, na frente de uma fachada recuada |

- **As cinco pontas têm os jogos contados.** Com pelo menos um jogo, o arco está aberto. Sem nenhum, o arco tem um portão de ferro fechado e um jardim atrás, e a rua curta não é montada.
- **A placa** fica no pilar do arco, à altura dos olhos, com o nome do lugar. No mapa, a ponta leva o mesmo nome.

## Subetapas
A coordenadora dispara cada subetapa quando a anterior passa nos testes e nomeia a aba (`<trilha> · 28.N <assunto> (<modelo>)`). São no máximo dois workers grandes ao mesmo tempo. A trilha A é o checkout principal, e a B, um worktree. As pequenas se juntam numa conferência só. A bateria completa roda no GitHub, no fim.

- **Trilha A (o mundo):** 28.1 → 28.3 → 28.4 → 28.5 → 28.8 → 28.13 → 28.14 → 28.15.
- **Trilha B (as peças, a torre e os bichos):** 28.2 → 28.9 → 28.10 → 28.6 → 28.7 → 28.11 → 28.12.
- **As esperas:** a 28.5 espera a 28.2 e a 28.4; a 28.6 e a 28.7 esperam a 28.5; a 28.8 espera a 28.5; a 28.11 espera a 28.8, a 28.9 e a 28.10; a 28.13 espera todas.

**Parte 1: por dentro (nada muda na tela)**
- [x] **28.1 A medida de antes, a planta e as pontas** — `e3be82f`, 2026-12-29 (grande: planta e dado salvo · Opus, worker · high · trilha A)
  - Faz: mede a cidade e a vila de hoje. Cria o `CenterPlan`, o `TipSpec`, os cinco `.tres` e a conta da estrela no `SectorLayout`, que a cidade ainda não usa. A medida ganha o trecho `MEDIDA_CENTRO`: girar na praça e andar da fonte até cada portão.
  - Arquivos: `worlds/city/center/center_plan.gd`, `profiles/tip_spec.gd` e `profiles/tips/*.tres` (novos), `profiles/world_profile.gd` e `.tres`, `worlds/city/sector_layout.gd`, `tools/gerar_pontas.gd` (novo), `tools/medir_desempenho.gd`.
  - Teste: `tests/check_center_plan.gd` (novo): nada se sobrepõe (fachada, arco, banco, poste, árvore, torre, metrô); a mesma entrada dá a mesma planta; toda categoria está em uma ponta só. `check_sector_layout`: com 0, 1, 10, 200 e 400 jogos, nenhum quarteirão repetido, fora da fatia, na faixa da vila ou a menos de 62 m.
  - Skills: `codebase-design`, `level-design`.
  - Commit: `Fase 28.1: A planta do centro e as cinco pontas`
- [x] **28.2 As peças do centro** — `ef70353`, 2026-12-29 (grande: modelos e materiais · Opus, worker · high · trilha B)
  - Faz: põe no kit as peças a mais que o centro usa (hera, grade de ferro e telhados), com a folha da hera, que falta hoje. Modela no Blender a arcada, os cinco arcos, a fonte, o banco, o lampião, o toldo, a mesa com cadeiras, a floreira e a boca do metrô. Cria o `CenterKit` com o tijolo, as três telhas e a luz quente do chão.
  - Arquivos: `tools/gerar_pecas_vila.py`, `assets/quaternius/medieval_village/`, `tools/blender/gerar_centro.py` e `assets/models/center/*.glb` (novos), `worlds/city/center/center_kit.gd` (novo), `worlds/city/village/village_kit.gd`.
  - Teste: `tests/check_center_kit.gd` (novo): toda peça existe, tem material do hub e cabe no orçamento de tamanho; o banco tem a altura do assento da pose de sentar; por baixo do arco passa alguém de 2,2 m. `check_village`: as casas da vila continuam iguais.
  - Captura: uma folha com todas as peças, às 13h e às 22h.
  - Skills: `create-game-assets`, `tecnicas-visuais`.
  - Commit: `Fase 28.2: As peças do centro`

**Parte 2: o mundo muda**
- [x] **28.3 A estrela no lugar da grade** — `724f2d5` e `c102178` (28.3.1), 2026-12-29 (grande: planta do mundo · Opus, worker · high · trilha A · revisão de risco)
  - Faz: a cidade passa a usar a estrela e os 62 m fixos. Saem a mureta, as ruas do meio, as poças, as vagas, os letreiros do céu e o horizonte de prédios. Entram o campo, as colinas, a mata da borda e a parede invisível. A praça antiga fica no lugar até a 28.5.
  - Arquivos: `worlds/city/city.gd`, `worlds/city/center/field.gd` (novo), `worlds/city/city_decor.gd`, `worlds/city/district_sector.gd`, `worlds/city/biome/` (`biome_builder.gd`, `heightfield.gd`, `mountain_trail.gd`), `worlds/city/district_props/` (os que leem a grade), `worlds/city/skyline.gd` e `worlds/city/district_sign.gd` (saem), `worlds/city/village/village.gd` (a cor que vinha do horizonte), `worlds/home/home.gd` (a camada dos letreiros).
  - Teste: `tests/check_field.gd` (novo): em 64 rumos, com 0, 10 e 200 jogos, quem anda reto bate na mata, e nunca cai nem vê o fim do chão; a emenda com a vila e a montanha não tem degrau. Mais `check_sector_layout`, `check_terrain`, `check_biome`, `check_divisa`, `check_landmarks`, `check_planta`, `check_village_plan`, `check_village` e `check_phase5`. Os quatro que olham a camada dos letreiros: `check_home`, `check_home_start`, `check_janela_de_verdade` e `check_window_view`.
  - Skills: `godot-3d-essentials`, `level-design`.
  - Manual: a vila no mesmo lugar, os bairros em volta e campo entre eles.
  - Commit: `Fase 28.3: Os bairros nas pontas da estrela`
- [x] **28.4 O caminho, o mapa e o metrô na estrela** — `cceab76`, 2026-12-29 (grande: contrato entre sistemas · Opus, worker · high · trilha A · revisão de risco)
  - Faz: a rede de caminhos, a faixa, o mapa, o minimapa, a bússola, a busca e as estações nas cinco pontas. A volta do jogo na mesma porta.
  - Arquivos: `worlds/city/city_route_guide.gd`, `worlds/city/center/center_ways.gd` (novo), `worlds/city/city_map.gd`, `ui/map_view.gd`, `worlds/city/village/village_route.gd`, `worlds/city/city.gd` (`_build_metro`).
  - Teste: `tests/check_star_ways.gd` (novo): de cada ponta para cada porta das outras, com 10 e 200 jogos, a faixa chega e não atravessa parede, árvore nem fonte, e o caminho nunca passa de 1,4 vez a reta por dentro do centro. Mais `check_city_map`, `check_search`, `check_metro`, `check_village_account` e a volta à mesma porta em cada ponta.
  - Commit: `Fase 28.4: A faixa, o mapa e o metrô na estrela`
- [x] **28.5 A praça de pedra** — `5a675e6`, 2026-12-31 (grande: geometria e luz · Opus/Neon, worker · high · trilha A)
  - Faz: o `Center`: o piso, a fonte com água, as 11 fachadas, os cinco arcos com placa, as ruas curtas com 16 casas, os bancos, as árvores e os lampiões, de dia e de noite, nas três qualidades. O arco fechado com o jardim atrás. Sai a praça antiga.
  - Arquivos: `worlds/city/center/center.gd`, `center_house.gd`, `center_arch.gd` e `center_fountain.gd` (novos), `worlds/city/city.gd`, `worlds/city/city_decor.gd`.
  - Teste: `tests/check_center.gd` (novo): o que está de pé confere com o `CenterPlan`; ponta sem jogo tem portão fechado e nenhuma rua; nenhuma fachada tem porta que abre; a montagem não trava um quadro por mais de 50 ms no desktop; na Leve, menos luzes e sem sombra nos lampiões. `check_friend_places` com a fonte nova.
  - Captura: os nove pontos do protótipo e os cinco arcos, lado a lado com as fotos dele.
  - Skills: `tecnicas-visuais`, `godot-3d-essentials`, `revisao-do-hub`.
  - Manual: sair da torre e ver o centro inteiro, com a vila pelo arco.
  - Commit: `Fase 28.5: O centro de pedra e tijolo`
- [x] **28.6 A torre do relógio** — `c3b2ba0` e `a85ec51` (28.6.1, correções da revisão de risco; merge `6d8badd`), 2027-01-01 (grande: a casa e um estado com várias entradas · Neon, worker · high · trilha B · revisão de risco)
  - Faz: a torre vai para o sul, de pedra, com janelinhas, os quatro relógios, as ameias e o telhado, e existe com qualquer tema. A porta de madeira em arco. Com a cabana, a porta fechada, a plaquinha e a janela acesa. Sai a coluna do relógio.
  - Arquivos: `worlds/city/home_tower.gd`, `worlds/city/plaza_clock_tower.gd` (sai), `worlds/city/tower_clock.gd` (novo), `worlds/city/city.gd` (o endereço da casa).
  - Teste: `check_torre_casa`, `check_endereco_casa`, `check_landmarks` e `check_daynight` (o relógio marca a hora da cidade nos quatro lados). A troca de tema com você na sala, no elevador, no saguão, na praça, no quintal da cabana e numa visita, cada par nos dois sentidos. `provar_troca_de_casa.sh`.
  - Manual: a vista da janela, com a vila e o castelo de frente.
  - Commit: `Fase 28.6: A torre do relógio é a sua casa`
- [x] **28.7 O metrô de pedra, os bairros antigos e os cantos do loft** — `6bd19b8` (merge `c5ea895`), 2026-12-31 (pequena · Carbon, worker · medium · trilha B)
  - Faz: a estação do centro em pedra e ferro. Nos bairros antigos, mais janelas acesas, luz quente nas portas e nos pórticos, e o néon dos marcos (roda-gigante, caixa d'água, farol, letreiros) em luz quente. Luz nos cantos do loft à noite.
  - Arquivos: `worlds/city/metro_entrance.gd`, `worlds/city/city_building.gd`, `worlds/city/door_light.gd`, `worlds/city/district_gate.gd`, `worlds/city/district_landmarks/`, `worlds/home/themes/loft_decor.gd`.
  - Teste: `check_metro`, `check_landmarks`, `check_home`. Fotos de antes e depois às 22h: o centro com um marco ao fundo e os quatro cantos do loft.
  - Commit: `Fase 28.7: O metrô de pedra e a luz quente nos bairros`

**Parte 3: a vida**
- [x] **28.8 Os amigos no centro** — `8d3cf9b` (ajustes de teste `1eacb2b` e `71b0104`), 2026-12-31 (grande: contrato e movimento · Neon, worker · high · trilha A)
  - Faz: as `CenterStops` no lugar das `PlazaStops`: os bancos, a beira da fonte e os dois cantos de dupla. O limite da praça vai de 8 para 12. Quem abre um jogo de uma ponta sai andando pelo arco e some aos poucos.
  - Arquivos: `worlds/city/center/center_stops.gd` (novo), `worlds/city/plaza_stops.gd` (sai), `worlds/city/city.gd`, `components/friend_walk/friend_crowd.gd` (só o limite).
  - Teste: `check_friend_places`, `check_friend_places_city`, `check_friend_walk`, `check_friend_crowd` e `check_friend_events` com o centro: 0, 1, 12, 17, 40 e 64 amigos, com e sem vila, nas três qualidades.
  - Skills: `game-feel`, `performance-optimization`.
  - Manual: amigos sentados nos bancos e na beira da fonte, e uma dupla conversando.
  - Commit: `Fase 28.8: Os amigos em volta da fonte`
- [x] **28.9 Os pombos** — `b911fd4`, 2026-12-29 (grande: modelo e movimento · Opus, worker · high · trilha B)
  - Faz: o pombo no Blender e o bando de 12: ciscar, andar, levantar voo quando alguém corre a menos de 4 m, dar a volta e pousar em outro ponto. De noite são 4, parados num beiral.
  - Arquivos: `tools/blender/gerar_pombo.py`, `assets/models/critters/pigeon.glb`, `components/critters/pigeon_flock.gd` e `pigeon.gdshader` (novos).
  - Teste: `tests/check_pigeons.gd` (novo), no relógio do teste, a 4, 60 e 144 FPS: andar devagar não espanta, correr espanta; ninguém pousa em gente, banco ou fonte; longe de você, não gastam nada; o hub que dorme no meio do voo; na Leve são 6. Um vídeo de 10 s da revoada para a coordenadora.
  - Skills: `godot-shaders`, `game-feel`.
  - Commit: `Fase 28.9: Os pombos da praça`
- [x] **28.10 O cachorro** — `9ab3840`, 2026-12-29 (grande: animação e movimento · Opus, worker · high · trilha B)
  - Faz: traz o Shiba Inu com só as animações usadas, faz no Blender o deitar e o levantar, e o comportamento: passear, cheirar um banco, deitar perto da fonte, olhar para quem chega e sair da frente.
  - Arquivos: `tools/blender/preparar_cachorro.py`, `assets/quaternius/animated_animals/` (com a licença), `components/critters/dog.gd` (novos), `README.md` (o crédito).
  - Teste: `tests/check_dog.gd` (novo): 10 minutos simulados com 12 amigos e você no caminho, sem atravessar ninguém e sem ficar preso; as patas não escorregam (a velocidade do passo bate com a do corpo); longe de você, não gasta nada; o hub que dorme no meio. Um vídeo de 15 s.
  - Skills: `godot-animation`.
  - Manual: o cachorro deitado perto da fonte levanta e sai andando.
  - Commit: `Fase 28.10: O cachorro da praça`
- [x] **28.11 Os robozinhos do centro** — `de02273` (merge `d3faf8c`), 2027-01-01 (pequena · Neon, worker · medium · trilha B)
  - Faz: um varre folhas, e o outro joga milho perto dos pombos, que vêm comer. Junta os bichos, os robozinhos e os amigos no centro.
  - Arquivos: `components/caretakers/caretakers.gd`, `components/light_crew/crew_robot.gd` (a pose do milho), `worlds/city/center/center_chores.gd` (novo), `worlds/city/center/center.gd`.
  - Teste: `check_caretakers` com os dois lugares, e os 10 minutos do "Pronto quando" com todos juntos. A vila continua com os dela.
  - Commit: `Fase 28.11: Os robozinhos do centro`
- [x] **28.12 O som do centro** — `9bc8eb5` e `741353d` (merge `a0fd887`), 2027-01-01 (pequena · Helium, worker · high · trilha B)
  - Faz: a água da fonte, a revoada, o arrulho baixo e a badalada da hora cheia.
  - Arquivos: `tools/gerar_sons_centro.py` e `assets/generated/*.wav` (novos), `worlds/city/center/center_fountain.gd`, `components/critters/pigeon_flock.gd`, `worlds/city/tower_clock.gd`.
  - Teste: `tests/check_center_sound.gd` (novo): uma badalada por hora cheia, e nenhuma ao mudar a hora no menu, ao acordar o hub ou ao abrir a cidade; o volume segue o canal de ambiente; de dentro da casa, a fonte não se ouve.
  - Skills: `godot-audio`, `audio-design`.
  - Commit: `Fase 28.12: O som da praça`

**Parte 4: o fim**
- [x] **28.13 O acabamento** — `de97223`, 2027-01-02 (grande: visual · Neon, worker · high · trilha A)
  - Faz: o que os desenhos mostram: toldos, mesas de café, floreiras nas sacadas, hera, mato entre as pedras e mais luz perto da fonte à noite. Fotos às 7h, 13h, 17h30 e 22h, com chuva e nas três qualidades, comparadas com os desenhos. Conserta o que as fotos mostrarem.
  - Arquivos: `worlds/city/center/center_dressing.gd` (novo) e os da 28.5.
  - Teste: `check_center` e `check_friend_places`: nenhum enfeite no caminho, numa parada ou na frente de uma porta.
  - Skills: `revisao-do-hub`, `tecnicas-visuais`.
  - Commit: `Fase 28.13: O acabamento do centro`
- [x] **28.14 A medida** — `4f4c6f1`, 2027-01-02 (grande: desempenho · Neon, worker · high · trilha A)
  - Faz: a medida do "Pronto quando", três rodadas por hora, contra a da 28.1.
  - Se faltar FPS, os cortes vêm nesta ordem, um por vez e medidos: juntar em lotes o que ainda é nó solto; a sombra das fachadas de trás; as luzes de lampião a mais de 45 m; a mata distante virar foto mais cedo; metade das mesas e floreiras.
  - Skills: `performance-optimization`.
  - Commit: `Fase 28.14: A medida do centro`
- [x] **28.15 O fim da fase** — `359f569` e `e2683ca`, 2027-01-02 (grande · a coordenadora · trilha A; concluída na `fase-28-neon`, sem merge na `main` nem Release 0.28.0 a pedido do dono)
  - Faz: a conferência do "Pronto quando", item por item. A bateria completa, a `--matriz` e a `provar_troca_de_casa.sh`. O vídeo. README, ROADMAP, Início e MAPA. O merge com o GitHub verde. O Release 0.28.0, com o exe do zip testado também a 4 FPS. O texto de abertura da Fase 29.
  - Commit: `Fase 28.15: O fim da fase`

## Riscos
- **Muita coisa pergunta pela grade.** São 23 arquivos e 15 testes, mais os quatro da camada dos letreiros. A 28.3 começa pela lista deles e termina com uma busca que mostra que ninguém mais usa a praça ou a mureta antigas.
- **A cidade fica no meio do caminho entre a 28.3 e a 28.5:** bairros novos com a praça velha. Fica só na branch, e a coordenadora não mostra isso ao dono como pronto.
- **A casa tem muitas portas de entrada.** Trocar de tema, receber visita, voltar de um jogo e acordar o hub chegam todos ao endereço da casa. A 28.6 testa cada par e pergunta sempre pelo estado.
- **Os testes antigos podem passar à toa.** Os que contavam com a mureta ou com vagas têm de mudar de pergunta, e não só de número. Cada `check_*` mexido é sabotado uma vez.
- **Uma biblioteca muito grande.** Com 400 jogos instalados, a borda do campo cresce. O teste da 28.3 confere a mata e a montanha nesse tamanho.
- **O computador lento.** O passo do cachorro, a revoada e os robozinhos são testados a 4 FPS.
- **Amigos de verdade nas fotos.** Toda captura usa `tests/quiet_friends.gd` e amigos falsos.

## Fora do escopo
- Entrar nas fachadas, sentar você mesmo num banco e fazer carinho no cachorro ([anotado](../ideias/centro-depois.md)).
- Uma porta "continuar jogando" no centro ([anotado](../ideias/centro-depois.md)).
- Reformar os bairros antigos: cada um é trocado na fase dele, da [29](../ROADMAP.md#15-galpões-e-telões) à [32](../ROADMAP.md#18-torres-de-vidro).
- O molde comum dos lugares, que é da Fase 29.
- A conferência no notebook: os números da Leve são um palpite até lá.

## O que baixar
**Nada mais.** O cachorro já foi baixado, com o sim do dono em 2026-12-29, e está fora do repositório: [Shiba Inu](https://poly.pizza/m/y4wdQpg767), de Quaternius, publicado em 2021-09-07, CC0, 0,85 MB, em glTF. A licença e o crédito entram com ele na 28.10.

## Decisões tomadas durante a fase
- 2026-12-29: **rodada 1 da entrevista** ("sim para todas"):
  - cada bairro antigo espera na ponta do lugar que vai trocá-lo (muda a decisão de 2026-12-27, "ficam entre as pontas"). Ponta sem jogo tem arco fechado e jardim;
  - a ordem das pontas; 17 m de raio e 62 m fixos até os portões; pedra e tijolo, sem neve;
  - as fachadas são cenário; a torre leva o relógio e fica de pé também com a cabana;
  - os letreiros do céu saem, e cada saída ganha um arco com o material do lugar;
  - campo com árvores e colinas no lugar do vazio; 12 amigos, pombos, um cachorro e dois robozinhos;
  - nos prédios antigos, só mais luz; 120 FPS na Alta, às 13h e às 22h, com 17 amigos online.
- 2026-12-29: **rodada 2, em cima das fotos** ("sim para todos"):
  - a planta do protótipo com o acabamento dos desenhos; a fonte baixa;
  - os marcos dos bairros antigos ficam, com luz quente no lugar do néon, até o lugar novo chegar;
  - com a cabana, a torre acesa e a porta fechada; o som da fonte, da revoada e uma badalada na hora cheia;
  - o cachorro pode vir do Poly Pizza, do mesmo autor, porque o site dele estava com o limite de downloads estourado.
- 2026-12-29: **cada bairro tem até 8 quarteirões com lugar guardado** (28.1). Um jogo novo nunca move os quarteirões das outras pontas nem os do próprio bairro. O vizinho da mesma ponta só pode se mexer quando os dois passam de 32 jogos: guardar lugar sem limite levaria o último quarteirão a 1 km da fonte.
- 2026-12-29: **os lampiões ficam dos dois lados de cada arco,** a 14,2 m da fonte, e as árvores da praça, mais longe dos arcos (28.1). No lugar do protótipo, uma árvore tapava a vila vista da torre, e os lampiões entrariam nas copas.
- 2026-12-29: **o cachorro é o Shiba Inu,** e não o Husky: a cor se destaca do chão de pedra e bate com os desenhos.

## Decisões que esperam você
Nenhuma.

## Checklist de teste manual (fim da fase)
1. Abra o hub e saia pela porta da torre. O centro aparece inteiro, com a vila pelo arco e o castelo por cima dos telhados.
2. Dê a volta na fonte. Ache os cinco arcos e leia as placas.
3. Corra na direção dos pombos: eles levantam voo e pousam em outro ponto. Andando devagar, eles só saem do caminho.
4. Ache o cachorro e espere: ele passeia, cheira um banco e deita.
5. Veja os amigos nos bancos e na beira da fonte. Fale com um deles (E).
6. Saia pelo arco dos Galpões e vá até a porta de um jogo. Abra, feche e confira que voltou à mesma porta.
7. Busque um jogo de outra ponta (Tab) e siga a faixa. Abra o mapa (M) e confira as cinco pontas.
8. Pegue o metrô no centro e volte.
9. Suba à casa e olhe pela janela, de dia e às 22h. Repare nos cantos do loft.
10. Troque para a cabana e desça à praça: a torre está acesa, com a porta fechada. Volte ao loft.
11. Ande pelo campo até a mata. Você para nas árvores, sem ver o fim do mundo.
12. Espere uma hora cheia na praça e ouça a badalada.
13. Uma noite jogando a partir do centro.
