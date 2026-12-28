---
rotulo: ready-for-agent
fase: 27
plano: "[[fase-27]]"
data: "2026-12-27"
---

# Spec da Fase 27: Amigos vivos

O spec do que a fase entrega, do ponto de vista de quem joga. **O como** (subetapas, arquivos, ordem e quem faz) está no [plano](fase-27.md). As palavras seguem o [glossário](../GLOSSARIO.md): **amigo**, **passeio**, **parada**, **rastro**, **ficha do amigo**, **plaquinha**, **robozinho**, **equipe da luz**, **lugar**, **vila**, **porta acesa**, **porta apagada**.

## O problema (Problem Statement)
- **O mundo está vazio:** a vila é bonita e não tem ninguém. Os amigos online ficam parados em volta do obelisco.
- **O amigo parece um enfeite:** é um holograma azul sobre um disco, longe de parecer uma pessoa.
- **Com todos offline, não há sinal deles:** nada diz que alguém jogou ali ontem.
- **Falar com um amigo é fora do hub:** é preciso abrir a Steam e procurar o nome.

## A solução (Solution)
Cada amigo online tem um corpo de verdade e passeia por um lugar que combina com o que ele joga. O que se lê nele é sempre verdade e vem da Steam. O que ele faz é só passeio.

- **Na vila e na praça,** eles andam, param, sentam, conversam em dupla e acenam.
- **O status muda o mundo:** quem abre um jogo vai até a porta, e quem sai some aos poucos.
- **Offline, fica o rastro:** o retrato ao lado da porta do jogo.
- **A ficha** aproxima da pessoa: abre a conversa na Steam.
- **Os robozinhos** mantêm a vila viva mesmo sem nenhum amigo.

## Histórias de usuário (User Stories)

### O corpo
1. Como jogador, quero ver os meus amigos com as cores do personagem deles, para parecerem gente e não projeção.
2. Como jogador, quero que cada amigo tenha sempre o mesmo personagem, para eu o reconhecer de longe.
3. Como jogador com muitos amigos, quero que dois não andem com o mesmo personagem, para não confundir um com o outro.
4. Como jogador que já encontrou um amigo no hub, quero vê-lo com o avatar que ele escolheu.
5. Como jogador, quero ler o nome e o status de quem passa por mim, para saber quem é e o que está fazendo.

### O passeio
6. Como jogador, quero ver amigos andando pela vila, para sentir que há vida ali.
7. Como jogador, quero vê-los sentar nos bancos, olhar o castelo e conversar em dupla, para cada volta ser um pouco diferente.
8. Como jogador, quero que o amigo olhe para mim e acene quando chego perto.
9. Como jogador, quero ficar parado no caminho sem que ninguém me empurre nem me atravesse.
10. Como jogador, quero ver o amigo ausente sentado e quieto, para saber que ele não está ali.
11. Como jogador, quero que o hub nunca invente uma fala, uma opinião ou um jogo de um amigo.
12. Como jogador num computador fraco, quero menos gente andando, para continuar sem travar.

### A Steam no mundo
13. Como jogador, quero ver o amigo ir até a porta quando ele abre um jogo, para saber o que está jogando sem abrir nada.
14. Como jogador, quero que ele volte a passear quando fecha o jogo.
15. Como jogador, quero que quem fica online apareça aos poucos, e quem sai suma do mesmo jeito, sem susto.
16. Como jogador que voltou de um jogo, quero encontrar cada um já no lugar certo.

### O rastro
17. Como jogador, quero ver na porta quem jogou aquele jogo há pouco, para lembrar com quem posso jogar.
18. Como jogador com todos os amigos offline, quero ainda ver esses retratos, para a vila não parecer abandonada.
19. Como jogador, quero ver o rastro também na porta apagada, para ter um motivo de instalar.
20. Como jogador, quero ler de perto quantos jogaram, sem uma lista comprida na parede.

### A ficha
21. Como jogador, quero falar com um amigo e ver a foto, o status e o que ele jogou há pouco.
22. Como jogador, quero abrir a conversa dele na Steam sem procurar o nome.
23. Como jogador, quero ir até a porta do jogo que ele está jogando.
24. Como jogador no controle, quero fazer tudo isso sem o teclado.
25. Como jogador, quero esconder um amigo do mundo e poder voltar atrás.

### Achar um amigo
26. Como jogador, quero ver no mapa onde cada amigo está.
27. Como jogador, quero buscar o nome dele e seguir a faixa de luz até lá, com ele me esperando.

### Os robozinhos
28. Como jogador, quero ver um robozinho varrer a neve e outro cuidar dos lampiões, para a vila ter vida sem download e sem amigos.
29. Como jogador, quero que eles parem e comemorem quando a luz de uma casa acende.
30. Como jogador sem chave da Steam, quero uma vila viva, sem aviso me cobrando nada.

## Decisões de implementação (Implementation Decisions)
As decisões de arquitetura, com os motivos, estão no [plano](fase-27.md#decisões-de-arquitetura). Em resumo, cada peça responde a uma pergunta só:
- **`FriendsService`:** quem está online e o que joga?
- **`FriendRecents`:** o que cada um jogou nas duas semanas?
- **`FriendPlace`:** por onde se anda e onde se para neste lugar?
- **`FriendCrowd`:** onde cada amigo está agora, e para onde vai?
- **`FriendSteps`:** qual é o próximo passo sem bater em ninguém?
- **`FriendNpc`:** como este corpo anda, senta e aparece?
- **`FriendTrace`, `FriendSheet`, `Caretakers`:** o retrato na porta, o painel e os robozinhos.

A verdade tem uma ordem só, e vale a primeira que servir:

```
escondido ou offline      → não tem corpo
joga algo com porta       → na porta (ou na estante do castelo)
ausente                   → sentado
qualquer RPG em 2 semanas → passeia na vila
o resto                   → passeia na praça; se ela encheu, na vila
```

## Decisões de teste (Testing Decisions)
- **Testar o que o jogador percebe:** onde o amigo está, se bate em algo, o que a plaquinha e a ficha dizem. O teste não confere nome de nó interno.
- **O tempo é do teste:** o passeio anda por `advance(delta)`, e 10 minutos cabem em segundos.
- **Os amigos são inventados,** pelo `FriendsService._set_friends`, com `tests/quiet_friends.gd`. Nenhum teste fala com a Steam.
- **O teste tem de falhar com o código errado:** cada `check_*` novo é sabotado uma vez antes da entrega.
- **Exemplos a seguir:** `check_light_crew` (corpos que andam no relógio do teste), `check_owned_games` (dado de fora) e `check_phase5` (amigos na praça e na porta).

## Fora do escopo (Out of Scope)
- Encontrar a pessoa de verdade: internet, convite e voz.
- Passear pelas ruas da grade antiga.
- Refazer a praça.
- Escolher o personagem de um amigo.

## Notas (Further Notes)
- **O pronto para VR** vale para o que é novo: a ficha é um painel no mundo, o banco e o retrato têm medida de gente, e nenhuma câmera se mexe sozinha.
- **Nada pessoal no repositório:** nome, foto, SteamID e jogos dos amigos ficam fora de log, teste, doc e captura.
