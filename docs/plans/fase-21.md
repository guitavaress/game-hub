# Fase 21: Visitar amigos

**Status:** aprovado em 2026-11-16 (o estudo) e em 2026-11-17 (as subetapas); em andamento
**Branch:** `fase-21`, criada da `main` depois do Release 0.20.0.

## Para o dono (até 10 linhas)
- **O que você vai ver quando a fase acabar:** você abre a sua casa para visita, um amigo entra com o endereço e um código, e cada um vê o avatar do outro andando pela sala (e no espelho). Com o microfone ligado, um ouve o outro, mais baixo quanto mais longe.
- **Ordem:** o encontro por dentro (nada na tela) e o avatar do visitante → a casa recebe visita e a aba "Encontro" no menu → a voz por proximidade → a decisão da internet → medida e fechamento.
- **Agora:** a 21.3 (o encontro por dentro) e a 21.4 (o avatar do visitante), em paralelo. Ainda nada para testar.
- **Para testar:** o primeiro teste é depois da 21.6: duas janelas do hub na mesma máquina e, depois, o desktop e o notebook na mesma rede.
- **Decisões que esperam você:** (1) a permissão para baixar o TwoVoIP, pedida na 21.7; (2) o caminho da internet (app ID na Steam, Epic ou servidor nosso), só depois de testar a voz.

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
- [ ] **21.3 O contrato do encontro** (tamanho: grande, arquitetura · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: um segundo Opus, só de leitura, porque é a porta por onde entra dado de fora)
  - Faz: `Meeting`, `MeetingSession`, o protocolo (entrada com código e versão, avatar, sala, pose, saída, limite de 4, tempo esgotado) e o transporte ENet. Nada muda na tela.
  - Arquivos: `autoload/meeting.gd`, `autoload/meeting/meeting_session.gd`, `autoload/meeting/meeting_protocol.gd`, `autoload/meeting/meeting_transport.gd`, `autoload/meeting/meeting_transport_enet.gd` (novos); `project.godot` (o autoload); `autoload/app_config.gd` (`[meeting] port`).
  - Teste: `tests/check_meeting.gd` (novo): duas e quatro sessões em `127.0.0.1`; código errado e versão errada são recusados; o quinto não entra; pacote malformado ou grande demais é descartado; sair avisa os outros. O `check_platform` continua ok. Bateria completa.
  - Manual: nada na tela.
  - Commit: `Fase 21.3: o contrato do encontro`
- [ ] **21.4 O avatar remoto** (tamanho: pequena · quem: Sonnet, worker · esforço: medium · trilha B, em paralelo com a 21.3)
  - Faz: `RemoteAvatar` recebe poses, suaviza e anima; pinta pelo dicionário do avatar (cor inválida vira a cor padrão); some com um fade quando as poses param.
  - Arquivos: `components/remote_avatar/remote_avatar.gd`, `tests/check_remote_avatar.gd` (novos).
  - Teste: `check_remote_avatar`, `check_avatar`. Uma captura do avatar andando.
  - Commit: `Fase 21.4: o avatar remoto`
- [ ] **21.5 A casa recebe visita** (tamanho: grande, integração · quem: Opus, worker novo · esforço: high · trilha A · depois da 21.3 e da 21.4)
  - Faz: a casa manda a pose, cria e remove os `RemoteAvatar` (na camada 20 e na do espelho), publica a "sala" (`set_room`) e, em quem visita, veste a sala de quem convida e depois devolve a sua. A porta mostra o estado ("Casa aberta · 1 visita").
  - Arquivos: `worlds/home/home.gd` (as escolhas passam a poder vir de um dicionário), `worlds/home/home_visit.gd` (novo, para o `home.gd` não crescer), `worlds/home/home_mirror.gd` (só se o reflexo pedir).
  - Teste: `tests/check_home_visit.gd` (novo): o visitante aparece na sala e some ao sair; a sala de quem visita troca e volta; o `config.cfg` não muda. `check_home`, `check_mirror`. Bateria completa. Capturas: a sala com um visitante, o espelho com os dois.
  - Commit: `Fase 21.5: a casa recebe visita`
- [ ] **21.6 Convidar e visitar** (tamanho: pequena, UI localizada · quem: Sonnet, worker · esforço: medium · trilha B, em paralelo com a 21.5)
  - Faz: a aba "Encontro" no menu de pausa: "Abrir a casa para visita" (mostra o endereço e o código), "Visitar" (endereço e código), o estado, quem está presente e "Encerrar". Avisos "Um amigo chegou" e "saiu". Quem visita é levado para dentro de casa (`travel_to`); sair pela porta encerra a visita.
  - Arquivos: `ui/meeting_view.gd` (novo), `ui/pause_menu.gd`; `tests/check_meeting_view.gd` (novo).
  - Teste: `check_meeting_view`, `check_menu_keyboard`, `check_gamepad`. Captura da aba.
  - Manual (o primeiro teste do dono): duas janelas do hub na mesma máquina e, depois, o desktop e o notebook na mesma rede. Um roteiro em `tools/` abre a segunda janela com um config de teste (outra cor de avatar), sem tocar no seu.
  - Commit: `Fase 21.6: convidar e visitar`

