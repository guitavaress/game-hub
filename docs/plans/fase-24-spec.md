---
rotulo: ready-for-agent
fase: 24
plano: "[[fase-24]]"
data: "2026-12-22"
---

# Spec da Fase 24: O corpo com peso

O spec do que a fase entrega, do ponto de vista de quem joga. **O como** (subetapas, arquivos, ordem e quem faz) está no [plano](fase-24.md). As palavras seguem o [glossário](../GLOSSARIO.md): **corpo**, **peso**, **passo**, **contato**, **giro parado**, **gesto**, **roda de gestos**, **holograma**, **caixilho** e **vão da janela**.

## O problema (Problem Statement)
O jogador tem um corpo, mas ele não parece gente, e dois defeitos atrapalham a casa.
- **O corpo desliza e não pesa:** ele chega à velocidade cheia e para quase de uma vez, vira num instante e atravessa os degraus. Anda a 5 m/s, a velocidade de um trote, até dentro da sala.
- **O controle só tem "parado" e "tudo":** inclinar pouco o analógico anda na velocidade cheia.
- **A câmera balança sozinha:** o balanço é uma onda que não sabe onde o pé está.
- **O corpo não faz nada além de andar:** as portas abrem sozinhas, sem mão; não dá para acenar para um amigo; e os hologramas da praça ficam parados, sem notar ninguém.
- **O hub fecha sozinho:** com o loft, sair até a praça e trocar para a cabana derruba o hub.
- **A janela parece dupla:** no loft há dois caixilhos com um vão de tijolo entre eles, e na chuva as gotas aparecem dentro desse vão.

## A solução (Solution)
**Primeiro os defeitos,** numa versão 0.23.1. Trocar de casa funciona de qualquer lugar. A janela vira uma só, na face de fora da parede, com o vão seco do lado de dentro.

**Depois, o corpo ganha peso.** Ele acelera e freia, inclina na curva, pisa em cada degrau, gira parado com os pés e afunda ao pousar. A velocidade é de gente: calma em casa, um pouco maior na rua, e o analógico escolhe o ritmo. O dono escolhe o peso jogando um protótipo, antes do resto.

**A cabeça e as mãos entram no mundo.** Na 1ª pessoa, a câmera segue a cabeça do corpo, com o olhar firme. A mão vai sozinha à maçaneta de casa e ao botão do elevador, e a porta corre com ela.

**O corpo se comunica.** Segurar G (↓ no controle) abre a **roda de gestos**: acenar, apontar, duas danças, comemorar e sentar no chão. No encontro, o amigo vê o gesto, e duas pessoas na mesma dança entram no mesmo compasso. Os hologramas da praça olham para quem chega, acenam uma vez e variam a pose.

É um corpo só: o do jogador, o das visitas e o dos hologramas se movem pela mesma peça.

## Histórias de usuário (User Stories)
**Os consertos**
1. Como jogador na praça, quero trocar a minha casa de loft para cabana sem o hub fechar, para escolher a casa de onde eu estiver.
2. Como jogador, quero trocar de casa várias vezes seguidas, dentro ou fora dela, para comparar os temas sem medo.
3. Como amigo que baixou a versão 0.23.0, quero uma versão 0.23.1 com o conserto, para não esperar a fase inteira.
4. Como jogador no loft, quero ver uma janela só, para a sala parecer uma sala de verdade.
5. Como jogador em casa com chuva, quero que as gotas fiquem no vidro e o vão da parede fique seco, para a chuva parecer estar do lado de fora.
6. Como jogador na cabana, quero a mesma janela única, com os flocos no vidro, para os dois temas seguirem a mesma lógica.
7. Como jogador na praça à noite, quero continuar vendo a minha janela acesa por fora, para a casa parecer habitada.
8. Como jogador diante do espelho ou na Leve, quero a janela no lugar novo também no reflexo e no retrato, para nada ficar fora do lugar.

