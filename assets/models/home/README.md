# Modelos da cabana — Fase 17.9.1b

Modelos originais do Game Hub, gerados no Blender 5.2.3 LTS. Licença **MIT**, como o projeto (texto em `LICENSE` nesta pasta). Os scripts em `tools/blender/` são GPL-3.0 por usarem a API do Blender. Nenhum asset foi baixado nesta subetapa.

## Contrato para a integração (17.9.2)

Todos os valores abaixo estão em **metros, nos eixos da Godot (Y para cima)**. Raiz e nós das malhas têm transformação identidade: extrair a malha diretamente preserva o referencial. Cada nome abaixo identifica **um nó MeshInstance3D, uma malha e um material, com uma superfície**. O GLB não contém colisões, luzes, câmeras, animações nem texturas embutidas.

| Arquivo | Malhas/materiais | AABB: mínimo → máximo | Tamanho X × Y × Z | Disco |
|---|---|---|---|---|
| `armchair.glb` | `wood`, `fabric` | (−0,35; 0; −0,35) → (0,35; 0,99; 0,35) | 0,70 × 0,99 × 0,70 | 265.372 bytes / 259,2 KiB |
| `fireplace.glb` | `stone`, `wood`, `soot`, `iron` | (0; 0; −1) → (1,06; 1,57; 1) | 1,06 × 1,57 × 2,00 | 233.848 bytes / 228,4 KiB |

Tolerância de importação: 5 mm. AABB medida pelo `check_home_models`; os limites da poltrona são os de `_add_armchair`, e os da lareira são os de `_add_fireplace` **sem chaminé e lampião**. A lareira mantém os pilares de 1,8 m de largura e o consolo de 2 m, a 1,57 m do chão; a soleira avança até X=1,06. Poltrona: 10.764 triângulos; lareira: 9.118. Orçamentos: 300 KiB e 800 KiB, sem exceção.

### Poltrona

Origem no chão e no centro da pegada; **frente −Z**. Assento a aproximadamente Y=0,49, encosto em +Z, topo em Y=0,99. Usa-se o mesmo modelo duas vezes, com os giros/posições atuais. A manta de uma das poltronas continua em código. Estrutura de madeira aparente, almofadas arredondadas e vivos de 1,5 mm; não há tecido ou manta novo para baixar.

### Lareira

Origem na parede, no centro da largura e no chão: **parede X=0, frente +X, centro Z=0**. Mantém-se o giro `-PI/2` do nó da cabana. Nenhum giro extra deve ser aplicado ao modelo.

- Abertura: Z entre −0,50 e +0,50; Y entre 0,30 e 1,17; pilares até X=0,70. O fundo de fuligem ocupa X=0 a 0,10; seu piso tem topo em Y=0,32.
- Fogo/lenha/chamas: manter `_add_fire(..., Vector3(0.32, 0.32, 0.0))`; a luz e o som também permanecem em código. A boca está vazia no modelo.
- Grade baixa já incluída: barras em X=0,73, até Y=0,6725. Remover a grade feita por caixas ao integrar para não duplicá-la.
- Lampião do consolo: manter a base em `(0.3, 1.57, -0.65)`, escala 0,7, pelo código atual.
- **Chaminé fora do GLB:** manter a peça dinâmica feita por código: tamanho `(0.5, Home.ROOM_SIZE.y - 1.57, 1.4)`, centro `(0.25, 1.57 + (Home.ROOM_SIZE.y - 1.57) / 2, 0)`. Não esticar o corpo do modelo. A altura continua dependente da sala.
- Colisões continuam responsabilidade da Godot. Manter as caixas sólidas de pilares, base, verga e consolo com as medidas atuais, sem desenhá-las por cima do modelo.

### Materiais compartilhados

**A casa deve ter seu leitor próprio**, sem depender de `worlds/city/biome/trail_models.gd`. O contrato de cor é o mesmo dos modelos da trilha: `COLOR.rgb` contém tom × oclusão dividido por **1,6**; habilitar a cor de vértice como albedo e multiplicar o tint do material por 1,6. São cores lineares (`vertex_color_is_srgb = false`). Os tons podem ser escolhidos pela casa sem refazer o modelo.

