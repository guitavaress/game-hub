# Fase 25: Avatares sem limite

**Status:** feita (2026-12-25), na `main` pelo PR #19, com os Releases [0.25.0](https://github.com/guitavaress/game-hub/releases/tag/v0.25.0) e [0.25.1](https://github.com/guitavaress/game-hub/releases/tag/v0.25.1). As decisões saíram do grilling de 2026-12-23 (quatro rodadas), e no mesmo dia o dono pediu a fase inteira.
**Branch:** `fase-25`, criada da `main` em `036a35c` (depois do Release 0.24.0).

## Para o dono (até 10 linhas)
- **O que você vai ver:** o espelho da casa vira um Provador com três abas. **Personagens** traz 16 avatares prontos (o astronauta, o tigre, o esqueleto), **Montar** faz uma pessoa do seu jeito, e **Trazer** abre um arquivo seu.
- **O rosto vive:** o avatar pisca, e a boca mexe com a voz.
- **Os amigos:** cada holograma vira um personagem, com a foto e o nome acima da cabeça, na metade do tamanho de antes. Depois de um encontro, o holograma do amigo usa o avatar que ele escolheu.
- **O brilho exagerado:** achei três causas, e o conserto é uma das primeiras entregas (25.2).
- **Uma versão só:** a 0.25.0 sai com as três abas (o seu pedido de 2026-12-24; o plano previa duas).
- **Agora:** tudo pronto. Falta o seu teste manual, no fim deste plano.
- **Decisões que esperam você:** nenhuma.

