# Roadmap do Game Hub

Este arquivo é a **fonte única** do roadmap: para onde o projeto vai e em que ordem. Como usar o que já está pronto fica no [README](../README.md). Cada fase ganha um plano em [`plans/`](plans/README.md) antes de começar, e o plano é o registro detalhado dela. Esta versão saiu da [revisão de 2026-11-02](revisao-roadmap-2026-11-02.md).

## Visão

O Game Hub é **um lugar feito com os seus jogos, onde os seus amigos aparecem**: um launcher em forma de mundo, inspirado no PlayStation Home.

- **A casa é o seu espaço:** a biblioteca, os amigos, as estatísticas e o seu avatar.
- **A cidade é a sua biblioteca:** cada jogo é uma porta, os bairros vêm das categorias, e o que você joga molda o lugar.
- **Os amigos estão lá:** hoje como hologramas; depois, num encontro de verdade dentro do hub.

O hub já é rápido e funciona bem. O que falta é o **"uau"**: encantar nos primeiros 5 minutos, de quem entra pela primeira vez a quem volta todo dia.

**A referência do corpo e do avatar** é o trailer "Welcome Home!" do PlayStation Home (2009). Ele abre com gente de verdade andando e cada pessoa vira o seu avatar, andando do mesmo jeito. O registro está em [referencia-ps-home](design/referencia-ps-home-2026-12-19.md).

```
Steam  →  dados do jogo  →  perfil do mundo  →  gerador  →  Godot  →  Game Hub
(biblioteca,  (tags, horas,     (bioma, clima,      (cidade,
 amigos)       capas)            arquitetura, som)   biomas)
```

### O caminho do produto