- `wood`: **Wood049** (`assets/ambientcg/Wood049/`, CC0/ambientCG), os três mapas existentes (Color, NormalGL, Roughness). UV em metros, U ao longo da peça; escala 1 m por repetição. Sugestão de tint linear `(0.35, 0.25, 0.18)` antes do ganho, roughness 0,6; a prévia usa esse tom.
- `stone`: **Rock058** (`assets/ambientcg/Rock058/`, CC0/ambientCG), projetada de modo triplanar, 1 m por repetição; tint da prévia `(0.70, 0.66, 0.59)`. A geometria já faz as juntas; evita aplicar uma segunda divisão de pedras da PavingStones070 por cima. O grão e o normal podem seguir o material PBR compartilhado.
- `fabric`: tecido procedural existente em `HomeMaterials.fabric`, duplicado para habilitar cor de vértice e o ganho acima. Tint linear da prévia `(0.34, 0.22, 0.16)`, roughness 1. O UV não é necessário porque o tecido da casa usa triplanar. A paleta final é da A.
- `soot`: fosco, tint linear `(0.035, 0.029, 0.024)`, roughness 1 e cor de vértice com ganho.
- `iron`: metal, tint linear `(0.075, 0.070, 0.065)`, metallic 0,7, roughness 0,65 e cor de vértice com ganho.

Os materiais do GLB são marcadores de integração e dão uma visualização básica sem texturas. A prévia Blender aplica as texturas **depois** da exportação. Licença/créditos das PBR: `assets/ambientcg/LICENSE.txt` e README da mesma pasta. Nenhuma textura faltante bloqueia a integração; a Rock058 produz uma pedra escura e veio aparente, a avaliar sob a iluminação final da cabana.

## Na casa (17.9.2)

O leitor é `worlds/home/home_models.gd` (`HomeModels`): abre cada `.glb` uma vez, guarda as malhas e põe cada uma num `MeshInstance3D` com o material da casa (um desenho por material; as duas poltronas dividem as mesmas malhas). Os tons finais estão em `worlds/home/themes/cabin_decor.gd`: a pedra ficou cinza-fria (a Rock058 com um tom quente acendia os veios em laranja sob o fogo), a madeira das poltronas mais escura e o tecido de lã crua. A chaminé de código usa a PavingStones070 de pé (a Rock058 lisa numa caixa daquele tamanho virava um rochedo só).

## Conferência manual

1. Abra `poltrona_frente.png` e `poltrona_tres_quartos.png` em `C:/Projetos/game-hub-referencias/uau/depois-17.9.1b/`: o assento fica livre, com encosto atrás, madeira aparente e costuras assentadas no tecido.
2. Abra `lareira_frente.png` e `lareira_tres_quartos.png`: boca aberta, grade baixa, juntas e soleira visíveis; fogo e chaminé serão acrescentados pela Godot.
3. No FileSystem da Godot, abra cada GLB em **Nova cena herdada**, sem salvar: verifique os nomes das malhas e a escala. A versão texturizada na sala só aparece depois da integração 17.9.2.

## A cabana por fora (23.7)

`cabin_exterior.glb` é a casca de fora da cabana, para morar no pé da trilha do RPG, na neve, em volta da sala que a `Home` monta por dentro. É gerada por `tools/blender/gerar_cabana_fora.py` (Blender 5.2.3 LTS, só por script, sem download). Licença **MIT**, como os outros modelos desta pasta. É uma **amostra**: o dono aprova antes da 23.8 (o lugar dela na cidade). Na **23.7.1** ela ficou mais rústica, a pedido do dono: troncos mais tortos e variados, com as pontas dos cantos de comprimentos diferentes; a massa mais larga e irregular; a chaminé de seixos de rio; mais neve (mais grossa no telhado e montes no pé das paredes) e mais pingentes; e um cepo de rachar lenha com o machado cravado.

**Referencial: o da `Home`.** Origem no chão da sala (y = 0), no meio dela; x para leste, z para o sul (a porta da rua), −z para o norte (a janela). Raiz e malhas com transformação identidade. A sala de dentro continua sendo a da `Home` (9 × 3 × 7 m, paredes de 0,3 m até x = ±4,8 e z = ±3,8): a casca fica toda por fora, e o `check_home_models` confere que nada dela entra na sala.

