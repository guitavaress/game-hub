---
rotulo: ready-for-agent
fase: 25
plano: "[[fase-25]]"
data: "2026-12-23"
---

# Spec da Fase 25: Avatares sem limite

O spec do que a fase entrega, do ponto de vista de quem joga. **O como** (subetapas, arquivos, ordem e quem faz) está no [plano](fase-25.md). As palavras seguem o [glossário](../GLOSSARIO.md#o-avatar): **avatar**, **personagem**, **galeria**, **avatar montado**, **avatar trazido**, **acabamento**, **plaquinha** e **provador**.

## O problema (Problem Statement)
O jogador tem um corpo que anda com peso, mas ele não é a cara de ninguém.
- **Só existe um corpo:** facetado, sem expressão, com cinco cores para trocar.
- **Todos os amigos são iguais:** cada holograma é o mesmo boneco, com a foto da Steam no lugar do rosto.
- **O avatar escolhido se perde:** o amigo vê o seu avatar no encontro, e depois dele volta a ser um holograma qualquer.
- **O texto acima da cabeça é grande** e não dá para desligar.
- **O espelho estraga a imagem:** os claros viram branco chapado de dia, e um véu de luz cobre o vidro à noite.

## A solução (Solution)
O espelho da casa vira um Provador com três caminhos.
- **Personagens:** 16 avatares prontos e bem diferentes entre si, mais o corpo de hoje, o Clássico.
- **Montar:** uma pessoa feita pelo jogador, com corpo, rosto, cabelo, roupa e cores.
- **Trazer:** um arquivo VRM do computador do jogador.

Qualquer avatar pode ganhar um acabamento (neon, ouro, argila ou contorno de desenho) e um jeito de andar. Ele pisca, e a boca acompanha a voz.

Os hologramas dos amigos viram personagens variados. Depois de um encontro, o hub lembra o avatar daquele amigo e passa a mostrá-lo sempre. Acima da cabeça fica uma plaquinha pequena, com a foto, o nome e o estado, que se desliga nas configurações.

A imagem do espelho fica limpa, de dia e à noite.

## Histórias de usuário (User Stories)
**A chegada**
1. Como jogador que já usa o hub, quero encontrar o meu avatar com as minhas cores depois de atualizar, para não perder o que escolhi.
2. Como jogador que abre o hub pela primeira vez, quero começar como o astronauta, para me surpreender já no primeiro espelho.
3. Como jogador, quero que uma escolha estragada no arquivo de configuração vire o avatar padrão, para o hub sempre abrir.

**A galeria**
4. Como jogador, quero ver os personagens numa grade com retratos, para escolher de olho.
5. Como jogador, quero que o avatar troque na hora em que escolho, para comparar sem esperar.
6. Como jogador, quero personagens de estilos bem diferentes (bicho, robô, fantasma, cavaleiro, comida), para achar um que combine comigo.
7. Como jogador, quero continuar podendo usar o corpo de hoje, o Clássico, com as cinco cores, para não ser obrigado a mudar.
8. Como jogador, quero que qualquer personagem ande, corra, pule, faça os gestos e deite na cama, para a escolha ser só de aparência.
9. Como jogador na 1ª pessoa, quero olhar para baixo e ver o corpo do meu personagem, para ser ele.
10. Como jogador, quero que a altura da minha câmera não mude com o avatar, para o mundo continuar na mesma escala.
11. Como jogador na 3ª pessoa, quero ver o personagem com os pés no chão e as mãos naturais, para ele não parecer quebrado.

**O Provador**
12. Como jogador, quero que o avatar vire para mim no Provador, para ver o rosto dele.
13. Como jogador, quero girar o avatar com o mouse ou com o analógico, para ver as costas.
14. Como jogador com controle, quero fazer tudo no Provador sem mouse, para não sair do sofá.
15. Como jogador, quero que uma aba só apareça quando funciona, para não abrir uma tela vazia.
16. Como jogador diante do espelho de dia, quero ver os detalhes de um avatar branco, para ele não virar uma mancha.
17. Como jogador diante do espelho à noite, quero uma imagem sem véu e com o rosto iluminado, para me ver bem.

**O rosto e a voz**
18. Como jogador, quero que o avatar pisque de vez em quando, para ele parecer vivo.
19. Como visita num encontro, quero ver a boca do amigo mexer quando ele fala, para saber quem está falando.
20. Como jogador de astronauta, quero que o capacete acenda com a minha voz, porque ele não tem boca.
21. Como jogador, quero que a minha boca só mexa com o microfone aberto, para o espelho não sugerir que estou sendo ouvido.

**Os acabamentos e o andar**
22. Como jogador, quero cobrir qualquer avatar de neon, ouro, argila ou contorno de desenho, para ter um visual só meu.
23. Como jogador, quero tirar o acabamento e ter o avatar original de volta, para experimentar sem medo.
24. Como amigo, quero ver o acabamento e o jeito de andar que o outro escolheu, para vê-lo como ele se vê.
25. Como jogador, quero escolher um jeito de andar (normal, relaxado, formal, feliz), para o corpo ter personalidade.

**Os amigos na cidade**
26. Como jogador na praça, quero que cada amigo seja um personagem diferente, para a praça parecer uma turma.
27. Como jogador, quero que o mesmo amigo tenha sempre o mesmo personagem, para reconhecê-lo de longe.
28. Como jogador, quero que o holograma de um amigo use o avatar que ele escolheu, depois de nos encontrarmos, para ele ser ele mesmo.
29. Como jogador, quero que isso continue valendo depois de fechar o hub, para não depender de outro encontro.
30. Como jogador, quero ver a foto da Steam ao lado do nome, para ligar o personagem à pessoa.
31. Como jogador, quero que a plaquinha seja pequena, para ela não tapar a cidade.
32. Como jogador, quero desligar a plaquinha nas configurações, para ter a cidade limpa.
33. Como jogador com a plaquinha desligada, quero ainda saber quem é o amigo ao olhar para ele, para não perder a informação.

**O encontro**
34. Como visita, quero ver a plaquinha dos amigos dentro da casa, para saber quem é quem.
35. Como jogador, quero que só os meus amigos da Steam sejam reconhecidos e lembrados, para um desconhecido não ficar guardado no meu hub.
36. Como visita, quero que o meu número da Steam não apareça para quem não é meu amigo, para continuar com a minha privacidade.
37. Como jogador com uma versão antiga do hub, quero um aviso claro de que as versões são diferentes, para saber que preciso atualizar.

**O Montar**
38. Como jogador, quero montar uma pessoa parecida comigo, para estar no hub de verdade.
39. Como jogador, quero escolher homem ou mulher, uma de quatro formas de corpo e a altura, para o corpo ser parecido com o meu.
40. Como jogador, quero partir de um rosto pronto e ajustar olhos, nariz, boca, queixo, maxilar e bochechas, para chegar perto sem começar do zero.
41. Como jogador, quero escolher cabelo, conjunto de roupa, calçado e chapéu, para ter o meu estilo.
42. Como jogador, quero cores prontas para pele, olhos, cabelo e roupa, para acertar rápido.
43. Como jogador sem paciência, quero um botão de sortear, para ter um ponto de partida.
44. Como jogador, quero que a roupa acompanhe a forma do corpo sem deixar a pele furar, para o avatar ficar bem de qualquer ângulo.
45. Como dono, quero ver o rosto e as roupas prontos antes de o resto ser feito, para dizer se é isso.

**Guardar e trazer**
46. Como jogador, quero guardar até seis avatares, para trocar conforme o dia.
47. Como jogador, quero uma confirmação antes de apagar um deles, para não perder por engano.
48. Como jogador, quero abrir um VRM do meu computador, para usar o avatar que já tenho.
49. Como jogador, quero ver o nome e a licença que estão no arquivo, para saber o que posso fazer com ele.
50. Como jogador, quero saber por que um arquivo foi recusado, para procurar outro.
51. Como jogador na Alta, quero ver o cabelo do meu avatar balançar, para ele ter vida.
52. Como jogador com um avatar trazido, quero ser avisado de que o amigo vê o meu último avatar do hub, para não me confundir.

**O dono**
53. Como dono, quero a galeria numa versão antes do Montar e do Trazer, para ver a mudança logo.
54. Como dono, quero os números de desempenho antes e depois, para saber quanto a fase custou.

## Decisões de implementação (Implementation Decisions)
- **Uma receita, e não um arquivo.** O avatar é um dicionário pequeno: qual corpo, as cores, o acabamento, o jeito de andar e, no avatar montado, as peças em números. A receita antiga continua sendo lida. Um número publicado nunca muda de significado.
- **Um lugar só sabe quem usa qual avatar.** O jogador, o Provador, o encontro e os hologramas perguntam a ele. Ele também decide o que vai para a rede.
- **Uma porta só para o corpo.** Quem mostra um corpo entrega a receita e recebe o corpo pronto, sem saber se ele é da galeria, montado ou trazido. A troca acontece com o hub rodando.
- **A galeria é dado:** personagem novo não pede código.
- **O que clareia demais se conserta em três lugares:** na cor do material (na conversão ou ao abrir o arquivo), no filme da imagem do espelho e na barra de luz.
- **O rosto recebe a força da voz pronta,** de 0 a 1. Ele não conhece microfone nem rede.
- **O amigo é reconhecido por um carimbo** calculado com o código do encontro e o SteamID. O nome e a foto vêm sempre da lista de amigos de quem olha.
- **O protocolo do encontro sobe para a versão 4.** O tamanho máximo da receita não muda.
- **O avatar montado usa módulos do mesmo molde,** com a pele que aparece já dentro de cada conjunto de roupa.
- **O arquivo trazido é conferido antes de ser montado,** com limites de tamanho, triângulos, ossos, materiais e imagens, e nunca sai do computador.
- **A licença:** só CC0, conferida por personagem e por peça.

## Decisões de teste (Testing Decisions)
- **O que é um bom teste aqui:** ele entrega uma receita e olha o corpo que saiu, sem espiar como foi montado. Ele precisa falhar quando o código é quebrado de propósito.
- **A costura principal é uma só: receita → corpo.** Tudo o que é visual entra por ela: galeria, montado, trazido, acabamento, rosto.
- **A segunda costura, que já existe, é a do pacote do encontro:** bytes estranhos entram, e sai um dicionário limpo ou nada.
- **O que ganha teste novo:** a receita e quem a guarda, a galeria, o rosto, a plaquinha, os acabamentos, as peças do Montar e o leitor de VRM.
- **O que já existe e serve de modelo:** os testes do corpo, do jogador, do espelho, do painel do avatar, dos hologramas, do encontro e da voz.
- **O que só se vê com janela:** o brilho do espelho (medido em foto, antes e depois), a prova da troca de casa e as folhas de captura.
- **Dados falsos sempre:** amigos, SteamID e biblioteca de teste.

## Fora do escopo (Out of Scope)
- Saber o avatar de um amigo que nunca esteve num encontro com você (pede um servidor na internet).
- Mandar o arquivo VRM ao amigo.
- Peças soltas de roupa, joias e acessórios de mão.
- Trocar a altura da câmera conforme o avatar.
- Expressões escolhidas pelo jogador (sorrir, ficar bravo).
- Os prédios e os biomas novos, que são a fase seguinte.

## Notas (Further Notes)
- A ordem é a do dono: galeria, Montar e Trazer, em dois Releases.
- O jeito de andar é o primeiro a sair, se a fase apertar.
- A amostra jogável com os 21 corpos fica fora do repositório e continua servindo de comparação.
