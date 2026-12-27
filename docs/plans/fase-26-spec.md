---
rotulo: ready-for-agent
fase: 26
plano: "[[fase-26]]"
data: "2026-12-26"
---

# Spec da Fase 26: A vila do RPG

O spec do que a fase entrega, do ponto de vista de quem joga. **O como** (subetapas, arquivos, ordem e quem faz) está no [plano](fase-26.md). As palavras seguem o [glossário](../GLOSSARIO.md): **vila**, **morador**, **casa do jogo**, **casa de cenário**, **tabuleta**, **castelo**, **largo do portão**, **porta acesa**, **porta apagada**, **equipe da luz**, **conta** e **disco**.

## O problema (Problem Statement)
- **O bairro é sem graça:** o RPG são arcos de pedra soltos num quarteirão de neve, com letreiros de néon. O dono disse que os prédios e os biomas estão "sem graça, vazio, a arquitetura é horrível".
- **A cidade só conta o disco:** quem tem poucos jogos instalados vê um bairro quase vazio, mesmo com dezenas de RPGs na conta.
- **Instalar é fora do hub:** para jogar algo que não está no disco, é preciso abrir a Steam, e o hub só mostra o jogo depois de reaberto.
- **Falta um motivo para voltar:** nada no mundo muda enquanto se espera um download.

## A solução (Solution)
O RPG vira um lugar próprio, fora da grade de ruas. Do **largo do portão**, ao norte da praça, um caminho de pedra sobe em curva entre 24 casas até o **castelo**. Atrás dele continuam a cabana, a trilha e o mirante.

- **Cada casa tem um morador:** um RPG da conta. A porta acesa abre o jogo. A apagada pede a instalação.
- **A equipe da luz trabalha enquanto o jogo baixa,** e a casa acende no fim, na frente do jogador.
- **O castelo guarda o resto da conta** numa estante, no salão por onde o caminho passa.
- **Os caminhos de sempre continuam valendo:** o mapa, a rota, a busca, o metrô e a volta à mesma porta.

## Histórias de usuário (User Stories)

### O lugar
1. Como jogador na praça, quero ver ao norte o portão, a vila e a torre do castelo, para saber que ali há um lugar diferente da cidade.
2. Como jogador, quero passar por um portão e deixar o asfalto para trás, para sentir que entrei em outro lugar.
3. Como jogador, quero um caminho em curva que mostra a vila aos poucos, para ter vontade de andar até o fim.
4. Como jogador, quero que a vila tenha sempre o mesmo tamanho, para ela não mudar quando a minha biblioteca muda.
5. Como jogador, quero passar por dentro do castelo para chegar à trilha e ao mirante, para a montanha continuar fazendo parte do bairro.
6. Como jogador que mora na cabana, quero que ela continue no pé da trilha, para não perder a minha casa.
7. Como jogador, quero ver os estandartes dos jogos na trilha e a torre do mirante crescendo com as minhas horas, para o que eu já conquistei continuar ali.
8. Como jogador sem nenhum RPG, quero que a cidade monte sem a vila, para não ver um lugar vazio.
9. Como jogador com poucos RPGs, quero que as casas que sobram pareçam habitadas, para a vila não ter buracos.
10. Como jogador num computador fraco, quero uma vila mais simples na Leve, para continuar andando sem travar.

### As portas
11. Como jogador, quero reconhecer de longe uma casa pronta, de dia pela fumaça e pela tabuleta colorida, para ir direto a ela.
12. Como jogador, quero reconhecer de longe uma casa para instalar, pela geada, pela neve na porta e pela janela em brasa, para não confundir as duas.
13. Como jogador à noite, quero que a vila continue acesa e quente mesmo com quase todas as portas apagadas, para ela não parecer abandonada.
14. Como jogador, quero reconhecer a capa do jogo mesmo com a geada, para saber quem mora ali.
15. Como jogador, quero entrar numa porta acesa e ver o jogo abrir, como em qualquer prédio da cidade.
16. Como jogador, quero fechar o jogo e voltar à mesma porta, para continuar de onde parei.
17. Como jogador, quero encostar numa porta apagada sem que nada aconteça, para não instalar nada por acidente.
18. Como jogador, quero ver no cartão as horas e o estado do jogo ("para instalar", "baixando", "pausado"), para entender a casa sem adivinhar.
19. Como jogador com amigos, quero ver o amigo na porta do RPG que ele está jogando, mesmo que eu não o tenha instalado, para saber o que ele joga.

### Instalar
20. Como jogador, quero segurar E na porta apagada e ver a janela da Steam, para escolher o disco e confirmar ali.
21. Como jogador, quero que nada mude se eu fechar a janela da Steam, para poder desistir.
22. Como jogador, quero ver três robozinhos chegarem quando o download começa, para saber que está andando.
23. Como jogador, quero ver a luz subir na barriga deles e a porcentagem no cartão, para saber quanto falta.
24. Como jogador, quero que a porcentagem nunca ande para trás, para confiar nela.
25. Como jogador, quero ver a equipe cochilar quando eu pauso o download, para entender que ele parou.
26. Como jogador, quero que uma parada de poucos segundos da própria Steam não faça ninguém cochilar, para a cena não piscar.
27. Como jogador, quero ver a escada e a caixa na porta de um jogo que está na fila, para saber que a vez dele vai chegar.
28. Como jogador que cancelou, quero que eles guardem tudo e saiam, sem aviso, para a vila voltar ao que era.
29. Como jogador, quero ver a luz acender e a equipe comemorar quando o jogo fica pronto, para ter vontade de entrar.
30. Como jogador, quero abrir o jogo recém-instalado sem reabrir o hub.
31. Como jogador que começou o download direto na Steam, quero ver a equipe trabalhando do mesmo jeito.
32. Como jogador que saiu para jogar outra coisa durante o download, quero achar a casa no estado certo quando volto.

