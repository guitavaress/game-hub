---
rotulo: ready-for-agent
fase: 23
plano: "[[fase-23]]"
data: "2026-12-19"
---

# Spec da Fase 23: A janela de verdade

O spec do que a fase entrega, do ponto de vista de quem joga. **O como** (subetapas, arquivos, ordem e quem faz) está no [plano](fase-23.md). As palavras seguem o [glossário](../GLOSSARIO.md): **casa**, **tema**, **endereço**, **prédio da casa**, **torre da casa**, **vidro**, **retrato** e **vista de reserva**.

## O problema (Problem Statement)
A casa é o canto do jogador, mas hoje ela não fica no mundo.
- **A casa fica longe:** ela fica a 1,5 km da cidade, e a porta "Casa" da praça é um teletransporte com tela preta. Ninguém vê a casa de fora, e entrar e sair não parecem passagem.
- **A janela é uma foto:** ela mostra um retrato da cidade tirado de um ponto alto. A foto não mostra a chuva caindo, as luzes acendendo nem o céu mudando, e deforma quando se anda pela sala.
- **Sair de casa não tem passagem de luz:** a Fase 22 trouxe a exposição automática, mas dentro de casa a câmera troca para o ambiente da casa e a Godot para de medir a luz. Ao sair, falta o "olho se acostumando", que é a sensação de passar de um ambiente para o outro.
- **A foto não serve para a VR:** o hub segue o "Pronto para VR", e na VR uma foto chapada parece infinitamente longe.

## A solução (Solution)
A casa passa a morar na cidade, e o **tema** decide o **endereço**:
- **O loft** mora no alto da **torre da casa**, na beira da praça. Você entra no saguão andando, sobe de elevador e chega à sala, sem tela preta. A janela fica acima das placas dos bairros e olha a praça e, atrás, a montanha.
- **A cabana** mora no pé da trilha do RPG, na neve, com a janela virada para a cidade. Sem montanha, ela mora na cobertura da torre.

**Na Alta e na Média, a janela é vidro de verdade:**
- a cidade aparece ao vivo, com a profundidade certa quando você anda;
- a sala usa o céu, a névoa e a exposição automática da cidade, então ao sair a imagem leva uns 2 s para se acertar;
- a luz de dentro é refeita com as luminárias, uma luz ambiente própria da sala e o sol de verdade entrando pela janela.

**O que fica de fora da sala:** a chuva e a neve continuam lá fora e param no telhado, e a névoa não entra. Na cabana, quando neva lá fora, o vidro mostra flocos.

**Na Leve,** a janela continua com o retrato, tirado agora do próprio vidro. A porta, o elevador e o endereço funcionam igual.

**Na abertura,** o vidro mostra a vista de reserva até a cidade ficar pronta, e depois a cidade aparece devagar.