| Malha/material | O que é | Na Godot |
|---|---|---|
| `wood` | troncos, forro dos vãos, molduras, caibros, forro do telhado, testeiras, terças, varanda, guarda-corpo, lenha, o cepo, as duas achas do chão e o cabo do machado | Wood049 pelo UV (em metros, U ao longo da peça), vezes a cor dos vértices |
| `stone` | a base de pedra, a chaminé (seixos de rio sobre um miolo de argamassa mais clara) e os dois degraus | Rock058 projetada pelo mundo, vezes a cor dos vértices (juntas escuras) |
| `roof` | a capa do telhado e a fiada de tabuinhas da beira | madeira (Wood049 pelo UV) mais escura e acinzentada |
| `snow` | a neve do telhado e do telhadinho, o rolo da cumeeira, os pingentes de gelo e os montes do pé das paredes | Snow010A projetada, como a da trilha |
| `chinking` | a massa clara entre os troncos (um cordão abaulado; aparecem de 7 a 11 cm) e a cabeça do machado (a cor dos vértices escura, o fio claro) | fosco, sem textura |

A cor dos vértices segue o contrato da casa: tom × oclusão dividido por **1,6**, linear. Tons da amostra (lineares, antes do ganho): madeira (0,56; 0,43; 0,30), telhado com a Wood049 em (0,20; 0,18; 0,16), pedra (0,78; 0,76; 0,72) a 1,2 m por repetição, massa (0,50; 0,47; 0,42), neve `TrailModels.vertex_tinted("Snow010A", 0.6, Color("C0CCD6"))`.

### Medidas (metros, eixos da Godot)
- **AABB:** (−5,79; −0,61; −5,60) → (5,79; 6,96; 6,62). 1.025.468 bytes (1.001 KiB; o orçamento cedeu na 23.7.1 para 1 MiB, de 800 KiB), 25.427 triângulos (eram 813.364 bytes e 17.473 triângulos na 23.7).
- **O chão de neve fica em y = −0,51** (três degraus de 17 cm abaixo do piso da sala): a 23.8 põe a origem 0,51 m acima da neve. A base de pedra entra 10 cm na neve. Os montes de neve (até uns 36 cm) ficam na linha do beiral no norte (z −4,4 → −5,6, parando na chaminé) e no sul (só a oeste do cepo), e contra as empenas (x ±5,05 → ±5,71); a varanda, a escada, a lenha e o cepo ficam no caminho limpo.
- **Troncos:** 34 cm de diâmetro (cada um sorteado entre 31 e 37 cm, mais fino numa ponta), uma fiada a cada 31 cm; eixos em z = ±3,93 (norte/sul) e x = ±4,93 (leste/oeste), a face de fora em ±4,10 e ±5,10. Cada tronco entorta até 6,5 cm para cima ou para baixo e uns 3 cm para fora (a primeira fiada não sobe nem desce: fica na base e embaixo da soleira). Nos cantos cruzados, cada ponta passa do canto entre 18 e 50 cm (até ±4,43 e ±5,43). A parte de trás dos troncos, encostada na sala, não existe (economia).
- **Telhado:** duas águas a 36°, a cumeeira de leste a oeste (sobre o eixo x, em z = 0). O alto das paredes (pé dos caibros) fica em 3,43; a capa na cumeeira em 6,50; a neve do telhado tem 30 cm (era 20), e a da cumeeira vai até 6,97. O beiral vai até z = ±4,75 (embaixo da testeira em y = 2,82) e x = ±5,75.
- **Porta da rua:** vão x 3,05 → 4,35 (no `DOOR_X` = 3,7 e `DOOR_WIDTH` = 1,3), y 0 → 2,30, forrado; soleira de 3 cm. **Sem folha de porta:** a porta é a da `Home`.
- **Janela:** vão x −1,50 → 1,45, y 0,80 → 2,70 (`WINDOW_*`), forrado, com moldura, verga e peitoril grosso. **Sem vidro:** o vidro é o da `Home`.
- **Varanda:** piso de tábuas x 2,00 → 4,72, z 4,10 → 5,90, topo em y = 0 (o piso da sala); postes e viga em z = 5,80, vão livre de 2,17 m; telhadinho de 9° por baixo do beiral (a neve dele começa em z = 4,83, fora do beiral). Escada de pedra x 3,00 → 4,58: degraus em y = −0,17 (z 5,88 → 6,18) e −0,34 (z 6,18 → 6,46), piso de 28 cm. Guarda-corpo e corrimãos a 0,90 m.
- **Chaminé:** por fora da parede norte, centrada na lareira da cabana (x = −2,7). Base x −3,55 → −1,85, z −3,93 → −4,95, até y = 2,1; um degrau até 2,4; o cano x −3,2 → −2,2, z até −4,82, até 6,25; a coroa em 6,37 (com a boca escura no meio). 23.7.1: as faces são de seixos de rio (cúpulas lisas de 30 a 56 cm, em fiadas de 24 a 36 cm, saindo 7 a 11 cm), com uma pedra redonda inteira em cada quina, alternando o lado comprido.
- **Lenha:** encostada na parede sul, x 0,15 → 1,75, embaixo do beiral, até uns 0,8 m.
- **Cepo e machado (23.7.1):** o cepo em pé em (−0,55; z 4,62), 50 cm de diâmetro, com o topo em y = −0,09; o machado cravado nele, com o cabo de 74 cm subindo para o sudoeste, e duas achas caídas ao lado.
- **Pingentes:** 98, em grupos, de 5 a 65 cm, nas testeiras norte e sul (fora da chaminé e da varanda) e na beira do telhadinho. Em cima da escada eles têm no máximo 22 cm: a ponta fica a mais de 2,3 m do degrau.