**O peso**
9. Como jogador, quero que o corpo acelere e freie com peso, para andar parecer andar.
10. Como jogador, quero que o corpo comece a se mover no instante em que eu aperto, para o peso não virar atraso.
11. Como jogador, quero que a câmera obedeça ao mouse na hora, sempre, para o controle continuar meu.
12. Como dono, quero jogar o protótipo em três pesos e escolher, para o resultado ter a sensação que eu espero.
13. Como jogador em casa, quero andar devagar, para a sala não parecer pequena demais.
14. Como jogador na rua, quero andar e correr em velocidades de gente, para a cidade ter a escala certa.
15. Como jogador com controle, quero que inclinar pouco o analógico dê um passo lento, para escolher o ritmo.
16. Como jogador, quero que sair de casa mude a velocidade aos poucos, para não sentir um degrau na porta.
17. Como jogador, quero que o corpo se incline na curva e ao correr, para o movimento ter intenção.
18. Como jogador, quero que o corpo freie com um ou dois passos ao parar de correr, para ele não congelar.
19. Como jogador em 3ª pessoa, quero que o corpo ande de lado e de ré com o passo certo, para ele não patinar.
20. Como jogador parado, quero virar a câmera e ver primeiro a cabeça, depois o tronco e só então os pés girarem, para o corpo não rodar como uma estátua.
21. Como jogador, quero que o corpo afunde um pouco ao pousar de um pulo, para a queda ter peso.
22. Como jogador, quero ouvir o passo quando o pé toca o chão, nas duas visões, para o som e a imagem baterem.

**Os pés**
23. Como jogador, quero que o pé fique onde pisou, para o corpo não deslizar.
24. Como jogador na escada da cabana, quero que cada pé pise num degrau, para a escada parecer uma escada.
25. Como jogador numa guia ou numa rampa, quero que os pés acompanhem o chão, para eles não flutuarem nem afundarem.
26. Como jogador na 1ª pessoa, quero olhar para baixo e ver os meus pés pisando certo, para o corpo ser meu.

**A cabeça e a câmera**
27. Como jogador na 1ª pessoa, quero que a câmera balance com o passo de verdade, para sentir que eu ando.
28. Como jogador na 1ª pessoa, quero que o ponto que eu olho fique firme, para ler um letreiro andando e não enjoar.
29. Como jogador sensível a movimento, quero desligar o "Balanço da câmera" e ter a câmera parada, para jogar bem.
30. Como jogador na 3ª pessoa ou no espelho, quero ver a cabeça do meu corpo olhar para onde eu olho, para ele parecer vivo.
31. Como jogador no foco de uma tela, na luneta, na cama ou na viagem, quero que nada disso mexa na câmera, para esses momentos continuarem como são.

**As mãos**
32. Como jogador, quero ver a minha mão ir à maçaneta e a porta correr com ela, para entrar em casa parecer entrar em casa.
33. Como jogador, quero ver a minha mão apertar o botão do elevador, para a viagem ter um começo.
34. Como jogador com pressa, quero que a porta abra mesmo que a mão não chegue, para nunca esperar uma animação.
35. Como jogador, quero que nada disso peça uma tecla nova, para as portas continuarem simples.

**Os gestos**
36. Como jogador, quero segurar G (↓ no controle), escolher um gesto numa roda e soltar, para me expressar sem abrir menu.
37. Como jogador, quero soltar no meio da roda e não fazer nada, para poder desistir.
38. Como jogador, quero que andar cancele o gesto, para nunca ficar preso numa animação.
39. Como jogador, quero apontar para onde eu olho, para mostrar algo a um amigo.
40. Como jogador, quero sentar no chão e ficar lá até andar, para conversar à toa.
41. Como jogador na 1ª pessoa, quero que a visão não mude sozinha ao fazer um gesto e que a roda me lembre do V, para eu decidir se quero me ver.
42. Como jogador, quero que o gesto apareça no espelho e na minha sombra, para o corpo ser um só.
43. Como dono, quero escolher as duas danças vendo vídeos das candidatas, para elas terem a cara do hub.
44. Como jogador novo, quero ver a tecla dos gestos na lista de teclas e no "COMO JOGAR", para descobrir que eles existem.

**Os amigos**
45. Como visitante, quero que o dono da casa me veja acenar, dançar e sentar, para o encontro ter presença.
46. Como jogador num encontro, quero escolher a mesma dança de quem está ao meu lado e entrar no compasso, para dançarmos juntos.
47. Como jogador num encontro, quero ver o meu amigo andar de lado e de ré com o passo certo, para ele não patinar na minha sala.
48. Como quem chega no meio de uma dança, quero ver os outros já dançando, para o encontro não começar vazio.
49. Como jogador com uma versão diferente da do meu amigo, quero o aviso de hoje dizendo que as versões não batem, para saber o que fazer.
50. Como jogador preocupado com privacidade, quero que só o número do gesto viaje pela rede, para nada meu ir junto.
51. Como jogador na praça, quero que os hologramas olhem para mim quando chego perto e acenem uma vez, para eu sentir que há gente ali.
52. Como jogador na praça, quero que cada amigo tenha uma pose, para a roda não parecer uma fila de cópias.