## Histórias de usuário (User Stories)
1. Como jogador, quero que a minha casa fique dentro da cidade, para ela ser um lugar do mundo, e não uma sala solta.
2. Como jogador com o loft, quero entrar num saguão na praça e subir de elevador até a minha sala, para chegar em casa andando, sem tela preta.
3. Como jogador com o loft, quero sair da sala, descer de elevador e sair na praça, para ir aos jogos andando.
4. Como jogador, quero que o elevador feche as portas sozinho e viaje uns 4 s, para não ter de apertar nada a cada ida e volta.
5. Como jogador, quero ouvir o zumbido e o "plim" e ver o número do andar mudar, para sentir que estou subindo.
6. Como jogador, quero poder olhar em volta durante a viagem do elevador, para nada tirar o controle da minha câmera.
7. Como jogador em 3ª pessoa, quero que a câmera caiba na cabine do elevador sem atravessar a parede, para a 3ª pessoa funcionar ali também.
8. Como jogador na praça, quero ver a torre da casa com o néon "CASA" no alto, para saber onde eu moro.
9. Como jogador na praça à noite, quero ver a minha janela acesa lá em cima, para a casa parecer habitada.
10. Como jogador com a cabana, quero morar no pé da trilha do RPG, na neve, para a cabana ser a casa da montanha.
11. Como jogador com a cabana, quero sair pela porta direto para a neve e voltar por ela, para a passagem ser andando.
12. Como jogador com a cabana numa cidade sem montanha, quero que a cabana more na cobertura da torre, para nunca ficar sem casa.
13. Como jogador, quero ver a cidade ao vivo pela janela na Alta e na Média: a chuva caindo, o céu mudando, as luzes acendendo.
14. Como jogador, quero que a vista não deforme quando eu ando pela sala, para a janela parecer uma janela de verdade.
15. Como jogador, quero que, ao sair de casa, a imagem leve uns 2 s para se acertar à luz de fora, como o olho, para sentir a passagem de dentro para fora.
16. Como jogador, quero que de dia a sala pareça iluminada pela janela, com a mancha de sol no chão andando com a hora, para a luz de dentro casar com a de fora.
17. Como jogador, quero que à noite a sala fique aconchegante, com as luminárias em poças quentes, como a casa de hoje.
18. Como jogador, quero que o céu não ilumine a sala por igual, como se não houvesse teto, para a sala continuar parecendo um lugar fechado.
19. Como jogador, quero que a chuva continue caindo lá fora quando estou em casa e pare no telhado, para ver a chuva sem molhar a sala.
20. Como jogador, quero ver as gotas no vidro quando chove, como hoje, para a chuva continuar no vidro.
21. Como jogador na cabana, quero ver flocos de neve grudados no vidro quando neva lá fora, sem gota escorrendo, para o vidro casar com a neve.
22. Como jogador, quero que a névoa da cidade não entre na sala, para o ar de dentro ficar limpo.
23. Como jogador, quero que o som da rua fique abafado dentro de casa, como hoje, para a casa continuar sendo o meu canto.
24. Como jogador ao abrir o hub, quero nascer em casa e andar por ela enquanto a cidade monta, como hoje.
25. Como jogador ao abrir o hub, quero que a janela mostre a vista de reserva até a cidade ficar pronta e então a cidade apareça devagar, para não ver os prédios surgindo aos pedaços.
26. Como jogador ao abrir o hub, quero que o elevador (ou a porta da cabana) fique trancado com "Montando a cidade… N%", para saber por que ainda não dá para sair.
27. Como jogador ao abrir o hub, quero que a casa vá para o endereço certo sem eu perceber, para a abertura não piscar nem me tirar do lugar.
28. Como jogador, quero trocar o tema na aba CASA e ir junto com a casa para o endereço novo, com um escurecer rápido, para a troca não me deixar no meio do nada.
29. Como jogador fora de casa, quero que a troca de tema só mude a casa de lugar, sem me mover, para eu continuar onde estou.
30. Como jogador, quero que o marco "Casa" do mapa e do minimapa fique na porta de verdade da casa e acompanhe a troca de tema, para sempre achar o caminho de casa.
31. Como jogador, quero ir para casa pelo mapa, pela busca ou ao entrar numa visita com o escurecer de viagem de hoje, chegando direto na sala, para a viagem rápida continuar rápida.
32. Como visitante, quero entrar na sala de quem me convidou vestida com o tema dele, como hoje, mesmo que isso mude o endereço da casa na minha cidade.
33. Como visitante, quero ver a minha própria cidade pela janela, para a visita funcionar sem mandar a cidade pela rede.
34. Como jogador diante do espelho, quero ver a sala e a janela refletidas, para o espelho continuar parecendo um espelho.
35. Como jogador em 3ª pessoa, quero a mesma luz, o mesmo vidro e a mesma passagem da 1ª pessoa, para a visão não mudar o visual.
36. Como jogador no notebook, na Leve, quero que a casa fique na cidade, com a porta e o elevador funcionando igual, mas com o retrato na janela, para o notebook não pesar.
37. Como jogador na Leve, quero que o retrato seja tirado do próprio vidro, para a foto mostrar o que a janela de verdade mostraria.
38. Como jogador, quero que trocar a qualidade no menu troque o vidro e o retrato na hora, sem reabrir o hub, para comparar e escolher.
39. Como jogador com a cabana, quero que a troca de qualidade (que refaz a montanha) deixe a cabana no pé da trilha, para a casa não sumir.
40. Como jogador com a cabana, quero que os pinheiros e as rochas da encosta não nasçam dentro nem na porta dela, para a cabana ficar limpa.
41. Como jogador no céu Sky3D, quero o mesmo resultado do céu de fotos, para a escolha do céu não estragar a janela.
42. Como dono, quero aprovar um protótipo descartável antes da construção, com o custo, a aparência e o lugar da torre, para não construir às cegas.
43. Como dono, quero aprovar a amostra da cabana por fora antes de ela entrar na cidade, para a cabana ter a cara que eu espero.
44. Como dono, quero aprovar as folhas "antes | depois" da luz da casa, para a casa refeita não perder o aconchego da Fase 17.
45. Como dono, quero ver o número do `medir_desempenho` (casa, espelho, rua e montanha; 13h e 22h) antes e depois da fase, para decidir se o custo vale.
46. Como dono, quero aprovar uma rodada final de folhas (loft na torre, cabana na trilha, 13h, 17h30 e 22h, chuva e neve, Alta, Média e Leve, 1ª e 3ª pessoa, a saída, o elevador e a praça), para a fase só fechar com o resultado que eu vi.
47. Como dono, quero que o endereço de cada tema seja dado do perfil da casa, e não um nome no código, para um tema novo ganhar endereço sem mexer na lógica.
48. Como agente, quero um só jeito de a casa mudar de lugar, que leva junto quem está dentro, para não haver dois caminhos com regras diferentes.
49. Como agente, quero que o elevador seja uma peça genérica, que não conhece a casa nem a cidade, para ele servir a outro prédio depois.
50. Como agente, quero que nenhuma chave liga-desliga do ambiente mude ao entrar ou sair de casa, para não haver tranco de compilação de shader na porta.
51. Como agente na revisão de risco, quero a lista de todas as portas de entrada do endereço (abertura, troca de tema, visita, viagem rápida, troca de qualidade e montanha refeita), para conferir cada uma.
52. Como agente, quero que o código novo siga o "Pronto para VR" (escala real, a câmera só do jogador, o painel ao alcance da mão, o aviso no mundo), para a VR entrar depois sem refazer a casa.

