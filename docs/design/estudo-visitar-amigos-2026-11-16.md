# Estudo: visitar amigos, o menor encontro (2026-11-16)

É a subetapa 21.1 da [Fase 21](../plans/fase-21.md). Atualiza a [exploração de 15/10](exploracao-open-source-2026-10-15.md) e responde às três perguntas da [ROADMAP](../ROADMAP.md#4-visitar-amigos): que funções queremos, que peças servem (e estão vivas) e qual é o menor encontro que dá para testar.

Nada foi baixado nem instalado. Os números de atividade vieram da API do GitHub e do Codeberg em 2026-11-16, contando commits de gente (os de robô ficaram de fora).

**O que este estudo não fez:** não rodou nenhuma peça na Godot 4.7.2. "Roda na 4.7.2" abaixo é o que cada projeto declara; a prova é o spike. Preços e termos dos serviços (Steam, Epic, GD-Sync) estão como eu os conheço e têm de ser conferidos na página de cada um antes de decidir.

## Resumo
1. **O menor encontro não precisa de nenhuma peça de fora.** A Godot já traz a rede (ENet). Dois hubs na mesma rede se veem numa sala, com o avatar de cada um andando.
2. **A voz por proximidade é quase toda da Godot.** O som da voz de cada amigo toca num `AudioStreamPlayer3D` preso ao avatar dele: perto ouve alto, longe ouve baixo, e o lado certo. A peça de fora só capta, comprime e entrega a voz. A candidata é o **TwoVoIP** (MIT, muito ativo).
3. **A decisão cara é como os amigos se acham pela internet**, sem abrir porta no roteador. Há quatro caminhos: Steam, Epic, um servidor pequeno nosso (noray) ou um serviço pronto. Cada um tem um preço diferente, e é a sua decisão principal.
4. **Avatar próprio (VRM) fica para depois do primeiro encontro.** O `AvatarSpec` de hoje (o boneco com as suas cores) já viaja pela rede como um dicionário pequeno e seguro.
5. **Mundos sociais prontos** (V-Sekai, Overte, Hubs) não servem de base: ou estão parados, ou são outro motor. Servem de leitura.

## 1. Que funções queremos

| Função | No primeiro encontro? | Por quê |
|---|---|---|
| Ver o avatar do amigo andando, com as cores dele | **Sim** | É o encontro. O `AvatarBody.animate()` (Fase 20) e o `AvatarSpec.to_dict()` (Fase 13) já existem |
| Uma sala de encontro | **Sim**: a casa de quem convida | A casa já é uma sala pronta, pequena e barata de desenhar |
| Rede simples (um convida, o outro entra) | **Sim** | Sem isso não há encontro |
| Voz por proximidade | **Logo depois** (segundo passo) | Pede a única peça de fora do começo (TwoVoIP) e o microfone. Vale um passo só dela |
| Achar o amigo pela internet, sem mexer no roteador | **Terceiro passo** | É a decisão cara (seção 4). Os dois primeiros passos funcionam sem ela, na rede de casa |
| Espelho | Já existe | O espelho mostra o seu corpo desde a Fase 20. Com um amigo na sala, ele passa a refletir os dois |
| Avatar próprio (`.vrm`) | **Depois** | Conteúdo de outra pessoa é não confiável; pede validador. Seção 5 |
| Passear juntos pela cidade | **Depois** | A cidade de cada um é diferente (vem da biblioteca). Visitar a cidade do outro é uma fase própria |
| Texto, emotes, sentar | **Depois** | Emotes pedem animações novas (pedido de asset) |

## 2. A voz por proximidade

O efeito "por proximidade" não vem da biblioteca de voz. Ele vem do jeito de tocar:
- a voz de cada amigo chega como pacotes pequenos de áudio;
- o hub toca esses pacotes num `AudioStreamPlayer3D` que é filho do avatar dele;
- a Godot faz o resto: o volume cai com a distância, o som vem do lado certo, e dá para abafar atrás de parede com o que o hub já usa nos sons de ambiente.

Por isso serve qualquer peça que entregue a voz **separada por pessoa**. Não serve a que mistura todas as vozes antes de entregar.

| Peça | Licença | Viva? | Pede servidor? | Proximidade | Veredito |
|---|---|---|---|---|---|
| [TwoVoIP](https://github.com/goatchurchprime/two-voip-godot-4) | MIT | **Sim**: 155 commits em 2026, versão 6.6.2 de 2026-11-16 | Não: os pacotes vão pela rede que já existir | Sim (voz por pessoa, tocada no avatar) | **Recomendada.** Opus, redução de ruído (RNNoise) e "só manda quando fala". Declara as seis plataformas da Godot |
| Voz da Steam (pelo GodotSteam) | MIT (o addon) | Sim (seção 4) | Não | Sim (entrega os pacotes por pessoa) | Boa **se** o caminho da rede for a Steam: não pede segunda peça. Sem redução de ruído própria |
| Voz da Epic (pelo [EOSG](https://github.com/3ddelano/epic-online-services-godot)) | MIT (o addon); o serviço é fechado | Sim: 40 commits em 2026 | Usa os servidores da Epic | **A conferir**: é voz por sala; preciso ler se entrega o volume por pessoa | Só se o caminho da rede for a Epic |
| [godot-livekit](https://github.com/NodotProject/godot-livekit) | MIT | Ativo (72 commits em 2026), mas novo e pequeno (6 estrelas) | **Sim**: um servidor LiveKit (nosso ou pago) | Sim | Não agora: é servidor e uma peça pouco testada |
| [godot-voip](https://github.com/ikbencasdoei/godot-voip) | MIT | **Parado** desde 2024-09 | Não | Sim | Não: parado, e sem compressão Opus |
| godot-speech (V-Sekai) | MIT | Arquivado | — | — | Não |
| Mumble, Vivox, Discord | variados | — | Sim, ou serviço fechado | — | Não: não achei peça viva e aberta para a Godot; Vivox e Discord são fechados e pedem conta |

**O que a voz traz de trabalho nosso**, com qualquer peça: a permissão do microfone, uma tecla de mudo, um aviso claro de "microfone ligado", e nunca gravar nada.

## 3. A rede: como os dois hubs conversam

Duas coisas diferentes:
- **o transporte** (como os pacotes vão de um hub ao outro);
- **a sincronia** (como o avatar do outro anda suave na minha tela).

Para a sincronia, o encontro é simples: ninguém atira em ninguém, não há disputa. Basta mandar a posição, a direção e a velocidade umas 10 a 20 vezes por segundo e suavizar na chegada. O `animate()` cuida do passo.

| Peça | Licença | Viva? | Para quê | Veredito |
|---|---|---|---|---|
| Rede da Godot (ENet, `MultiplayerAPI`, `MultiplayerSynchronizer`) | MIT (é a Godot) | Sim | Transporte direto e sincronia básica. Zero download | **A base do primeiro encontro** |
| [netfox](https://github.com/foxssake/netfox) | MIT | **Sim**: 90 commits em 2025, 73 em 2026 (o último em 2026-11-09). Só GDScript | Movimento suave, relógio comum, correção de atraso | **Só se precisar.** É feito para jogo de ação. Para avatares passeando, a suavização nossa deve bastar; o spike diz |
| [webrtc-native](https://github.com/godotengine/webrtc-native) | MIT | Sim: 38 commits em 2026, versão 1.2.2 de 2026-09-30 (é da própria Godot) | Transporte que atravessa roteador | Um dos caminhos da seção 4 |
| [Nakama](https://github.com/heroiclabs/nakama) + [cliente Godot](https://github.com/heroiclabs/nakama-godot) | Apache-2.0 | Servidor vivo (100 commits em 2026); o cliente Godot anda devagar (versão de 2024) | Contas, amigos, salas, chat | Não agora: é um servidor inteiro para manter |

## 4. A decisão cara: achar o amigo pela internet

Dentro da mesma rede (ou com duas janelas na mesma máquina), o ENet liga direto. Pela internet, o roteador de casa barra a conexão que chega. Alguém tem de apresentar um hub ao outro e, quando a ligação direta falha, repassar os pacotes. Os caminhos:

| Caminho | Peça | Viva? | O que custa | O amigo precisa de | Observação |
|---|---|---|---|---|---|
| **A. Steam** | [GodotSteam](https://codeberg.org/godotsteam/godotsteam) (MIT; versão 4.24 de 2026-11-08, GDExtension para a Godot 4.4+) | **Sim**, uma versão por mês | Um **app ID próprio** na Steam (uma taxa única, a conferir). Sem ele, só o app de teste da Valve (480), que não serve para distribuir | Só a Steam aberta, que ele já tem | Convite pela lista de amigos da Steam, repasse pelos servidores da Valve e voz inclusa. É o que mais combina com o hub. O peso: o hub passa a rodar como um app da Steam |
| **B. Epic** | [EOSG](https://github.com/3ddelano/epic-online-services-godot) (MIT; versão 2.3.1 de 2026-09-15, Godot 4.2+, Windows e Linux x64) | Sim: 40 commits em 2026 | Uma conta de desenvolvedor da Epic (gratuita, a conferir) | Nada, se usar a identificação por aparelho (a conferir) | Repasse e voz de graça, sem app ID da Steam. O SDK da Epic é fechado e tem termos próprios |
| **C. Servidor pequeno nosso** | [noray](https://github.com/foxssake/noray) (MIT) + netfox.noray | Anda devagar, mas anda: 7 commits em 2026 | **Um servidor ligado** (uma máquina barata na nuvem). É o primeiro custo mensal do projeto | Nada | Tudo aberto e sob o nosso controle. O autor mantém um servidor público só para testes |
| **D. WebRTC** | webrtc-native (MIT) | Sim | Um servidor de apresentação (pequeno) e, para os casos difíceis, um de repasse | Nada | Parecido com o C, com mais peças para montar |
| **E. Serviço pronto** | [GD-Sync](https://github.com/GD-Sync/GD-Sync) (169 estrelas, ativo em 2026-10; licença a conferir) | Sim | Plano grátis com limite (a conferir); depois, pago | Nada | Salas e repasse prontos. Fica preso a uma empresa pequena |
| **F. Sem nada** | só o ENet | — | Zero | **Abrir uma porta no roteador**, ou usar uma VPN de amigos (Tailscale, ZeroTier) | Serve ao teste entre você e um amigo paciente. Não serve à etapa 2 do produto |

**Recomendação:** não decidir agora. Os passos 1 e 2 (seção 6) não dependem disto e mostram se o encontro tem graça. Quando chegar a hora, a ordem que eu olharia é **A (Steam)**, se você aceitar o app ID; senão **B (Epic)**; e o **C** só se você preferir tudo aberto e aceitar o custo mensal.

**Regra de arquitetura, em qualquer caminho:** o hub fala com um contrato só ("abrir encontro", "entrar", "sair", "mandar", "chegou"). Quem sabe se por baixo é ENet, Steam ou Epic é um ponto único, como o `SteamClient` em `autoload/platform/`. Assim o passo 1 (ENet) não é jogado fora quando o caminho de internet entrar.

## 5. Avatar próprio

- **Hoje:** o `AvatarSpec` vira um dicionário pequeno (`{"version": 1, "body": "human", "colors": {...}}`). Mandar isso pela rede é seguro: quem recebe valida as cores e o corpo conhecido, e nada é carregado como arquivo.
- **[godot-vrm](https://github.com/V-Sekai/godot-vrm)** (MIT): anda devagar (4 commits em 2025, 7 em 2026, o último em 2026-07-08, quando foi acertado para a Godot 4.7). Abre e exporta `.vrm`. Três pendências, as mesmas de outubro: carregar o arquivo com o hub rodando (o addon é pensado para o editor), o peso do material de anime, e o `.vrm` de outra pessoa, que é conteúdo não confiável e tem de passar por um validador.
- **Veredito:** fora do primeiro encontro. Entra como um spike próprio depois, primeiro só para o **seu** avatar (arquivo seu, no seu `user://`), e só depois pela rede.

## 6. O menor encontro que dá para testar

Três passos, do mais barato ao mais caro. Cada um se testa sozinho.

**Passo 1: dois avatares numa sala (sem nenhuma peça de fora).**
- Na casa, uma opção "Abrir a casa para visita". O outro hub escolhe "Visitar" e digita o endereço.
- O visitante aparece na sua sala com o corpo e as cores dele, andando, correndo e pulando. Você aparece na dele.
- Teste: **duas janelas do hub na mesma máquina** (os testes automáticos fazem isso sem janela) e, depois, o desktop e o notebook na mesma rede.
- O que o hub já tem: `AvatarBody.animate()`, `AvatarSpec.to_dict()`, a casa e o espelho.
- O que é novo: o contrato de rede (em `autoload/`, sem conhecer mundo), uma peça "avatar remoto" em `components/`, e a casa aceitar um visitante.

**Passo 2: voz por proximidade.**
- TwoVoIP capta e comprime; os pacotes vão pela mesma conexão; a voz toca no avatar do amigo.
- Teste: desktop e notebook, um em cada cômodo. Andando para longe do avatar, a voz baixa.
- Pede a sua permissão para baixar o TwoVoIP (um zip; digo o tamanho e a versão na hora) e um spike numa branch.

**Passo 3: pela internet.**
- O caminho escolhido na seção 4, atrás do mesmo contrato.
- Teste: você e um amigo de verdade, cada um na sua casa.

## 7. Mundos sociais prontos (só leitura)

| Projeto | Situação | Serve de base? |
|---|---|---|
| [V-Sekai](https://github.com/V-Sekai/v-sekai-game) (MIT, Godot) | Parado: o último commit de código é de 2025-06-10; em 2026, 8 commits, 4 de robô | Não. Leitura de ideias (validador de conteúdo, avatar) |
| [Overte](https://github.com/overte-org/overte) (Apache-2.0) | Vivo, mas é um motor próprio | Não. Referência de voz espacial e de mundos ligados |
| [Hubs](https://github.com/Hubs-Foundation/hubs) (MPL-2.0) | Mantido pela comunidade; roda no navegador | Não. Referência de convite por link |
| VRChat, Resonite | Fechados | Não. Só como referência de função, vistos de fora |

## 8. Perguntas para o dono

1. **O primeiro encontro é o passo 1** (dois avatares na sua casa, na mesma rede, sem voz)? É o que recomendo: dá para ver em uma ou duas subetapas.
2. **A sala é a casa de quem convida?** A alternativa é uma sala nova, só de encontro (mais trabalho, sem ganho no começo).
3. **A voz entra nesta fase** (passo 2, com o TwoVoIP) ou fica para a fase seguinte?
4. **O caminho da internet:** você aceita o hub ter um **app ID na Steam** (caminho A)? Se não, prefere a Epic (B) ou um servidor nosso com custo mensal (C)? Pode responder "decido depois do passo 2".
5. **Quantas pessoas por encontro?** Recomendo começar com 2 e desenhar para até 4.

## Fontes
- API do GitHub e do Codeberg em 2026-11-16: licença, commits por ano e versões de cada repositório citado.
- [Exploração de 2026-10-15](exploracao-open-source-2026-10-15.md) e a correção de 2026-11-12 sobre o V-Sekai.
- Código do hub: `profiles/avatar_spec.gd`, `components/avatar/avatar_body.gd`, `autoload/friends_service.gd`.