### O que fica com a Godot (23.8 e depois)
- **Colisões:** nenhuma no modelo. Paredes, varanda, degraus, guarda-corpo e chaminé ganham caixas em código.
- **Luzes, vidro e porta:** da `Home`. A amostra usou uma luz quente simples por dentro e uma na varanda.
- Ao reimportar uma versão nova, confira o `check_home_models`: a AABB, o orçamento e as conferências de raio (vãos, piso, degraus, corrimão, chaminé, telhado).

## As camas (23.11)

`bed_loft.glb` e `bed_cabin.glb` são as duas camas de casal da casa, uma por tema, geradas por `tools/blender/gerar_cama.py` (Blender 5.2.3 LTS, só por script, sem download). Licença **MIT**, como os outros modelos desta pasta. São uma **amostra**: o dono aprova antes da 23.12, que põe a cama em todas as versões da casa e faz o deitar e os olhos fechando.

- **A do loft:** baixa, de plataforma (o tampo de madeira "flutua" sobre um rodapé recuado e escuro), linhas retas, a cabeceira com cinco gomos estofados na frente de uma tábua com friso; lençol liso e um cobertor dobrado no pé.
- **A da cabana:** de toras, rústica (quatro postes, cinco toras deitadas na cabeceira, três no pé, laterais de tábua grossa lavrada); colcha de retalhos acolchoada, a dobra do lençol por cima dela e uma manta de lã xadrez dobrada no pé, mais para um lado.

**Referencial (o mesmo nas duas):** metros, eixos da Godot (y para cima). A origem fica no chão, no meio do **pé** da cama; a cama deita para **−z** (a cabeceira fica no −z). Raiz e malhas com transformação identidade. Para encostar a cabeceira numa parede, gire o nó para o −z dele apontar para a parede.

| Malha/material | O que é | Na Godot |
|---|---|---|
| `wood` | a madeira (plataforma e cabeceira no loft; postes, toras, laterais e estrado na cabana) | `HomeModels.wood(tom)`: Wood049 pelo UV (em metros, U ao longo da peça), vezes a cor dos vértices |
| `fabric` | só no loft: os gomos estofados da cabeceira | `HomeModels.fabric(tom)` |
| `mattress` | o colchão (quase todo escondido pela roupa de cama) | `HomeModels.fabric(tom)` |
| `sheet` | o lençol; na cabana, também a dobra dele por cima da colcha | `HomeModels.fabric(tom)` |
| `pillow` | os dois travesseiros | `HomeModels.fabric(tom)` |
| `blanket` | o cobertor dobrado no pé (loft) / a manta de lã xadrez (cabana) | `HomeModels.fabric(tom)` |
| `quilt` | só na cabana: a colcha de retalhos | `HomeModels.fabric(Color.WHITE)` |

