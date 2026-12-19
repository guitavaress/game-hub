---
rotulo: ready-for-agent
fase: 22
plano: "[[fase-22]]"
data: "2026-12-19"
---

# Spec da Fase 22: Luz de cinema

O spec do que a fase entrega, do ponto de vista de quem joga. **O como** (subetapas, arquivos, ordem e quem faz) está no [plano](fase-22.md). O spec diz o que tem de ser verdade quando a fase acabar.

## O problema (Problem Statement)
O hub já é rápido, mas a cidade ainda não tem o "uau" de luz que o dono viu num jogo feito na mesma Godot 4.7.2.
- De dia, a neve e o céu estouram e as cores ficam lavadas.
- À noite, os néons, os postes e as luzes de festa brilham pouco: não têm o halo que dá o ar de filme.
- No fim da tarde falta a contraluz dourada.
- A imagem é "limpa demais": não tem o acabamento de câmera que faz a cena parecer filmada.

Ao mesmo tempo, o notebook do dono (qualidade Leve, placa fraca) não pode ficar mais pesado nem diferente, e a casa, cuja luz foi calibrada à mão na Fase 17, não pode estragar.

## A solução (Solution)
Na Alta e na Média, a cidade ganha a luz do "combo2", escolhido pelo dono num mock em 2026-12-15. Tudo sai da Godot comum, sem fork e sem addon:
- **Glow que se alarga com a noite:** de dia fica o glow de hoje. A partir do pôr do sol, o halo cresce até ficar largo à noite.
- **Exposição automática:** a imagem se ajusta à luz como o olho. De dia a neve não estoura e o céu fica mais azul. Ao abrir o hub ou voltar de um jogo, não pisca. O "olho se acostumando" ao sair de casa vem com a casa dentro da cidade (Fase 23).
- **Um LUT de cor fixo:** dá à cidade o tom de filme, com sombra levemente fria, luz levemente quente e uma curva em S suave.
- **Acabamento de câmera:** vinheta, grão animado e franja de cor leves, abaixo do HUD e dos menus. Desliga em Vídeo → "Efeito de câmera".
- **Debanding:** tira as faixas do céu.

Fica como está:
- **A Leve:** idêntica a hoje.
- **A casa:** mantém a luz dela; lá dentro vale só o acabamento de câmera.
- **O retrato da janela:** mostra a cidade com a luz nova, bem exposta.
- **O espelho:** fica igual.

