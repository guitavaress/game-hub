# Fase 21: Visitar amigos

**Status:** aprovado em 2026-11-16 (só a 21.1, o estudo; o resto da fase sai dele)
**Branch:** `fase-21`, criada da `main` depois do Release 0.20.0.

## Para o dono (até 10 linhas)
- **O que você vai ver quando a fase acabar:** você e um amigo, cada um no seu hub, se encontram no mesmo lugar e veem o avatar um do outro andando. O tamanho exato do encontro (voz, avatar próprio, sala) sai do estudo.
- **Agora:** a 21.1 (o [estudo](../design/estudo-visitar-amigos-2026-11-16.md)) está feita. A próxima é a 21.2: com as suas respostas, o plano ganha as subetapas de verdade.
- **Para testar:** nada ainda. Leia o resumo e a seção 8 do estudo.
- **Decisões que esperam você** (seção 8 do estudo): (1) o primeiro encontro é dois avatares na sua casa, na mesma rede, sem voz? (2) a sala é a casa de quem convida? (3) a voz por proximidade entra nesta fase? (4) o caminho da internet: app ID na Steam, Epic ou servidor nosso (pode ficar para depois); (5) quantas pessoas por encontro.

## Contexto
É a fase [4. Visitar amigos](../ROADMAP.md#4-visitar-amigos), escolhida pelo dono em 2026-11-16 para ser a Fase 21. O encontro com os amigos passa a acontecer **dentro do hub**: avatar próprio, espelho, voz, sala de encontro e uma rede simples.

A fase tinha sido adiada em 2026-11-12, porque o jogo do V-Sekai (a base pensada) está parado desde junho de 2025. Por isso ela começa por um estudo curto, que atualiza o [estudo de 15/10](../design/exploracao-open-source-2026-10-15.md). O V-Sekai entra como leitura de ideias, e não como base.

O que o hub já tem e serve ao encontro:
- **O corpo que anda** (Fase 20): `AvatarBody.animate(velocidade, no_chão)`, em `components/avatar/avatar_body.gd`, escolhe parado, andar, correr e pular sem o pé deslizar.
- **O avatar como dado:** `AvatarSpec` e `avatar_catalog.tres` (Fase 13), feitos para ser "o formato que a V4 vai trocar".
- **O holograma do amigo:** `components/friend_npc/`, com os amigos vindos do `friends_service` (Steam Web API).
- **A casa:** uma sala pronta, que não conhece nenhum mundo.

## Pronto quando
- O plano da fase sai do estudo, com o menor encontro definido (é o critério da ROADMAP).
- Os critérios do encontro em si entram aqui depois da 21.1.

## Decisões de arquitetura
- **Nenhuma ainda.** Saem do estudo. O que já vale, pelas regras do projeto:
  - a rede é um sistema genérico em `autoload/`, que não conhece mundo;
  - código de terceiros fica atrás de um ponto único, com licença permissiva, versão fixada e permissão antes de baixar;
  - toda adoção começa com um spike numa branch.

## Subetapas
- [x] **21.1 Estudo: o menor encontro** (feita em 2026-11-16: [estudo](../design/estudo-visitar-amigos-2026-11-16.md))
  - Cabeçalho original: (tamanho: só de docs · quem: a sessão coordenadora · sem bateria)
  - Faz: escreve `docs/design/estudo-visitar-amigos-2026-11-16.md`, que responde às três perguntas da ROADMAP:
    1. **Que funções queremos** (avatar próprio, espelho, voz, sala de encontro, rede) e quais cabem no primeiro encontro.
    2. **Para cada peça candidata:** a licença; se o projeto está vivo (commits **de código** por ano, não de robô); se roda na Godot 4.7.2 oficial, com binários de Windows e Linux x86_64; se pede servidor. Candidatas: a rede da própria Godot (ENet e WebRTC, sem addon), netfox (com o noray), GodotSteam (lobby e relay da Steam; pesa o app ID próprio), TwoVoIP (voz), godot-vrm (avatar próprio) e Nakama (só se houver servidor).
    3. **Qual é o menor encontro que dá para testar,** com o que o hub já tem.
  - Como: leitura do código aberto e da API do GitHub. Sem REA e sem baixar nada.
  - Arquivos: `docs/design/estudo-visitar-amigos-2026-11-16.md` (novo); este plano, a ROADMAP e o `Início.md` (andamento).
  - Manual: o dono lê o resumo do estudo e responde às perguntas.
  - Commit: `Docs: estudo da Fase 21 (visitar amigos)`
- [ ] **21.2 Replanejar** (quem: a sessão coordenadora, no modo plano)
  - Faz: com as respostas do dono, este plano ganha as subetapas de verdade, com tamanho, modelo, esforço e trilha.
  - Esboço provável, a confirmar pelo estudo:
    - um spike numa branch: dois hubs se veem numa sala;
    - o avatar de quem visita anda com o `animate()` e é pintado pelo `AvatarSpec` dele;
    - o convite e a entrada (como o amigo chega);
    - voz e avatar próprio, só se o estudo disser que cabem;
    - medida no desktop e fechamento.

## Riscos
- **Peça morta ou presa a servidor.** O estudo conta os commits de código antes de qualquer adoção (foi o que faltou com o V-Sekai).
- **Privacidade.** SteamID, nome de amigo e chave nunca vão para doc, teste, log ou prompt da trilha grátis.
- **Conteúdo de outra pessoa** (avatar, dados que chegam pela rede) é não confiável: nunca passa por `load()` direto (achado do estudo de 15/10, seção 2).
- **A rede pede duas máquinas para testar.** O estudo diz como o menor encontro é testado numa máquina só (duas janelas do hub) e com o notebook.

## Fora do escopo
- Eventos, loja, mundos da comunidade e servidor pago ([Horizonte](../ROADMAP.md#horizonte-sem-compromisso)).
- Os amigos andando inventados pelo hub ([item 6](../ROADMAP.md#6-amigos-andando-pela-cidade)): é outra fase.

## Decisões tomadas durante a fase
- 2026-11-16: o item 4 da ROADMAP vira a Fase 21, por escolha do dono. A fase começa pelo estudo, e o resto do plano sai dele.
- 2026-11-16 (21.1): a pedido do dono, o estudo olhou também outras alternativas, com a voz por proximidade como requisito (voz da Steam, Epic/EOSG, LiveKit, godot-voip, GD-Sync, WebRTC). Achados: a proximidade vem da Godot (`AudioStreamPlayer3D` no avatar), e a peça de fora só entrega a voz; o primeiro encontro não pede nenhuma peça de fora (ENet); a decisão cara é o caminho da internet. Nenhuma peça foi rodada na 4.7.2: isso é do spike. Preços e termos dos serviços ficam a conferir.

## Checklist de teste manual (fim da fase)
Entra depois da 21.2, quando o menor encontro estiver definido.
