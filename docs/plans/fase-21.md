# Fase 21: Visitar amigos

**Status:** aprovado em 2026-11-16 (o estudo) e em 2026-11-17 (as subetapas); **fechada em 2026-11-29** (na branch `fase-21`; vai para a `main` quando o dono pedir)
**Branch:** `fase-21`, criada da `main` depois do Release 0.20.0.

## Para o dono (até 10 linhas)
- **O que você vai ver quando a fase acabar:** você abre a sua casa para visita, um amigo entra com o endereço e um código, e cada um vê o avatar do outro andando pela sala (e no espelho). Com o microfone ligado, um ouve o outro, mais baixo quanto mais longe.
- **Ordem:** o encontro por dentro (nada na tela) e o avatar do visitante → a casa recebe visita e a aba "Encontro" no menu → a voz por proximidade → a decisão da internet → medida e fechamento.
- **Agora:** a fase está feita. Você testou sozinho, com duas janelas, e funcionou (2026-11-29). A casa com 3 visitas custa ~2% (meta: 3%). A internet (21.9) virou o item 9 da ROADMAP.
- **Para testar:** tudo dá para testar sem amigos: duas janelas do hub na mesma máquina e, depois, o desktop e o notebook na mesma rede.
- **Sem amigos por enquanto (2026-11-20):** a fase segue com o que você testa sozinho (21.7, 21.8 e 21.10). O caminho da internet (21.9) espera até haver amigos para testar.