## Contexto
É o [item 12 da ROADMAP](../ROADMAP.md#12-avatares-sem-limite). Hoje o avatar é um corpo só, facetado, com cinco cores. A Fase 24 deixou o esqueleto e os movimentos no padrão humanoide, e a amostra provou que eles servem em corpos muito diferentes.

A fase troca o "corpo com cores" por uma **receita** que pode ser um personagem, uma pessoa montada ou um arquivo trazido. Você, as visitas e os hologramas continuam usando a mesma peça (`AvatarBody`).

- **O spec** (as histórias de usuário): [fase-25-spec.md](fase-25-spec.md).
- **As palavras** (avatar, personagem, galeria, avatar montado, avatar trazido, acabamento, plaquinha, provador): [GLOSSARIO.md](../GLOSSARIO.md#o-avatar).
- **O estudo** dos estilos, das licenças e da amostra: [estudo-avatares-2026-12-23.md](../design/estudo-avatares-2026-12-23.md).
- **O protótipo:** a branch local `prototipo/fase-25` (worktree `prototipo-25`), que nunca vai para a `main`. Os conversores de `prototipo/*.py` são o ponto de partida das 25.3 e 25.12.
- **Fora do repositório:** `C:\Projetos\game-hub-referencias\fase-25\amostra\`, com os arquivos baixados, as fotos e o `ABRIR_AMOSTRA.bat`. São dados de fora: abrem com `--disable-autoexec` no Blender e `-I` no Python.

## Pronto quando
- **A galeria:** os 16 personagens e o Clássico se escolhem no Provador, andam, fazem os seis gestos, deitam na cama e aparecem no espelho, na 1ª e na 3ª pessoa.
- **O brilho:** no espelho, às 16h, no máximo 2% do corpo de qualquer personagem fica em branco puro. Às 22h, a faixa escura do alto do vidro marca no máximo 35 de 255 (hoje marca 139; sem a barra de luz, 20).
- **O rosto:** todo personagem que tem as formas pisca, e a boca acompanha a voz de quem fala no encontro.
- **O Montar:** dá para fazer dois avatares bem diferentes, e o amigo vê o mesmo avatar no encontro.
- **O Trazer:** um VRM do VRoid anda na 1ª e na 3ª pessoa, com o cabelo balançando na Alta. Um arquivo fora dos limites é recusado com o motivo na tela.
- **Os amigos:** o holograma é um personagem estável. Depois de um encontro, ele usa o avatar escolhido pelo amigo, também com o hub reaberto.
- **A plaquinha:** foto e nome na metade do tamanho de hoje, com a opção de desligar em Esc › Configurações › Amigos.
- **A rede:** só a receita viaja, conferida campo a campo. Um hub de outra versão é recusado com o aviso de hoje.
- **O tamanho:** o pacote cresce no máximo 60 MB no total (a galeria importada mediu 40 MB na amostra).
- **A medida:** `medir_desempenho` e `medir_encontro_casa` (4 pessoas) no desktop, na Alta, antes e depois, em rodadas alternadas. O número é mostrado.
- **Os testes:** a bateria completa e a `--matriz` passam, e cada recurso novo tem o seu `check_*`.

## O que a amostra provou (2026-12-23)

### O brilho exagerado
Nenhum personagem tem material que brilha sozinho. São três causas somadas:
1. **A pintura clara demais.** Os avatares do VRChat são pintados para um mundo sem luz. Um branco real reflete cerca de 80% da luz. O esqueleto e o pinguim têm partes em 100%, e o AstroNacho, o fantasma e o astronauta têm mais da metade do corpo acima de 50%.
2. **O filme do espelho corta os claros.** A tela escondida do reflexo usa `TONE_MAPPER_LINEAR`: tudo o que passa do branco vira branco chapado. O corpo de hoje, de cores médias, nunca mostrou isso.
3. **O halo da barra de luz.** À noite, o brilho largo da Fase 22 espalha a `MirrorSconce` por cima do vidro, e um véu cobre qualquer avatar, até o de hoje. Sem a barra, a imagem fica limpa. Com 30% da força, o véu quase não muda (107 contra 139).

**O que foi testado:** baixar a pintura até um teto de 0,55 ajuda na rua e pouco no espelho. No espelho, a curva suave (`TONE_MAPPER_REINHARDT`, branco 3,0, exposição 1,35) devolve os detalhes. As fotos estão em `amostra\brilho\`.

### O resto
- **Os movimentos servem em todos:** os 16 personagens e os corpos de gente param, andam e acenam com os clipes da Fase 24.
- **A Godot lê VRM sem addon:** o `GLTFDocument` abriu três VRM 0.x em 25 a 97 ms, com os dados do VRM à mão em `GLTFState.json`. O balanço do cabelo também é da Godot (`SpringBoneSimulator3D`).
- **A receita cabe na rede de hoje:** a maior receita do Montar mede 416 bytes, com as peças num `PackedByteArray`. O teto atual é 640.
- **A voz já tem um medidor:** o `AudioStreamPlaybackOpus.get_chunk_max()` dá a força de cada pessoa, sem conta nova.
- **A roupa acompanha o corpo:** o corpo e as roupas do MakeHuman mantêm o número de pontos em quatro formas. O esqueleto muda junto.
- **Peças soltas de pacotes diferentes se atravessam.** Só um conjunto inteiro foi conferido.
- **Os dedos:** os clipes só mexem o polegar e o indicador, que fica esticado nos corpos com cinco dedos.

## Decisões de arquitetura
- **A receita (`AvatarSpec`) cresce, e a de hoje continua valendo.** Formato 2:
  - `body`: `human` (o Clássico), o nome de um personagem, ou `man`/`woman` (o avatar montado).
  - `colors`: as cinco de hoje mais `outfit`, `shoes` e `hat`, no máximo 8.
  - `finish` (0 a 4) e `walk` (0 a 3): números que **não mudam nunca**, porque são contrato de rede, como os gestos.
  - `parts`: um `PackedByteArray` de até 16 números, só no avatar montado (forma, altura, rosto, seis controles, sobrancelha, cabelo, conjunto, calçado, chapéu).
  - A receita da versão 1 lê como Clássico, com as cores salvas. O que não se conhece vira o padrão, campo a campo.
  Descartado: mandar o nome de cada peça em texto (passa do teto de rede).
- **Uma peça nova é dona de "quem usa qual avatar": o autoload `Avatars`.** Por fora, ela oferece só:
  - `get_mine()`, `set_mine(spec)` e o sinal `mine_changed`;
  - `network_recipe()`: a receita que o amigo recebe (nunca o arquivo trazido);
  - `recipe_for_friend(steam_id)`, `remember_friend(steam_id, recipe)` e o sinal `friend_changed(steam_id)`;
  - a fila "Meus avatares" (ler, guardar, apagar).

  Por dentro, o avatar em uso continua no `config.cfg`, pelo `AppConfig`. A fila e as receitas dos amigos ficam em `user://avatars/`, em JSON conferido na leitura. O jogador, o Provador, o encontro e os hologramas perguntam a ela.
  Descartado: guardar tudo no `config.cfg` (ele é editado à mão e cresceria com os amigos).
- **O `AvatarBody` continua sendo a porta única.** Quem usa o corpo só troca a receita (`apply_spec`), e ele refaz o modelo por dentro, com os modificadores, a sombra e as camadas. A escolha entre galeria, montado e trazido mora numa peça interna (`avatar_model.gd`). O modelo novo carrega em segundo plano, e o corpo antigo fica até ele chegar.
  A troca de camada continua só no `_swap` (o defeito de luz da 24.1).
- **A galeria é dado:** `profiles/avatar_gallery.tres`, com um `AvatarCharacter` por personagem (nome, arquivo, altura, retrato, formas do rosto, licença). Personagem novo é uma linha a mais, sem código.
- **A conversão mora em `tools/blender/`,** refazível, com as fontes fora do repositório. Ela entrega o esqueleto humanoide, os pés no chão, o centro no quadril, a altura entre 1,55 e 1,95 m e as imagens de até 1024 px.
  - **O teto da pintura** entra ali, como um fator de cor no material: a parte mais clara reflete no máximo 55%. A imagem não é regravada. O avatar trazido passa pela mesma conta ao abrir.
- **A câmera do jogador fica na altura dos olhos do avatar** (mudou em 2026-12-25, depois do Release; antes ela ficava sempre em 1,6 m).
- **A cabeça na 1ª pessoa:** todo modelo novo traz uma segunda malha sem os triângulos do pescoço e da cabeça, e o corpo mostra essa enquanto a cabeça está escondida. O Clássico continua encolhendo o osso do pescoço.
  Descartado: só encolher o osso. Num capacete ou numa cabeça larga, a malha estica da gola ao pescoço e tapa as pernas (revisão da 25.1).
- **O espelho ganha um filme com curva suave e uma barra que não vela o vidro.** O brilho largo da cidade não muda.
- **O rosto é uma peça só (`avatar_face.gd`):** ela pisca sozinha e recebe a força da voz de 0 a 1. O personagem sem formas no rosto fica como é (Cyberpal, MushroomFairy, UrbanTV). O astronauta troca a boca por uma luz no capacete.
- **A plaquinha é um componente só (`components/name_plate/`),** para hologramas e visitas. O nome e a foto vêm sempre da **sua** lista de amigos da Steam, e nunca da rede.
- **O encontro reconhece o amigo por um carimbo, e não pelo SteamID aberto.** Cada hub manda um resumo SHA-256 do código do encontro com o seu SteamID. Quem já tem aquele amigo na lista faz a mesma conta e reconhece.
  - `VERSION` sobe de 3 para 4. `HELLO`, `WELCOME` e `PEER_JOINED` ganham o carimbo (3 bytes desde a 25.9.1, ou vazio sem Steam ou com os amigos desligados).
  - Só a receita de quem está na sua lista é guardada. Visita desconhecida aparece como "Visita", sem foto.
  Descartado: mandar o SteamID em claro (um visitante veria o dos outros). Com 16 bytes, a revisão de risco achou o SteamID a partir do carimbo em 12 minutos de conta, testando todas as contas possíveis. Com 3, cada carimbo serve a umas 256 contas, e a chance de um estranho parecer seu amigo é de 1 em 56 mil (com 300 amigos).
  **A plaquinha é uma dica, e não uma prova de quem é:** quem está na mesma rede, com o código da casa e um hub modificado, pode copiar o carimbo de um amigo que saiu. O estrago é um nome errado naquele encontro; o avatar guardado do amigo não muda (25.9.1).
- **O sorteio do holograma é estável:** sai do `steam_id`, então o mesmo amigo tem sempre o mesmo personagem até o hub conhecer a escolha dele.
- **O avatar montado é feito de módulos do mesmo molde.** A cabeça, os conjuntos (já com a pele que aparece), os calçados, os cabelos e os chapéus nascem do mesmo corpo do MakeHuman e dividem o esqueleto. Assim nenhuma pele fura a roupa.
  - As quatro formas viram formas de mistura em cada módulo, com a altura igualada antes, e uma tabela com a posição das juntas por forma. A 25.12 prova isso; se falhar, a saída é um arquivo por forma.
- **O arquivo trazido é dado de fora.** O leitor confere antes de montar: só GLB num arquivo único (nenhum endereço externo), até 100 MB, 150 mil triângulos, 512 ossos, 32 materiais e 64 imagens de até 4096 px. Ele lê VRM 0.x e 1.0, fica só no seu computador e mostra a licença que está no arquivo.
  Descartado: o godot-vrm (abre torto na 4.7.2 com o hub rodando, e o balanço dele é lento).
- **No Provador, o avatar vira para você** e gira com o mouse ou o analógico direito. A câmera vai para o lugar do Provador, como hoje, e não se mexe mais (Pronto para VR).

## Subetapas
**Os portões:** a galeria anda inteira, com o pedido do dono de 2026-12-23. A 25.12 esperou um "segue" próprio, que veio em 2026-12-24. Na mesma madrugada, o dono autorizou o merge na `main` e o Release quando a fase inteira acabar: sai um só, o 0.25.0, com tudo.

A coordenadora dispara cada subetapa quando a anterior passa nos testes e nomeia a aba (`<trilha> · 25.N <assunto> (<modelo>)`). No máximo dois workers grandes ao mesmo tempo, cada um no seu worktree. As trilhas se juntam na `fase-25`, com a bateria completa a cada junção.

- **Trilha A (a receita, o Provador e os amigos):** 25.1 → 25.7 → 25.4 → 25.8 → 25.9 → 25.9.1 → 25.10 → 25.11, e depois 25.14 → 25.15 → 25.16 → 25.18.
- **Trilha B (modelos, luz e corpo):** 25.2 → 25.3 → 25.5 → 25.6, e depois 25.12 → 25.13 → 25.17 → 25.19 → 25.20 → 25.20.1 → 25.21.
- **As esperas:** a 25.3 espera a 25.1; a 25.4 espera a 25.2 e a 25.3; a 25.8 espera a 25.3; a 25.9 espera a 25.6; a 25.14 espera a 25.13; a 25.17 anda junto com a 25.13 (mudou em 2026-12-24: o arquivo novo dela não depende do Montar; o que as duas mudam no `avatar_model.gd` entra na 25.14); a 25.18 espera a 25.17; a 25.16 saiu da fila do Montar e anda junto com a 25.18, no mesmo worktree, porque a aba Trazer guarda o avatar nela (mudou em 2026-12-24). A 25.12 pode começar com a galeria ainda em andamento.

**Parte 1: a galeria (Release 0.25.0)**
- [x] **25.1 A receita e a porta única** — `73d3b14`, 2026-12-23 (grande: contrato e dado salvo · Opus, worker · high · trilha A · revisão de risco)
  - Faz: o formato 2 do `AvatarSpec`; o autoload `Avatars`; o catálogo da galeria com o Clássico e um personagem (o astronauta) para provar o caminho; o `AvatarBody` que troca de modelo com o hub rodando.
    - Quem já usa o hub continua com o corpo e as cores salvas. Um `config.cfg` novo começa com o astronauta.
    - Nada muda na tela de quem já usa o hub.
  - Arquivos: `profiles/avatar_spec.gd`, `profiles/avatar_character.gd` e `avatar_gallery.gd`/`.tres` (novos), `autoload/avatars.gd` (novo), `autoload/app_config.gd`, `components/avatar/avatar_body.gd`, `components/avatar/avatar_model.gd` (novo), `player/player_avatar.gd`, `components/remote_avatar/remote_avatar.gd`, `project.godot`.
  - Teste: `tests/check_avatars.gd` (novo):
    - a receita 1 vira Clássico com as mesmas cores; campo estranho vira o padrão;
    - ida e volta pelo `config.cfg`; o JSON quebrado de `user://avatars/` não derruba nada;
    - trocar de corpo dez vezes não deixa nó sobrando, e os modificadores ficam na ordem fixa.
    - Mais `check_avatar`, `check_player_avatar`, `check_remote_avatar`, `check_mirror` e a prova com janela da troca de casa.
  - Manual: abrir o hub e ver o avatar de sempre, com as mesmas cores.
  - Commit: `Fase 25.1: A receita do avatar e a porta única`
- [x] **25.2 A luz do espelho** — `ff29a2e`, 2026-12-23 (grande: luz e tela do reflexo · Opus, worker · high · trilha B)
  - Faz: a curva suave no filme do reflexo; a barra do espelho sem o halo por cima do vidro; uma luz de frente, fraca, para o rosto não ficar no escuro à noite. Vale no loft e na cabana, na Leve, na Média e na Alta.
  - Arquivos: `worlds/home/home_mirror.gd`, `worlds/home/home_mirror.gdshader`, `tests/check_mirror.gd`.
  - Teste: `check_mirror` confere o filme e a luz. Uma medida com janela compara antes e depois às 16h e às 22h, com o Clássico, o astronauta e o esqueleto (os números do "Pronto quando").
  - Manual: à noite, olhar o espelho: a imagem fica limpa, sem véu.
  - Commit: `Fase 25.2: A luz do espelho`
- [x] **25.3 Os 16 personagens** — `4df0bb9`, 2026-12-23 (grande: modelos 3D · Opus, worker · high · trilha B)
  - Faz: os conversores refazíveis (o do VRM e o do astronauta), os 16 `.glb`, os retratos da grade e as linhas do catálogo.
    - A lista: Astronauta branco, AstroNacho, CoolTiger, BotBunny, GoodKnight, UrbanTV, MushroomFairy (se a ponta do pé ficar feia, entra o Teddy), YetiDude, MeganTheFox, Cyberpal, SportMecha, GhostPumpking, CuteSaurus, ChillPenguin, Avocado e Skelly.
    - O teto da pintura, o yeti no centro do corpo e os `mipmaps` ligados nas imagens.
    - A licença: a ficha de cada um no `LICENSE.txt` da pasta, e o crédito no README.
  - Arquivos: `tools/blender/avatar_vrm.py`, `tools/blender/avatar_astronauta.py`, `tools/gerar_retratos.gd` (novos), `assets/models/avatar/personagens/` (novo), `profiles/avatar_gallery.tres`, `README.md`.
  - Teste: `tests/check_gallery.gd` (novo): em cada personagem, os ossos do hub existem, a altura fica na faixa, os pés tocam o chão, nada passa do teto de triângulos e de imagem, e o retrato existe. O total da pasta importada cabe em 42 MB.
  - Manual: uma folha com os 16 parados, andando e no espelho.
  - Commit: `Fase 25.3: Os 16 personagens da galeria`
- [x] **25.4 O Provador e a aba Personagens** — `71c9a81`, 2026-12-23 (grande: interface e câmera · Opus, worker · high · trilha A)
  - Faz: o Provador com a grade de retratos; escolher troca na hora; o avatar vira para você e gira. No Clássico, as cores de hoje continuam ali. As abas Montar e Trazer só aparecem quando ficam prontas.
  - Arquivos: `ui/avatar_panel.gd` (vira a moldura das abas), `ui/avatar_tab_characters.gd` (novo), `worlds/home/home_mirror.gd`, `player/player_avatar.gd`.
  - Teste: `check_avatar_panel` (a grade com o mouse e com o controle, o foco que não se perde, a escolha salva) e `check_theme`. Conferir a 1ª e a 3ª pessoa, o HUD escondido e o hub dormindo com o Provador aberto.
  - Manual: E no espelho, escolher o tigre, girar, sair e andar.
  - Commit: `Fase 25.4: O Provador e a galeria`
- [x] **25.5 As mãos e o piscar** — `ea5ab64`, 2026-12-23 (grande: esqueleto e movimento · Opus, worker · high · trilha B)
  - Faz: os cinco dedos relaxados em qualquer corpo, com o indicador esticado só no gesto de apontar; o piscar sozinho, a cada 3 a 6 segundos, fora de compasso entre as pessoas.
  - Arquivos: `components/avatar/avatar_face.gd` (novo), `components/avatar/avatar_clips.gd`, `components/avatar/avatar_hand.gd`, `components/avatar/avatar_body.gd`.
  - Teste: `tests/check_avatar_face.gd` (novo): pisca e abre de novo; sem formas, não faz nada e não avisa erro. `check_gestos` e `check_avatar` continuam passando.
  - Manual: no espelho, o avatar pisca, e a mão parada parece mão.
  - Commit: `Fase 25.5: As mãos e o piscar`
- [x] **25.6 A boca com a voz** — `f36a88c`, 2026-12-23 (pequena · Sonnet, worker · medium · trilha B)
  - Faz: a boca segue a força da voz de cada visita e a sua (no espelho, só com o microfone aberto). O astronauta acende o capacete no lugar. Nada muda na rede.
  - Arquivos: `autoload/voice/voice_speaker.gd` e `autoload/voice.gd` (a força, de 0 a 1), `components/avatar/avatar_face.gd`, `components/remote_avatar/remote_avatar.gd`, `player/player_avatar.gd`.
  - Teste: `check_voice` (silêncio dá 0, fala dá mais que 0, sair zera) e `check_remote_avatar`.
  - Manual: um encontro com duas janelas; falar numa e ver a boca na outra.
  - Commit: `Fase 25.6: A boca com a voz`
- [x] **25.7 A plaquinha** — `18a926f`, 2026-12-23 (pequena · Sonnet, worker · medium · trilha A)
  - Faz: a foto ao lado do nome, na metade do tamanho de hoje; a opção "Foto e nome acima dos amigos" em Configurações › Amigos, ligada de fábrica. Desligada, some tudo acima da cabeça, e olhar para o amigo ainda mostra o cartão de baixo. Quando uma plaquinha cobre a outra, a mais longe esmaece.
  - Arquivos: `components/name_plate/name_plate.gd` (novo), `components/friend_npc/friend_npc.gd`, `autoload/app_config.gd`, `ui/settings_view.gd`.
  - Teste: `tests/check_name_plate.gd` (novo), `check_holograms`, `check_theme`. Os valores de partida são os do protótipo.
  - Manual: na praça, ligar e desligar a opção.
  - Commit: `Fase 25.7: A plaquinha`
- [x] **25.8 Os hologramas variados** — `d50c0e9`, 2026-12-23 (pequena · Sonnet, worker · medium · trilha A)
  - Faz: cada amigo vira um personagem da galeria, sorteado pelo `steam_id`, na praça e na porta dos jogos. A foto sai do rosto e fica só na plaquinha.
  - Arquivos: `components/friend_npc/friend_npc.gd`, `components/friend_npc/hologram.gdshader`, `autoload/avatars.gd`.
  - Teste: `check_holograms`: o mesmo amigo tem sempre o mesmo personagem, e 30 amigos falsos usam pelo menos 10 personagens diferentes. O custo da praça com 10 amigos, antes e depois.
  - Manual: a praça com vários amigos.
  - Commit: `Fase 25.8: Os hologramas variados`
- [x] **25.9 O encontro reconhece o amigo** — `926acbb`, 2026-12-24 (grande: rede e dado salvo · Opus, worker · high · trilha A · revisão de risco)
  - Faz: o carimbo e a versão 4 do protocolo; a plaquinha nas visitas; a receita do amigo guardada depois do encontro e usada no holograma dele, já na praça e com o hub reaberto.
  - Arquivos: `autoload/meeting/meeting_protocol.gd`, `autoload/meeting/meeting_session.gd`, `autoload/meeting.gd`, `autoload/avatars.gd`, `ui/meeting_view.gd`, `components/remote_avatar/remote_avatar.gd`.
  - Teste: `check_meeting` e `check_avatars`:
    - carimbo de tamanho errado, repetido ou de quem não é amigo; receita grande demais; versão 3 contra 4;
    - nada é guardado de quem não está na lista; o SteamID não aparece no pacote nem no log;
    - três visitas com a maior receita cabem no pacote de boas-vindas.
  - Manual: encontro entre o desktop e o notebook; depois, o holograma do amigo na praça.
  - Commit: `Fase 25.9: O encontro reconhece o amigo`
- [x] **25.9.1 A troca de avatar na visita** — `67e4c08`, 2026-12-24 (grande: rede · Opus, worker · high · trilha A · revisão curta)
  - Por quê: quem troca de avatar no meio do encontro continua com o antigo para os outros. Na versão 4, ainda não lançada, a mensagem nova sai de graça; depois do Release, pediria a versão 5. Entram junto os consertos da revisão de risco da 25.9.
  - Faz: a troca aparece para todos em até 2 s, e quem entra depois vê o avatar novo; o carimbo de 3 bytes; por encontro, só o primeiro número de visita reconhecido como um amigo grava o avatar dele, no máximo ao chegar e ao sair; com os amigos desligados, o hub não manda carimbo.
  - Arquivos: os da 25.9.
  - Teste: `check_meeting`, `check_home_visit` e `check_avatars`: troca fora de hora, de quem não está presente, estragada, repetida e em rajada; a impostora com o carimbo da amiga que saiu não muda o avatar guardado.
  - Commit: `Fase 25.9.1: A troca de avatar na visita`
  - **Resultado (2026-12-24):** a revisão aprovou, e as provas antigas agora falham em enganar o hub. Aceitos: quem troca duas vezes e sai em menos de 2 s perde a última troca; e uma casa mal-intencionada (na mesma rede, com o código) ainda deixa a visita lenta, entrando e saindo sem parar, mas não faz gravar nada.
- [x] **25.10 Os acabamentos** — `5e46104`, 2026-12-23 (grande: shader · Opus, worker · high · trilha A)
  - Faz: neon, ouro, argila e contorno de desenho, em qualquer avatar, escolhidos numa linha comum às abas. O amigo vê o seu acabamento. O recorte do cabelo e da roupa continua valendo, e o neon brilha sem velar a tela.
  - Arquivos: `components/avatar/avatar_finish.gd` e `.gdshader` (novos), `components/avatar/avatar_model.gd`, `ui/avatar_panel.gd`.
  - Teste: `tests/check_avatar_finish.gd` (novo): os cinco números, a troca que volta ao original, e a cabeça escondida na 1ª pessoa. Captura de quatro personagens nos quatro acabamentos, às 13h e às 22h.
  - Manual: o astronauta de ouro na praça.
  - Commit: `Fase 25.10: Os acabamentos`
- [x] **25.11 A medida e o Release 0.25.0** — `6c82035`, 2026-12-25 (pequena · coordenadora · trilha A)
  - Faz: a bateria completa, a `--matriz`, a prova da troca de casa, as medidas antes e depois, o tamanho do pacote, o README, a ROADMAP e o Início. O merge e o Release só quando o dono pedir.
  - Commit: `Fase 25.11: A medida da galeria`
  - **A medida** (desktop, Alta, 200 jogos, 1600 × 900, sem vsync, três rodadas alternadas; mediana do FPS médio, a `main` contra a fase já com o Trazer e as peças do Montar):

    | Trecho | 13h | 22h |
    |---|---|---|
    | Rua | 238 → 230 (−3%) | 212 → 207 (−2%) |
    | Casa | 248 → 247 (0%) | 217 → 206 (−5%) |
    | Espelho | 266 → 271 (+2%) | 231 → 235 (+2%) |
    | Montanha | 325 → 320 (−1%) | 285 → 275 (−3%) |

    O encontro com quatro pessoas: 202 → 199 (−1,5%). Uma rodada muda sozinha até 10%, então a diferença está perto do ruído. A montagem da cidade ficou igual (8,4 → 8,5 s).
  - **O pacote com a galeria:** o zip foi de 90 para 116 MB (+27 MB). O tamanho final é medido na 25.21, com o Montar.
  - **Achado:** a trava do pacote confundia a lista de triângulos de um modelo com uma chave da Steam e recusava o zip. Corrigido na 25.11.1, com teste.

**Parte 2: o Montar**
- [x] **25.12 A prova do Montar** — `e1220c9`, 2026-12-23 (grande: protótipo e portão · Opus, worker · high · trilha B)
  - Faz: um homem e uma mulher do MakeHuman com o rosto caprichado, no protótipo. Nada vai para a `fase-25`. Ela responde:
    1. **O rosto:** a sobrancelha, a borda do cabelo, a pele, os dentes e o tanto que a boca abre.
    2. **As quatro formas** com o esqueleto acompanhando, andando e sentando, sem rasgar a roupa.
    3. **Os seis controles do rosto** (olhos, nariz, boca, queixo, maxilar e bochechas): funcionam ou ficam só os seis rostos prontos.
    4. **Os oito conjuntos,** escolhidos entre os do pacote, cada um conferido nos dois corpos e nas quatro formas.
    5. **O peso** de tudo no pacote.
  - Entrega: folhas de foto, a amostra jogável atualizada e o veredito por pergunta.
  - **Marco do dono:** ver o rosto e as roupas e dizer "segue" ou o que ajustar.
- [x] **25.13 As peças do Montar** — `97ad2b2`, 2026-12-25 (grande: modelos 3D · Opus, worker · high · trilha B)
  - Faz: o conversor refazível e os módulos: 2 corpos, 6 rostos por corpo, 6 peles, 10 cabelos, 8 conjuntos, calçados e chapéus, com a tabela das juntas.
    - A ficha de licença é lida **por peça**. A `culturalibre_heroine_boots_4` (CC-BY) fica fora.
  - Arquivos: `tools/blender/avatar_montar.py` (novo), `assets/models/avatar/montar/` (novo), `profiles/avatar_parts.gd`/`.tres` (novos), `README.md`.
  - Teste: `tests/check_avatar_parts.gd` (novo): toda peça tem o mesmo esqueleto, as formas e a licença anotada. A pasta importada cabe em 18 MB.
  - Commit: `Fase 25.13: As peças do Montar`
  - **Ficou assim:** 2 corpos, 4 formas, 6 rostos por corpo, 6 peles, 10 cabelos, 8 sobrancelhas, 8 roupas, 6 calçados, 3 chapéus e 6 controles do rosto. A pasta importada tem 24,1 MB, com teto de 25: peça nova com pintura grande pede uma decisão.
  - **Fica assim:** de muito perto sobra um pontinho de pele em algumas roupas (até 15 mm), e a barra da saia e do short dobra dura nos gestos sentados. A pessoa montada faz 8 desenhos a 10 m, contra 1 a 3 da galeria: juntar é da 25.14.
- [x] **25.14 O corpo montado** — `8f25238`, 2026-12-25 (grande: geometria e contrato · Opus, worker · high · trilha A · revisão de risco)
  - Faz: a receita vira um corpo: módulos, forma, altura, rosto e cores. Os números das peças ficam fixos.
  - Arquivos: `components/avatar/avatar_builder.gd` (novo), `components/avatar/avatar_model.gd`, `profiles/avatar_spec.gd`, `autoload/meeting/meeting_protocol.gd`.
  - Teste: `tests/check_avatar_builder.gd` (novo): os extremos de cada campo, um número que não existe, a mesma receita nos dois lados da rede e o tamanho máximo. Os pés no chão nas quatro formas.
  - Commit: `Fase 25.14: O corpo montado`
  - **Os consertos (25.14.1, `4345977`):** a revisão de risco achou dois defeitos graves. Uma peça que não abre derrubava o hub do pacote, e a visita montada surgia sem cabelo. Agora a peça estragada vira a peça padrão, e a visita surge e some inteira.
  - **Fica assim:** no holograma, com o fedora e o cabelo comprido, sobram pontinhas claras na aba. A mulher de 1,55 m, a 30 quadros, para até 7 cm antes do puxador, e a porta abre igual. Num pulo, a coxa aparece um pouco pela saia. A primeira pessoa montada da sessão custa um quadro de 26 ms. Enquanto uma visita montada surge (0,6 s), um vidro ou um holograma atrás dela some no recorte do corpo.
- [x] **25.15 A aba Montar** — `ab3a019`, 2026-12-25 (grande: interface · Opus, worker · high · trilha A)
  - Faz: Corpo, Rosto, Cabelo, Roupa e Cores, em páginas curtas, com cores prontas e um botão "Sortear". Tudo pelo mouse e pelo controle.
  - Arquivos: `ui/avatar_tab_build.gd` (novo), `ui/avatar_panel.gd`.
  - Teste: `check_avatar_panel` e `check_theme`.
  - Manual: montar uma pessoa parecida com você.
  - Commit: `Fase 25.15: A aba Montar`
  - **Ficou assim:** são cinco páginas curtas. Quem abre pela primeira vez vê uma pessoa sorteada, e nada muda até clicar em "Usar esta pessoa". A 25.15.1 (`81a0e69`) junta as gravações do `config.cfg` numa só.
  - **Fica assim:** na primeira vez que cada página abre, um quadro leva até 34 ms. O rosto aparece pequeno no espelho: a ideia de um retrato ao lado está em [docs/ideias](../ideias/camera-perto-do-rosto.md).
- [x] **25.16 Meus avatares** — `532e9a1`, 2026-12-25 (pequena · Sonnet, worker · medium · trilha A)
  - Faz: a fila com 6 lugares no Provador, com retrato, para guardar, usar e apagar (apagar pede confirmação).
  - Arquivos: `autoload/avatars.gd`, `ui/avatar_closet.gd` (novo), `ui/avatar_panel.gd`.
  - Teste: `check_avatars` e `check_avatar_panel`: cheio, vazio e com o arquivo estragado.
  - Commit: `Fase 25.16: Meus avatares`

**Parte 3: o Trazer**
- [x] **25.17 Ler um VRM** — `78044f1`, 2026-12-24 (grande: arquivo de fora · Opus, worker · high · trilha B · revisão de risco)
  - Faz: o leitor confere o arquivo, traduz os ossos do VRM 0.x e 1.0 para os do hub, traz o piscar e a boca, aplica o teto da pintura e devolve o corpo ou o motivo da recusa.
  - Arquivos: `components/avatar/vrm_reader.gd` (novo), `components/avatar/avatar_model.gd`.
  - Teste: `tests/check_vrm.gd` (novo), com arquivos pequenos gerados pelo próprio teste: cortado no meio, com endereço externo, com números absurdos, sem os ossos e acima de cada limite. Fora da bateria, os 15 VRM da amostra e um VRM 1.0.
  - Commit: `Fase 25.17: Ler um VRM`
  - **A revisão de risco** achou quatro graves, corrigidos na 25.17.1 (`78044f1`): fechar o hub no meio da leitura deixava o programa preso; um esqueleto torto era aceito sem corpo; uma imagem que mentia o tamanho gastava 1 GB de memória; e um arquivo feito para travar levava minutos. O prazo subiu para 15 s na 25.17.2, por causa do notebook.
  - **Fica assim:** imagem WebP é recusada; um arquivo com os pesos todos zerados abre com os pés 10 cm abaixo do chão; não foi medido no notebook nem no Linux.
- [x] **25.18 A aba Trazer** — `7a9e854`, 2026-12-25 (pequena · Sonnet, worker · medium · trilha A)
  - Faz: o botão que abre a janela de arquivos, a cópia em `user://avatars/`, o nome e a licença do arquivo na tela, a recusa explicada e o lugar na fila. Um aviso diz que o amigo vê o seu último avatar do hub.
  - Arquivos: `ui/avatar_tab_import.gd` (novo), `autoload/avatars.gd`.
  - Teste: `check_avatar_panel` e `check_avatars`: a receita da rede nunca cita o arquivo; apagar da fila apaga a cópia.
  - Manual: trazer um avatar do VRoid Studio.
  - Commit: `Fase 25.18: A aba Trazer`
  - **Os acertos:** a 25.18.1 fez o retrato encher o lugar da fila e alinhou as linhas do Provador; na 25.18.2, o estúdio de retratos passou a existir só enquanto há foto a tirar.
  - **Falta provar à mão:** a janela de arquivos do Windows e do Linux com o hub em tela cheia, um controle de verdade e um arquivo saído agora do VRoid Studio.
- [x] **25.19 O cabelo que balança** — `6c880b2`, 2026-12-25 (grande: física no corpo · Opus, worker · medium · trilha B)
  - Faz: o balanço do cabelo e da roupa do VRM no `SpringBoneSimulator3D`, só na Alta e só perto da câmera. Vale para o avatar trazido e para os personagens que têm esses ossos.
  - Arquivos: `components/avatar/avatar_sway.gd` (novo), `components/avatar/vrm_reader.gd`, `components/avatar/avatar_body.gd`.
  - Teste: `check_vrm` (as correntes certas; nada na Leve) e o custo com 4 pessoas.
  - Commit: `Fase 25.19: O cabelo que balança`
  - **Ficou assim:** além do avatar trazido, balançam o rabo do Tigre, da Raposa, do Dinossauro e do Yeti, as orelhas do Coelho Robô e a capa do Cavaleiro, só na Alta e a menos de 8 m. Quatro pessoas custam cerca de 0,1 ms. O rabo e a capa não batem no corpo: num giro brusco podem atravessar uma perna por um instante.
- [x] **25.20 O jeito de andar** — `fabd646`, 2026-12-24 (grande: movimento · Opus, worker · high · trilha B · **a primeira a sair, se a fase apertar**)
  - Faz: normal, relaxado, formal e feliz, em qualquer avatar, com os clipes CC0 já baixados na Fase 24. O amigo vê o seu jeito.
  - Arquivos: `tools/blender/juntar_animacoes.py`, `assets/models/avatar/movimentos.glb`, `components/avatar/avatar_clips.gd`, `components/avatar/avatar_motion.gd`, `ui/avatar_panel.gd`.
  - Teste: `check_avatar`: o escorregão do pé fica dentro dos 3 cm da Fase 24 em cada jeito.
  - Commit: `Fase 25.20: O jeito de andar`
- [x] **25.20.1 As pernas curtas no degrau** — `6632552`, 2026-12-24 (grande: movimento · Opus, worker · high · trilha B)
  - Por quê: a medida da 25.20 achou um defeito que já existia. Na rampa de 20 graus e na escada, a 1,8 m/s, o Astronauta escorrega até 10,4 cm, e o Abacate, o Pinguim, o Esqueleto e o Tigre enterram a sola até 13 cm no degrau por um instante. No plano todos andam certo, e o Clássico anda certo em tudo.
  - Faz: o pé dos personagens de perna curta fica dentro dos 3 cm da Fase 24 também na rampa e na escada, sem mudar o Clássico.
  - Arquivos: `components/avatar/avatar_feet.gd`, `components/avatar/avatar_legs.gd`, `tests/check_passo.gd`.
  - Teste: `check_passo`: os casos que a 25.20 deixou com teto próprio passam para o limite comum.
  - Commit: `Fase 25.20.1: As pernas curtas no degrau`
  - **Resultado (2026-12-24):** o passo encolhe com a raiz do tamanho da perna, e o pé que não alcança sobe até sair do degrau. O Dinossauro escorregava 26 cm até no plano e passou a 0,8. O Clássico ficou igual, byte a byte. Dos 867 casos medidos na galeria, os que passam do limite caíram de 113 para 14. Os que ficam são raros e curtos: o Dinossauro na escada, a Raposa freando da corrida na trilha (só a 30 quadros) e três pernas compridas num degrau (defeito de antes). A bateria não os acusa.
- [x] **25.21 A medida e o fechamento** — `abb0917`, 2026-12-25 (pequena · coordenadora · trilha B)
  - Faz: o mesmo da 25.11, para o Montar e o Trazer, e o fechamento da fase.
  - Commit: `Fase 25.21: O fechamento da fase`
  - **A medida final** (desktop, Alta, 200 jogos, 1600 × 900, sem vsync, três rodadas alternadas; mediana do FPS médio, a `main` contra a fase inteira):

    | Trecho | 13h | 22h |
    |---|---|---|
    | Rua | 257 → 259 (+1%) | 245 → 241 (−2%) |
    | Casa | 276 → 282 (+2%) | 259 → 257 (−1%) |
    | Espelho | 297 → 307 (+3%) | 288 → 283 (−2%) |
    | Montanha | 330 → 331 (0%) | 302 → 303 (0%) |
    | Casa com 3 visitas de Clássico | 243 → 238 (−2%) | |

    Andar pela cidade e pela casa custa o mesmo de antes. A cidade demora 0,3 s a mais para montar (8,1 → 8,4 s).
  - **O que custa:** receber gente montada. A casa com três visitas de Clássico faz 237 FPS; com três pessoas do Montar, 209 (−12%, 0,6 ms por quadro). A ferramenta ganhou a opção `montado` para medir isso.
  - **O pacote:** o zip foi de 90 para 131 MB (+41, com teto de 60). Aberto na pasta, são 64 MB a mais.
  - **As provas:** a bateria completa, a `--matriz` com sete testes do corpo e do Provador nas 8 combinações, e a prova da troca de casa (4 trocas, 0 avisos).
  - **O brilho da camisa listrada (25.21.1):** a prova do pacote final mostrou a listra vermelha e a laranja soltando um halo no Provador. O teto da pintura olhava a luz média da cor, e um vermelho vivo passava muito do branco. Agora ele olha o canal mais forte: a parte estourada foi de 7% da foto para zero, e o pano branco ficou igual.
- **Depois do Release (25.22, `637e346`, na 0.25.1), pelo seu teste de 2026-12-25:**
  - **A altura dos olhos:** a câmera ficava a 1,60 m com qualquer avatar, e no espelho os olhos do astronauta apareciam uns 30 cm mais baixos. Agora ela fica nos olhos de cada um (de 1,24 a 1,74 m). O valor da galeria está na ficha (`AvatarCharacter.eyes`); num `.vrm` trazido vem do ponto de visão que o autor marcou e, sem ele, da piscada. O Abacate tem os olhos a 1,02 m, e a câmera para em 1,20 m por causa da grade do mirante.
  - **A nitidez do espelho:** 960 × 1800 com bordas lisas na Alta (era 480 × 900 sem alisar), as luzes da sala com sombra e o mesmo filme de cor da tela. O brilho do vidro nunca passa do da barra, e os avatares claros não ganham halo. A Leve não vê as luzes da sala. Em frente ao espelho, no desktop: de 447 para 344 FPS (0,6 ms por quadro).
  - **Achado no caminho:** a Godot não limpa uma tela escondida nova, e ela nasce com lixo de memória. O espelho agora se desenha uma vez a cada troca de qualidade, mesmo desligado. As manchas raras na tela inteira ao trocar a qualidade são outro defeito, que já existia na 0.25.0: estão em [ideias](../ideias/manchas-ao-trocar-a-qualidade.md).

## Riscos
- **O rosto do Montar não agradar.** É o maior risco de gosto. A 25.12 é o portão, e a galeria já sai antes dela.
- **As formas do corpo com o esqueleto.** Só foi provado que os pontos batem, e não o corpo andando. A saída é um arquivo por forma.
- **O tamanho.** A galeria usa 40 dos 60 MB. Se o Montar passar de 18, as imagens das roupas caem para 512 px antes de cortar peça.
- **O defeito de luz da 24.1.** Trocar de corpo cria e tira malhas perto das luzes da casa. A prova com janela roda antes de cada merge que mexe em corpo, luz ou camada.
- **Um engasgo ao trocar de avatar.** O modelo carrega em segundo plano; a 25.4 mede o pior quadro.
- **Alguém no encontro fingir ser um amigo.** Quem tem o código e conhece o SteamID do seu amigo consegue. O estrago é visual (a foto, o nome e o avatar errados). Impedir de verdade pede o servidor da Steam.
- **O arquivo de fora.** O leitor confere tudo antes de montar, mas quem abre a imagem e a malha é a Godot. Os limites ficam baixos, e o arquivo nunca vem pela rede.
- **O `project.godot` com o editor aberto.** A 25.1 acrescenta um autoload. Antes do merge, a coordenadora pede ao dono para fechar o editor.

## Fora do escopo
- **Saber o avatar de um amigo que nunca esteve num encontro com você:** pede um servidor na internet ([item 9](../ROADMAP.md#9-visitar-amigos-pela-internet)).
- **Mandar o seu arquivo VRM ao amigo:** continua no [Horizonte](../ROADMAP.md#horizonte-sem-compromisso).
- **Peças soltas de roupa** (blusa e calça separadas): elas se atravessam, e cada par pediria conserto.
- **Mais personagens na galeria:** cada um é uma linha de dado; entram depois, com a licença conferida.
- **Os corpos da Quaternius:** ficaram fora do Montar (só roupa de fantasia, sem piscar).
- **Os prédios e os biomas novos:** são a [fase seguinte](../ROADMAP.md#13-o-mundo-novo--feita-na-fase-26).

## Decisões tomadas durante a fase
- 2026-12-23: **o grilling, em quatro rodadas.** O dono respondeu "sim" às recomendações, com três pedidos próprios (marcados).
  - **Rodada 1:**
    - a ordem galeria, Montar e Trazer;
    - a amostra com os dois corpos;
    - uma galeria mista de uns 16, com 20 a 60 MB a mais;
    - os acabamentos em qualquer avatar;
    - só CC0. **Pedido:** o astronauta do Stuffin3D e o AstroNacho.
  - **Rodada 2:**
    - os 16 nomes e a altura de 1,55 a 1,95 m com a câmera igual;
    - tudo no Provador, em três abas;
    - o piscar, a boca com a voz e o jeito de andar;
    - o amigo vê o seu último avatar do hub quando você usa um arquivo;
    - dois Releases.
    - **Pedido:** os hologramas viram personagens variados. Quem escolheu um avatar aparece sempre com ele. A foto fica ao lado do nome, acima da cabeça, com uma opção para desligar.
  - **Rodada 3:**
    - os hubs se reconhecem só durante o encontro, e o hub guarda o avatar daquele amigo;
    - a plaquinha também nas visitas, com a opção em Configurações › Amigos;
    - o avatar vira para você no Provador.
    - **Pedido:** a plaquinha na metade do tamanho.
  - **Rodada 4:**
    - o MakeHuman no Montar;
    - homem ou mulher, quatro formas e a altura;
    - seis rostos e seis controles;
    - oito conjuntos inteiros, com calçado e chapéu à parte;
    - as cores prontas;
    - o Clássico na galeria, e o astronauta para quem abre o hub pela primeira vez;
    - seis lugares em Meus avatares;
    - os limites do arquivo trazido.
- 2026-12-23: **o brilho em alguns personagens é um problema (o dono).** O diagnóstico achou as três causas acima. A 25.2 e o teto da pintura da 25.3 consertam.
- 2026-12-23: **o encontro troca um carimbo, e não o SteamID aberto.** O combinado era trocar o SteamID; o resultado é o mesmo, sem mostrar o número de um visitante aos outros.
- 2026-12-23: **o dono pediu a fase inteira** ("concluir a fase 25"), com os workers no Orca: o Opus 5.6 nas grandes e o Sonnet 5.6 nas pequenas, no lugar do 5.5.
- 2026-12-23: **o godot-vrm sai do plano,** porque a Godot já abre o VRM sozinha.
- 2026-12-23: **a revisão da 25.1** achou o cone do capacete na 1ª pessoa. O conserto é a malha sem cabeça, na 25.3, para os 16. Os dois acertos pequenos entraram na 25.1.1; o `friend_npc` ouvir `model_changed` fica para a 25.8.
- 2026-12-23: **a luz do espelho (25.2) custa 0,017 ms na tela escondida, e o provador da cabana fica em 41 de 255 às 22h** (antes: 150). A meta era 35; aceito, porque sem barra nenhuma ela já dá 33.
- 2026-12-23: **olhando reto para baixo (25.3),** a malha sem cabeça ganhou um remendo da cor da roupa na gola de sete personagens. O Abacate mostra só os braços e as pernas.
- 2026-12-23: **a licença dos 15 da galeria** foi conferida na lista da coleção: são das séries R1, R2 e R3 da 100Avatars (Polygonal Mind), CC0.
- 2026-12-23: **a prova do Montar (25.12) deu certo,** e o dono disse "segue" em 2026-12-24, depois de abrir a amostra. O que ela muda no plano:
  - a roupa é vestida na hora de montar, e a forma mora só no corpo (no lugar das formas de mistura em cada peça);
  - o teto da pasta das peças passa de 18 para 25 MB, para as pinturas ficarem no formato que a placa lê direto;
  - ficam fora um cabelo que tapa o rosto, dois calçados em que a meia fura e as peças que não são CC0;
  - os chapéus são o fedora e dois feitos por nós, se ficarem bons.

## Checklist de teste manual (fim da fase)
1. Abra o hub: o seu avatar é o de sempre, com as suas cores.
2. No espelho, aperte E. Escolha o astronauta, gire com o mouse e saia andando.
3. Às 22h, volte ao espelho: a imagem está limpa, sem véu, e o branco tem detalhe.
4. Troque para o tigre, o esqueleto e o abacate. Olhe para baixo na 1ª pessoa e aperte V para se ver de fora.
5. Segure G e faça um gesto com cada um.
6. Ponha o acabamento de ouro e ande na praça.
7. Na praça, olhe os amigos: cada um é um personagem, com a foto ao lado do nome. Desligue a opção em Configurações › Amigos: tudo acima da cabeça some.
8. Faça um encontro com o notebook. Fale: a boca mexe. Encerre: o holograma do amigo usa o avatar dele.
9. Na aba Montar, faça uma pessoa e guarde em Meus avatares. Feche e abra o hub: ela continua lá.
10. Na aba Trazer, abra um VRM. Ande com ele. No encontro, o amigo vê o seu último avatar do hub.
11. Tente trazer um arquivo que não é VRM: o hub explica por que recusou.
