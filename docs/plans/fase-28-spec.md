---
rotulo: ready-for-agent
fase: 28
plano: "[[fase-28]]"
data: "2026-12-29"
---

# Spec da Fase 28: O centro

O spec do que a fase entrega, do ponto de vista de quem joga. **O como** (subetapas, arquivos, ordem e quem faz) está no [plano](fase-28.md). As palavras seguem o [glossário](../GLOSSARIO.md): **centro**, **ponta**, **arco**, **fachada**, **campo**, **lugar**, **vila**, **torre da casa**, **endereço**, **amigo**, **passeio**, **parada** e **robozinho**.

## O problema (Problem Statement)
- **A primeira vista é a pior:** quem sai de casa pisa num quadrado de concreto entre ruas de asfalto, com uma coluna no meio.
- **Com poucos jogos, a cidade parece abandonada:** sobram terrenos vazios, uma mureta e um horizonte de blocos cinza.
- **Nada diz para onde ir:** letreiros enormes flutuam no céu porque a cidade não se explica sozinha.
- **O mundo muda de lugar:** um jogo instalado pode empurrar um bairro inteiro, e o que se aprendeu do caminho se perde.
- **Os lugares novos não têm onde entrar:** só o norte tem espaço reservado.

## A solução (Solution)
O meio do mundo vira um **centro** pequeno, fechado e sempre igual. Dele saem cinco **pontas**, cada uma no seu rumo, para sempre.

- **O centro** tem fonte, bancos, árvores, lampiões e fachadas de pedra e tijolo. Ele não depende da biblioteca.
- **Cada arco** conta para onde leva: pedra e neve para a vila, pedra com musgo para a mata, tijolo e aço para os galpões, vidro para as torres, reboco colorido para os sobrados.
- **Os bairros antigos** esperam na ponta do lugar que vai trocá-los.
- **A torre da casa** é o marco do centro, com o relógio, de frente para o castelo.
- **O campo e a mata** ocupam o lugar do vazio.
- **Amigos, pombos, um cachorro e robozinhos** dão vida, mesmo sem nenhum jogo.

## Histórias de usuário (User Stories)

### O centro
1. Como jogador que sai de casa, quero ver um lugar bonito e completo logo na porta, para ter vontade de ficar.
2. Como jogador com poucos jogos instalados, quero um centro sem buracos, para o hub não parecer vazio.
3. Como jogador sem nenhum jogo, quero o mesmo centro, para o hub funcionar desde o primeiro dia.
4. Como jogador, quero ver a vila e o castelo da porta de casa, para saber que há algo além da praça.
5. Como jogador, quero dar a volta na fonte em poucos segundos, para o centro ser um lugar de passagem gostoso, e não uma caminhada.
6. Como jogador à noite, quero janelas acesas, lampiões e luz perto da fonte, para o centro continuar acolhedor.
7. Como jogador, quero ouvir a água de perto e uma badalada baixa na hora cheia, para o lugar parecer vivo.
8. Como jogador num computador fraco, quero um centro mais simples na Leve, para andar sem travar.

### Os caminhos
9. Como jogador, quero saber aonde cada saída leva só de olhar o arco, sem letreiro no céu.
10. Como jogador, quero que cada lugar fique sempre no mesmo rumo, para aprender o caminho uma vez.
11. Como jogador que instala um jogo novo, quero que nada mude de lugar por causa disso.
12. Como jogador sem jogos de um tipo, quero ver um portão fechado com um jardim atrás, e não uma rua que dá em nada.
13. Como jogador, quero que os marcos dos bairros antigos continuem à vista, para saber para que lado ir enquanto o lugar novo não chega.
14. Como jogador, quero buscar um jogo e seguir a faixa até a porta, em qualquer ponta.
15. Como jogador, quero abrir o mapa e reconhecer a estrela, com as cinco pontas e os nomes.
16. Como jogador com pressa, quero o metrô no centro, como atalho para cada bairro.
17. Como jogador, quero fechar um jogo e voltar à mesma porta, como sempre.