O colchão, o travesseiro e cada peça da roupa de cama são malhas próprias: a 23.12 sabe onde o corpo deita, e a casa escolhe cada tom. Os nomes novos (`mattress`, `sheet`, `pillow`, `blanket`, `quilt`) não pedem nada novo do `HomeModels`: o `place()` aceita qualquer nome de malha, e o material é o `fabric()` com o tom de cada peça.

**A cor dos vértices** segue o contrato da casa (tom × oclusão ÷ 1,6, linear). Nas peças lisas o tom gravado é cinza (perto de 1): a cor é a que a casa der. **Na colcha de retalhos e na manta xadrez da cabana, a cor de cada retalho e de cada quadro vai na própria cor dos vértices** (por canto, para a divisa sair nítida): use o tom branco nelas. A cor fica como está no `gerar_cama.py` (escrita em sRGB, `#RRGGBB`, e gravada linear). O lado de baixo da manta tem uma cor só (ninguém vê, e o arquivo fica menor).

### Medidas (metros, eixos da Godot)

| | loft | cabana |
|---|---|---|
| AABB | (−0,86; 0; −2,15) → (0,86; 1,045; 0) | (−0,827; 0; −2,215) → (0,828; 1,08; 0,003) |
| colchão (x × y × z) | 1,40 × 0,20 × 1,90, de y 0,25 a 0,45 | 1,40 × 0,22 × 1,90, de y 0,33 a 0,55 |
| meio do colchão (z) | −1,05 (o pé em −0,10, a cabeça em −2,00) | −1,115 (o pé em −0,165, a cabeça em −2,065) |
| **tampo do colchão** | **y = 0,45** | **y = 0,55** |
| **onde a cabeça deita** (o topo de cada travesseiro) | **(±0,335; 0,586; −1,76)** | **(±0,335; 0,686; −1,825)** |
| alto da cabeceira | 1,045 (o friso; os gomos vão até 1,0) | 0,99 (a tora de cima); os postes até 1,08 |
| pé da cama | a plataforma, a 0,25 (o colchão começa 10 cm para dentro) | três toras até 0,745 m e os postes até 0,80 |
| disco | 219.252 bytes (214 KiB) | 279.444 bytes (273 KiB) |
| triângulos | 9.194 | 9.498 |

- **Os travesseiros** têm 66 × 44 cm e ~14 cm de altura, deitados no lençol e encostados na cabeceira (a ponta de cima a 2 cm da cabeça do colchão), com o lado da cabeceira 4° mais alto. Para um corpo só, a 23.12 escolhe um dos dois lados (x = −0,335 ou +0,335) e deita a cabeça no topo dele; o corpo fica ao longo do −z → +z, com os pés para o pé da cama.
- **A roupa de cama** é fina e fica a poucos milímetros do colchão: o lençol a 3 mm do tampo; a colcha (cabana) cobre do pé até 55 cm da cabeceira e cai pelos lados até pousar nas laterais (a barra a 0,385 m); o cobertor e a manta têm ~4 cm de altura e ficam a 3 a 50 cm do pé. Um corpo deitado fica por cima de tudo isso (o tampo + ~1 a 5 cm).
- **Escala de gente (Pronto para VR):** colchão de casal de verdade (1,40 × 1,90 m), o tampo à altura de sentar (0,45 a 0,55 m: o joelho de quem tem 1,75 m fica a ~0,5 m), cabeceira a ~1 m.

### O que fica com a Godot (23.12)
- **Colisões:** nenhuma no modelo. Uma caixa simples do pé à cabeceira, até o tampo do colchão, basta para andar em volta (e o raio de "olhar a cama").
- **Onde a cama mora** em cada disposição da casa (sem tapar a janela nem o caminho da porta) e os tons de cada peça, nos `*_decor.gd`.
- Ao reimportar uma versão nova, confira o `check_home_models`: a AABB, o orçamento (300 KiB), o colchão (1,40 × 1,90 m e o tampo), a roupa de cama por cima dele, o topo dos travesseiros e a cabeceira no −z.