**Quem faz e mantém**
53. Como dono, quero vídeos curtos de cada situação ao lado da abertura do trailer, para aprovar o que eu vejo, e não o que me contam.
54. Como dono, quero o FPS de antes e de depois, mesmo sem limite, para saber o que a fase custou.
55. Como agente, quero uma entrada só para mover o corpo, para o jogador, as visitas e os hologramas não terem três passos diferentes.
56. Como agente do item 12, quero que o esqueleto fale o padrão do VRM, para o corpo novo entrar sem refazer o movimento.
57. Como agente da VR, quero que os pés, as mãos e a cabeça sigam alvos, para trocar o alvo pelo headset e pelos controles.
58. Como agente, quero uma prova com janela para a troca de casa, porque a bateria sem janela não vê aquele defeito.

## Decisões de implementação (Implementation Decisions)
- **A troca de camada de uma malha viva passa por um lugar só.** Ele a esconde no servidor de desenho, troca e mostra de novo. É o contorno de um defeito da Godot, provado num projeto mínimo.
- **A janela mora na face de fora da parede da casa.** O vidro, as gotas, o caixilho, o quadro do espelho e o ponto do retrato usam a mesma profundidade. A torre e a cabana ficam só com a face de fora, que não aparece de dentro. O vão pertence à sala.
- **O corpo é um módulo só, com uma entrada pequena:** mover (velocidade no espaço do corpo e se está no chão), olhar para um ponto, levar a mão a um ponto, fazer e parar um gesto, dizer quando um pé tocou o chão e baixar o detalhe. A mistura de clipes, o IK e a tabela de gestos ficam escondidos.
- **O esqueleto usa os nomes do perfil humanoide da Godot,** os mesmos do VRM. O modelo de hoje ganha os nomes na importação.
- **As animações** vêm da Universal Animation Library 1 e 2 (Quaternius) e do Mesh2Motion, todas CC0. Um script junta só as usadas num arquivo do projeto. As fontes ficam fora do repositório.
- **O passo é uma mistura sincronizada pela fase do pé,** com a cadência tirada da velocidade real e da velocidade natural medida de cada clipe.
- **O peso é do jogador:** a aceleração, a freada e o limite de velocidade são uma função pura de entrada, estado e tempo. O corpo só mostra o que recebeu.
- **As velocidades de partida:** 1,8 m/s em casa e 3,5 na rua; com Shift, 3,5 e 6,5. O protótipo confirma ou ajusta.
- **O pé trava onde pisou.** Um raio acha o chão, o quadril desce, e a trava solta quando a perna estica demais. Onde o jogador anda numa rampa invisível, os pés têm uma superfície própria.
- **A câmera da 1ª pessoa** recebe o deslocamento da cabeça do corpo pela mesma camada de efeitos de hoje, a que a opção do menu e a VR desligam. Só a posição se move.
- **A mão é pedida por quem abre.** O jogador responde "não" quando não dá, e a porta ou o elevador seguem como hoje. Há um prazo máximo, então a passagem nunca espera.
- **O gesto é um número fixo:** 1 acenar, 2 apontar, 3 e 4 danças, 5 comemorar, 6 sentar no chão, 0 nenhum. A roda, o corpo e a rede leem a mesma tabela.
- **Pela rede, o gesto é um campo da pose,** de 0 a 15, conferido como os outros. A versão do protocolo sobe para 3. O amigo vê o "apontar" na direção do corpo, porque a altura do olhar não viaja.
- **O compasso da dança é resolvido em cada hub,** sem mensagem nova: o corpo que começa perto de outro na mesma dança entra na fase dele.
- **O detalhe cai com a distância:** o corpo longe não usa IK. Os hologramas nunca usam o dos pés.
- **O protótipo é um portão.** Ele fica numa branch local que nunca entra na `main`. O plano guarda o veredito e os números.