### Em volta
18. Como jogador, quero ver campo, árvores e colinas em vez de blocos cinza, para o mundo não parecer inacabado.
19. Como jogador curioso, quero andar pelo campo e parar numa mata fechada, sem cair nem ver o fim do chão.
20. Como jogador, quero que os bairros antigos tenham mais luz à noite, para não destoarem tanto do centro.

### A sua casa
21. Como jogador que mora no loft, quero que a torre seja a construção mais bonita do centro, para reconhecer a minha casa de qualquer ponta.
22. Como jogador, quero ver a vila e o castelo da minha janela.
23. Como jogador que mora na cabana, quero que a torre continue de pé, acesa e com o relógio andando, e que a porta me diga onde a minha casa está.
24. Como jogador, quero trocar de tema quando quiser, sem ficar preso nem perder a porta.
25. Como jogador no loft à noite, quero enxergar os cantos da sala.

### A vida
26. Como jogador, quero ver amigos sentados nos bancos e na beira da fonte, e uma dupla conversando.
27. Como jogador, quero que os pombos ciscem, saiam do caminho quando ando e levantem voo quando corro.
28. Como jogador, quero um cachorro que passeia, cheira os bancos e deita perto da fonte, para cada volta ser um pouco diferente.
29. Como jogador, quero ver um robozinho varrer as folhas e outro jogar milho aos pombos.
30. Como jogador com todos os amigos offline, quero que o centro continue vivo com os bichos e os robozinhos.

## Decisões de implementação (Implementation Decisions)
As decisões de arquitetura, com os motivos, estão no [plano](fase-28.md#decisões-de-arquitetura). Em resumo, cada peça responde a uma pergunta só:
- **`CenterPlan`:** onde fica cada coisa do centro?
- **`TipSpec`:** o que há nesta ponta, em que rumo e com que arco?
- **`SectorLayout`:** onde ficam os quarteirões dos bairros que esperam nesta ponta?
- **`Center`:** como o centro se monta, de dia e de noite?
- **`Field`:** o que há em volta, e onde o mundo acaba?
- **`CenterWays`:** qual é o caminho a pé entre dois pontos?
- **`CenterStops`:** onde os amigos param e por onde andam?
- **`HomeTower`:** como é a torre, e a porta dela abre agora?
- **`PigeonFlock`, `Dog`, `Caretakers`:** como os bichos e os robozinhos se mexem nos pontos que receberam?

O que muda com a biblioteca, e o que nunca muda:

```
nunca muda          → centro, arcos, rumo das pontas, portões, vila, torre, metrô do centro
muda com os jogos   → quantos quarteirões há em cada ponta, e se o arco dela está aberto
muda com o tema     → se a porta da torre abre
muda com as horas   → nada na planta (o terreno que crescia vira campo)
```

## Decisões de teste (Testing Decisions)
- **Testar o que o jogador percebe:** se a posição mudou, se o caminho chega, se há algo no meio, se dá para ver o fim do mundo. O teste não confere nome de nó interno.
- **A mesma pergunta em cinco bibliotecas:** 0, 1, 10, 200 e 400 jogos, com a lista falsa de sempre.
- **O tempo é do teste:** pombos, cachorro, robozinhos e amigos andam por `advance(delta)`, e 10 minutos cabem em segundos.
- **O teste tem de falhar com o código errado:** cada `check_*` novo, e cada antigo que mudar de pergunta, é sabotado uma vez antes da entrega.
- **Exemplos a seguir:** `check_village_plan` (planta sem nós), `check_friend_places` (nada no caminho), `check_caretakers` (corpos no relógio do teste) e `check_endereco_casa` (a troca de tema).

## Fora do escopo (Out of Scope)
- Entrar nas fachadas, sentar você mesmo num banco e fazer carinho no cachorro.
- Reformar os bairros antigos, além da luz.
- Os lugares das Fases 29 a 32 e o molde comum deles.
- Encontrar a pessoa de verdade.

## Notas (Further Notes)
- **O pronto para VR** vale para o que é novo: portas, bancos e degraus com medida de gente, e nenhuma câmera se mexe sozinha.
- **Nada pessoal no repositório:** as fotos e o vídeo usam amigos e jogos falsos, e ficam fora dele.