## Decisões de implementação (Implementation Decisions)
- **O endereço é dado do tema.**
  - O perfil do tema ganha o tipo de endereço: "torre" no loft e "trilha" na cabana, escritos pelos geradores dos perfis.
  - A cidade guarda uma tabela "tipo de endereço → lugar", no mesmo padrão das cascas de prédio e de arco, sem nenhuma escolha por nome de tema.
  - Tipo desconhecido, ou "trilha" sem montanha, cai em "torre".
- **A torre:** fica na beira da praça, do lado oposto à montanha, com o andar da casa a uns 30 m. A janela olha a praça e a montanha; sem montanha, olha para o norte. O lugar exato e a altura saem do protótipo, porque a praça tem 28 m de lado.
- **A trilha:** a montanha passa a oferecer o lugar do pé da trilha, junto do vão da mureta, num chão plano, com a frente virada para a praça.
- **A casa muda de lugar por um só caminho:** um "mover para" da casa, que recebe o endereço novo.
  - Leva junto, no mesmo quadro de física, o jogador que estiver dentro e os avatares da visita, com a pose de cada um em relação à sala.
  - Desloca também a suavização da câmera e o braço da 3ª pessoa, para não haver tranco.
  - A cidade decide o endereço e pede a mudança; quem move é a casa.
- **As portas de entrada do endereço:**
  - **A abertura:** a casa nasce na torre, virada para o norte, porque monta antes de a biblioteca ser lida, e a primeira leitura das categorias pode levar até 8 s. Quando a cidade sabe a forma dela, a casa vai para o endereço certo, enquanto o vidro ainda mostra a vista de reserva.
  - **A troca de tema:** dentro de casa, com um escurecer de ~0,5 s; fora, sem escurecer.
  - **A visita**, que veste a sala com o tema de quem convidou.
  - **A troca de qualidade**, que refaz a montanha e recalcula a trilha.
  - **A viagem rápida**, que continua com o escurecer e chega no ponto de nascer da sala.
- **O elevador é uma peça genérica:**
  - recebe duas cabines;
  - fecha as portas sozinho ~1 s depois de o jogador entrar;
  - viaja ~4 s, com zumbido, "plim" e número do andar;
  - com as portas fechadas, passa o jogador para a cabine igual do outro lado, sem mexer na vista;
  - tem um painel à altura da mão (de 1,0 a 1,3 m), com o motivo de estar trancado.
  Os sons saem dos que o projeto já tem, ou de um som gerado pelo script de sons do projeto.
