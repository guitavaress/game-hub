# Game Hub: início

O painel do cofre. Daqui se chega a tudo o que organiza o projeto.

**Painel visual, ao vivo:** com o Docker aberto, `docker compose -f painel/compose.yaml up -d` na pasta do projeto e abra http://localhost:4170 ([como funciona](../painel/README.md)).

## Agora
- **Pronta para revisão (2027-01-02, branch `fase-28-neon`):** [Fase 28, O centro](plans/fase-28.md). Tem o [spec](plans/fase-28-spec.md) e as palavras novas no [glossário](GLOSSARIO.md#o-centro). **Ainda não subiu para a `main`** nem gerou Release 0.28.0 (aguardando revisão do dono).
  - **O que muda:** a praça virou um centro pequeno e fechado de pedra e tijolo, com fonte baixa, toldos, mesas de café, floreiras e hera, e cinco arcos em estrela (Vila, Mata, Galpões, Torres e Sobrados). A torre do loft virou a torre do relógio permanente, o metrô ganhou boca de pedra, os bairros antigos ficaram mais quentes à noite, os letreiros no céu saíram e o vazio em volta virou campo, colinas e mata fechada.
  - **A vida e o som:** 12 amigos nos bancos e na beira da fonte, um bando de pombos, um cachorro Shiba Inu, dois robozinhos (varrendo folhas e jogando milho), água da fonte, revoada e badalada na hora cheia.
  - **A medida e os testes:** Alta 1440p com 17 amigos entre **170,6–256,2 FPS às 13h** e **147,7–237,9 FPS às 22h** nos 23 pontos (`MEDIDA_CENTRO 225,4 / 207,6 FPS`; 0 quadros > 50 ms na montagem). Bateria completa (`184/184`), `--matriz` e `provar_troca_de_casa.sh` todos verdes.
  - **Fotos, vídeo e som:** `C:\Projetos\game-hub-referencias\fase-28-neon\28.13\ABRA_PRIMEIRO.jpg`, `C:\Projetos\game-hub-referencias\fase-28-neon\28.15\centro-30s.mp4` e os 6 `.wav` em `C:\Projetos\game-hub-referencias\fase-28\28.12\ouvir\`.
  - **Espera você:** o teste manual no fim do [plano](plans/fase-28.md#checklist-de-teste-manual-fim-da-fase), ouvir os sons e autorizar o merge da `fase-28-neon` na `main`.
- **Feita (2026-12-28):** [Fase 27, Amigos vivos](plans/fase-27.md), na `main` pelo PR #23, com o [Release 0.27.0](https://github.com/guitavaress/game-hub/releases/tag/v0.27.0). Tem o [spec](plans/fase-27-spec.md) e as palavras novas no [glossário](GLOSSARIO.md#o-corpo).
  - **O que muda:** não há mais hologramas. Os amigos têm corpo de verdade e passeiam pela vila e pela praça: andam, sentam, conversam em dupla e acenam para você.
  - **A Steam no mundo:** quem abre um jogo vai até a porta dele, quem fica online aparece aos poucos e quem sai some.
  - **O que se lê neles:** os retratos na porta mostram quem jogou ali há pouco. O E num amigo abre a ficha, com a conversa na Steam, a rota até a porta e o esconder.
  - **Achar um amigo:** a foto dele no mapa e o nome na busca, com a faixa até ele.
  - **Os robozinhos:** um varre a neve da vila, e o outro limpa os lampiões.
  - **O vídeo de 30 segundos:** `C:\Projetos\game-hub-referencias\fase-27\release\amigos-30s.mp4`.
  - **Espera você:** o teste manual, no fim do [plano](plans/fase-27.md#checklist-de-teste-manual-fim-da-fase), com uma noite jogando com amigos de verdade online.
- **Feita (2026-12-27):** [Fase 26, A vila do RPG](plans/fase-26.md), na `main` pelo PR #22, com o [Release 0.26.0](https://github.com/guitavaress/game-hub/releases/tag/v0.26.0). Tem o [spec](plans/fase-26-spec.md) e as palavras novas no [glossário](GLOSSARIO.md#a-vila).
  - **O que muda:** o RPG vira uma vila na neve, entre a praça e a montanha, com um portão, 24 casas e um castelo. A porta acesa abre o jogo, e a apagada instala. Três robozinhos lampiões trabalham na porta enquanto o jogo baixa.
  - **A conta inteira:** a vila mostra também os RPGs que não estão no disco. Os que não têm casa ficam na estante do salão do castelo.
  - **Achar o caminho:** a busca, o mapa, o metrô e a faixa de luz conhecem a vila, inclusive o que falta instalar.
  - **O vídeo de 30 segundos:** `C:\Projetos\game-hub-referencias\fase-26\release\vila-30s.mp4`.
  - **Espera você:** o teste manual, no fim do [plano](plans/fase-26.md#checklist-de-teste-manual-fim-da-fase), com uma noite jogando pela vila, e a pergunta em [Decisões que esperam você](plans/fase-26.md#decisões-que-esperam-você).
- **O rumo novo (2026-12-27):** o mundo inteiro no nível da vila, e as pessoas de verdade por último. São seis fases, uma por vez, na [ROADMAP](ROADMAP.md#próximas-fases):
  - **27, [amigos vivos](plans/fase-27.md): feita em 2026-12-28.** Os amigos ganham corpo de verdade, passeiam pela vila e pela praça, e a porta mostra quem jogou ali há pouco.
  - **28, [o centro](plans/fase-28.md): pronta na branch `fase-28-neon` em 2027-01-02 (aguardando merge na `main`).** Uma praça pequena e fechada de pedra e tijolo, com cinco arcos em estrela, torre do relógio, campo com mata e vida própria.
  - **29, [galpões e telões](ROADMAP.md#15-galpões-e-telões): é a próxima.** Ação e Esportes, com uma arena no fim.
  - **30, [sobrados coloridos](ROADMAP.md#16-sobrados-coloridos):** Casual, Cartas e Outros, com a roda-gigante.
  - **31, [a cidade tomada pela mata](ROADMAP.md#17-a-cidade-tomada-pela-mata):** Aventura e Sobrevivência, com uma torre em ruínas.
  - **32, [torres de vidro](ROADMAP.md#18-torres-de-vidro):** Estratégia e Simulação. A grade antiga some.
  - **Depois delas:** chamar as pessoas, quando os [quatro sinais](ROADMAP.md#pronto-para-chamar-as-pessoas) forem verdade.
  - **As fotos de hoje e os desenhos de conceito:** `C:\Projetos\game-hub-referencias\proximas-fases-2026-12-27\`.
- **Feita (2026-12-25):** [Fase 25, Avatares sem limite](plans/fase-25.md), na `main` pelo PR #19, com os Releases [0.25.0](https://github.com/guitavaress/game-hub/releases/tag/v0.25.0) e [0.25.1](https://github.com/guitavaress/game-hub/releases/tag/v0.25.1). Tem o [spec](plans/fase-25-spec.md) e o [estudo](design/estudo-avatares-2026-12-23.md).
  - **O que muda:** o espelho vira um Provador com três abas. **Personagens** traz 16 avatares prontos e o Clássico. **Montar** faz uma pessoa do seu jeito. **Trazer** abre um arquivo `.vrm` seu.
  - **Em qualquer avatar:** o acabamento (neon, ouro, argila ou desenho) e o jeito de andar (normal, relaxado, formal ou feliz). Eles piscam e mexem a boca quando você fala. Na Alta, os rabos, a capa e o cabelo do trazido balançam.
  - **Meus avatares:** seis lugares, com retrato.
  - **Os amigos:** cada holograma é um personagem, com a plaquinha pequena. Depois de um encontro, ele usa o avatar que o amigo escolheu.
  - **O espelho à noite:** a imagem ficou limpa, sem a névoa da barra de luz.
  - **Na 0.25.1 (25.22):** a câmera fica na altura dos olhos do avatar, e o espelho ficou nítido e com a luz da sala.
  - **Espera você:** o teste manual, no fim do [plano](plans/fase-25.md). O que só dá para provar à mão: a janela de arquivos com o hub em tela cheia, um controle de verdade, um arquivo saído agora do VRoid Studio, dois computadores e o notebook.
- **Feita (2026-12-23):** [Fase 24, O corpo com peso](plans/fase-24.md), na `main` pelo PR #17, com o [Release 0.24.0](https://github.com/guitavaress/game-hub/releases/tag/v0.24.0). Tem o [spec](plans/fase-24-spec.md) e as palavras novas no [glossário](GLOSSARIO.md). As decisões são as das suas duas rodadas de respostas.
  - **O que muda:** o seu corpo, o das visitas e o dos hologramas andam com peso, pisam em cada degrau e giram com os pés. A mão vai à maçaneta e ao botão do elevador, e a tecla G abre uma roda com seis gestos.
  - **Antes dela, os seus dois consertos:** o hub não fecha mais ao trocar a casa estando na praça (24.1), e a janela vira uma só, com o vão seco (24.2). Estão no [Release 0.23.1](https://github.com/guitavaress/game-hub/releases/tag/v0.23.1), na `main`.
  - **O protótipo (24.4):** uma pista em três pesos, para você jogar e escolher. Você aprovou o peso médio, as danças Body Roll e Reach Hip, a barra comprida na porta e a câmera que segue a cabeça.
  - **O que ficou pronto:**
    - **O andar:** parado, o corpo fica em pé e relaxado (24.5). Andando, ele inclina, freia, pousa e gira com os pés (24.6), nas velocidades novas (24.7). Cada pé fica onde pisou, no degrau e na guia (24.8).
    - **O olhar e as mãos:** a câmera segue a cabeça, e o corpo olha para onde você olha (24.9). A mão pega a barra da porta e aperta o botão do elevador (24.10).
    - **Os gestos:** a tecla G abre a roda com os seis gestos (24.11), e o amigo vê o seu gesto no encontro (24.12). Os amigos da praça se viram, olham e acenam (24.13).
    - **A rodada final (24.14):** os vídeos, a medida e todos os testes.
  - **A luz, antes do Release:** você disse sim aos vídeos da 24.14. Os três defeitos da luz (24.15: a vitrine com chuvisco, o meio-dia que escurece de frente para o sol e a névoa dentro da cabana) e o fim de tarde com cor (24.16) estão prontos, e você disse sim às fotos. O dia que passa (24.17) também está pronto: a Hora em Ciclo, com o dia inteiro em 1 hora, a Hora em Tarde e um anoitecer mais longo, com uma hora azul (o vídeo é o `C:\Projetos\game-hub-referencias\fase-24\24.17\ABRA_PRIMEIRO.mp4`).
  - **Espera você:** o teste manual, no fim do [plano](plans/fase-24.md).
- **Feita (2026-12-22):** [Fase 23, A janela de verdade](plans/fase-23.md), com as folhas finais aprovadas sem ajuste e o merge na `main` pelo PR #14. É o [Release 0.23.0](https://github.com/guitavaress/game-hub/releases/tag/v0.23.0). Tem o [spec](plans/fase-23-spec.md) e o [glossário](GLOSSARIO.md).
  - **O que muda:** a casa passa a morar na cidade. O loft fica no alto de uma torre na praça, e você sobe de elevador, sem tela preta. A cabana fica no pé da trilha do RPG, na neve. Pela janela (Alta e Média) se vê a cidade ao vivo, e ao sair a imagem leva ~2 s para se acertar.
  - **O que ficou pronto:**
    - **A casa na cidade:** o loft no alto da torre da praça, com saguão e elevador; a cabana de toras no pé da trilha, com varanda, neve e lampião. Você sai andando dos dois, sem tela preta.
    - **A janela:** na Alta e na Média, a cidade ao vivo, com a chuva parando no telhado, gotas no vidro do loft e flocos no da cabana. Na Leve, a foto tirada do próprio vidro.
    - **A luz de dentro:** mais calma à noite, sem a "bola" de luz nas luminárias, e sem o brilho cinza do céu no chão de dia.
    - **A cama, a seu pedido:** olhar e apertar E deita você, os olhos fecham devagar e o hub fecha. Mexer-se cancela.
    - **O som da porta, a seu pedido:** a porta da casa agora soa como uma porta de madeira.
  - **A medida (desktop, Alta):** a rua ficou igual (−1%; −9% com a cabana). A casa foi de ~700 para ~330–390 FPS, porque agora desenha a cidade ao vivo.
  - **Espera você:** o teste manual, no fim do [plano](plans/fase-23.md); a Leve no notebook ainda não foi conferida.
  - **Dois defeitos achados por você depois do Release (2026-12-22):** trocar a casa estando na praça fecha o hub, e a janela do loft parece dupla. Os consertos abrem a [Fase 24](plans/fase-24.md).
- **Feita (2026-12-19):** [Fase 22, Luz de cinema](plans/fase-22.md), aprovada e fechada no mesmo dia, sem ajuste ("funcionou tudo perfeito"). Está na `main` (PR #11), com o [Release 0.22.0](https://github.com/guitavaress/game-hub/releases/tag/v0.22.0).
  - Na Alta e na Média, a cidade ganha a luz do "combo2" do mock: halo largo à noite, exposição automática, LUT de cor e vinheta com grão.
  - A Leve e a casa ficam como estão.
  - Foram duas trilhas em paralelo: a luz da cidade (22.1 a 22.3) e o acabamento de câmera (22.4).
  - **Feita:** 22.1 (`b62ef0e`). Na Alta e na Média, à noite, os postes e os néons ganham halo largo; de dia fica tudo igual. Capturas em `C:\Projetos\game-hub-referencias\fase-22\22.1\`.
  - **Feita:** 22.2 (`ee5ee03`): a exposição automática. A noite fica como a do combo1, o dia como o do combo2, e a casa, o retrato e o espelho ficam iguais. Capturas em `C:\Projetos\game-hub-referencias\fase-22\22.2\`.
    - A revisão de risco não achou nada grave, e os achados leves foram corrigidos na 22.2.1 (`a90c4e2`).
    - O "olho se acostumando" ao sair de casa vem com a casa dentro da cidade, que é a **Fase 23, a próxima** (escolha sua, 2026-12-19).
  - **Feita:** 22.3 (`15fc6ea`): o LUT de cor. A cidade ganha mais contraste e sombra levemente fria, como no combo2; a Leve e a casa ficam iguais. O LUT é um PNG (`assets/generated/lut_cidade.png`) que dá para retocar num editor de imagem. Capturas em `C:\Projetos\game-hub-referencias\fase-22\22.3\`.
  - **Feita:** 22.4 (`e28381b`, juntada em `dff5d96`): a vinheta, o grão e a franja, com a caixa "Efeito de câmera" em Vídeo, apagada na Leve. Capturas em `C:\Projetos\game-hub-referencias\fase-22\22.4\`.
  - **Feita:** 22.5 (`2e1e192`): a conferência final.
    - A medida no desktop (Alta, 200 jogos, 22h) dá cerca de 2% de FPS médio a menos na cidade e na montanha, com o quadro p99 igual (11 ms).
    - A matriz deu TUDO OK.
    - As folhas estão em `C:\Projetos\game-hub-referencias\fase-22\22.5\`.
- **Feita (2026-12-13):** [Fase Ambiente](plans/fase-ambiente.md), na `main` junto com a Fase 21 (PR #9, 2026-12-14). O hub não muda: mudou o ambiente dos agentes. O git recusa o commit errado, a bateria roda com uma Steam de teste e num `user://` só dela (nunca mais toca o seu `config.cfg`), e o AGENTS.md caiu de 239 para 97 linhas.
  - **Espera você:** no notebook, rodar uma vez `bash tools/instalar_ganchos.sh` e depois `bash tests/run_tests.sh check_test_library` (prova o isolamento no Linux). A próxima fase de produto já foi escolhida: a 22 e depois a 23.
- **Fase de produto anterior:** [Fase 21, Visitar amigos](plans/fase-21.md), aprovada em 2026-11-16 e **fechada em 2026-11-29**, na `main` (PR #9, 2026-12-14), com o [Release 0.21.0](https://github.com/guitavaress/game-hub/releases/tag/v0.21.0). O encontro com os amigos acontece dentro do hub, na mesma rede, com voz por proximidade.
  - **Feita:** 21.1 (2026-11-16), o [estudo do menor encontro](design/estudo-visitar-amigos-2026-11-16.md). O primeiro encontro não pede nenhuma peça de fora: dois hubs na mesma rede se veem numa sala. A voz por proximidade vem quase toda da Godot (a voz toca no avatar do amigo); a peça candidata para captar e comprimir é o TwoVoIP. A decisão cara é como os amigos se acham pela internet (Steam, Epic ou um servidor nosso).
  - **Feita:** 21.2 (2026-11-17): o plano das subetapas, com as suas respostas. Três passos: dois avatares na casa de quem convida, na mesma rede (21.3 a 21.6); a voz por proximidade (21.7 e 21.8); e a decisão da internet (21.9).
  - **Feitas:** 21.3 (2026-11-17, `800e66e`), o encontro por dentro: abrir a casa, entrar com o código, sair, até 4 pessoas, com as defesas contra dados de fora; e 21.4 (`0014a3c`), o avatar do visitante, que anda suave e some quando as poses param. Nada muda na tela ainda. A revisão de risco da 21.3 não achou nada grave (dois médios: a casa escutava também pelo IPv6, e o código de 4 dígitos aguentava tentativa sem fim).
  - **Feitas:** 21.3.1 (`b32cfa9`), as correções da revisão (a casa só por IPv4, a tranca do código que dobra e fecha a casa depois de 3); e 21.5 (`012e0d3`), a casa recebe visita: o visitante anda pela sua sala com as cores dele, aparece no espelho, e a porta mostra "Casa aberta · 1 visita". Quem visita veste o tema e as cores de quem convidou, e depois volta à sua casa.
  - **Feita:** 21.6 (`2f08d6c`), a aba "Encontro" no menu de pausa: abrir a casa (mostra endereço e código), visitar, quantas pessoas estão na casa, encerrar, e os avisos "Um amigo chegou" e "saiu". **O passo 1 está pronto para você testar:**
    1. Abra o hub pelo editor (F5) e, no Git Bash, na pasta do projeto: `bash tools/abrir_segunda_janela.sh` (abre outro hub, com avatar de camiseta verde, sem tocar no seu config).
    2. Numa janela: Esc › Encontro › "Abrir a casa para visita". Se o Windows perguntar do firewall, permita na rede privada.
    3. Na outra: Esc › Encontro, endereço `127.0.0.1:47630`, o código que apareceu, "Entrar". Ela vai para dentro da casa, com o tema e as cores da primeira.
    4. Ande, corra e pule nas duas: cada uma vê o avatar da outra, e o espelho mostra os dois. A porta diz "Casa aberta · 1 visita".
    5. Saia pela porta na segunda janela: a visita acaba e a primeira avisa "Um amigo saiu". Depois, teste o "Encerrar" e a aba só com o teclado ou o controle.
  - **Feita:** 21.7 (`c8ca17e`, na branch `spike-voz`, apagada em 2026-12-14), o spike da voz: o TwoVoIP funciona na 4.7.2, custa pouco e a fala chega em ~90 ms. Recomendação: seguir com ele na 21.8. O checklist está em `C:\Projetos\game-hub-referencias\fase-21\21.7\entrega.md`.
  - **Feita:** 21.6.1 (`be967ac`, juntada em `e676575`), o menu em lista: o Esc abre só Continuar, Casa, Encontro, Configurações e Sair do hub; cada uma abre a sua tela, e Esc volta. Som e vídeo, Controles e Amigos ficam em Configurações, e nada mais passa por baixo dos botões. Capturas em `C:\Projetos\game-hub-referencias\fase-21\21.6.1\`.
  - **Feitas:** 21.8 (`17f2c11`) e 21.8.1 (`21b4f3e`, `e482c97`), juntadas em `bddcf68`: **a voz no encontro.** Num encontro, **T** (↑ no controle) abre o microfone e aparece "● Microfone aberto" em vermelho, embaixo à direita, até com o menu aberto. A voz do amigo sai do avatar dele e baixa com a distância. Em Esc › Encontro há a linha do microfone; em Configurações › Som e vídeo, o volume **Voz**. O microfone começa sempre fechado e fecha sozinho quando o encontro acaba, quando um jogo ou app abre e quando o hub fecha; nada é gravado. A revisão de risco achou 2 graves e 2 médios, todos corrigidos na 21.8.1. Bateria: 111 testes, TUDO OK. **Para testar (com fone):**
    1. Como no passo 1: F5 e `bash tools/abrir_segunda_janela.sh`; abra a casa numa e visite pela outra.
    2. Na janela 1, aperte **T**: aparece o aviso vermelho e o ícone do microfone na barra do Windows. Fale: na janela 2, a voz sai do avatar da janela 1 (você se ouve com ~90 ms de atraso, porque é a mesma máquina).
    3. Na janela 2, ande para perto e para longe: a voz sobe e baixa; de lado, vai para um ouvido.
    4. Com o microfone aberto, abra o Esc, a busca (Tab) e o mapa (M): o aviso continua. Olhe o espelho (E) e aperte T: nada muda.
    5. Mude o volume **Voz** em Som e vídeo e ouça a diferença; feche e abra o hub: o valor ficou e o microfone começa fechado.
    6. Com o microfone aberto, Encerrar o encontro, abrir um jogo ou fechar o hub: o ícone do microfone some.
    7. Com o hub atrás de outra janela (Alt+Tab), aperte ↑ no controle: o microfone não pode mudar.
    8. No notebook (Linux): visite o desktop pela rede, um em cada cômodo; com o microfone fechado, `pactl list short source-outputs` não mostra a Godot. O checklist inteiro está em `C:\Projetos\game-hub-referencias\fase-21\21.8\entrega.md`.
  - **Testado por você (2026-11-29):** "funcionou tudo certo", sozinho, com duas janelas.
  - **Feita:** 21.10 (2026-11-29), a medida e o fechamento: no desktop (Alta), a casa com 3 visitas andando e falando fica ~2% acima da casa vazia (meta: 3%; `tools/medir_encontro_casa.gd`). Bateria completa ok; README e ROADMAP atualizados. A 21.9 (a internet) virou o [item 9 da ROADMAP](ROADMAP.md#9-visitar-amigos-pela-internet), para quando houver amigos para testar.
  - **Espera você:** dizer se o microfone deve fechar quando o hub fica atrás de outra janela (hoje fica aberto, como no Discord).
- **Fase anterior:** [Fase 20, Primeira e terceira pessoa](plans/fase-20.md), aprovada e **fechada em 2026-11-16**, e **na `main`** (PR #7, 2026-11-16), com o [Release 0.20.0](https://github.com/guitavaress/game-hub/releases/tag/v0.20.0) publicado no mesmo dia. A tecla V (R3 no controle) alterna a visão: na terceira pessoa você vê o seu avatar por trás; na primeira, vê o próprio corpo ao olhar para baixo. Bateria completa ok; a primeira pessoa não custou FPS, e a terceira fica ~2% abaixo dela (medido junto com o código do começo da fase).
  - **Feita:** 20.1 (2026-11-16, `aee6ef2`): o corpo do avatar anda, corre e pula pela velocidade (ainda sem mudança na tela).
  - **Feita:** 20.2 (2026-11-16, `f3e3b44`): Esc › Controles tem a linha "Visão" (primeira ou terceira pessoa), e a tecla V (R3 no controle) aparece na lista de teclas e no cartão "COMO JOGAR". Apertar V ainda não faz nada: a câmera chega na 20.4.
  - **Feita:** 20.3 (2026-11-16, `1dc947d`): olhando para baixo você vê o seu corpo; a sombra no chão tem cabeça; o espelho mostra o corpo de verdade, e no provador o avatar aparece também na frente do vidro. A caminhada não caiu (151,3 e 148,5 FPS). A revisão de risco não achou nada grave. Capturas em `C:\Projetos\game-hub-referencias\fase-20\20.3\`.
  - **Feita:** 20.3.1 (2026-11-16, `7d77f27`): olhando reto para a frente o corpo não aparece mais (o braço não cruza a tela); reto para baixo aparecem o peito, os braços, as pernas e a sombra; descer uma guia não faz o corpo pular. Capturas em `C:\Projetos\game-hub-referencias\fase-20\20.3.1\`.
  - **Espera você:** testar a 20.3 (checklist no plano); dizer se a pose parada do avatar no provador incomoda (é a do modelo, com um pé à frente); dizer se quer ver mais do corpo ao olhar um pouco para baixo; confirmar o R3 como botão da visão.
  - **Feita:** 20.4 (2026-11-16, `67fe3ec`): **a tecla V (R3 no controle) alterna a visão.** Na terceira pessoa a câmera fica atrás do ombro direito, você vê o avatar andar, correr e pular, e ela se aproxima quando bate em parede, prédio ou no teto da casa. A caminhada ficou dentro da meta (pior rodada 2,5% abaixo da partida). Capturas das duas variantes em `C:\Projetos\game-hub-referencias\fase-20\20.4\ombro\` e `...\livre\`.
  - **Decidido (2026-11-16):** a terceira pessoa fica no jeito "Ombro": o avatar fica sempre de costas e gira com o mouse.
  - **Feita:** 20.5 (2026-11-16, `57d159c`, e a correção do teste 20.5.1, `ca9767f`): **na floresta os galhos não tapam mais a tela** (a câmera bate num volume invisível na copa; o mesmo nas luminárias da casa). Encostado num prédio o corpo não some mais. Computador, luneta e provador vão e voltam sem a câmera passar pela cabeça; voltando de um jogo ou de uma viagem a câmera já chega atrás do ombro; entrar e sair de casa encurta e alonga o braço suavemente; na terceira pessoa cada passo soa quando o pé toca o chão. A caminhada ficou 1,6% abaixo da partida. Capturas em `C:\Projetos\game-hub-referencias\fase-20\20.5\`.
  - **Feita:** 20.6 (2026-11-16): bateria completa ok, a medida nas duas visões, README e ROADMAP.
  - **Espera você:** confirmar o R3 como botão da visão e dizer se a sombra do corpo em casa fica (uns 100 desenhos a mais, sem mudar o FPS).
- **Antes dela:** [Fase 19, Biomas baratos, árvores e céu vivo](plans/fase-19.md), **fechada em 2026-11-15 e na `main`** (PR #5, 2026-11-16), com o [Release 0.19.0](https://github.com/guitavaress/game-hub/releases/tag/v0.19.0) publicado em 2026-11-16 (zip de 83 MB): árvores feitas no Blender, o dia em gradiente, clima dinâmico com a chuva refeita, a floresta e o deserto, e os bairros crescendo com as horas.
  - **Fechamento (19.13, 2026-11-15):** bateria completa ok. No desktop (Alta, 200 jogos), a caminhada não caiu em relação ao começo da fase: 132 FPS antes e 136 agora, medidos na mesma hora. A chuva forte custa cerca de 1%. A cidade leva cerca de 1 s a mais para montar (de ~9,3 para ~10,2 s). Os números estão no [plano](plans/fase-19.md).
  - **Subetapa anterior:** 19.8 (2026-11-15, `b3dbf33`): a Sobrevivência vira deserto. Areia no chão e nas ruas, rochas maiores com areia por cima, nenhuma árvore, vento, **poeira** no lugar da chuva, névoa quente e leve, arcos no lugar dos prédios e passos com o som da neve. Capturas em `C:\Projetos\game-hub-referencias\fase-19\19.8\`. Antes, 19.7 (2026-11-14, `408c116`): a Aventura vira floresta. Grama no chão e nas ruas, calçada de pedra, árvores altas de mata (feitas no Blender) com árvores novas por baixo, rochas com musgo, pássaros cantando, folhas caindo na chuva, uma névoa verde leve e passos na grama. As portas viraram **arcos** no meio da mata (a recomendação); com prédios, as árvores só cabem nas vagas. Capturas das duas em `C:\Projetos\game-hub-referencias\fase-19\19.7\arcos\` e `...\19.7\predios\`.
  - **Antes dela:** 19.6.1 (2026-11-14, `8d187a6`): a janela na chuva. Dentro de casa, com chuva lá fora, o vidro mostra os riscos caindo e as gotas paradas e escorrendo (poucas na chuva fraca, muitas na forte; à noite elas pegam as luzes). A vista não entorta mais quando você anda pela sala ou chega perto do vidro. Capturas em `C:\Projetos\game-hub-referencias\fase-19\19.6.1\` (antes e depois do warp, nos três tempos). A janela ao vivo continua sendo uma fase própria ([A janela de verdade](ROADMAP.md#5-a-janela-de-verdade--feita-na-fase-23)).
  - **Antes ainda:** 19.6 (2026-11-14, `5a1e679`): o clima dinâmico. O tempo muda sozinho na cidade toda (limpo, nublado, chuva fraca, chuva forte), com passagens suaves; o céu fecha, o chão molha, a montanha neva (nevasca na chuva forte) e a janela da casa mostra o tempo fechado, com a chuva abafada lá dentro. **Esc › Som e vídeo › Clima** escolhe dinâmico ou um tempo fixo (o F9 saiu). Capturas em `C:\Projetos\game-hub-referencias\fase-19\19.6\`.
  - **Feita fora da ordem:** 19.9 (2026-11-14, `fe0f163`): o bairro cresce com as horas. Pela fatia das suas horas, cada bairro tem um nível de 0 a 3, e o nível dá mais terreno (vagas com o chão do bairro), não mais prédios. Sem horas (ou com menos de 10 h no total), a cidade fica igual. Veja no mapa (M). Capturas em `C:\Projetos\game-hub-referencias\fase-19\19.9\`. A revisão de risco achou dois problemas graves, **corrigidos** (`4f623eb`): com horas, a cidade não cresce mais (a mesma mureta, o mesmo metrô e a mesma montanha), e o mirante continua com a plataforma quando o RPG está no nível 3. O preço: o bairro cresce menos (nos 200 jogos falsos, o RPG vai de 24 para 27 zonas, e não mais para 30). Capturas da correção em `C:\Projetos\game-hub-referencias\fase-19\19.9-revisao\`.
  - **Espera você:** aprovar a 19.8 e a 19.7 (a casca ficou em arcos, decidida em 2026-11-15); aprovar a 19.6.1 (a chuva no vidro e a vista sem warp), a 19.6 e a 19.9 (dizer se o crescimento menor depois da correção basta, e se as vagas dos bairros sem bioma devem ganhar enfeites); repetir a medida da correção da 19.9 com você na frente da máquina (a da sessão ficou presa em 60 FPS, com e sem horas iguais); decidir quanto tempo o céu fica limpo (hoje 38%) e se a montanha volta a nevar sempre (hoje 28% do tempo); duas perguntas da chuva (o piso claro da praça não parece molhado; do alto não se vê a chuva caindo), com o custo de cada uma nas decisões da 19.6. Da 19.4, falta ainda medir o F8 das 16 às 19 h com o F3 aberto (veja o plano).
  - **Feita agora:** a 19.12 (2026-11-15, `00c91fe`): a montanha do RPG ganhou pinheiros e rochas na encosta, fora da trilha, do mirante e da vista da luneta. Dá para ver da praça, da trilha, do mirante e da janela da cabana. Custa cerca de 20% dos FPS na montanha (aceito por você). Capturas em `C:\Projetos\game-hub-referencias\fase-19\19.12\` (antes e depois). Antes dela, a 19.10 (`a8a2426`): o marco de cada bairro cresce com o nível de horas. A 19.13 (medida e fechamento) também está feita. A 19.11 (canto da divisa e bandeira na torre) está feita e juntada.
  - **Teste do modelo grátis (OpenCode):** o `free-coding` reprovou na 19.11 (ela passa ao Sonnet). O `free-reasoning` foi aprovado para pesquisa e texto com revisão: escreveu a ideia do [fork da NVIDIA](ideias/godot-fork-nvidia.md).
- **Esperando os amigos:** [Fase 18, Mostrar para amigos](plans/fase-18.md). O [Release 0.18.0](https://github.com/guitavaress/game-hub/releases/tag/v0.18.0) foi publicado em 2026-11-12 (PR #4 na `main`, tag `v0.18.0`, zip de 74 MB com o `.exe`, o `LEIA-ME.txt` e as 22 licenças).
  - **Falta:** 2 ou 3 amigos usarem e mandarem o resumo do botão "Contar o que achei". Cole o resumo (sem o nome) para um agente registrar no plano; aí a fase fecha.
- **Ainda espera você, de antes:**
  - **Abrir jogo só pelo hub, por sete dias.** Cada vez que for direto à Steam, anote o motivo em uma linha. É também o segundo dos [quatro sinais](ROADMAP.md#pronto-para-chamar-as-pessoas).
  - **A primeira visita fora de casa,** quando quiser: o notebook no 4G e o desktop em casa, pelo [roteiro](design/roteiro-visita-fora-de-casa-2026-12-24.md). Pede o seu ok para instalar a Tailscale.
- **Para fazer num dia só:** [Dia de conferência no desktop](plans/conferencia-desktop.md).
- **Feita (2026-11-10):** [Fase 17, O momento uau](plans/fase-17.md), na `main` (PR #3). As capturas de antes e depois ficam em `C:\Projetos\game-hub-referencias\uau\` (fora do repositório).
- **Decidido em 2026-11-02:** a [revisão da ROADMAP](revisao-roadmap-2026-11-02.md#decisões) e a [revisão de design](design/revisao-2026-11-02.md).

## O que falta
Lista montada sozinha pelo plugin **Tasks**: junta os `- [ ]` abertos dos planos. Clique no nome do arquivo para abrir. Sem o plugin, aparece só o texto da consulta: para instalar, Configurações › Plugins da comunidade › Procurar › "Tasks" › Instalar e Ativar.

**Nas fases**
```tasks
not done
path includes plans/fase-
description does not include ~~
group by filename
short mode
```

**No dia de conferência**
```tasks
not done
path includes plans/conferencia-desktop
short mode
```

## Linha do tempo
Datas tiradas dos commits. As próximas fases ainda não têm data: ali o tamanho das barras só mostra a ordem.

```mermaid
gantt
    title Game Hub, fase a fase
    dateFormat YYYY-MM-DD
    axisFormat %d/%m

    section Base
    Fases 1 a 6, andar, portal, cidade, launcher, amigos, dia e noite :done, f1, 2026-09-26, 2026-09-28
    Visual v2                        :done, v2, 2026-09-27, 2026-09-29

    section Mundo
    Fase 7 World Profile             :done, f7, 2026-09-30, 2026-10-06
    Fase 8 Escala                    :done, f8, 2026-10-05, 2026-10-07
    Fase 9 A casa                    :done, f9, 2026-10-06, 2026-10-11
    Fase 10 Acabamento               :done, f10, 2026-10-10, 2026-10-11
    Fase 11 Sensação e marcos        :done, f11, 2026-10-10, 2026-10-12
    Fase 12 Tema e controles         :done, f12, 2026-10-11, 2026-10-13
    Fase 13 Casa, parte 2            :done, f13, 2026-10-12, 2026-10-13

    section Plataforma
    Fase Linux                       :done, fl, 2026-10-04, 2026-10-20
    Fase 14 O hub no Omarchy         :done, f14, 2026-10-13, 2026-10-20

    section Biomas e leitura
    Fase 15 Primeiro bioma           :done, f15, 2026-10-17, 2026-11-03
    Fase 16 Leitura                  :done, f16, 2026-11-02, 2026-11-03

    section Uau
    Fase 17 O momento uau            :done, f17, 2026-11-02, 2026-11-10

    section Amigos
    Fase 18 Mostrar para amigos      :active, f18, 2026-11-10, 7d

    section Biomas e céu
    Fase 19 Biomas, árvores e céu    :done, f19, 2026-11-12, 2026-11-15

    section Visão
    Fase 20 Primeira e terceira pessoa :done, f20, 2026-11-16, 1d

    section Encontro
    Fase 21 Visitar amigos           :done, f21, 2026-11-16, 2026-11-29

    section Luz
    Fase 22 Luz de cinema            :done, f22, 2026-12-19, 1d

    section Casa na cidade
    Fase 23 A janela de verdade      :done, f23, 2026-12-20, 2026-12-22

    section Corpo
    Fase 24 O corpo com peso         :done, f24, 2026-12-22, 2026-12-23

    section Avatar
    Fase 25 Avatares sem limite      :done, f25, 2026-12-23, 2026-12-25

    section Vila
    Fase 26 A vila do RPG            :done, f26, 2026-12-26, 2026-12-27

    section Amigos vivos
    Fase 27 Amigos vivos             :done, f27, 2026-12-27, 2026-12-28

    section Centro
    Fase 28 O centro                 :done, f28, 2026-12-29, 2027-01-02

    section Próximas, sem data
    Galpões e telões                 :u29, after f28, 7d
    Sobrados coloridos               :u30, after u29, 5d
    A cidade tomada pela mata        :u31, after u30, 5d
    Torres de vidro                  :u32, after u31, 5d
    Visitar amigos pela internet     :u9, after u32, 7d
```
Ao fechar uma fase, troque `active` por `done` e acerte a data do fim. A fase que começar ganha uma linha com a data de início e sai de "Próximas".

## Rumo
- [ROADMAP](ROADMAP.md): para onde o projeto vai e em que ordem (a fonte única).
- [Ideias](ideias/README.md): a caixa de entrada, com a tabela [ideias.base](ideias/ideias.base).
- [Planos das fases](plans/README.md): um plano por fase, que também é a memória entre as sessões dos agentes.

## Referência
- [Plataforma](PLATAFORMA.md): Steam, Windows e Linux.
- Design: [storyboard](design/storyboard-brief.md), [revisão de 2026-11-02](design/revisao-2026-11-02.md), [revisão de 2026-10-10](design/revisao-2026-10-10.md), [bioma montanha](design/bioma-montanha.md), [addons](design/addons-2026-10-13.md), [exploração open source](design/exploracao-open-source-2026-10-15.md).

## Regras do cofre
1. **Ideia nova vai para `ideias/`**, com o modelo "ideia". Ideia não é tarefa: só vira trabalho quando entra na ROADMAP como fase.
2. **Não edite `plans/` de uma fase em andamento:** os agentes marcam os `[x]` lá.
3. **Imagem colada vai para `_anexos/`**, que fica fora do git. Capa de jogo nunca entra no repositório (ele é público).
4. **Links no formato `[texto](arquivo.md)`**, que já é o padrão deste cofre: assim eles funcionam no GitHub e para os agentes.