## Histórias de usuário (User Stories)
1. Como jogador na Alta, quero que à noite os néons, os postes e as luzes de festa tenham um halo largo, para a cidade parecer uma cena de filme.
2. Como jogador na Alta, quero que o halo comece a crescer já no pôr do sol, para ver a contraluz dourada no fim da tarde.
3. Como jogador na Alta, quero que ao meio-dia o céu e a neve continuem limpos, sem o brilho lavar a imagem, para o dia não ficar leitoso.
4. Como jogador, quero que a passagem do glow do dia para o da noite seja suave, minuto a minuto, para não perceber pulo nenhum enquanto o relógio anda.
5. Como jogador, quero que a imagem se ajuste à claridade como o olho, para a neve não estourar de dia e a cidade não ficar escura demais à noite.
6. Como jogador, quero que, ao sair da casa ou subir do metrô, a imagem leve uns 2 s para se acertar, para sentir a passagem de um ambiente para o outro. **Adiada para a Fase 23 (2026-12-19):** dentro de casa a exposição automática fica desligada e a Godot para de medir a luz, então a saída não mostra a adaptação. O dono escolheu resolver pondo a casa no mesmo ambiente da cidade (item 5 da ROADMAP).
7. Como jogador, quero que a tela não pisque nem clareie de repente ao abrir o hub, para a primeira impressão ser boa.
8. Como jogador, quero que a tela não pisque ao voltar de um jogo pela porta, para a volta ao hub ser tranquila.
9. Como jogador, quero que as cores da cidade tenham tom de filme (sombra fria, luz quente, contraste suave), para a cidade ganhar personalidade.
10. Como jogador, quero ver um tom dourado no fim da tarde, para a hora do pôr do sol ficar especial.
11. Como jogador, quero uma vinheta leve nas bordas da tela, para o olhar ir ao centro da cena.
12. Como jogador, quero um grão de filme leve e animado, para a imagem parecer filmada e não "limpa demais".
13. Como jogador, quero uma franja de cor muito leve nas bordas, para completar o acabamento de lente sem incomodar.
14. Como jogador, quero que o HUD, a bússola, os avisos e os menus fiquem nítidos por cima do acabamento, para ler tudo sem grão nem vinheta.
15. Como jogador incomodado com grão ou franja, quero desligar "Efeito de câmera" em Vídeo, para jogar com a imagem limpa.
16. Como jogador, quero que desligar "Efeito de câmera" tire só a vinheta, o grão e a franja, mantendo a luz nova da cidade, para não perder o resto.
17. Como jogador, quero que a escolha de "Efeito de câmera" fique salva, para valer da próxima vez que eu abrir o hub.
18. Como jogador novo, quero o "Efeito de câmera" ligado por padrão, para ver o hub do jeito que foi pensado.
19. Como jogador no notebook, na Leve, quero que a cidade fique idêntica a antes da fase, para o hub não ficar mais pesado nem diferente.
20. Como jogador na Leve, quero ver a caixa "Efeito de câmera" apagada, com a dica "só na Média e na Alta", para entender por que ela não faz nada ali.
21. Como jogador na Média, quero a mesma luz nova da Alta, para ter o visual novo sem precisar da qualidade máxima.
22. Como jogador, quero que trocar a qualidade no menu ligue ou desligue a luz nova na hora, sem reabrir o hub, para comparar e escolher.
23. Como jogador no céu Sky3D, quero o mesmo resultado do céu de fotos, para a escolha do céu não estragar a luz.
24. Como jogador, quero que trocar o céu no menu mantenha a luz nova funcionando, para não ter de reabrir o hub.
25. Como jogador, quero que na chuva e no tempo nublado a luz nova continue bonita, com o halo nas luzes molhadas, para o clima não estragar a cena.
26. Como jogador, quero que a passagem do tempo limpo para a chuva siga suave como hoje, para o clima e a luz nova não brigarem.
27. Como jogador dentro da casa, quero a mesma luz aconchegante de sempre, para a casa continuar sendo o meu canto.
28. Como jogador dentro da casa, quero o acabamento de câmera lá também, para a casa e a cidade parecerem a mesma câmera.
29. Como jogador dentro da casa, quero que a vista da janela mostre a cidade com a luz nova e bem exposta, sem o tom de cor aplicado duas vezes, para a janela continuar bonita.
30. Como jogador diante do espelho, quero ver o meu avatar com a mesma luz de hoje, para o espelho não clarear nem escurecer de repente.
31. Como jogador em terceira pessoa, quero a mesma luz e o mesmo acabamento da primeira pessoa, para a visão não mudar o visual.
32. Como jogador que usa a luneta, o mapa, a busca ou o menu de pausa, quero que eles continuem como hoje, por cima do acabamento, para nada ficar escondido.
33. Como jogador que abre um jogo pela porta, quero que a vinheta da porta e a cortina preta continuem como hoje, para a transição não mudar.
34. Como jogador no desktop, quero que a luz nova custe pouco (o mock mediu +0,17 ms), para o hub seguir leve aberto junto com os jogos.
35. Como dono, quero ver o número do `medir_desempenho` antes e depois da fase, para decidir se o custo vale o visual.
36. Como dono, quero aprovar uma rodada final de folhas (antes, combo2 do mock e hub novo; 13h, 17h30 e 22h; os dois céus; chuva; casa; terceira pessoa), para a fase só fechar com o resultado que eu vi no mock ou melhor.
37. Como dono, quero que a noite do hub fique pelo menos tão bonita quanto o "combo1" do mock, que teve o halo mais forte, para não perder o melhor das duas versões.
38. Como dono, quero poder abrir e retocar o LUT num editor de imagem comum, para mudar o tom da cidade sem programar.
39. Como dono, quero que o glow e a exposição de cada momento do dia sejam dados do ciclo do dia, e não números soltos no código, para ajustar a luz como ajusto o resto do ciclo.
40. Como dono, quero que as folhas de captura mostrem o acabamento de câmera, para elas mostrarem o que eu vejo no jogo.
41. Como agente que implementa uma subetapa, quero um teste que prove que a Leve ficou idêntica, para não quebrar o notebook sem perceber.
42. Como agente, quero que nenhuma chave liga-desliga do ambiente mude ao longo do dia, para o jogo não dar tranco de compilação de shader enquanto o relógio anda.
43. Como agente na revisão de risco, quero a lista de todas as portas de entrada dos estados novos, para conferir cada uma: abrir o hub, voltar de um jogo, entrar e sair da casa, trocar qualidade, trocar céu, trocar tempo, a luneta e a viagem.