- **A sala é da casa; o prédio por fora é cenário da cidade.**
  - A torre é feita por código, como os prédios da cidade, com o néon "CASA". Ela só existe com o endereço "torre".
  - A cabana por fora é um modelo feito por script no Blender, com uma amostra aprovada antes.
  - A porta da casa vira passagem de verdade: para o patamar do elevador, ou para a neve.
  - O quiosque "Casa" da praça e o lugar distante da casa saem.
- **Um ambiente só:** dentro de casa, a câmera usa o mesmo ambiente e os mesmos atributos de câmera da cidade, em todas as qualidades.
  - O "estar dentro" continua ligando o HUD de dentro, o som abafado, o eco dos passos, o braço da 3ª pessoa e o mapa, mas não troca mais o ambiente.
  - O ambiente próprio da casa, os atributos neutros da casa (da Fase 22) e o alcance curto da câmera dentro de casa saem.
  - O retrato e o espelho continuam com atributos neutros.
- **A luz da sala:** uma sonda de reflexo de interior cobre a sala e dá a luz ambiente do tema (as cores de dia e de noite do perfil); as luminárias são recalibradas; o sol de verdade entra pela janela. O sol e a luz do dia falsos saem, se o sol de verdade fizer o papel deles. Onde não há sombra, o sol continua fora da sala.
- **O vidro e o retrato:**
  - **Alta e Média:** vidro transparente, com as gotas de hoje.
  - **Leve:** o retrato, tirado de um ponto de vista no próprio vidro, virado para fora. O ponto alto que a cidade oferece hoje sai.
  - **A abertura:** a vista de reserva até a cidade ficar pronta, e o vidro aparece em ~1,5 s, junto do som "A cidade está pronta".
- **As tampas de oclusão** (paredes, chão e teto, com a janela aberta só onde há vidro) e **o espelho vendo a cidade** só entram se o protótipo mostrar que compensam. Se o espelho não couber, ele vê o retrato no lugar do vidro.
- **A chuva e a névoa:**
  - dentro de casa, a chuva e a neve não se escondem mais;
  - as gotas que entrariam na sala morrem no telhado, pela caixa da casa: colisão das partículas ou descarte no shader, a que o teste conseguir conferir;
  - um volume de névoa negativa do tamanho da sala segura a névoa volumétrica, onde ela existe.
- **A neve no vidro** vem do que cai no endereço, que a cidade já passa à casa, e não de um campo no perfil.
- **Nenhum booleano do ambiente muda ao entrar ou sair.** Como o ambiente não troca mais, isso sai de graça; a troca de qualidade no menu pode dar um tranco único, aceito desde a Fase 22.
- **Pronto para VR:** escala real na torre, no elevador e na cabana; o elevador e a mudança de endereço não movem a vista; a troca de tema usa o escurecer; o painel, a maçaneta e o aviso de montagem ficam no mundo.

## Decisões de teste (Testing Decisions)
- **O bom teste olha o comportamento de fora,** e não os detalhes: onde a casa está e o que o jogador recebe. Ele não confere o número de nós nem a fórmula da luz.
- **Uma costura só, aprovada pelo dono: "onde a casa está e o que o jogador recebe".**
  - **O que o teste mexe,** só pelas entradas que já existem:
    - o tema e a qualidade, pelo `AppConfig`;
    - a biblioteca de teste com montanha, e a de 1000 jogos falsos, sem montanha;
    - a hora, pelo dia e noite;
    - o jogador andando pela porta e pelo elevador;
    - a visita, pela escolha da sala.
  - **O que ele confere:**
    - **o endereço:** onde a casa ficou e para onde a janela olha;
    - **o jogador:** se continua "dentro" e com a mesma pose em relação à sala depois de uma mudança;
    - **a câmera:** o ambiente e os atributos que ela recebe (os da cidade, com o automático ligado na Alta e na Média);
    - **a janela:** o vidro ou o retrato;
    - **o clima e o som:** a chuva emitindo lá fora, a caixa do telhado e o volume de névoa, e o som abafado.