## Decisões de teste (Testing Decisions)
- **O bom teste olha o que se vê de fora:** onde o pé, a mão, a cabeça e a câmera estão, e o que chegou pela rede. Ele não confere quais nós existem nem os pesos da mistura.
- **A costura principal, nova: "dado um movimento, onde o corpo fica".** O teste entrega ao corpo um movimento escrito (velocidade, chão e um cenário simples), avança o tempo e lê a pose depois dos modificadores. Ela roda sem janela: o IK de dois ossos levou o pé ao alvo com 0,0008 cm de erro na bateria, desde que a leitura seja no sinal certo.
- **As outras costuras já existem:** o jogador movido por entrada, a mensagem de rede por texto de bytes, a visita por dicionário de pose, e a casa e a cidade montadas.
- **Os testes novos:**
  - **`check_animacoes`:** os clipes usados existem, repetem sem pulo e têm a velocidade natural e os contatos medidos;
  - **`check_passo`:** o escorregão (até 3 cm) e o afundamento (até 2 cm) por contato, no plano, na rampa e nos degraus; o giro parado, a curva, a ré e o lado; o joelho para a frente;
  - **`check_jogador_peso`:** as velocidades, o analógico, o movimento no 1º quadro e o mesmo tempo a 30 e a 144 quadros por segundo;
  - **`check_cabeca`:** a cabeça segue o olhar dentro do limite, o ponto olhado fica firme, e a opção desligada zera tudo;
  - **`check_maos`:** a palma no puxador e no botão, e a porta que abre igual quando a mão não vai;
  - **`check_gestos`:** cada gesto, cada jeito de cancelar, cada caso em que a roda não abre e o compasso da dança.
- **Os testes que mudam de propósito:** os da câmera (a onda sai), os do avatar e do jogador (as velocidades e os clipes), os que andam pela cidade por tempo (passam a esperar o lugar), o do encontro (a versão 3) e o dos hologramas. A revisão confere que nenhum virou vazio.
- **A prova com janela,** fora da bateria: trocar de casa estando na praça, no editor e no executável, sem nenhum aviso de luz e sem cair. Ela roda antes de cada merge que mexe em corpo, luz ou camada.
- **Pela revisão de risco** ([INVARIANTES](../INVARIANTES.md)):
  - todas as portas de entrada de "não pode gesticular" e de "o gesto acaba" (padrão 1);
  - a 1ª e a 3ª pessoa, e a Leve, na matriz (padrão 2);
  - a roda pelo tema, com o HUD escondido, com painel aberto e com o hub dormindo (padrão 3);
  - a sabotagem de cada teste novo (padrão 4);
  - o dado de rede conferido campo a campo, e o "Pronto para VR".
- **A aparência não é teste automático.** O dono aprova por vídeo em dois marcos (o protótipo e a rodada final), e a janela, por folha.
- **O desempenho também não:** a medida no desktop, na `main` e na fase, em rodadas alternadas, com o número mostrado.

## Fora do escopo (Out of Scope)
- O corpo semi-realista, o editor de avatar, o VRM importado e o jeito de andar por avatar (item 12 da ROADMAP).
- Amigos andando pela cidade (item 6).
- A altura do olhar, a expressão do rosto e a boca pela rede.
- Sentar em móveis, pegar objetos, cumprimentar com a mão e abrir a porta dos jogos.
- *Motion matching* e addons de IK.
- A VR de verdade: esta fase só segue as regras do "Pronto para VR".

## Notas (Further Notes)
- **A origem:** o pedido do dono de 2026-12-19, com a abertura do trailer do PlayStation Home; o relato de 2026-12-22 sobre o crash e a janela; e o grilling de 2026-12-22, em duas rodadas.
- **O limite dos vídeos:** o gravador da Godot 4.7.2 cai sem janela. Os vídeos abrem uma janela por alguns instantes, sempre com os amigos falsos da bateria.
- **O que não existe pronto nas bibliotecas grátis:** o passo de saída, o de parada e o apontar. Eles saem de mistura, IK e código.
- **As referências** (fotos, provas, animações e medidas) ficam fora do repositório, em `game-hub-referencias/fase-24/`.
- **Ao fim:** o PR para a `main` e o Release 0.24.0, só quando o dono pedir. O 0.23.1 já está autorizado.