## Decisões de implementação (Implementation Decisions)
- **Uma trava de qualidade só:** o ajudante de qualidade ganha uma pergunta "luz de cinema?", verdadeira na Alta e na Média. Todos os efeitos perguntam a ela, e a Leve segue o caminho de hoje sem desvio.
- **O ciclo do dia ganha dois dados por momento:**
  - **"glow_spread":** de 0 (o glow de hoje) a 1 (o glow largo da noite). Tarde 0, pôr do sol cerca de 0,5, anoitecer e noite 1.
  - **"auto_exposure_scale":** 0,25 de dia; a noite é ajustada até bater com o combo1, que tinha a exposição "sem freio".
  - **Como entram:** os dois são floats e se misturam sozinhos entre momentos, pelo mix genérico do momento do dia.
  - **Onde nascem:** no gerador do ciclo do dia, inclusive na fórmula de referência "hoje()", e o `.tres` é refeito pelo gerador.
- **O `DayNight` converte os dados em ambiente,** só com a trava ligada:
  - o `glow_spread` vira força, níveis largos e bloom, pelas constantes da "forma do glow largo", no mesmo padrão das constantes do nublado;
  - a escala da exposição vai para os atributos de câmera da cidade.
- **Os valores de partida da forma do glow largo** vieram do protótipo (o mock):
  ```
  força       = lerp(1,0, 1,25, spread)
  nível 4     = lerp(0,1, 1,0,  spread)
  nível 6     = lerp(0,0, 0,8,  spread)   # na fase, nunca 0 exato
  bloom       = lerp(0,0, 0,05, spread)
  ```
  Blend Screen e limiar HDR 1,0, como hoje.
- **Nenhum booleano do ambiente muda com a hora:**
  - o ajuste de cor fica sempre ligado, como desde a 19.4;
  - o LUT é posto uma vez;
  - os níveis de glow nunca cruzam o 0.
  Trocar um booleano troca a variante do shader e dá tranco. A troca de qualidade no menu pode dar um tranco único, e isso é aceito.
- **Os atributos de câmera da cidade:**
  - **Quem cria:** a cidade cria um `CameraAttributesPractical` (sensibilidade de 50 a 400, velocidade 2,0) e o põe no WorldEnvironment dos dois céus.
  - **No Sky3D:** o atributo entra antes de o nó entrar na árvore, para o addon não criar o dele.
  - **Na Leve:** o automático fica desligado.
  - **Na abertura e na volta de um jogo:** a velocidade fica alta por um instante, para não piscar.
- **Atributos neutros, sem automático,** em três câmeras:
  - **A casa:** ao entrar, o jogador passa a receber os atributos da casa junto com o ambiente dela.
  - **O retrato da janela:** a câmera dele é tirada uma vez só e sairia sem adaptação.
  - **O espelho.**
- **O LUT:**
  - **O que é:** um PNG em faixa de 33 fatias (33³), gerado por uma ferramenta e importado como textura 3D sem perda e sem mipmaps, na pasta dos gerados, com a nota de licença.
  - **Onde mora:** o perfil do mundo da cidade ganha o campo do LUT.
  - **Quem liga:** a cidade liga a correção de cor uma vez, com a trava ligada. A casa não tem LUT; o retrato herda o da cidade.
  - **A gradação** veio do protótipo:
    ```
    v' = lerp(v, smoothstep(0, 1, v), 0,35)          # curva em S
    s = (1 - luz)²   a = luz²                          # sombra e luz
    r *= 1 - 0,06 s + 0,05 a
    g *= 1 - 0,01 s + 0,01 a
    b *= 1 + 0,08 s - 0,07 a
    ```
- **O acabamento de câmera é um componente reutilizável:**
  - **O que é:** uma camada de tela com um shader que lê a tela e aplica a vinheta, o grão animado e a franja de cor.
  - **Os valores de partida, do protótipo:** vinheta 0,35 com `smoothstep(0,35, 0,95, |d·(1; 0,7)|·1,6)`, grão 0,03 e franja 0,003.
  - **Onde fica:** a camada fica abaixo do HUD (o HUD está na camada 1, então ela fica na ≤ 0).
  - **Quem cria:** o jogador, então vale na cidade e na casa, em 1ª e 3ª pessoa.
  - **Quando aparece:** só com a trava ligada e a opção ligada. Escondida, não custa nada.
  - **Nas capturas:** a ferramenta de captura põe o mesmo componente na imagem dela.
- **A opção "Efeito de câmera":**
  - fica salva numa chave nova da seção de vídeo, com padrão ligado;
  - a caixa de marcar fica logo abaixo de Qualidade, apagada na Leve com a dica;
  - o hub só toca o `config.cfg` pelo `AppConfig`.
- **O debanding** fica no ajuste da janela por qualidade, ligado na Alta e na Média, e acompanha a qualidade, não a opção.
- **As mudanças em tempo real** chegam pelo sinal de configuração que já existe: a qualidade, o céu e a opção nova.