**Passo 2: voz por proximidade**
- [ ] **21.7 Spike da voz** (tamanho: grande, adoção de addon · quem: Opus · esforço: high · trilha A · branch `spike-voz`)
  - Antes: **pedir permissão ao dono** para baixar o TwoVoIP (nome, origem, versão, tamanho, e as licenças do Opus, do RNNoise e do SpeexDSP).
  - Faz: prova que ele carrega na Godot 4.7.2, no Windows e no Linux; capta o microfone, comprime e toca num `AudioStreamPlayer3D`; mede o atraso e o custo. O resultado e a decisão (segue ou troca de peça) vêm para este plano.
- [ ] **21.8 A voz no encontro** (tamanho: grande, integração e dados salvos · quem: Opus, worker novo · esforço: high · trilha A · revisão de risco: um segundo Opus, por causa do microfone e da privacidade)
  - Faz: a voz de cada visitante sai do avatar dele (o volume cai com a distância). Microfone desligado por padrão; uma tecla de mudo; um sinal claro no HUD quando ele está aberto; o volume da voz em Esc › Som e vídeo; nada é gravado.
  - Arquivos: `autoload/voice/` (o ponto único do TwoVoIP), `components/remote_avatar/remote_avatar.gd`, `autoload/meeting/` (o canal da voz), `ui/hud.gd`, `ui/settings_view.gd`, `autoload/app_config.gd`, `default_bus_layout.tres` (um barramento "Voz", gerado pelo editor ou por script), `README.md` (crédito e licença).
  - Teste: `tests/check_voice.gd` (novo; sem microfone: pacotes de teste entram e saem, o mudo corta o envio, o volume segue a distância). Bateria completa.
  - Manual: o desktop e o notebook, um em cada cômodo.
  - Commit: `Fase 21.8: a voz no encontro`

**Passo 3: pela internet**
- [ ] **21.9 Portão: o caminho da internet** (decisão do dono, depois de testar a 21.8)
  - A coordenadora propõe um spike com o app de teste da Valve (480) pelo GodotSteam, que não custa nada, para ver o convite pela lista de amigos funcionando. Se o dono aprovar, vira subetapas novas (volta ao modo plano). Se não, a fase fecha com o encontro na mesma rede, e o passo 3 vira uma fase própria na ROADMAP.

- [ ] **21.10 Medida e fechamento** (tamanho: grande · quem: coordenadora)
  - Faz: bateria completa; a medida no desktop (Alta), casa vazia e casa com 3 visitantes; README, ROADMAP e `Início.md`; versão 0.21.0 só se o dono pedir o Release.

## Riscos
- **O firewall do Windows** pergunta na primeira vez que a casa abre. O checklist avisa.
- **Duas janelas na mesma máquina dividem o `user://`:** a segunda roda com um config de teste, só de leitura.
- **A sala de quem convida, com as coisas de quem visita:** nesta fase, o visitante vê o tema, a disposição e as cores de quem convida, mas a estante, o mural e as estatísticas continuam mostrando os dados dele.
- **O TwoVoIP não rodar na 4.7.2:** o spike (21.7) vem antes de qualquer integração; a reserva é a voz da Steam, que depende do portão 21.9.
- **Privacidade:** endereço, código, SteamID e nome de amigo nunca vão para log, doc, teste ou prompt da trilha grátis.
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

## Checklist de teste manual (fim da fase)
1. Abrir dois hubs (duas janelas, ou o desktop e o notebook na mesma rede).
2. No primeiro: Esc › Encontro › "Abrir a casa para visita". Se o Windows perguntar do firewall, permitir na rede privada. Anotar o endereço e o código.
3. No segundo: Esc › Encontro › "Visitar", com o endereço e o código. Ele deve ir para dentro da casa, que passa a ter o tema e as cores da casa do primeiro.
4. Andar, correr e pular em cada um: o avatar aparece na tela do outro, com as cores certas, sem deslizar. Olhar o espelho: os dois aparecem.
5. Ligar o microfone nos dois e falar: a voz vem do avatar; andando para longe, ela baixa. Apertar a tecla de mudo: o outro para de ouvir.
6. Sair pela porta no segundo: o avatar some da sala do primeiro, e a casa do segundo volta a ser a dele.
7. "Encerrar" no primeiro: a porta volta ao normal.