## Contexto
É a fase [4. Visitar amigos](../ROADMAP.md#4-visitar-amigos), escolhida pelo dono em 2026-11-16 para ser a Fase 21. O encontro com os amigos passa a acontecer **dentro do hub**.

A fase tinha sido adiada em 2026-11-12, porque o jogo do V-Sekai (a base pensada) está parado desde junho de 2025. Por isso ela começou por um estudo, o [estudo de 2026-11-16](../design/estudo-visitar-amigos-2026-11-16.md), que concluiu:
- o menor encontro não pede nenhuma peça de fora (a Godot já traz a rede);
- a voz por proximidade vem quase toda da Godot (a voz toca num som 3D preso ao avatar); a peça de fora só capta, comprime e entrega;
- a decisão cara é como os amigos se acham pela internet, e os dois primeiros passos não dependem dela.

O que o hub já tem (lido em 2026-11-16):
- `components/avatar/avatar_body.gd`: `apply_spec()`, `animate(velocidade, no_chão)`, `set_render_layers()`.
- `profiles/avatar_spec.gd`: `to_dict()` (`{"version", "body", "colors"}`), feito para a rede.
- `worlds/home/home.gd`: a sala tem tamanho fixo (`ROOM_SIZE`), então a mesma posição vale em qualquer tema; lê as escolhas em `_read_choices()` e `_apply_choices()`; tudo fica na camada 20 (`INTERIOR_LAYER`); já recebe o corpo do jogador ao entrar e sair (onde chama `set_indoors`); `set_door_status()` escreve na porta.
- `worlds/city/city.gd` cria a casa (`Home.new()`).
- `ui/pause_menu.gd`: as abas (`SettingsView`, `HomeSettingsView`, `SystemSettingsView`).
- O `FriendsService` é o modelo de sistema com sinais e `problem(message)`.

## Pronto quando
- Dois hubs na mesma rede: um abre a casa, o outro entra com o endereço e o código, e cada um vê o avatar do outro (com as cores dele) andar, correr e pular na sala de quem convidou, inclusive no espelho.
- Com a voz ligada, um ouve o outro, mais baixo quanto mais longe; com o microfone mudo, nada sai.
- Sair (pela porta, pelo menu ou fechando o hub) tira o avatar da sala do outro, e a casa de quem visitou volta a ser a dele.
- Nenhum dado que chega pela rede é carregado como arquivo; pacote inválido não derruba o hub.
- Desktop, Alta: a casa com 3 visitantes não cai mais que 3% em relação à casa vazia.
- Regras: nada em `autoload/` conhece mundo; o `RemoteAvatar` não conhece a casa.

## Decisões de arquitetura
- **Um sistema novo, `Meeting` (autoload), que não conhece casa nem mundo.** Ele sabe abrir, entrar, sair e quem está presente, e repassa três coisas opacas: o avatar de cada um (o dicionário do `AvatarSpec`), a "sala" de quem convida (um dicionário que a casa preenche) e a pose de cada um.
  Descartado: a rede dentro da casa (a casa viraria dona de um sistema, e a cidade não poderia usar depois).
- **A lógica mora numa classe (`MeetingSession`), e o autoload só a embrulha.** Assim um teste cria duas sessões (quem convida e quem visita) no mesmo processo, ligadas por `127.0.0.1`.
- **O transporte fica atrás de um ponto único** (`MeetingTransport`, com a versão ENet). O caminho da internet (Steam, Epic, noray) entra depois como outro transporte, sem mexer no resto.
- **Sem RPC e sem cena pela rede.** Só pacotes pequenos, lidos com `bytes_to_var` **sem objetos**, com cada campo conferido (tipo, tamanho, faixa). Pacote estranho é descartado; quem insiste é desligado. Nada que chega passa por `load()`.
  Descartado: `MultiplayerSynchronizer` e RPC da Godot (prendem a rede à árvore de cenas e aceitam mais do que precisamos de quem está do outro lado).
- **Quem convida repassa** (estrela): com até 4 pessoas, os visitantes só falam com ele.
- **Um código de visita** (4 dígitos, mostrado junto do endereço) é conferido na entrada, para ninguém da mesma rede entrar sem ser chamado.
- **A casa é dona do encontro na tela.** Ela manda a pose do jogador (relativa à sala) enquanto ele está dentro, cria um `RemoteAvatar` por visitante e, em quem visita, veste o tema, a disposição e as cores de quem convida, sem gravar no `config.cfg`. Ao sair, volta ao seu.
- **`RemoteAvatar` é uma peça genérica** em `components/`: recebe poses, suaviza (atraso de cerca de 100 ms entre duas amostras) e chama o `animate()`. Serve depois aos amigos andando e à V4 ao vivo.
- **A voz** usa o mesmo canal do encontro (pacotes sem garantia de entrega) e toca num `AudioStreamPlayer3D` dentro do `RemoteAvatar`. O TwoVoIP fica atrás de um ponto único. O microfone começa **desligado**.

### Contratos congelados (para a trilha B trabalhar em paralelo)
```gdscript
# autoload Meeting
enum State { OFF, HOSTING, JOINING, VISITING }
signal state_changed
signal peer_joined(id: int)
signal peer_left(id: int)
signal peer_pose(id: int, pose: Dictionary)
signal room_changed
signal problem(message: String)
func host() -> Error                          # a porta vem do config ([meeting] port)
func join(address: String, code: String) -> Error
func leave() -> void
func get_state() -> State
func get_address() -> String                  # endereço local e porta, para mostrar
func get_code() -> String
func get_peers() -> Array[int]
func get_peer_avatar(id: int) -> Dictionary   # o formato do AvatarSpec.to_dict()
func set_room(room: Dictionary) -> void       # quem convida; opaco para o Meeting
func get_room() -> Dictionary
func send_pose(pose: Dictionary) -> void

# pose: {"p": Vector3 (relativa à sala), "y": float (giro), "v": float (velocidade horizontal), "f": bool (no chão)}
```
Um contrato só muda combinado com a trilha A.

## Subetapas
- [x] **21.1 Estudo: o menor encontro** (só de docs · coordenadora) — `5c1f701`, 2026-11-16
  - Entregue: o [estudo](../design/estudo-visitar-amigos-2026-11-16.md), com as peças candidatas (licença e atividade de cada uma), a voz por proximidade e os três passos.
- [x] **21.2 Replanejar** (só de docs · coordenadora) — 2026-11-17
  - Entregue: este plano, com as respostas do dono.

**Passo 1: dois avatares na casa**
- [x] **21.3 O contrato do encontro** — `800e66e`, 2026-11-17 (tamanho: grande, arquitetura · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: um segundo Opus, só de leitura, porque é a porta por onde entra dado de fora)
  - Faz: `Meeting`, `MeetingSession`, o protocolo (entrada com código e versão, avatar, sala, pose, saída, limite de 4, tempo esgotado) e o transporte ENet. Nada muda na tela.
  - Arquivos: `autoload/meeting.gd`, `autoload/meeting/meeting_session.gd`, `autoload/meeting/meeting_protocol.gd`, `autoload/meeting/meeting_transport.gd`, `autoload/meeting/meeting_transport_enet.gd` (novos); `project.godot` (o autoload); `autoload/app_config.gd` (`[meeting] port`).
  - Teste: `tests/check_meeting.gd` (novo): duas e quatro sessões em `127.0.0.1`; código errado e versão errada são recusados; o quinto não entra; pacote malformado ou grande demais é descartado; sair avisa os outros. O `check_platform` continua ok. Bateria completa.
  - Manual: nada na tela.
  - Commit: `Fase 21.3: o contrato do encontro`
  - **Entregue:** a API bate com o contrato. O ENet é usado direto, com dois canais (com garantia: entrada, sala e saída; sem garantia: poses). Defesas: pacote até 4096 bytes, lido sem objetos, cada campo conferido; 5 pacotes ruins desligam; 5 s para se apresentar; 5 códigos errados trancam por 1 minuto; no máximo 40 poses por segundo por pessoa. A "sala" só aceita tipos simples (até 1024 bytes, 64 itens, fundura 4; cor vai como "#rrggbb"). `send_pose` pode ser chamado a cada quadro (sai uma a cada 50 ms). O `Meeting` segue rodando com o hub pausado. Ids: quem convida é o 1; as visitas, 2, 3, 4...
  - **Revisão de risco (2026-11-17): nada grave.** Dois médios, sete leves e três lacunas no teste; as correções são a 21.3.1.
- [x] **21.3.1 Correções da revisão de risco** — `b32cfa9`, juntada em `fd9dca2`, 2026-11-17 (tamanho: pequena · quem: Opus, worker · esforço: medium · trilha B, num worktree, em paralelo com a 21.5)
  - Faz:
    - M1: escutar só em IPv4 (`"0.0.0.0"`), para a casa não ficar alcançável pelo IPv6 público;
    - M2: o tempo da tranca dobra a cada tranca, e a casa fecha com um aviso depois de 3 trancas;
    - L1: fechar antes de avisar (ou sair da função se o estado virou OFF depois de um sinal), para um `leave()` dentro de um sinal não dar erro nem sinal em dobro;
    - L3: desligar a conexão quando o número da visita passar do `MAX_ID`;
    - L4: recusar conexões novas enquanto a casa está trancada;
    - L5: corrigir o comentário do "sem objetos";
    - testes: uma casa mal-intencionada (T1), as duas checagens fracas (T2) e os casos que faltam (T3: `leave()` dentro de um sinal e durante a entrada, abrir e fechar de novo, o limite de poses, o `MAX_ID`).
  - Arquivos: `autoload/meeting/*.gd`, `tests/check_meeting.gd`. A API pública não muda.
  - Teste: `check_meeting`, `check_platform`.
  - Commit: `Fase 21.3.1: correções da revisão de risco`
  - **Entregue:** todos os achados (M1, M2, L1, L3, L4, L5) e os testes T1 a T3. O ENet só recusa conexão nova com DTLS, então a tranca desliga na hora quem chega; o visitante ouve "a casa não aceitou a entrada agora". Mudanças de comportamento: os avisos `problem` saem depois do `state_changed` para OFF, e pode vir um `peer_left` de alguém cujo `peer_joined` nunca saiu (a casa aguenta os dois). Pendência para a 21.9: quem visita só entra por IPv4.
- [x] **21.4 O avatar remoto** — `0014a3c`, juntada em `b11dc02`, 2026-11-17 (tamanho: pequena · quem: Sonnet, worker · esforço: medium · trilha B, em paralelo com a 21.3)
  - Faz: `RemoteAvatar` recebe poses, suaviza e anima; pinta pelo dicionário do avatar (cor inválida vira a cor padrão); some com um fade quando as poses param.
  - Arquivos: `components/remote_avatar/remote_avatar.gd`, `tests/check_remote_avatar.gd` (novos).
  - Teste: `check_remote_avatar`, `check_avatar`. Uma captura do avatar andando.
  - Commit: `Fase 21.4: o avatar remoto`
  - **Entregue:** `setup(avatar)`, `push_pose(pose)`, `set_render_layers(layers)` e `step(delta)`. Mostra 0,1 s atrás da última pose e nunca extrapola; some em 0,6 s depois de 3 s sem pose. Revisada pela coordenadora. Para a 21.5 conferir: o fade só foi testado na lógica (se a transparência não aparecer na casa, o avatar some de uma vez), e a cópia "só sombra" do corpo não entra no fade.
- [x] **21.5 A casa recebe visita** — `012e0d3`, 2026-11-17 (tamanho: grande, integração · quem: Opus, worker novo · esforço: high · trilha A · depois da 21.3 e da 21.4)
  - Faz: a casa manda a pose, cria e remove os `RemoteAvatar` (na camada 20 e na do espelho), publica a "sala" (`set_room`) e, em quem visita, veste a sala de quem convida e depois devolve a sua. A porta mostra o estado ("Casa aberta · 1 visita").
  - Da revisão de risco (L7): a casa só aceita nomes do catálogo na sala recebida (nunca monta um caminho para `load()`), e junta os `room_changed` (veste a sala no máximo uma vez por quadro).
  - Arquivos: `worlds/home/home.gd` (as escolhas passam a poder vir de um dicionário), `worlds/home/home_visit.gd` (novo, para o `home.gd` não crescer), `worlds/home/home_mirror.gd` (só se o reflexo pedir).
  - Teste: `tests/check_home_visit.gd` (novo): o visitante aparece na sala e some ao sair; a sala de quem visita troca e volta; o `config.cfg` não muda. `check_home`, `check_mirror`. Bateria completa. Capturas: a sala com um visitante, o espelho com os dois.
  - Commit: `Fase 21.5: a casa recebe visita`
  - **Entregue:** `worlds/home/home_visit.gd` liga a casa ao `Meeting`; a casa ganhou `set_visit_status()` (a placa mostra a visita em cima e o recado do mundo embaixo, para a cidade não apagar o estado); a sala recebida só aceita nomes do catálogo e cores "#rrggbb", e campo inválido fica com a escolha própria; várias mudanças de sala no mesmo quadro vestem a casa uma vez. O espelho não precisou mudar. O fade aparece na casa; a sombra some de uma vez na metade dele (a Godot não faz sombra transparente). Bateria completa do worker e a do merge (107 testes): TUDO OK. Capturas conferidas pela coordenadora (a sala com o visitante, o espelho com os dois, a placa da porta), fora do repositório.
  - Pendências: a pose do jogador de verdade só foi vista nas capturas (o teste usa uma pose fixa); o reflexo no espelho sai mais escuro que a sala (já era assim); quem visita pode mudar o tema pelo computador, mas só vê depois da visita.
- [x] **21.6 Convidar e visitar** — `2f08d6c`, juntada em `36d0a11`, 2026-11-17 (tamanho: pequena, UI localizada · quem: Sonnet, worker · esforço: medium · trilha B, em paralelo com a 21.5)
  - Faz: a aba "Encontro" no menu de pausa: "Abrir a casa para visita" (mostra o endereço e o código), "Visitar" (endereço e código), o estado, quem está presente e "Encerrar". Avisos "Um amigo chegou" e "saiu". Quem visita é levado para dentro de casa (`travel_to`); sair pela porta encerra a visita.
  - Arquivos: `ui/meeting_view.gd` (novo), `ui/pause_menu.gd`; `tests/check_meeting_view.gd` (novo).
  - Teste: `check_meeting_view`, `check_menu_keyboard`, `check_gamepad`. Captura da aba.
  - Manual (o primeiro teste do dono): duas janelas do hub na mesma máquina e, depois, o desktop e o notebook na mesma rede. Um roteiro em `tools/` abre a segunda janela com um config de teste (outra cor de avatar), sem tocar no seu.
  - Commit: `Fase 21.6: convidar e visitar`
  - **Entregue:** a aba "Encontro" (depois de "Casa"), com "Abrir a casa para visita" (endereço e código grandes), "Visitar" (endereço, código, "Entrar"), o estado, quantas pessoas estão na casa e "Encerrar"; os avisos "Um amigo chegou" e "Um amigo saiu"; quem entra é levado para dentro da casa. Sair de casa durante a visita a encerra (qualquer saída, não só a porta, porque usa o `is_indoors()`). A segunda janela: `bash tools/abrir_segunda_janela.sh` abre outro hub com um config de teste só de leitura (o argumento `--config-so-leitura=<arquivo>`, lido pelo `AppConfig`, que nesse modo nunca grava em disco), com avatar de camiseta verde e a porta 47631. Bateria completa do merge (108 testes): TUDO OK. Capturas da aba conferidas pela coordenadora (endereço e código falsos), fora do repositório.
  - Pendências: duas janelas de verdade ainda não foram abertas juntas (é o teste do dono); as duas dividem o cache do `user://`. Na mesma máquina, o endereço é `127.0.0.1:47630`.
- [x] **21.6.1 O menu em lista** — `be967ac`, juntada em `e676575`, 2026-11-20 (pedido do dono em 2026-11-20: "o menu está horrível, muito cheio de opções" · tamanho: pequena, UI localizada · quem: Sonnet, worker · esforço: medium · trilha B, worktree `menu`, em paralelo com a 21.7)
  - Por quê: o menu de pausa tinha 5 abas num painel de 460 px, e a aba Controles passava por baixo do rodapé (a "Sensibilidade do mouse" sumia atrás do "Continuar"; captura da coordenadora, fora do repositório).
  - Faz (forma escolhida pelo dono, "Lista curta"): o Esc abre só uma lista grande (Continuar, Casa, Encontro, Configurações, Sair do hub); cada linha abre a sua tela, e Voltar (Esc/B) volta à lista. Som e vídeo, Controles, Amigos (e Sistema, no Linux) ficam dentro de Configurações, com rolagem onde não cabe. "Contar o que achei" vira uma linha pequena no pé, junto da versão.
  - Arquivos: `ui/pause_menu.gd`, `ui/settings_view.gd` (só tirar as páginas de fora e a rolagem); os testes do menu.
  - Teste: `check_pause_menu`, `check_settings_view`, `check_menu_keyboard`, `check_gamepad`, `check_meeting_view`, `check_home_view`, `check_friends_wall`, `check_autostart`. Capturas de cada tela.
  - Commit: `Fase 21.6.1: o menu em lista`
  - **Entregue:** o Esc abre só Continuar (com a dica Esc/B), Casa, Encontro, Configurações e Sair do hub. Cada tela tem "‹ Voltar" e o nome no lugar do PAUSA; Esc/B volta à lista com o foco na linha de onde veio, e na lista fecha. Configurações tem Som e vídeo, Controles, Amigos (e Sistema no Linux), com LB/RB só ali. As páginas rolam (barra fina) e o foco desce junto: Controles não passa mais por baixo do pé. "Contar o que achei · Game Hub 0.20.0" virou uma linha pequena no pé. O painel passou de 460 para 580 px (a Casa e o Clima não cabiam). O `open_tab` continua (o mural abre direto em Amigos). O computador da casa já não usava o `SettingsView`: nada mudou lá. Teste novo `check_pause_list`; bateria completa do merge (109 testes): TUDO OK. Capturas em `C:\Projetos\game-hub-referencias\fase-21\21.6.1\`.
  - Pendências: o teste do dono (Windows, Linux e controle de verdade); dizer se a dica "Esc" ao lado do Voltar agrada.

**Passo 2: voz por proximidade**
- [x] **21.7 Spike da voz** — `c8ca17e`, na branch `spike-voz` (não juntada: a 21.8 junta só o addon; branch apagada em 2026-12-14, a pedido do dono), 2026-11-20 (tamanho: grande, adoção de addon · quem: Opus, worker · esforço: high · worktree `spike-voz`)
  - Antes: **pedir permissão ao dono** para baixar o TwoVoIP (nome, origem, versão, tamanho, e as licenças do Opus, do RNNoise e do SpeexDSP). Autorizado em 2026-11-20.
  - Faz: prova que ele carrega na Godot 4.7.2, no Windows e no Linux; capta o microfone, comprime e toca num `AudioStreamPlayer3D`; mede o atraso e o custo. O resultado e a decisão (segue ou troca de peça) vêm para este plano.
  - **Resultado: seguir com o TwoVoIP na 21.8.** O TwoVoIP v6.6.2 (TwoVoIP.zip, 119.648.653 bytes, SHA-256 igual ao publicado) carrega na 4.7.2 no Windows, com e sem janela, sem erro. Entram no repositório só os binários de Windows e Linux x86_64 (~25 MiB), o LICENSE (MIT) e as licenças do Opus, RNNoise e SpeexDSP (BSD-3) e do godot-cpp (MIT); os exemplos do addon ficaram de fora. O `project.godot` ganha só `audio/driver/enable_input=true` (sozinho não abre o microfone).
  - Medidas (desktop, som gerado, Opus a 16 kbit/s): codificar com RNNoise custa 0,64 ms por quadro de 20 ms (roda numa `Thread`); decodificar uma voz, 0,03 ms; 3 vozes juntas, 0,72 ms por quadro de áudio. Uns 2 KB/s por voz (~4 KB/s no fio). Da fala ao ouvido, ~90 ms com a fila de 3 pacotes. O microfone abriu no desktop (48 kHz); nada foi gravado.
  - Achados para a 21.8: o RNNoise abafa tom constante (com fala, é o que se quer); o tocador começa pausado e o nosso código decide quando soltar; a fila cresce depois de uma travada (jogar fora o excesso); parar o tocador antes de sair; o TwoVoIP não liga o FEC do Opus. A voz vai num terceiro canal sem garantia do ENet (`VERSION` 2), com tipos `VOICE` e `PEER_VOICE`, até 512 bytes e 60 pacotes por segundo por pessoa; o ponto único fica em `autoload/voice/`.
  - Fora da lista combinada: `tools/pacote/licencas.txt` (as 5 licenças, exigidas pelo `check_package`); conferido pela coordenadora.
  - Testes: `check_voice_spike` (novo) e a bateria completa no worktree, 109 testes, TUDO OK (na terceira rodada: a 1ª pegou as licenças no pacote; a 2ª, o `check_look_card` instável).
  - Pendências: o teste do dono (a cena `tools/spike_voz/spike_voz.tscn` na branch `spike-voz`; checklist em `C:\Projetos\game-hub-referencias\fase-21\21.7\entrega.md`) e o notebook (Linux). Os 26 MB de binários pesam no histórico a cada versão nova; usar só os de release corta à metade, com teste próprio.
- [x] **21.8 A voz no encontro** — `17f2c11`, juntada em `bddcf68` com a 21.8.1, 2026-11-21 (tamanho: grande, integração e dados salvos · quem: Opus, worker novo · esforço: high · trilha A, worktree `voz` · revisão de risco: um segundo Opus, por causa do microfone e da privacidade)
  - **Entregue:** o autoload `Voice` e `autoload/voice/` (captura numa `Thread`, alto-falante com fila de 3 pacotes), únicos a citar o TwoVoIP; os pacotes `VOICE = 10` e `PEER_VOICE = 11` (o 9 já era o `BYE`) num terceiro canal do ENet sem garantia e sem ordem, `VERSION` 2 (a versão 1 é recusada); `Meeting.send_voice` e `peer_voice` (só acréscimo ao contrato). Tecla **T** (↑ no controle), só num encontro; o aviso "● Microfone aberto"; a linha do microfone em Esc › Encontro; o volume **Voz** em Som e vídeo (`[audio] voice_volume`, barramento "Voz" criado em código, o `default_bus_layout.tres` não mudou); o crédito no README. O microfone começa sempre fechado e o estado dele nunca é gravado. Fora da lista: `autoload/input_device.gd` (a dica `"mic"`, 1 linha).
  - **Medida (desktop, Alta, vsync desligado na medida):** a casa com 3 vozes tocando e a captura comprimindo ficou igual à casa vazia (−0,1%, nas duas rodadas); a voz custa 0,04 ms por quadro na linha principal, e a captura ~1 ms por pedaço de 20 ms, fora do quadro. Nenhum microfone foi aberto (som gerado).
  - **Revisão de risco** (`C:\Projetos\game-hub-referencias\fase-21\21.8\revisao.md`): 2 graves (o microfone aberto com o hub dormindo por um jogo ou app aberto por fora; a tecla valendo com o HUD escondido), 2 médios (o aviso sumia com o HUD; voz para um par de 2 canais enchia o log) e 4 leves. Defesas, thread, alto-falantes e contrato conferidos sem achado.
  - **21.8.1** (`21b4f3e` e `e482c97`, Sonnet): o microfone fecha quando o hub dorme (`HubWindow.is_sleeping`); a tecla foi para o `player.gd`, com a trava do V e a janela em foco; o aviso virou `ui/mic_badge.gd`, camada própria acima do menu, no canto de baixo à direita, com o tema do hub (antes saía branco); o ENet não manda voz a quem tem menos de 3 canais; L1 e L3.
  - Testes: `check_voice` (novo) e a bateria completa no merge, 111 testes, TUDO OK.
  - Pendências: o teste do dono (duas janelas e desktop + notebook; checklist no Início); no Linux, conferir que o `enable_input` não abre o microfone sozinho (`pactl list short source-outputs`); o Alt+Tab com o controle; a decisão do microfone com o hub atrás de outra janela (hoje fica aberto, como no Discord). A branch `spike-voz` pode ser apagada depois do seu teste da cena.
  - Faz: a voz de cada visitante sai do avatar dele (o volume cai com a distância). Microfone desligado por padrão; uma tecla de mudo; um sinal claro no HUD quando ele está aberto; o volume da voz em Esc › Som e vídeo; nada é gravado.
  - Arquivos: `autoload/voice/` (o ponto único do TwoVoIP), `components/remote_avatar/remote_avatar.gd`, `autoload/meeting/` (o canal da voz), `ui/hud.gd`, `ui/settings_view.gd`, `autoload/app_config.gd`, `default_bus_layout.tres` (um barramento "Voz", gerado pelo editor ou por script), `README.md` (crédito e licença).
  - Teste: `tests/check_voice.gd` (novo; sem microfone: pacotes de teste entram e saem, o mudo corta o envio, o volume segue a distância). Bateria completa.
  - Manual: o desktop e o notebook, um em cada cômodo.
  - Commit: `Fase 21.8: a voz no encontro`

**Passo 3: pela internet**
- [x] **21.9 Portão: o caminho da internet** — decidido em 2026-11-29: sai da fase e vira o [item 9 da ROADMAP](../ROADMAP.md#9-visitar-amigos-pela-internet) (o dono não tem amigos para testar por enquanto) (decisão do dono, depois de testar a 21.8)
  - A coordenadora propõe um spike com o app de teste da Valve (480) pelo GodotSteam, que não custa nada, para ver o convite pela lista de amigos funcionando. Se o dono aprovar, vira subetapas novas (volta ao modo plano). Se não, a fase fecha com o encontro na mesma rede, e o passo 3 vira uma fase própria na ROADMAP.

- [x] **21.10 Medida e fechamento** — 2026-11-29 (tamanho: grande · quem: coordenadora)
  - Faz: bateria completa; a medida no desktop (Alta), casa vazia e casa com 3 visitantes; README, ROADMAP e `Início.md`; versão 0.21.0 só se o dono pedir o Release.
  - **Teste do dono (2026-11-29):** "funcionou tudo certo", sozinho, com duas janelas na mesma máquina (o visitante de teste proposto como 21.8.2 não foi preciso).
  - **Medida** (`tools/medir_encontro_casa.gd`, novo; desktop, Alta, vsync desligado na medida, 15 s por trecho): três `MeetingSession` entram por 127.0.0.1, andam em círculo pela sala e falam sem parar (50 pacotes por segundo cada), e a casa manda a própria pose e a própria voz (captura com som gerado). Em 4 rodadas com tudo: **+1,7%, +2,0%, +1,8% e +1,9%** no quadro médio (1,79 → 1,82 ms; ~558 → ~549 fps): dentro da meta de 3%. Separado: só os avatares, +1,2% e +1,7%; só a voz, +0,5%. A rede das 4 pontas custa ~0,12 ms por quadro, mas a parte das 3 visitas não existe na máquina de quem convida (num encontro de verdade, cada visita é outra máquina): a conta real é um pouco menor. Duas rodadas fugiram da curva e foram descartadas: a primeira (a casa vazia já estava em 2,87 ms, contra 1,79 nas outras: a máquina estava ocupada com outra coisa; deu +12,6%) e a primeira só de avatares (uma travada de 83 ms, a primeira compilação dos materiais dos avatares; deu +49%). A janela da medida abriu em 1278x1360.
  - **Bateria completa:** 111 testes, RESULTADO GERAL: TUDO OK (2026-11-29, no checkout da `fase-21`).
  - README (o encontro e a voz no passeio, os caminhos novos do menu), ROADMAP (a fase feita, o item 9) e `Início.md`. Versão: continua 0.20.0 (o Release 0.21.0 só com o pedido do dono).

## Riscos
- **O firewall do Windows** pergunta na primeira vez que a casa abre. O checklist avisa.
- **Duas janelas na mesma máquina dividem o `user://`:** a segunda roda com um config de teste, só de leitura.
- **A sala de quem convida, com as coisas de quem visita:** nesta fase, o visitante vê o tema, a disposição e as cores de quem convida, mas a estante, o mural e as estatísticas continuam mostrando os dados dele.
- **O TwoVoIP não rodar na 4.7.2:** o spike (21.7) vem antes de qualquer integração; a reserva é a voz da Steam, que depende do portão 21.9.
- **Privacidade:** endereço, código, SteamID e nome de amigo nunca vão para log, doc, teste ou prompt da trilha grátis.
- **Limites conhecidos do ENet na mesma rede** (revisão da 21.3): ele monta pacotes de até 32 MB antes da nossa conferência de tamanho (L2; não confirmamos se a Godot deixa baixar esse limite); pacote malformado imprime um ERROR no log (L6); o código de visita passa sem criptografia. Aceitos para a mesma rede; o caminho da internet (21.9) pede um transporte com criptografia.
- **Conteúdo de outra pessoa** é não confiável: nunca passa por `load()` direto (achado do estudo de 15/10, seção 2).

## Fora do escopo
- Nome em cima da cabeça, texto, emotes e sentar.
- Avatar próprio (`.vrm`): um spike depois, primeiro só para o avatar do dono.
- Passear juntos pela cidade (a cidade de cada um é diferente) e a estante do outro na sala.
- Servidor próprio, eventos, loja e mundos da comunidade ([Horizonte](../ROADMAP.md#horizonte-sem-compromisso)).
- Os amigos andando inventados pelo hub ([item 6](../ROADMAP.md#6-amigos-andando-pela-cidade)): é outra fase.

## Decisões tomadas durante a fase
- 2026-11-16: o item 4 da ROADMAP vira a Fase 21, por escolha do dono. A fase começa pelo estudo, e o resto do plano sai dele.
- 2026-11-16 (21.1): a pedido do dono, o estudo olhou também outras alternativas, com a voz por proximidade como requisito (voz da Steam, Epic/EOSG, LiveKit, godot-voip, GD-Sync, WebRTC). Achados: a proximidade vem da Godot (`AudioStreamPlayer3D` no avatar), e a peça de fora só entrega a voz; o primeiro encontro não pede nenhuma peça de fora (ENet); a decisão cara é o caminho da internet. Nenhuma peça foi rodada na 4.7.2: isso é do spike. Preços e termos dos serviços ficam a conferir.
- 2026-11-16 (respostas do dono ao estudo): (1) o primeiro encontro são dois avatares na casa, na mesma rede, sem voz; (2) a sala é a casa de quem convida; (3) a voz por proximidade entra nesta fase; (4) o caminho da internet fica sem decisão: o dono perguntou o que o app ID na Steam implica (taxa de US$ 100 por app, conta de parceiro com dados fiscais, e o hub passa a ser um produto na Steam) e decide depois de testar a voz; (5) começar com 2 pessoas, desenhado para até 4.
- 2026-11-17 (21.2): o plano das subetapas foi aprovado pelo dono.
- 2026-11-17 (21.3): o `check_look_card` ("clique toca quando o alvo muda") falhou uma vez na bateria completa do worker; a triagem repetiu só ele, passou, e o classificou como instável, sem ligação com o diff. As duas baterias seguintes (a do worker e a do merge da 21.4, 106 testes) deram TUDO OK. Fica de olho: se oscilar de novo, vira correção.
- 2026-11-17 (21.3): o avatar só vai na entrada; mudar de cor no meio da visita não chega aos outros (o contrato não tem sinal para isso). Aceito por enquanto.
- 2026-11-20: o dono autorizou o download do TwoVoIP v6.6.2 (TwoVoIP.zip, ~114 MB, MIT) e a 21.7 foi disparada num worktree (`spike-voz`). O dono não terá amigos para testar por um tempo: a fase segue com o que se testa sozinho (duas janelas, desktop e notebook, visitantes simulados na medida da 21.10); a 21.9 (internet) fica para quando houver amigos.
- 2026-11-20 (21.7): o `check_look_card` ("clique toca quando o alvo muda") oscilou pela terceira vez registrada (Fase 17, 21.3 e agora); passou 5 de 5 sozinho. Na próxima oscilação, vira correção.
- 2026-11-21 (21.8): o dono disse "pode disparar a 21.8". Defesas da voz mudadas pelo worker e aceitas pela revisão: ritmo acima de 60 por segundo é jogado fora **sem falta** (depois de uma travada os pacotes chegam juntos); voz de id ausente ou antes do WELCOME é ignorada sem falta; a própria voz de volta vale falta. Volume salvo fora da faixa (todos os volumes) volta ao padrão, em vez de ser cortado.
- 2026-11-21 (21.8): o `check_daynight` ("às 16h15 o sol é dourado", Sky3D) oscilou uma vez na bateria do worker (triagem: instável, sem ligação). Primeira vez registrada.
- 2026-11-29: o dono não consegue ter 2 usuários testando; testou sozinho com duas janelas e disse "funcionou tudo certo". A fase fecha com o encontro na mesma rede, e a 21.9 vira o item 9 da ROADMAP ("Visitar amigos pela internet").
- 2026-11-21 (21.8.1): com o hub acordado mas atrás de outra janela, o microfone continua aberto (como no Discord). Fica assim até o dono decidir; fechar ao perder o foco é uma condição a mais no `can_open_mic()`.
- 2026-12-14 (Release, a pedido do dono): a fase foi para a `main` com a Fase Ambiente (PR #9). Versão **0.21.0** (`project.godot`), pacote do Windows montado por `tools/empacotar_windows.sh` (`GameHub-0.21.0-windows.zip`, 88 MB, 31 arquivos, 27 licenças; a trava passou). O primeiro pacote saiu sem a DLL do TwoVoIP (o empacotador copiava só o exe e o pck, e a 21.8 não o mudou): o exe do pacote abria com a voz quebrada (`voice.gd` não compilava). O empacotador agora copia as bibliotecas dos addons e recusa o pacote sem elas; com a DLL, o exe abriu sem erro de voz. Tag `v0.21.0` e Release no GitHub; o README aponta para ele. A branch `spike-voz` foi apagada (o hash da 21.7 está nas exceções do `check_plan_hashes`).

## Checklist de teste manual (fim da fase)
1. Abrir dois hubs (duas janelas, ou o desktop e o notebook na mesma rede).
2. No primeiro: Esc › Encontro › "Abrir a casa para visita". Se o Windows perguntar do firewall, permitir na rede privada. Anotar o endereço e o código.
3. No segundo: Esc › Encontro › "Visitar", com o endereço e o código. Ele deve ir para dentro da casa, que passa a ter o tema e as cores da casa do primeiro.
4. Andar, correr e pular em cada um: o avatar aparece na tela do outro, com as cores certas, sem deslizar. Olhar o espelho: os dois aparecem.
5. Ligar o microfone nos dois e falar: a voz vem do avatar; andando para longe, ela baixa. Apertar a tecla de mudo: o outro para de ouvir.
6. Sair pela porta no segundo: o avatar some da sala do primeiro, e a casa do segundo volta a ser a dele.
7. "Encerrar" no primeiro: a porta volta ao normal.