## Decisões de teste (Testing Decisions)
- **O bom teste olha o comportamento de fora,** e não os detalhes: o que cada câmera realmente usa. Ele não reimplementa a fórmula do glow nem a do LUT.
- **Uma costura só, aprovada pelo dono: "o que cada câmera recebe".**
  - **O que o teste mexe,** só pelas entradas que já existem: a qualidade e a opção pelo `AppConfig`, a hora pela aplicação de hora do `DayNight`, e a entrada e saída da casa.
  - **O que ele confere** nas câmeras do jogador, do retrato e do espelho:
    - o ambiente efetivo: a forma do glow por hora e o LUT;
    - os atributos efetivos: automático ligado ou neutro;
    - as camadas de tela: o acabamento abaixo do HUD, visível ou não;
    - o *debanding* da janela.
- **Os testes novos:**
  - **`check_luz_de_cinema` (a luz da cidade):**
    - a Leve fica idêntica: o ambiente, a janela e a câmera iguais aos de antes da fase;
    - na Alta e na Média, a forma do glow muda por hora, e nenhum nível cruza o 0;
    - os atributos ficam neutros na casa, no retrato e no espelho;
    - o LUT existe, com 33 fatias, na cidade e não na casa;
    - nada pisca na abertura.
  - **`check_camera_finish` (o acabamento):**
    - a camada fica abaixo do HUD;
    - ela aparece só com a trava e a opção ligadas;
    - o padrão é ligado, e a escolha fica salva;
    - a caixa fica apagada na Leve;
    - o *debanding* acompanha a qualidade.
  - Os dois entram no grupo da matriz (qualidade × horas × vista), porque dependem da qualidade.
- **Os testes que já existem continuam valendo e ganham o que for preciso:**
  - o do ciclo do dia (o `.tres` igual ao gerador, o `sample` igual a `hoje()` nas horas fixas e nenhum salto acima de 5% por minuto, que agora vale também para os dois campos novos);
  - o do dia e noite, o do clima (o contrato do nublado continua: 0 não muda nada);
  - o do céu Sky3D, o da casa, o da janela, o do espelho;
  - o do menu de pausa, o da tela de configurações, o do tema (toda camada nova passa por ele) e o da qualidade.
- **O padrão a seguir:** os testes de dia e noite, de menu de pausa e de casa já montam a cidade, trocam a qualidade e a hora e conferem o ambiente. Os novos imitam esse jeito.
- **Pela revisão de risco** ([INVARIANTES](../INVARIANTES.md)):
  - conferir todas as portas de entrada de cada estado (padrão 1);
  - a Leve, a 3ª pessoa e o "com horas" estão cobertos pela matriz (padrão 2);
  - a camada nova passa pelo teste do tema (padrão 3);
  - sabotar uma cópia para provar que cada teste novo fica vermelho (padrão 4).
- **A aparência não é teste automático.** Ela é conferida pelas folhas de captura contra as referências do mock e aprovada pelo dono no fim da fase.
- **O desempenho também não é teste automático.** O `medir_desempenho` no desktop (Alta, 200 jogos, 22h), na `main` e na fase, sem teto fixo: o dono decide vendo.

## Fora do escopo (Out of Scope)
- A sombra suave PCSS (+0,4 ms sem diferença visível), o SDFGI, o SSIL na cidade (descartado na 17.5) e a névoa volumétrica no ar (esbranquiçou o dia no mock).
- O sol mais alto ao meio-dia, a bruma de altura, o ambiente frio e o branco do AgX.
- O LUT por bairro ou por hora, e qualquer regra nova por clima.
- Os halos falsos nos postes (que valeriam na Leve), o interior falso nas janelas acesas e a névoa local (`FogVolume`) nos postes da praça.
- O néon que ilumina de verdade (luzes pontuais nos letreiros) e o asfalto molhado com verniz e reflexo cheio.
- Os raios de sol e o lens flare, que pedem um addon e uma permissão.
- Qualquer mudança na Leve.

## Notas (Further Notes)
- **A origem:** a ideia [luz de cinema](../ideias/luz-de-cinema.md) e o mock de 2026-12-15, com 3 levas e a pesquisa de 3 workers. As referências (folhas finais, fotos do antes, do combo1 e do combo2, o script do mock e os tempos de GPU) ficam fora do repositório, em `game-hub-referencias/fase-22/mock/`.
- **O risco principal:** a exposição automática brigar com a exposição por momento do ciclo do dia. A escala por momento, mais as capturas contra o mock, é o controle.
- **Captura com falha ao fechar:** a ferramenta de captura sai com o código 139 depois de salvar as fotos. Já acontecia antes da fase e não bloqueia.
- **Ao fim:** PR para a `main` e Release 0.22.0, só quando o dono pedir.