- **Os testes novos:**
  - **`check_endereco_casa`:**
    - o loft na torre;
    - a cabana na trilha, e na torre sem montanha;
    - a mudança leva o jogador;
    - a troca de tema dentro e fora de casa;
    - a visita;
    - a troca de qualidade com a montanha refeita;
    - o marco do mapa;
    - sair da cabana para a neve e voltar.
  - **`check_elevador`,** numa cena própria:
    - a viagem mantém a pose e a direção do olhar;
    - trancado, não viaja e mostra o motivo;
    - o painel fica à altura da mão;
    - nada gira a câmera.
  - **`check_torre_casa`:**
    - o caminho praça → saguão → elevador → sala, e a volta;
    - o elevador trancado durante a montagem;
    - a torre some com a cabana e volta com o loft.
  - **`check_janela_de_verdade`:**
    - na Alta e na Média, a câmera de dentro recebe o ambiente e os atributos da cidade, e o vidro está transparente;
    - na Leve, o retrato tirado do vidro;
    - nenhum booleano do ambiente muda na porta;
    - a reserva fica até a cidade ficar pronta;
    - o espelho fica na camada certa.
  - O `check_endereco_casa` e o `check_janela_de_verdade` entram no grupo da matriz (qualidade × horas × vista), porque dependem da qualidade e das horas, e a montanha cresce com as horas.
- **Os testes que já existem mudam de propósito:**
  - **o da luz de cinema:** a checagem "atributos neutros na casa" vira "a casa usa os atributos da cidade"; o retrato e o espelho seguem neutros;
  - **os da casa, da abertura, da vista da casa, da visita, do mapa, dos passos, do clima, da encosta e da montanha sem lugar** ganham o endereço novo.
  - A revisão confere que nenhuma checagem virou vazia.
- **O padrão a seguir:** os testes da casa, da abertura, da visita e da montanha sem lugar já montam a cidade, trocam o tema e a qualidade e conferem o resultado. Os novos imitam esse jeito.
- **Pela revisão de risco** ([INVARIANTES](../INVARIANTES.md)):
  - todas as portas de entrada do endereço e do "estar dentro" (padrão 1);
  - a Leve, a 3ª pessoa e o "com horas" na matriz (padrão 2);
  - o painel do elevador e o aviso de montagem pelo teste do tema, se usarem texto de interface (padrão 3);
  - sabotar uma cópia para provar que cada teste novo fica vermelho (padrão 4);
  - e o "Pronto para VR".
- **A aparência não é teste automático.** Ela é conferida pelas folhas de captura e aprovada pelo dono em quatro marcos: o protótipo, a amostra da cabana, a luz da casa e a rodada final.
- **O desempenho também não é teste automático.** O `medir_desempenho` no desktop (Alta, 200 jogos, 13h e 22h; casa, espelho, rua e montanha), na `main` e na fase, em rodadas alternadas, sem teto fixo: o dono decide vendo.

## Fora do escopo (Out of Scope)
- A vista ao vivo em baixa taxa (o retrato redesenhado algumas vezes por segundo), descartada pelo vidro.
- Um som novo de chuva batendo no vidro.
- Mostrar a cidade de quem convidou na visita: pediria mandar a cidade pela rede.
- Os prédios da cidade no Blender; a torre é feita por código, como eles.
- Temas novos de casa, móveis novos e uma sacada para sair da sala.
- A VR de verdade: esta fase só segue as regras do "Pronto para VR".

## Notas (Further Notes)
- **A origem:**
  - o pedido do dono de 2026-11-14 (a foto não mostra a chuva e deforma ao andar);
  - a revisão de risco da 22.2 (sem o "olho se acostumando" ao sair de casa);
  - o grilling de 2026-12-19, em três rodadas, com a regra do dono "a escolha do tipo de casa muda a sua localização".
- **O protótipo (23.1)** fica numa branch local descartável, `prototipo/fase-23`, que nunca entra na `main`. O plano guarda o veredito, os números e os trechos que fixam uma decisão (o lugar e a altura da torre, os valores da sonda e da exposição).
- **Os riscos principais:**
  - o tranco da câmera quando a casa muda de lugar com o jogador dentro;
  - o sol vazando nas emendas das paredes;
  - o custo de ver mais cidade lá de cima;
  - a sala escura demais de dia, com a exposição da cidade.
  O protótipo e as folhas da luz da casa são o controle.
- **As referências** (folhas, medidas e o relatório do protótipo) ficam fora do repositório, em `game-hub-referencias/fase-23/`.
- **Captura com falha ao fechar:** a ferramenta de captura sai com o código 139 depois de salvar as fotos. Já acontecia antes da fase e não bloqueia.
- **Ao fim:** PR para a `main` e Release 0.23.0, só quando o dono pedir.
