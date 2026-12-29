# Estudo: o que a Steam conta sobre os amigos

Data: 2026-12-27 · Só leitura · Base: `dee300c` · Serve ao [item 6 da ROADMAP](../ROADMAP.md#6-amigos-vivos)

A pergunta do dono: o que mais o hub pode saber de um amigo com a chave que já usa, sem gastar e respeitando a privacidade de cada um?

Convenção: **[documentado]** = está na página da Valve. **[medido]** = conferi nesta máquina, contando só quantos amigos mostram cada campo. **[não documentado]** = existe, mas a Valve não descreve nem promete.

Privacidade: nenhum nome, SteamID ou chave aparece aqui nem no log da medida. Os números são ordens de grandeza.

## Resumo

1. **Dá para saber o que cada amigo jogou nas últimas duas semanas,** se ele deixa. Cerca de metade dos amigos mostra, e quase todos esses jogaram algo que o dono também tem **[medido]**. É a base do rastro na porta e da escolha de onde cada um passeia.
2. **É de graça.** O limite da chave comum é de 100.000 consultas por dia **[documentado]**, e uma volta inteira custa uma consulta por amigo.
3. **Cada amigo decide o que mostra.** Quem fecha o perfil não mostra nada, e o hub não tenta contornar.
4. **Nada disso vai para o disco.** Fica na memória e some quando o hub fecha.

## O que o hub já lê

| O quê | De onde | De quanto em quanto tempo |
|---|---|---|
| Quem são os amigos | `ISteamUser/GetFriendList` | 10 minutos |
| Nome, foto, status e jogo atual | `ISteamUser/GetPlayerSummaries`, até 100 pessoas por pedido **[documentado]** | 60 segundos |

A lista de amigos de um perfil privado devolve o erro 401 **[documentado]**.

## O que dá para ler a mais

| O quê | De onde | Quantos amigos mostram **[medido]** | Serve para |
|---|---|---|---|
| Jogos das últimas duas semanas, com o tempo | `IPlayerService/GetRecentlyPlayedGames` **[documentado]** | cerca de metade | o rastro na porta, o lugar do passeio e a ficha |
| A última vez online | `lastlogoff`, no `GetPlayerSummaries` | todos trazem o campo | nada por enquanto: contar quando alguém saiu parece vigia |
| Todos os jogos da pessoa | `IPlayerService/GetOwnedGames`, se os detalhes dos jogos forem visíveis **[documentado]** | a grande maioria | "jogos em comum", se um dia fizer falta. Pesa mais que os recentes |
| Nível e insígnias | `GetSteamLevel` e `GetBadges` **[documentado]** | quase todos | nada por enquanto |
| Moldura e fundo do perfil | `GetProfileItemsEquipped` **[não documentado]** | mais da metade | um enfeite na ficha. Pode sumir sem aviso, então o hub não depende dele |

## O que não dá

- **Saber onde a pessoa está dentro do hub, ou se ela tem o hub.** Isso pede internet entre os hubs, que é o [item 9](../ROADMAP.md#9-visitar-amigos-pela-internet).
- **As horas de um amigo num jogo só.** O `GetSingleGamePlaytime` pede a chave do próprio jogo **[documentado]**.
- **Ver um amigo que está invisível.** Para a Steam ele está offline, e para o hub também.

## As regras que saem daqui

- **A plaquinha só diz a verdade; o corpo só passeia.** Nome, foto, status, jogo e jogos recentes vêm da Steam. Andar, sentar e acenar são do hub.
- **Perguntar pouco:** os jogos recentes, de cada amigo, uma vez por abertura e depois a cada algumas horas. Eles mudam devagar.
- **Só o que serve ao que está na tela.** O hub não pede dado que não mostra.
- **Nada em disco, em log ou em aviso.** A resposta com erro não imprime o endereço, porque a chave vai nele.
- **O amigo escondido:** quem o dono não quiser ver andando fica fora. É uma ideia para a entrevista da fase.

## O que os termos da Steam pedem

Os [termos da Web API](https://steamcommunity.com/dev/apiterms) valem para a chave de cada pessoa:
- a chave é confidencial, e o limite é de 100.000 consultas por dia;
- o programa só busca dado a pedido de quem o usa;
- quem distribui um programa assim precisa de uma política de privacidade e de não parecer endossado pela Valve.

O terceiro ponto só pesa quando o hub for para outras pessoas. Entra na conta da [etapa pública](../ROADMAP.md#horizonte-sem-compromisso).

## O que falta provar

- **Abrir a conversa na Steam a partir do hub.** O hub já usa endereços `steam://` para abrir e instalar jogos. O da conversa não foi testado, e a página da Valve que lista os endereços recusou a leitura automática.
- **De quanto em quanto tempo os jogos recentes mudam** depois que um amigo fecha um jogo.

## Fontes

- [ISteamUser](https://partner.steamgames.com/doc/webapi/ISteamUser) e [IPlayerService](https://partner.steamgames.com/doc/webapi/IPlayerService), da Valve
- [Termos da Web API da Steam](https://steamcommunity.com/dev/apiterms)
- [Lista de métodos do xPaw](https://steamapi.xpaw.me/IPlayerService), para os não documentados
- [GetPlayerSummaries na wiki do TF2](https://wiki.teamfortress.com/wiki/WebAPI/GetPlayerSummaries), para os valores do status