### Os moradores e o castelo
33. Como jogador, quero que cada jogo tenha sempre a mesma casa, para decorar o caminho.
34. Como jogador, quero que desinstalar um jogo só apague a luz da casa, para ele não perder o lugar.
35. Como jogador, quero encontrar no castelo todos os outros RPGs da minha conta, para nada ficar escondido.
36. Como jogador, quero instalar um jogo do castelo e vê-lo ganhar uma casa na vila, para a vila mostrar o que eu jogo.
37. Como jogador, quero que a troca só tire a casa do jogo apagado que eu menos joguei, para os outros 23 ficarem onde estão.
38. Como jogador com as 24 casas acesas, quero abrir o jogo direto da estante, para poder jogar mesmo sem casa livre.
39. Como jogador, quero fechar o jogo aberto pela estante e voltar para a frente dela.

### Achar o caminho
40. Como jogador, quero ver a vila no mapa, com o caminho, o castelo e um ponto por casa, para me orientar sem ruas.
41. Como jogador, quero que o ponto diga se a casa está acesa ou apagada.
42. Como jogador, quero que a faixa de luz siga as ruas até o portão e depois a curva do caminho, sem atravessar nada.
43. Como jogador, quero buscar qualquer RPG da minha conta e saber na lista se ele está pronto.
44. Como jogador, quero que a busca por um jogo do castelo me leve à estante, na página dele.
45. Como jogador, quero descer do metrô no largo do portão, para chegar à vila com ela na minha frente.
46. Como jogador com pressa, quero ir direto à porta pela busca (Shift+Enter), como hoje.

## Decisões de implementação (Implementation Decisions)
As decisões de arquitetura, com os motivos e o que foi descartado, estão no [plano](fase-26.md#decisões-de-arquitetura). Em resumo:
- **Seis peças novas, cada uma com uma pergunta só:**
  - a planta ("onde fica cada coisa?");
  - a conta ("que jogos eu tenho?");
  - o vigia ("como está esta instalação?");
  - os moradores ("quem mora em cada casa?");
  - a casa ("como este estado se vê?");
  - a equipe ("o que os robôs fazem agora?").
- **O estado mora no portal,** e a aparência, na casca. A casa e a equipe escutam o portal, e nenhuma das duas lê arquivo da Steam.
- **O bairro fora da grade é dado do perfil.** O próximo bairro usa o mesmo caminho.
- **O pronto só vem do manifesto** (o bit 4). A porcentagem é uma estimativa:

```
baixado = último valor do manifesto + velocidade do log x tempo desde ele
mostrado = maior entre o que já foi mostrado e min(baixado / total, 99%)
pausado = a Steam diz que não está atualizando há mais de 15 s
parado em 99% = o cartão diz "Quase pronto", sem número
```

## Decisões de teste (Testing Decisions)
- **Testar o que o jogador percebe:** o estado do portal, a luz da casa, onde se nasce na volta, onde a rota chega. O teste não confere nome de nó interno nem quantas peças uma casa tem.
- **Os pontos de teste são os que já existem:** a Steam de teste (uma pasta inventada), a biblioteca falsa (1, 8 e 200 jogos) e a cidade montada sem janela. O único ponto novo é a linha do tempo de um download: uma lista de momentos que o teste toca no relógio dele.
- **O registro do download real** vira dado de teste com nome, id e tamanho inventados.
- **O teste tem de falhar com o código errado:** cada `check_*` novo é sabotado uma vez antes da entrega.
- **Exemplos a seguir:** `check_planta` (a planta não muda sem motivo), `check_avatars` (arquivo salvo quebrado), `check_scale` (200 jogos) e os testes da montanha.

## Fora do escopo (Out of Scope)
- A equipe da luz e a instalação nos outros bairros.
- Pausar, cancelar ou desinstalar por dentro do hub.
- Entrar nas casas da vila. A casa é uma porta para o jogo, e o único interior é o salão do castelo.
- Moradores andando pela rua e amigos andando pela vila.
- A Steam Web API como segunda fonte da conta.

## Notas (Further Notes)
- **O pronto para VR** vale para tudo o que é novo: portas e degraus com medida de gente, a tabuleta e o cartão no mundo, e nenhuma câmera que se mexe sozinha.
- **Nada pessoal no repositório:** a lista de jogos, as fotos com capas e o registro do download ficam fora dele.
- **O robô é desenho nosso.** O espírito é o de um robozinho que trabalha com capricho; a forma, as cores e o nome não copiam nenhum personagem.