| Etapa | Para quem | Chega quando |
|---|---|---|
| 1 | Para mim | você abre o hub para jogar no dia a dia, no lugar da Steam |
| 2 | Para mim e os amigos | 2 ou 3 amigos instalam e usam (fase [Mostrar para amigos](#2-mostrar-para-amigos)) |
| 3 | Público | um PoC publicado em subreddits específicos. Antes: custos, questões legais e monetização ([Horizonte](#horizonte-sem-compromisso)) |

### A régua das ideias novas

Uma ideia nova só entra na fila se responder "sim" a pelo menos uma destas perguntas (decisão de 2026-12-24):
- ela dá um motivo para voltar amanhã?
- ela fica melhor com mais alguém dentro?
- ela aparece num vídeo de 30 segundos?

### A régua da vila

A vila do RPG (Fase 26) é a régua de qualidade do mundo (decisão de 2026-12-27). Todo [lugar](GLOSSARIO.md#a-cidade) novo segue estas oito regras:
1. Um caminho estreito em curva, que esconde o próximo trecho.
2. Um marco alto no fim, visto de longe.
3. Bordas fechadas: nunca se vê o vazio.
4. Uma só família de materiais, com o chão contínuo.
5. Luz quente nas portas contra um ambiente mais frio, e nenhuma fachada escura demais à noite.
6. A porta conta o estado do jogo, e o lugar mostra a conta inteira, não só o que está instalado.
7. Nenhum letreiro flutuando.
8. Robozinhos que cuidam do lugar, cada um com um trabalho dali.

A neve não é regra: cada lugar tem o seu clima.

### Pronto para chamar as pessoas

As pessoas de verdade ficam por último (decisão de 2026-12-27). É hora de chamá-las quando os quatro sinais forem verdade:
1. Nada da grade antiga sobrou: o centro e os cinco lugares passam na régua da vila.
2. Durante duas semanas, você abriu jogos pelo hub em pelo menos 4 de cada 7 dias.
3. Existe um vídeo de 60 segundos, sem corte, que você publicaria.
4. O programa baixado do Release roda uma semana sem erro e dentro da meta de desempenho.

O segundo é o mais importante: se você não usa todo dia, ainda não é hora de convidar.

### Quando passar adiante

| De | Para | Passa quando |
|---|---|---|
| A Fase 25 (feita) | A vila do RPG (feita) | feito em 2026-12-27 |
| A vila do RPG (feita) | O mundo no nível da vila (Fases 27 a 32) | **em andamento:** a 27 está feita (2026-12-28) e a 28 está concluída na branch `fase-28-neon` (2027-01-02, aguardando revisão para merge na `main`). Os seus 4 de 7 dias abrindo jogos pela vila correm junto |
| **O mundo no nível da vila** | As pessoas de verdade | os quatro sinais de [Pronto para chamar as pessoas](#pronto-para-chamar-as-pessoas) |
| **As pessoas de verdade** (a visita pela internet) | [Horizonte](#horizonte-sem-compromisso) | duas pessoas, cada uma na sua casa, passam meia hora juntas e querem voltar |

### As versões da visão (storyboard V1–V6)

| Versão | O que é | Situação |
|---|---|---|
| **V1** Cidade e categorias | A biblioteca vira uma cidade com bairros | ✅ fases 1–6 |
| **V2** Mundo pessoal | Casa, avatar e amigos | ✅ fases 9 e 13 |
| **V3** Mundo dinâmico | O que você joga molda o lugar | 🟡 primeiro bioma na Fase 15; floresta, deserto, clima e bairros que crescem com as horas na Fase 19 ([biomas baratos](#3-biomas-baratos-poc--feita-na-fase-19), feita); a vila do RPG, com a conta inteira, na Fase 26 ([o mundo novo](#13-o-mundo-novo--feita-na-fase-26)); o [centro](#14-o-centro) concluído na branch `fase-28-neon` (Fase 28); a seguir, mais quatro lugares |
| **V4** Amigos | Encontrar e visitar os amigos | 🟡 [Visitar amigos](#4-visitar-amigos--feita-na-fase-21-na-mesma-rede) na mesma rede, com voz, feita na Fase 21; os [amigos vivos](#6-amigos-vivos), passeando pela vila e pela praça, na Fase 27. [Pela internet](#9-visitar-amigos-pela-internet) fica por último |
| **V5** Desktop | O hub como ambiente de desktop | ⏸️ mesa com três monitores na Fase 14 (só Linux); [parado](#parados) |
| **V6** Plataforma | Mundos criados pela comunidade, loja | ⏸️ [parado](#parados) |

### Pronto para VR

O hub deve dar a sensação de um jogo de VR, para que a passagem à VR de verdade seja tranquila (decisão de 2026-12-19). O alvo é um headset ligado ao PC, pelo OpenXR que a Godot já traz. Ainda não há headset, então a VR é uma regra, e não uma fase:
- **todo código novo segue o "Pronto para VR"** das [invariantes](INVARIANTES.md#pronto-para-vr): escala de gente real, a câmera é só do jogador, a interação vem do alcance da mão, a interface mora no mundo e o corpo vem de IK;
- **o que já existe e não serve na VR** está listado no item "VR de verdade" do [Horizonte](#horizonte-sem-compromisso). Não se refaz agora.

## Próximas fases

Nesta ordem, até alguém decidir mudar. **O número é dado quando a fase começa** (o próximo livre, a partir de 26), com o plano aprovado em `plans/fase-N.md`.

**A ordem de agora** (2026-12-27). A lista abaixo segue o número de cada item, e não a ordem:
1. o [item 6](#6-amigos-vivos), os amigos vivos: a [Fase 27](plans/fase-27.md), **feita em 2026-12-28**;
2. o [item 14](#14-o-centro), o centro: a [Fase 28](plans/fase-28.md), **concluída na branch `fase-28-neon` em 2027-01-02** (aguardando revisão para merge na `main`);
3. o [item 15](#15-galpões-e-telões), os galpões e telões: **é a próxima**, Fase 29;
4. o [item 16](#16-sobrados-coloridos), os sobrados coloridos: Fase 30;
5. o [item 17](#17-a-cidade-tomada-pela-mata), a cidade tomada pela mata: Fase 31;
6. o [item 18](#18-torres-de-vidro), as torres de vidro: Fase 32;
7. o [item 9](#9-visitar-amigos-pela-internet), as pessoas de verdade: só depois dos [quatro sinais](#pronto-para-chamar-as-pessoas).

**Os 10 bairros viram 5 lugares,** e o centro liga todos:

| Lugar | Junta | O marco | Fase |
|---|---|---|---|
| Vila | RPG | o castelo | 26, feita |
| Galpões e telões | Ação e Esportes | uma arena iluminada | 29 |
| Sobrados coloridos | Casual, Cartas e Outros | a roda-gigante | 30 |
| Cidade tomada pela mata | Aventura e Sobrevivência | uma torre em ruínas | 31 |
| Torres de vidro | Estratégia e Simulação | a torre mais alta | 32 |

O retrato de partida (as fotos dos 10 bairros, da praça e da casa), os números da biblioteca e os desenhos de conceito ficam fora do repositório, em `game-hub-referencias/proximas-fases-2026-12-27/`.

Os planos e as revisões antigas citam outros números: a "Fase 16" deles é a fase 3 abaixo (biomas), a "Fase 17" é a 4 (amigos) e a "Fase 18" está em [Parados](#parados).

### 1. O momento uau — feita na Fase 17
**Objetivo:** o hub encanta. É onde mora a frustração de hoje:
- a casa está vazia e pouco aconchegante, e a vista da janela está péssima;
- a trilha não tem conteúdo, e o mirante está feio;
- a luz apaga a praça e o mirante à noite e deixa o dia sem contraste (revisão de design, C1 e C2).

**Como:**
- **Primeira subetapa:** você escolhe de 3 a 5 referências do que é "uau" (imagens que ficam fora do repositório).
- Uma amostra é aprovada antes de construir o resto (skill `create-game-assets`).
- Primeiro a luz e o que já existe; modelos novos só se a amostra pedir. Assets só CC0, com permissão antes de baixar.

**Pronto quando:** a casa, a janela, a trilha e o mirante passam na sua comparação de antes e depois, nas capturas e no jogo.

**Andamento:** é a [Fase 17](plans/fase-17.md): **feita e na `main`** (PR #3, 2026-11-10). As capturas de antes e depois e a folha da fase estão em `C:\Projetos\game-hub-referencias\uau\`. Medida no desktop (200 jogos, Alta): 144,8 FPS na caminhada, p99 13 ms. O tranco de ~87 ms na abertura foi aceito (é compilação de shader, uma vez por abertura).

### 2. Mostrar para amigos
**Objetivo:** a etapa 2 do produto. Um build que 2 ou 3 amigos instalam e usam.

**Entregas** (o plano decide os detalhes):
- o export para o Windows;
- o primeiro uso sem editar arquivo à mão;
- o que fazer sem a chave da Steam Web API;
- um jeito simples de ouvir o que eles acharam.

**Pronto quando:** um amigo instala sozinho, abre um jogo pelo hub e conta o que achou.

**Andamento:** é a [Fase 18](plans/fase-18.md), em andamento desde 2026-11-10. **Falta só o retorno dos amigos:** a fase fecha quando o primeiro resumo entrar no plano.

As subetapas 18.0 a 18.6 estão feitas: versão 0.18.0, executável do Windows, primeira abertura guiada, amigos opcionais sem cobrança, botão "Contar o que achei" e zip com LEIA-ME e licenças. O `tools/empacotar_windows.sh` gera e confere o pacote, recusando dados pessoais e sobras de desenvolvimento, inclusive dentro do pck. O [README](../README.md) foi reorganizado em 2026-11-11 para apresentar o mundo e orientar quem vai experimentar. O [Release 0.18.0](https://github.com/guitavaress/game-hub/releases/tag/v0.18.0) foi publicado em 2026-11-12 (PR #4 na `main`, tag `v0.18.0`).

### 3. Biomas baratos (PoC) — feita na Fase 19
**Objetivo:** provar o coração da V3 ("o que você joga molda o lugar") sem o custo da montanha.

**Entregas:**
- 2 biomas só com chão, enfeites e clima, sem terreno: a floresta (Aventura) e o deserto (Sobrevivência);
- o bairro (e o marco dele) cresce com as horas jogadas;
- as sobras da Fase 15: a encosta com pinheiros e rochas, o canto côncavo da divisa neve/asfalto e o destaque da torre de dia;
- pedidos do dono no planejamento (2026-11-12): **todas as árvores como modelos do Blender** (inclusive as da janela da cabana) e **o céu vivo**: o dia em gradiente (nascer do sol, manhã, tarde, pôr do sol, noite), o clima dinâmico e a chuva refeita.

**Pronto quando:** um bioma novo é um perfil novo, e dá para ver um bairro maior que outro pelas horas jogadas.

**Andamento:** é a [Fase 19](plans/fase-19.md), aprovada em 2026-11-12, **feita e na `main`** (PR #5, 2026-11-16), com o Release 0.19.0 publicado no mesmo dia.

As árvores e o céu (19.1 a 19.6): o código aceita mais de um bioma. Todas as árvores do hub são modelos do Blender, com a foto do mesmo modelo de longe; o dono aprovou o pinheiro por script em 2026-11-13. O dia passa por nascer do sol, manhã, tarde, pôr do sol e noite, sem pulo. A chuva nova, em camadas, foi aprovada pelo dono em 2026-11-14. O tempo muda sozinho na cidade toda, com a opção "Clima" no menu. A revisão de risco da 19.6 foi feita e corrigida.

A janela da casa (19.6.1, pedida pelo dono ao testar a casa): ela mostra a chuva no vidro, e a vista não deforma mais ao andar pela sala, porque a lente da foto ficou mais larga.

Os biomas (19.7 e 19.8): a Aventura virou floresta, com grama, árvores de mata feitas no Blender, rochas com musgo, pássaros e folhas na chuva. A Sobrevivência virou deserto, com areia, rochas com areia por cima, vento, poeira no lugar da chuva e névoa quente, sem árvores. Nos dois, as portas são arcos no lugar dos prédios: o dono escolheu entre arcos e prédios pelas capturas da floresta, e a escolha vale para o deserto.

As horas jogadas (19.9 e 19.10): o bairro que você mais joga ocupa mais terreno, e o marco cresce 15% de altura por nível. A 19.9 foi adiantada, e a revisão de risco achou dois problemas graves, corrigidos em 2026-11-14: com horas, a cidade e a montanha não mudam de tamanho, e o bairro cresce só nas vagas que já existiam.

A montanha do RPG (19.12): pinheiros e rochas na encosta, fora da trilha, do mirante e da vista da luneta. Custa cerca de 20% dos FPS na montanha, aceito pelo dono.

O fechamento (19.13, 2026-11-15): bateria completa ok. No desktop (Alta, 200 jogos), a caminhada não caiu em relação ao começo da fase: 132 FPS antes, 136 agora, medidos na mesma hora. A chuva forte custa cerca de 1%.

### 4. Visitar amigos — feita na Fase 21 (na mesma rede)
**Objetivo:** o encontro com os amigos acontece **dentro do hub**: avatar próprio, espelho, voz, sala de encontro e uma rede simples. Substitui a "visita sem servidor" de antes.

**Adiada em 2026-11-12** (era a fase 3, "Visitar amigos (V-Sekai)"). O dono conferiu o V-Sekai e achou o projeto parado. Os números do GitHub nesse dia:
- o jogo ([v-sekai-game](https://github.com/V-Sekai/v-sekai-game)): 253 commits em 2024, 82 em 2025 (o último de código em junho de 2025) e 8 em 2026, todos de robô;
- o servidor (uro): o último commit é de junho de 2025;
- seguem vivos: o godot-vrm (do V-Sekai, atualizado para a Godot 4.7 em julho de 2026) e, fora dele, o netfox e o TwoVoIP.

**Quando voltar, a primeira subetapa é um estudo curto**, que atualiza o [estudo de 15/10](design/exploracao-open-source-2026-10-15.md) e responde:
- que funções queremos;
- para cada peça candidata: a licença, **se o projeto está vivo** (commits de código, não de robô), se roda na Godot 4.7.2 oficial e se precisa de servidor;
- qual é o menor encontro que dá para testar.

O V-Sekai entra como leitura de ideias (o código é MIT e continua aberto), e não como base. O **REA** (engenharia reversa) só no que existir apenas compilado; as regras estão no [AGENTS.md](../AGENTS.md#modelos-e-esforço).

**Pronto quando:** o plano da fase sai do estudo, com o menor encontro definido.

**Andamento:** é a [Fase 21](plans/fase-21.md), aprovada em 2026-11-16 (o dono retomou a fase depois da Fase 20) e **feita em 2026-11-29**. Está na `main` (PR #9, 2026-12-14, junto com a Fase Ambiente), com o [Release 0.21.0](https://github.com/guitavaress/game-hub/releases/tag/v0.21.0). O dono testou sozinho, com duas janelas, e funcionou.

O [estudo](design/estudo-visitar-amigos-2026-11-16.md) (21.1) definiu o menor encontro: dois avatares na casa de quem convida, na mesma rede, sem peça de fora. Depois viria a voz por proximidade, e por último o caminho da internet. O plano das subetapas foi aprovado em 2026-11-17 (21.2).

O encontro (21.3 a 21.6): o contrato, o avatar remoto, a casa que recebe visita e a aba "Encontro". A revisão de risco não achou nada grave, e as correções saíram na 21.3.1.

A voz (21.7, 21.8 e 21.8.1): a voz do amigo sai do avatar dele, com o microfone fechado por padrão. A revisão de risco achou 2 graves, corrigidos.

A medida no desktop (Alta): a casa com 3 visitas andando e falando fica ~2% acima da casa vazia (meta: 3%). O caminho da internet (21.9) virou o [item 9](#9-visitar-amigos-pela-internet), para quando houver amigos para testar.

### 5. A janela de verdade — feita na Fase 23
**Feita: a [Fase 23](plans/fase-23.md)** (2026-12-22, PR #14, [Release 0.23.0](https://github.com/guitavaress/game-hub/releases/tag/v0.23.0)), com o plano aprovado em 2026-12-19 (escolha do dono durante a Fase 22): a casa no mesmo ambiente da cidade, pelo vidro transparente. Ela resolve também a passagem de dentro para fora: com a casa fora da cidade, a exposição automática da Fase 22 não mostra o "olho se acostumando" ao sair de casa.

**Objetivo:** a janela da casa deixa de ser uma foto da cidade e passa a mostrar a cidade ao vivo: a chuva caindo, o céu mudando, as luzes acendendo, com a profundidade certa quando você anda pela sala.

**Pedida pelo dono em 2026-11-14**, depois de notar na Fase 19 que a foto não mostra a chuva e deforma ao andar. A Fase 19 melhora a foto (chuva desenhada no vidro e lente mais larga, subetapa 19.6.1); esta fase troca a foto.

**A primeira subetapa é uma medida no desktop**, que compara dois caminhos:
- a vista ao vivo em baixa taxa (a janela redesenha a cidade algumas vezes por segundo, em resolução menor);
- o vidro transparente olhando a cidade real (a casa num lugar de verdade da cidade, e a cidade desenhada enquanto você está em casa). **É o caminho preferido do dono** (2026-11-14): a casa ou a cabana vira parte da cidade, entra-se pela porta andando, sem a tela escurecer, e a cidade não é desenhada duas vezes.

O que o vidro transparente tem de resolver, e o teste da primeira subetapa já mostra:
- a luz de dentro: hoje a câmera troca para o ambiente da casa ao entrar; com o vidro, a sala usa o céu, a névoa e a exposição da cidade, e o visual da casa à noite é refeito só com luzes;
- o custo de desenhar a cidade o tempo todo de dentro de casa;
- onde a casa fica, para a janela ter vista (andar alto ou ponto elevado), e o prédio por fora, que muda com o tema (a cabana talvez na beira da trilha);
- a chuva, a névoa e o som da rua não entram na sala.

A foto continua como reserva na qualidade Leve e enquanto a cidade monta.

**Pronto quando:** de dentro de casa, na Alta, dá para ver a chuva cair lá fora e a vista não deforma ao andar, sem a casa perder a meta de desempenho do desktop.

**Andamento:** é a [Fase 23](plans/fase-23.md), com o [spec](plans/fase-23-spec.md). O plano saiu do grilling com o dono (2026-12-19) e mudou três coisas deste item:
- **A comparação sai:** no lugar dela, a primeira subetapa é um protótipo descartável no lugar real, que mede o custo e mostra a aparência. Ele é um portão: o resto anda depois do "segue" do dono.
- **O tema decide o endereço:** o loft mora no alto de uma torre na praça, com elevador e sem tela preta; a cabana mora no pé da trilha do RPG, na neve, ou na torre, se não houver montanha. A casa muda de lugar com você dentro.
- **A neve no vidro entra:** a [ideia](ideias/neve-no-vidro-da-cabana.md) vira a subetapa 23.9.

- **A cama (2026-12-21, pedido do dono):** deitar na cama da casa e deixar os olhos fecharem fecha o hub.
- **Todas as subetapas feitas (2026-12-22):** o loft na torre, a cabana no pé da trilha, o vidro de verdade na Alta e na Média, a chuva que para no telhado, a neve no vidro da cabana, a cama e o som de porta de madeira. A bateria completa e a matriz passam. Na Alta, a rua custa ~1% a mais (9% com a cabana), e a casa roda a ~330–390 FPS, contra ~640–715 antes, porque agora desenha a cidade ao vivo. O dono aprovou a rodada final de folhas, sem ajuste.
- **O protótipo passou (2026-12-20):** com o vidro, a casa roda a ~200–220 FPS na Alta (hoje ~255), graças às tampas de oclusão ligadas só em casa; a rua não muda. A casa fica a 30 m, com as placas dos bairros escondidas da câmera em casa; o sol falso da sala fica, guiado pelo de verdade; o espelho vê o retrato no lugar do vidro.

As palavras (casa, prédio da casa, endereço, retrato e vidro) estão no [glossário](GLOSSARIO.md).

### 6. Amigos vivos
**Feita (2026-12-28):** é a [Fase 27](plans/fase-27.md), na `main` (PR #23), com o [Release 0.27.0](https://github.com/guitavaress/game-hub/releases/tag/v0.27.0). As decisões do plano valem mais do que a lista abaixo.

**Falta só o que é do dono:** uma noite jogando com amigos de verdade online.

**Objetivo:** o mundo deixa de estar vazio: os amigos da Steam passeiam pela vila e pela praça, e o que se lê neles é sempre verdade.

**O que você vai ver:**
- **amigos passeando:** eles andam pelo caminho da vila, sentam, param para olhar o castelo, conversam em dupla com gestos e acenam quando você chega perto;
- **o que acontece na Steam acontece no mundo:** o amigo aparece aos poucos quando fica online, vai até a porta quando abre um jogo e some do mesmo jeito quando sai;
- **o rastro:** ao lado da porta de um jogo, os retratos dos amigos que jogaram ali nas últimas duas semanas, mesmo com eles offline;
- **a ficha do amigo:** apertar E abre a foto, o status, o jogo e o que ele jogou há pouco, com "Conversar na Steam", "Ir até a porta do jogo" e "Esconder este amigo";
- **robozinhos soltos:** eles varrem a neve e cuidam das lanternas da vila quando não há nada baixando.

**Decidido pelo dono em 2026-12-27:**
- **a verdade e o passeio:** a plaquinha só diz a verdade, e o corpo só passeia. O hub nunca inventa fala, opinião nem jogo;
- **sem hologramas:** o corpo é sólido, com sombra, na cidade toda. O status fica só na plaquinha (na entrevista da fase, trocou o "continuam hologramas");
- **onde cada um passeia:** no lugar do jogo que mais jogou nas últimas duas semanas. Até os outros lugares ficarem prontos, quem jogou qualquer RPG vai para a vila, e o resto fica na praça;
- **o que não fazem:** seguir você, entrar na casa do jogo ou visitar a sua casa;
- **na praça de hoje, só uns poucos pontos** em volta do obelisco, porque ela é refeita na fase seguinte.

**O que a fase tem de resolver (o plano decide):**
- **quem escolhe aonde ir:** uma peça genérica em `components/`. O lugar só publica os seus caminhos e pontos de parada, como dado; os lugares novos já nascem com os deles;
- **não atravessar nada:** casa, porta, carroça, você, nem um ao outro;
- **sentar em banco:** com a pose da cama, que o hub já tem (provado);
- **achar o amigo:** o mapa (M) e a busca mostram onde ele está andando;
- **os dados:** o que a Steam deixa ler, os limites e a privacidade estão no [estudo](design/estudo-dados-dos-amigos-2026-12-27.md). Nada vai para o disco;
- **o custo:** quantos corpos andam perto e quantos ficam simples de longe.

O [estudo de 2026-11-15](design/estudo-amigos-andando-2026-11-15.md) foi escrito para as calçadas da grade. Dele valem a rede de pontos e a peça genérica; a parte das ruas ficou para trás.

**Pronto quando:** com amigos online, você os vê andar, sentar e conversar na vila sem atravessar nada; um amigo que abre um jogo anda até a porta dele; a ficha abre a conversa na Steam; com todos offline, ainda há rastros e robozinhos; e a vila continua em 120 FPS ou mais, no desktop, na Alta. A lista inteira está no [plano](plans/fase-27.md#pronto-quando).

### 7. Instalar jogos pelo hub
**No RPG, feita (2026-12-27),** com a [Fase 26](plans/fase-26.md). Nos outros, entra junto com cada lugar refeito (itens 15 a 18), e não tem fase própria.

**Objetivo:** a cidade conta a conta inteira, e não só o disco. O jogo que você tem, mas não instalou, já tem a casa dele de pé, com a luz da porta apagada, e dá para mandar instalar de dentro do hub.

**Decidido pelo dono em 2026-12-24** (vale mais do que a lista de baixo, que é a do pedido original):
- **quantas casas:** até 24 por bairro, primeiro os jogos instalados e depois os mais jogados. Na conta do dono, isso cobre cerca de 96% das horas. O resto fica no prédio gigante do bairro, numa estante como a da casa;
- **a porta:** luz acesa é jogo pronto; luz apagada é jogo seu fora do disco. Segurar E na porta apagada pede a instalação à Steam. As janelas ficam sempre acesas, para o bairro não parecer morto;
- **o download:** uma [equipe da luz](GLOSSARIO.md#a-cidade), de robozinhos pequenos e fofos, instala a luz na casa. A porcentagem aparece ao vivo, e aos 100% a luz acende e a porta abre o jogo. Não há obra nem andaime;
- **a luz é a do bairro:** lampião na vila, néon na cidade, tocha na mata. É dado do perfil do bairro.

**Respondido na entrevista da [Fase 26](plans/fase-26.md) (2026-12-26):** o jogo do prédio gigante fica com a casa do apagado menos jogado; na pausa a equipe cochila, e no cancelamento guarda tudo e sai. A janela da casa apagada fica em brasa, mais fraca que a da acesa.

**Pedida pelo dono em 2026-11-15** (a ideia é de 2026-11-02: [instalar-jogos-pelo-hub](ideias/instalar-jogos-pelo-hub.md)). O crescimento **já existe**: a cidade é montada a partir da biblioteca, e os testes com a biblioteca falsa de 200 jogos mostram os bairros maiores e com mais quarteirões. Com poucos jogos instalados, o que é o seu caso, a cidade real fica pequena; esta fase deixa você enchê-la por dentro.

O que a fase tem de resolver (o plano decide):
- **de onde vem a lista dos jogos não instalados:** o [estudo](design/estudo-instalar-jogos-2026-11-15.md) mostrou que dá para tirar dos arquivos locais da Steam, **sem chave** (`appcache/packageinfo.vdf` e `appinfo.vdf`), mas o formato é interno da Steam e já mudou uma vez (dezembro de 2026; a correção está no estudo); a Steam Web API (`GetOwnedGames`, com a chave que o hub já usa para os amigos) fica como segunda fonte;
- **como instalar:** o hub pede à Steam (`steam://install/<id>`), e a Steam mostra a própria janela de instalação. O hub não baixa nada sozinho. Só `autoload/platform/` fala com a Steam;
- **como o jogo não instalado aparece:** a porta apagada tem de se ler de longe, de dia e de noite, sem confundir com um jogo pronto;
- **a porcentagem ao vivo:** ela vem do `appmanifest` do jogo (observado em 2026-12-26: a Steam só o grava no começo, nas pausas e no fim; no meio, a conta usa a velocidade do log dela). A luz e a equipe são peças genéricas do portal (regra 3): valem para casa, prédio e o que vier. Isso troca o pedido de 2026-11-15, em que o prédio subia do terreno vazio;
- **a luz acender na hora:** quando a instalação acaba, a porta passa a abrir o jogo sem reabrir o hub. Hoje a cidade é montada uma vez, ao abrir;
- **a planta não pode pular:** as casas já estão de pé, então instalar não muda o tamanho do bairro. Falta garantir que um jogo não troque de casa quando a ordem dos mais jogados mudar;
- **o custo:** uma biblioteca de centenas de jogos não pode derrubar a medida do desktop (os 200 falsos são a referência).

Estudo de partida, com a menor versão testável ("um terreno que instala") e o corte em duas trilhas: [estudo-instalar-jogos](design/estudo-instalar-jogos-2026-11-15.md). A decisão que mais pesava, quantos lugares, está tomada: 24 por bairro.

**Pronto quando:** você para numa porta apagada, manda instalar, vê a equipe trabalhar junto com a porcentagem do download e, ao terminar, a luz acende e a porta abre o jogo.

### 8. Primeira e terceira pessoa — feita na Fase 20
**Objetivo:** uma tecla (e um botão do controle) alterna entre a primeira e a terceira pessoa. Na terceira, a câmera fica atrás do seu avatar e você o vê andar pela cidade. Na primeira, **ao olhar para baixo você vê o próprio corpo** (tronco, braços, pernas e pés), andando junto.

**Pedida pelo dono em 2026-11-15.** Hoje o hub é só primeira pessoa e o jogador não tem corpo no mundo: o avatar (`AvatarBody`, com as cores e as peças que você escolhe na casa) aparece só no espelho e nos hologramas dos amigos. Ele já tem as animações de parado e de andar.

O que a fase tem de resolver (o plano decide):
- **o corpo em primeira pessoa:** o avatar preso ao jogador, **sem a cabeça** na visão de quem olha (senão a câmera fica dentro dela), com os pés no lugar certo e o passo casado com a velocidade, para não parecer que desliza;
- **a câmera em terceira pessoa:** atrás e acima do ombro, girando com o mouse e o controle, **sem atravessar parede** (ela se aproxima quando bate em prédio, árvore ou no teto da casa) e com a mesma suavidade da câmera de hoje (`player/camera_feel.gd`);
- **o que depende de para onde você olha:** a mira do "E para interagir", olhar para a porta de um jogo, a luneta do mirante, sentar na mesa e os monitores. Tudo isso tem de funcionar nas duas visões (ou voltar sozinho à primeira onde só ela faz sentido, como na mesa);
- **dentro de casa:** a sala é pequena para uma câmera atrás do corpo, e o espelho passa a ter o seu corpo de verdade na frente dele;
- **a sombra e o reflexo:** o corpo faz sombra no chão nas duas visões;
- **a escolha fica guardada** (`config.cfg`) e aparece no menu e nas dicas de tecla;
- **serve aos amigos:** o corpo que anda aqui é a mesma peça dos [amigos vivos](#6-amigos-vivos) e do "V4 ao vivo"; vale fazer o andar uma vez só, em `components/avatar/`.

**Pronto quando:** você aperta a tecla e passa a ver o seu avatar por trás, anda pela cidade e pela casa sem a câmera entrar em parede, volta à primeira pessoa, olha para baixo e vê o seu corpo andando; abrir um jogo, o mapa e a busca funcionam igual nas duas.

**Andamento:** é a [Fase 20](plans/fase-20.md), aprovada em 2026-11-16. O dono escolheu este item para vir antes dos itens 4 a 7. A ordem: o corpo aprende a andar sem deslizar → a tecla e a opção no menu → o corpo em primeira pessoa → a câmera em terceira pessoa → o que depende da visão → medida e fechamento. **A fase está feita e na `main`** (PR #7, 2026-11-16), com o [Release 0.20.0](https://github.com/guitavaress/game-hub/releases/tag/v0.20.0) publicado no mesmo dia; a terceira pessoa ficou no jeito "Ombro" (o avatar sempre de costas).

### 9. Visitar amigos pela internet
**Fica por último** (escolha do dono em 2026-12-27, no lugar da ordem de 2026-12-24): vem depois dos cinco lugares e dos [quatro sinais](#pronto-para-chamar-as-pessoas). Antes dela, sem código novo, a [primeira visita fora de casa](design/roteiro-visita-fora-de-casa-2026-12-24.md).

**Objetivo:** o encontro da Fase 21 deixa de depender da mesma rede: um amigo em outra casa entra na sua pelo hub, sem configurar roteador.

**Saiu da Fase 21 em 2026-11-29** (era a 21.9, um portão de decisão). O dono não tem, por enquanto, amigos para testar, e a fase fechou com o encontro na mesma rede. O encontro já foi feito com o transporte atrás de um ponto único (`MeetingTransport`), então a internet entra como outro transporte, sem mexer na casa, nos avatares nem na voz.

O que a fase tem de resolver (o plano decide):
- **o caminho:** a proposta da coordenadora é começar por um spike com o app de teste da Valve (480) pelo GodotSteam, que não custa nada, para ver o convite pela lista de amigos da Steam. As outras saídas (um app ID próprio na Steam, a Epic, um servidor nosso) estão no [estudo](design/estudo-visitar-amigos-2026-11-16.md), com o custo de cada uma;
- **a voz pela internet:** perde mais pacotes que a rede de casa; o TwoVoIP 6.6.2 não liga a correção de perda do Opus (FEC) no codificador;
- **as defesas:** o que hoje se confia à rede de casa (o código de 4 dígitos) passa a valer contra qualquer um na internet.

**Pronto quando:** você convida um amigo em outra casa pela lista de amigos e ele entra na sua sala, vendo e ouvindo como na mesma rede.

### 10. Luz de cinema — feita na Fase 22
**Objetivo:** na Alta e na Média, a cidade ganha luz de filme, só com o que a Godot comum já tem:
- glow que se alarga com a noite (halo nos néons e postes, a partir do pôr do sol);
- exposição automática (o "olho se acostumando");
- um LUT de cor;
- vinheta, grão e franja leves, desligáveis em Vídeo.

A Leve fica igual, e a casa mantém a luz dela.

**De onde veio:** a ideia [luz de cinema](ideias/luz-de-cinema.md) (2026-12-15). Um mock testou cerca de 15 efeitos, e o dono escolheu o "combo2", que custou +0,17 ms de GPU no desktop.

**Pronto quando:** as capturas das 13h, 17h30 e 22h, nos dois céus, ficam iguais ou melhores que as do mock, e você aprova a rodada final de folhas.

**Feita:** a [Fase 22](plans/fase-22.md), aprovada e fechada em 2026-12-19, sem ajuste depois da rodada final de folhas. Ela custou cerca de 2% de FPS médio na Alta, no desktop, com o quadro p99 igual. Entrou na `main` pelo PR #11, com o [Release 0.22.0](https://github.com/guitavaress/game-hub/releases/tag/v0.22.0). Fica para a Fase 23: o "olho se acostumando" ao sair de casa.

### 11. O corpo com peso
**É a [Fase 24](plans/fase-24.md)**, com o [spec](plans/fase-24-spec.md). O plano saiu do grilling com o dono (2026-12-22), em duas rodadas.

**O que o plano mudou ou acertou neste item:**
- **Dois consertos entram antes,** a pedido do dono: o hub que fechava ao trocar a casa estando na praça e a janela que parecia dupla. Saíram no [Release 0.23.1](https://github.com/guitavaress/game-hub/releases/tag/v0.23.1) (2026-12-22).
- **As animações:** a versão grátis da Quaternius tem 43 + 43 clipes, e não 250 (o número é do pacote pago). O Mesh2Motion (CC0) completa o que falta, sem comprar nada.
- **Os vídeos** abrem uma janela da Godot: sem janela, a 4.7.2 cai ao gravar.
- **O portão** é um protótipo jogável em três pesos, e o resto anda depois do "segue" do dono.
- **As mãos** vão à maçaneta da casa e ao botão do elevador; nos portais dos jogos só se entra.
- **Os hologramas** ganham vida já: olham, acenam uma vez e variam a pose. Andar pela cidade continua no item 6.

**Feita (2026-12-23):** as 17 subetapas estão na `main` (PR #17), no [Release 0.24.0](https://github.com/guitavaress/game-hub/releases/tag/v0.24.0), com o seu sim aos vídeos do corpo e às fotos do fim de tarde. As três últimas são da luz: três defeitos (24.15), o fim de tarde com cor (24.16) e o dia que passa (24.17: a Hora em Ciclo e em Tarde). O próximo é o [item 12](#12-avatares-sem-limite).

**O que segue é o texto de antes do plano; onde os dois diferem, vale o plano.**

**Objetivo:** o seu corpo, o das visitas e o dos hologramas se movem como gente: com peso, sem deslizar e sem atravessar o chão. O balanço da câmera passa a vir do passo. É a tese da abertura do trailer do Home: o avatar anda como você.

**Pedida pelo dono em 2026-12-19**, com o trailer como referência ([registro](design/referencia-ps-home-2026-12-19.md)). Hoje o corpo tem 4 animações (parado, andar, correr e pular), e o balanço da câmera é uma onda (`player/camera_feel.gd`).

O que a fase tem de resolver (o plano decide):
- **as animações:** a Universal Animation Library 1 e 2 (Quaternius, CC0, mais de 250 animações num rig humanoide), passadas para o corpo de hoje na importação. Antes de baixar, o pedido de permissão com o nome, a origem, a versão e o tamanho;
- **o peso:** a aceleração e a freada com curva, o passo de saída e o de parada, o corpo que inclina na curva e gira parado com os pés, o pouso que afunda o corpo, correr e frear;
- **o IK nativo da Godot 4.6+, sem addon:** nos pés (`TwoBoneIK3D`), para pisar no degrau e não atravessar a rampa; nas mãos, para pegar a maçaneta; e na cabeça, que olha para onde você olha. É a mesma peça que a VR de corpo inteiro vai pedir. O *motion matching* (um addon MIT, versão 0.2, instável) fica só como leitura;
- **o balanço da câmera vem da cabeça:** na primeira pessoa, a câmera segue o osso da cabeça do avatar, estabilizada (o olho compensa, como no corpo real), no lugar da onda. A opção "Balanço da câmera" continua. Na VR, o balanço é sempre zero;
- **os gestos:** acenar, apontar e dançar (inclusive em grupo, como no trailer), num menu rápido. No encontro, o amigo vê o gesto; pela rede vai só o número do gesto, conferido;
- **uma peça só:** o corpo em `components/avatar/` anda igual para você, para as visitas e para os hologramas. Ele prepara o [item 6](#6-amigos-vivos);
- **o custo:** o IK de 4 visitas e dos hologramas da praça não pode derrubar a meta do desktop. O corpo longe pode desligar o IK.

**Pronto quando:** você aprova um vídeo curto de cada situação, comparado com a abertura do trailer, e a bateria confere que o pé não escorrega mais que poucos centímetros nem afunda no degrau. Os vídeos saem do Movie Maker da Godot (determinístico e sem janela): sair andando, parar, virar parado, subir e descer escada, rampa, correr e frear, olhar em volta, abrir a porta e um gesto.

### 12. Avatares sem limite
**Feita (2026-12-25):** está na `main` (PR #19), nos Releases [0.25.0](https://github.com/guitavaress/game-hub/releases/tag/v0.25.0) e [0.25.1](https://github.com/guitavaress/game-hub/releases/tag/v0.25.1) (a câmera nos olhos do avatar e o espelho nítido). É a [Fase 25](plans/fase-25.md), com o [spec](plans/fase-25-spec.md) e o [estudo](design/estudo-avatares-2026-12-23.md). As decisões do plano valem mais do que a lista abaixo, que é a do pedido original. O que mudou: a galeria de personagens vem primeiro, só entra CC0, o godot-vrm saiu (a Godot já abre o VRM), e o corpo padrão não vira VRM.

**Vem depois do [item 11](#11-o-corpo-com-peso)** (escolha do dono em 2026-12-19).

**Objetivo:** uma personalização no nível do VRChat, por dois caminhos: um editor grande dentro do hub (corpo, rosto, cabelo, roupas e acessórios) e a porta aberta para trazer o seu próprio avatar. A fase aprofunda a V2 (o mundo pessoal).

**Pedida pelo dono em 2026-12-19** ([registro](design/referencia-ps-home-2026-12-19.md)). Hoje o avatar é um corpo só, com as cores de cinco partes.

O que a fase tem de resolver (o plano decide):
- **o esqueleto:** a [Fase 24](plans/fase-24.md) já deixa o corpo com os nomes de osso do padrão VRM, e o jeito de andar por avatar (relaxado, formal, feliz) ficou para este item;
- **o formato:** o **VRM**, o padrão aberto dos avatares. Ele traz o cabelo e a roupa com física, as expressões e o modo de primeira pessoa. O corpo padrão do hub também vira VRM. A peça candidata é o godot-vrm (MIT, atualizado para a Godot 4.7 em julho de 2026); antes, a fase conta os commits de código por ano;
- **o corpo padrão:** semi-realista, como as pessoas do trailer, feito com o MPFB/MakeHuman no Blender. O que ele exporta é CC0; o plugin é GPL e fica só na máquina de quem desenvolve. **A primeira subetapa é uma amostra que você aprova**, antes de construir o resto;
- **o editor:** os controles de corpo e de rosto e o armário. O provador vira a grade de roupas do "create" do trailer. O avatar continua sendo uma receita (`AvatarSpec`), e não um arquivo 3D;
- **importar o seu VRM:** de um arquivo do seu computador (o VRoid Studio e vários sites exportam VRM). Ele aparece só para você e no seu espelho, e o amigo vê o seu avatar do editor;
- **os limites do importado:** um teto de tamanho, polígonos, ossos e materiais, como a nota de desempenho do VRChat (acima do teto, o hub avisa e recusa), e a licença lida dos metadados do arquivo e mostrada;
- **o que vai pela rede:** só a receita, campo a campo, como as cores hoje. O VRM pela rede está no [Horizonte](#horizonte-sem-compromisso);
- **o custo:** a casa com 4 visitas de corpo semi-realista fica dentro da meta do desktop.

**Pronto quando:** você monta no editor um avatar bem diferente do padrão e o amigo o vê igual no encontro; e você importa um VRM do VRoid e anda com ele na primeira e na terceira pessoa, com o cabelo balançando.

### 13. O mundo novo — feita na Fase 26
**O piloto está feito (2026-12-27):** a vila do RPG está na `main` (PR #22), no [Release 0.26.0](https://github.com/guitavaress/game-hub/releases/tag/v0.26.0). É a [Fase 26](plans/fase-26.md), com o [spec](plans/fase-26-spec.md). As decisões do plano valem mais do que a lista abaixo. Os outros lugares são os itens 14 a 18.

**Veio logo depois do [item 12](#12-avatares-sem-limite)** (escolha do dono em 2026-12-23). A vila do RPG levou junto a menor versão do [item 7](#7-instalar-jogos-pelo-hub) (2026-12-24).

**Objetivo:** cada bairro com a sua arquitetura, e os biomas como lugares de verdade, sem a grade de ruas e sem os arcos. A vila do RPG na neve é o piloto, e a cidade vem depois.

**Pedida pelo dono em 2026-12-23,** depois de um mock de antes e depois. As decisões dele, as medidas do mock e as dúvidas estão na [ideia](ideias/mundo-novo.md). A fase reabre a decisão dos arcos (Fases 15, 16 e 19) e troca os canteiros de obra pela porta apagada e pela equipe da luz.

**A vila prova a conta inteira:** até 24 casas de jogos, com a porta acesa ou apagada, e o prédio gigante no fim do caminho com os outros RPGs da conta numa estante.

**Pronto quando:** a medida no desktop fica dentro da meta, existe um vídeo de 30 segundos da vila, e você abre jogos por ela em 4 de 7 dias. Sem um amigo disponível antes disso, o vídeo é o convite.

**Falta só o que é do dono:** uma noite jogando pela vila e, depois, jogos abertos por ela em 4 de 7 dias.

### 14. O centro — concluída na Fase 28 (branch `fase-28-neon`)
**Concluída na branch `fase-28-neon` em 2027-01-02** (aguardando revisão do dono para merge na `main` e Release 0.28.0). É a [Fase 28](plans/fase-28.md), com o [spec](plans/fase-28-spec.md). Todas as 15 subetapas foram entregues e validadas: centro de pedra e tijolo com fonte baixa, cinco pontas em estrela com arcos temáticos, campo/colinas/mata no lugar do vazio, torre do relógio permanente (loft ou cabana), metrô de pedra e luz quente nos bairros antigos, 12 amigos em volta da fonte, pombos, cachorro Shiba Inu, dois robozinhos (folhas e milho), sons do centro e acabamento completo (toldos, mesas de café, floreiras, hera e proteção de chuva nas arcadas). Medida final em Alta 1440p (17 amigos, sem vsync): **170,6–256,2 FPS às 13h** e **147,7–237,9 FPS às 22h** nos 23 pontos (`MEDIDA_CENTRO 225,4 / 207,6 FPS`, `MEDIDA_VILA 180,8 / 152,2 FPS`, 0 quadros > 50 ms na montagem). Bateria completa (`184/184`), `--matriz` (22 testes × 8 combinações) e `provar_troca_de_casa.sh` verdes (`TUDO OK` / `PROVA OK`). Vídeo de 30 s em `C:\Projetos\game-hub-referencias\fase-28-neon\28.15\centro-30s.mp4`. **Falta só o que é do dono:** o teste manual (incluindo ouvir os 6 `.wav` em `...\fase-28\28.12\ouvir\`), uma noite jogando a partir do centro e autorizar o merge na `main`.

**Plano original (2026-12-29):** o tamanho é grande: muda a planta do mundo. Depende do [item 6](#6-amigos-vivos), que diz do que os amigos precisam para andar e sentar.

**Objetivo:** a primeira coisa que se vê passa na régua da vila: a praça vira um centro pequeno e fechado, de onde sai um caminho para cada lugar.

**O que você vai ver:**
- **uma praça aconchegante:** fachadas baixas em volta, fonte, bancos, árvores e lampiões, sem asfalto e sem letreiro no céu;
- **cinco pontas, como uma estrela:** a vila ao norte e, no sentido do relógio, a mata, os galpões, as torres e os sobrados. Cada saída tem um arco com o material do lugar;
- **os amigos** em volta da fonte, sentados e conversando;
- **bichos** e robozinhos: um bando de pombos, um cachorro, um robozinho que varre e outro que joga milho;
- **a sua casa:** a torre do loft vira a torre do relógio, de pedra, de frente para o castelo, e os cantos do loft ficam menos escuros à noite.

**Decidido pelo dono em 2026-12-27:** o centro é refeito, e o metrô continua como atalho.

**Decidido pelo dono em 2026-12-29:** cada bairro antigo espera **na ponta do lugar que vai trocá-lo** (antes, ficariam entre as pontas). As pontas não mudam mais de posição. As outras escolhas estão no [plano](plans/fase-28.md#decisões-tomadas-durante-a-fase).

**O que a fase resolve:**
- **a planta em estrela:** hoje só o norte tem lugar reservado. O mapa, o minimapa, a rota, a busca, o metrô e a volta do jogo na mesma porta passam a conhecer as cinco direções;
- **o vazio em volta:** o quadrado cinza vira campo, colinas e mata;
- **os bichos:** o pombo é feito no Blender, e o cachorro é um modelo CC0, já aprovado pelo dono.

**Pronto quando:** com só 10 jogos instalados, o centro parece completo de dia e de noite; dele se vê o caminho da vila; um lugar novo entra na sua ponta sem mudar os outros de posição; e a meta de desempenho vale. A lista inteira está no [plano](plans/fase-28.md#pronto-quando).

### 15. Galpões e telões
**Será a Fase 29.** O tamanho é grande: é o maior lugar, e dele sai o molde dos seguintes. Depende do [item 14](#14-o-centro), que reserva a direção.

**Objetivo:** Ação e Esportes viram um lugar só, com a mesma força da vila e uma cara oposta: tijolo, aço, luz de néon e telões, com uma arena acesa no fim.

**O que você vai ver:**
- um beco em curva entre galpões, com passarelas de aço, portões de correr e telões de luz;
- uma arena com torres de refletores, vista por cima dos telhados, com a estante dos outros jogos dentro;
- as portas acesas e apagadas, e a instalação de dentro do hub;
- robozinhos polindo os telões, e os amigos que têm jogado ação ou esporte.

**O que a fase tem de resolver (o plano decide):**
- **o molde:** hoje o caminho, as casas, os moradores e o marco são código da vila. O que serve a todo lugar vira peça comum, e a vila passa a usá-la sem mudar de aparência;
- **quantas casas:** é o lugar com mais jogos. Com 24 casas cabem cerca de 80% das horas dele; com 32, perto de 90%;
- **os telões** mostram só luz e formas. Trailers continuam no [Horizonte](#horizonte-sem-compromisso).

**Pronto quando:** você sai do centro, segue o beco e chega à arena sem ver o vazio; instala e abre um jogo dali; a vila continua igual nas fotos de antes e depois; e um lugar novo passa a ser um perfil mais uma família de peças, sem copiar código.

### 16. Sobrados coloridos
**Será a Fase 30.** O tamanho é médio: é o menor lugar e usa o molde do [item 15](#15-galpões-e-telões).

**Objetivo:** Casual, Cartas e Outros viram uma rua alegre de sobrados e cafés, o melhor lugar para ver os amigos sentados.

**O que você vai ver:**
- sobrados estreitos em cores vivas, com sacadas, toldos e varais de luz;
- mesas na calçada com cartas e tabuleiros, e hologramas sentados nelas;
- a roda-gigante no fim da rua, girando;
- robozinhos regando as plantas.

**Pronto quando:** cada jogo das três categorias tem uma casa ou um lugar na estante da roda-gigante; um amigo senta à mesa sem flutuar nem atravessar a cadeira; e as fotos das 13h e das 22h passam na régua da vila.

### 17. A cidade tomada pela mata
**Será a Fase 31.** O tamanho é médio para grande, por causa das plantas. Usa o molde do [item 15](#15-galpões-e-telões) e as árvores que o hub já tem.

**Objetivo:** Aventura e Sobrevivência, os dois bairros mais fracos do retrato, viram um lugar só: o caminho começa em ruínas na mata e termina numa cidade abandonada.

**O que você vai ver:**
- arcos e colunas com musgo na entrada, e depois prédios vazios cobertos de hera;
- raios de sol entre as árvores de dia, e lanternas com névoa à noite, sem ficar escuro demais;
- uma torre em ruínas acima das copas;
- robozinhos cortando o mato.

**Pronto quando:** a passagem das ruínas para a cidade se sente andando, sem placa; de dia e de noite se lê qual porta está acesa; e a mata cabe na meta de desempenho.

### 18. Torres de vidro
**Será a Fase 32.** O tamanho é médio. Usa o molde do [item 15](#15-galpões-e-telões) e é o último lugar.

**Objetivo:** Estratégia e Simulação viram um passeio moderno entre torres de vidro, e a grade antiga some do hub.

**O que você vai ver:**
- um caminho com jardins e um canal raso entre torres finas, com saguões acesos na altura da rua;
- pontes de vidro entre as torres, e um guindaste ao lado da mais alta;
- robozinhos limpando os vidros;
- o mundo inteiro visto de cima, com cinco lugares em volta do centro e nenhum quarteirão cinza.

**Pronto quando:** nenhum bairro mora mais na grade, e o código dela sai; o passeio pelos cinco lugares cabe num vídeo de 60 segundos; e os [quatro sinais](#pronto-para-chamar-as-pessoas) podem começar a ser contados.

## Dia de conferência

As fases feitas que diziam "falta a conferência no desktop" viram **um checklist único, feito num dia só**: [plans/conferencia-desktop.md](plans/conferencia-desktop.md).

## Parados

Nada aqui anda sem uma decisão nova sua.

| O quê | Por quê |
|---|---|
| Compositor e o desktop virtual (V5) | A mesa com três monitores fica como está (só Linux). Outras prioridades vêm antes. A ideia completa era o hub como a sessão inteira do Hyprland, com janelas em qualquer lugar e dmabuf |
| Mundos da comunidade e loja (V6) | Mundos, biomas e enfeites criados por usuários pedem usuários, e ninguém além de você usa o hub ainda |
| Veículos | Carros decorativos, dirigir e tráfego. Outras prioridades vêm antes, e o metrô já leva de um bairro a outro |
| Perfis do usuário (a antiga Fase 18) | Ninguém além de você usa o hub ainda |
| Ouvir e trocar os sons (Fase 11) | Não é o "uau" agora. Mais tarde, talvez com sons comprados |
| Meta de 50 ms na montagem (Fase 15: 86 ms) | Ninguém sentiu o tranco. Fica em aberto até o produto pedir |
| Jev (TypeSafe) | Não se pagou até aqui: sem tarefa nova e sem gasto. A triagem da bateria é só código e continua, opcional |

## Feito

| Fase | O que entregou | Plano |
|---|---|---|
| 1–6 | Andar em primeira pessoa, portal de jogo, cidade por categorias, launcher, amigos como hologramas, dia e noite | — |
| Visual v2 | Céus HDRI, materiais PBR, telas "Abrindo" e "Jogando", pausa, busca, pórticos e a identidade dos 10 bairros | — |
| 7 World Profile | Bairros como dado (`profiles/`), `PortalShell`, garoa por bairro | [fase-7](plans/fase-7.md) |
| 8 Escala | Biblioteca falsa de 200 jogos, viagem rápida, bússola, minimapa, mapa (M) e metrô | [fase-8](plans/fase-8.md) |
| 9 A casa | Loft, estante, mural, computador e "E para interagir" | [fase-9](plans/fase-9.md) |
| 10 Acabamento | Mipmaps, anti-aliasing, UI que escala, primeira vez guiada e letreiros | [fase-10](plans/fase-10.md) |
| 11 Sensação e marcos | Curvas nas transições, câmera com peso, porta que pesa, torre do relógio e marcos, som | [fase-11](plans/fase-11.md) |
| 12 Tema e controles | Tema único, menus pelo teclado e controle Xbox (conferido por você em 2026-11-02) | [fase-12](plans/fase-12.md) |
| 13 Casa, parte 2 | Loft e cabana, cores, disposições, estatísticas, avatar e espelho | [fase-13](plans/fase-13.md) |
| 14 O hub no Omarchy | Painel do sistema, autostart, compositor Wayland e a mesa com três monitores (só Linux; em [Parados](#parados)) | [fase-14](plans/fase-14.md) |
| 15 Primeiro bioma | O RPG na neve, com arcos, pinheiros e uma montanha com trilha e mirante; setores contínuos | [fase-15](plans/fase-15.md) |
| 16 Leitura | Capas inteiras na estante, arco legível dos dois lados, avisos e título em lugares próprios, nomes da praça só de perto, textos que dizem o que apertar e estações do metrô com o lugar | [fase-16](plans/fase-16.md) |
| 17 O momento uau | A casa à noite com objetos e a cidade de verdade na janela (que acende quando fica pronta); a cidade com contraste de dia e de noite; a trilha do RPG com paradas e os modelos do Blender; o mirante como destino; a torre em pedra; a cabana com o aconchego do loft | [fase-17](plans/fase-17.md) |
| 19 Biomas, árvores e céu vivo | Árvores em modelo (Blender) em todo o hub; o dia em gradiente, sem pulo; clima dinâmico com a chuva refeita e a chuva no vidro da casa; a Aventura como floresta e a Sobrevivência como deserto; bairro e marco que crescem com as horas; a encosta do RPG com pinheiros e rochas | [fase-19](plans/fase-19.md) |
| 20 Primeira e terceira pessoa | O seu corpo no mundo: olhando para baixo você vê o avatar andando, com sombra; V (ou R3) passa à terceira pessoa, com a câmera atrás do ombro que não atravessa parede, árvore nem teto; o espelho mostra o seu corpo; telas, luneta, provador, portas e viagem funcionam nas duas visões | [fase-20](plans/fase-20.md) |
| 21 Visitar amigos | Abrir a casa para um amigo na mesma rede (endereço e código): cada um vê o avatar do outro na sala e no espelho, até 4 pessoas; voz por proximidade (TwoVoIP), com o microfone fechado por padrão e um aviso na tela; o menu do Esc em lista | [fase-21](plans/fase-21.md) |
| 22 Luz de cinema | Na Alta e na Média, a cidade ganha luz de filme: halo largo nos néons e postes a partir do pôr do sol, exposição automática (a neve não estoura de dia), um LUT de cor gerado por código (`tools/gerar_lut.gd`) e vinheta, grão e franja leves, desligáveis em "Efeito de câmera"; a Leve e a casa ficam iguais; custa cerca de 2% de FPS na Alta | [fase-22](plans/fase-22.md) |
| 23–27 | Casa na cidade com janela transparente e cama (23), corpo com peso, IK e gestos (24), provador com personagens, editor e VRM (25), vila do RPG na neve com conta inteira e instalação (26), amigos vivos passeando com ficha, mapa e robozinhos (27) | [fase-23](plans/fase-23.md) a [fase-27](plans/fase-27.md) |
| 28 O centro | Centro pequeno de pedra e tijolo com fonte baixa, cinco arcos em estrela, campo/colinas/mata sem vazio, torre do relógio permanente, metrô de pedra, 12 amigos, pombos, cachorro Shiba Inu, dois robozinhos, sons da praça, acabamento de café/toldos/hera e 147–256 FPS em Alta 1440p (concluída na branch `fase-28-neon`, aguardando merge na `main`) | [fase-28](plans/fase-28.md) |
| Ambiente (2026-12-13) | Para os agentes, não para o hub: o git recusa o commit errado (e-mail, `config.cfg`, chave, SteamID, print, `.gd` sem `.uid`); a bateria roda com uma Steam de teste e num `user://` só dela (nunca toca o `config.cfg` do dono), repete e conta os instáveis, e tem a matriz qualidade × horas × vista (`--matriz`); o AGENTS.md caiu de 239 para 97 linhas (fluxo em `docs/FLUXO.md`, revisor em `docs/INVARIANTES.md`) | [fase-ambiente](plans/fase-ambiente.md) |
| Linux | O hub roda no Linux; a plataforma fica isolada em `autoload/platform/` ([PLATAFORMA](PLATAFORMA.md)) | [fase-linux](plans/fase-linux.md) |

## Horizonte (sem compromisso)

Ideias guardadas para não se perderem. Nada aqui está planejado. Ideias novas vão para [`ideias/`](ideias/README.md).

- **Etapa pública do produto:** custos, questões legais, monetização e o PoC no Reddit.
- **Noite de jogo marcada:** um dia e uma hora em que os amigos se encontram no hub. Só depois que duas pessoas de casas diferentes quiserem voltar.
- **V4 ao vivo:** ver o amigo andando, com o avatar dele, e eventos. É o primeiro item com custo de servidor; o estudo da fase [Visitar amigos](#4-visitar-amigos--feita-na-fase-21-na-mesma-rede) diz se ele é necessário.
- **Addons para depois** ([avaliação](design/addons-2026-10-13.md)): GodotSteam (amigos sem a chave da Web API), gdcef (navegador no `Screen3D`), trailers nos telões, LimboAI e Godot Steam Audio.
- **Brand kit** (`game-hub-brand-kit/`, estudo não aprovado): no máximo um acento de cor e o símbolo, quando o produto pedir (revisão de design).
- **VR de verdade:** o hub num headset ligado ao PC, pelo OpenXR (SteamVR ou o Quest pelo cabo ou pelo Air Link). O Quest sozinho fica de fora, porque pediria outro renderizador. Começa por um spike, quando houver headset. Na VR, cada quadro é desenhado duas vezes, a 90 FPS. **A dívida** (o que já existe e não serve na VR): o HUD grudado na tela (bússola, minimapa, dicas e avisos); o "E para interagir" pela mira do centro da tela; a câmera que vai sozinha até o computador, a luneta, o provador e a mesa; a viagem rápida e o metrô com corte; a tela "Abrindo" e as telas cheias (a busca, o mapa e o menu); o balanço da câmera em onda; e a terceira pessoa, que na VR seria só uma opção.
- **O seu VRM para os amigos:** mandar o avatar importado pela rede, com um leitor próprio e limites (tamanho, polígonos, ossos, texturas refeitas, sem script, licença conferida). Pede uma exceção escrita na invariante de rede e uma revisão de risco. Decidir quando houver amigos usando.
- **Do trailer do Home:** minijogos (boliche, pôquer), um telão com vídeo (junto com os trailers nos telões, acima) e eventos marcados.

## Decisões registradas

- **Engine: seguir na Godot.** O hub fica aberto junto com os jogos, então ser leve é requisito.
- **Sem protótipo paralelo** (outra engine, web 3D): dividiria o esforço antes de a experiência estar validada.
- **Monetização depois** da etapa 2 do produto.
- **2026-12-27, o mundo no nível da vila:** o dono escolheu o rumo e respondeu a duas rodadas de perguntas. Vale mais do que a ordem de 2026-12-24.
  - a vila é a régua, com oito regras. Os robozinhos entram nela por escolha dele: todo lugar tem os seus;
  - as pessoas de verdade ficam por último, depois de quatro sinais;
  - os 10 bairros viram 5 lugares, e o centro também é refeito;
  - a ordem é amigos vivos, centro, galpões, sobrados, mata e torres;
  - a plaquinha do amigo só diz a verdade, e o corpo só passeia. Os hologramas saíram no mesmo dia, na entrevista da Fase 27;
  - o amigo offline não anda, mas deixa o rastro do que jogou;
  - entram robozinhos e bichos, e não entra gente desconhecida: todo corpo no hub é alguém que ele conhece;
  - instalar pelo hub entra junto com cada lugar;
  - a casa de um jogo que some da conta fica vazia.
- **2026-12-24, conversa sobre o conceito e o horizonte:** o dono respondeu às oito perguntas.
  - o conceito é "um lugar feito com os seus jogos, onde os seus amigos aparecem";
  - a cidade conta a conta inteira, com até 24 casas por bairro e o resto no prédio gigante; a vila do RPG prova primeiro;
  - a porta apagada e a equipe da luz (ideia do dono) trocam o prédio que subia do terreno vazio;
  - a menor versão do item 7 entra na vila, e o item 9 passa à frente do 6;
  - sem amigo disponível, o vídeo de 30 segundos da vila é o convite; se houver um nome, a visita vem antes;
  - V5, V6 e veículos vão para [Parados](#parados), e a VR continua como regra;
  - cada fase tem um plano de uma página e termina com uma noite jogando.
- **2026-10-12:** o bairro vira o bioma, nos quarteirões do próprio bairro e no mesmo mapa da cidade.
- **2026-11-02, revisão da ROADMAP:**
  - o norte é o launcher + o encontro com amigos; o desktop virtual entra em pausa;
  - o produto tem 3 etapas;
  - a ordem é Leitura → Uau → Amigos → V-Sekai → Biomas baratos (Leitura feita na Fase 16);
  - o fluxo de trabalho fica congelado por 3 fases;
  - a cerimônia completa vale só para subetapas grandes, e a revisão cruzada só nos pontos de risco;
  - as conferências pendentes viram um dia só.
  Detalhes no [AGENTS.md](../AGENTS.md) e na [revisão](revisao-roadmap-2026-11-02.md).
- **2026-11-16:** a Fase 20 é "Primeira e terceira pessoa" (o item 8), por escolha do dono: dá mudança visível logo, e o corpo que anda serve depois aos amigos andando. Os itens 4 a 7 seguem na mesma ordem.
- **2026-12-13:** a retro das fases 1 a 21 vira a Fase Ambiente: as regras que se repetiam viram conferências de máquina, e o "fluxo congelado por 3 fases" (de 2026-11-02) sai, porque durou 11 dias. O método de trabalho agora mora em [docs/FLUXO.md](FLUXO.md).
- **2026-12-19:** a Fase 22 é "Luz de cinema" (o item 10), por escolha do dono depois do mock de 2026-12-15: é a mudança visível mais barata para a cidade inteira. Os itens 5 a 7 e 9 seguem na mesma ordem.
- **2026-12-19:** a [janela de verdade](#5-a-janela-de-verdade--feita-na-fase-23) (o item 5, pelo vidro transparente) será a Fase 23, logo depois da 22. A revisão de risco da 22.2 mostrou que, com a casa fora da cidade, a exposição automática não mostra o "olho se acostumando" ao sair de casa. O dono pediu a casa no mesmo ambiente do mundo, para acabar com os problemas de passagem.
- **2026-12-19:** o plano da [Fase 23](plans/fase-23.md) foi aprovado pelo dono, em três rodadas de grilling: o tema decide o endereço da casa (o loft na torre da praça, com elevador; a cabana no pé da trilha), o vidro vale na Alta e na Média, e o retrato fica na Leve. A luz de dentro é refeita, e a sala passa a usar o ambiente da cidade. A primeira subetapa é um protótipo que serve de portão, e as palavras novas ficam no [glossário](GLOSSARIO.md).
- **2026-12-22:** o plano da [Fase 24](plans/fase-24.md) (o item 11, o corpo com peso) saiu do grilling com o dono, em duas rodadas. Entram antes dois consertos pedidos por ele, com a versão 0.23.1: o hub que fechava ao trocar a casa estando na praça (um defeito da Godot, com o contorno provado) e a janela dupla. O portão é um protótipo jogável em três pesos. O corpo de hoje fica: melhorar os modelos em massa é uma fase à parte.
- **2026-12-22:** a [Fase 23](plans/fase-23.md) está feita: o dono aprovou a rodada final de folhas, sem ajuste, e ela vai para a `main` pelo PR #14. No caminho entraram, a pedido dele, o som de porta de madeira na casa (23.10.2, RPG Audio da Kenney, CC0) e os workers no Opus 5.6.
- **2026-12-21:** a cama entra na [Fase 23](plans/fase-23.md), a pedido do dono: em todas as versões da casa, deitar na cama e deixar os olhos fecharem fecha o hub (23.11, o modelo; 23.12, a interação). A cabana por fora fica mais rústica (23.7.1).
- **2026-12-20:** o protótipo da [Fase 23](plans/fase-23.md) passou no portão: o dono aprovou a casa a 30 m com as placas escondidas em casa, o sol falso guiado pelo de verdade, o espelho sem a cidade, a oclusão só em casa e o olho mais lento (0,7, de 25 a 1600).
- **2026-12-19:** com o trailer "Welcome Home!" do PlayStation Home como referência, o dono aceitou as 11 recomendações ([registro](design/referencia-ps-home-2026-12-19.md)). O hub segue o [Pronto para VR](#pronto-para-vr) no código novo, e a VR de verdade fica no Horizonte, porque ainda não há headset. Depois da Fase 23 vêm o [corpo com peso](#11-o-corpo-com-peso) (item 11) e os [avatares sem limite](#12-avatares-sem-limite) (item 12), e só então os itens 6, 7 e 9. O movimento realista vem antes do corpo realista, o VRM é o formato do avatar, e pela rede vai só a receita.
- **2026-11-29:** a Fase 21 fecha com o encontro na mesma rede e a voz. O caminho da internet (a 21.9) vira o [item 9](#9-visitar-amigos-pela-internet), porque o dono não tem amigos para testar por enquanto.
- **2026-11-16:** a Fase 21 é "Visitar amigos" (o item 4), retomada pelo dono. Ela começa por um estudo curto, e o V-Sekai entra só como leitura de ideias. Os itens 5 a 7 seguem na mesma ordem.
- **2026-11-12:** os biomas baratos passam à frente de visitar amigos, porque o jogo do V-Sekai está parado desde junho de 2025 (números na [fase 4](#4-visitar-amigos--feita-na-fase-21-na-mesma-rede)). A Fase 19 ganha também as árvores no Blender e o céu vivo (dia em gradiente, clima dinâmico, chuva refeita).

As regras de arquitetura (dados de mundo em perfis, plataforma isolada etc.) estão no [AGENTS.md](../AGENTS.md#regras-de-arquitetura).
