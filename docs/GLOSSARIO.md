# Glossário do Game Hub

As palavras do mundo do hub, como o dono e os agentes as usam. Cada palavra tem um sentido só. Este arquivo não guarda decisão nem detalhe de código: isso mora nos planos (`docs/plans/`) e nas [invariantes](INVARIANTES.md).

## A cidade

**Centro**:
A praça do meio do mundo, fechada por **Fachadas**, de onde sai um caminho para cada **Lugar**. Ela não muda com os jogos.
_Evite_: cidade, praça central

**Lugar**:
Um pedaço do mundo com caminho, casas de jogos e clima próprios, que junta uma ou mais categorias da Steam. A **Vila** é um deles.
_Evite_: bioma, setor, bairro (é a parte da cidade em grade, uma categoria por bairro)

**Marco**:
A maior construção de um **Lugar**, no fim do caminho e visível de longe. Os jogos da **Conta** que não têm casa ficam na estante dele.
_Evite_: prédio gigante, torre

**Conta**:
Todos os jogos que o jogador tem na Steam, instalados ou não.
_Evite_: biblioteca (serve para os dois sentidos), catálogo

**Disco**:
Os jogos da **Conta** que estão instalados e abrem na hora.
_Evite_: biblioteca, instalados

**Porta acesa**:
A porta de um jogo que está no **Disco**: entrar nela abre o jogo.
_Evite_: porta ativa, prédio pronto

**Porta apagada**:
A porta de um jogo da **Conta** que não está no **Disco**: a casa já está de pé, e dali se pede a instalação.
_Evite_: terreno, tapume, canteiro de obra

**Equipe da luz**:
Os três robozinhos que instalam a luz numa **Porta apagada** enquanto o jogo baixa. Quando terminam, ela vira **Porta acesa**. Há uma equipe só.
_Evite_: obra, andaime, NPC

**Robozinho**:
Um robô pequeno que cuida de um **Lugar** e anda por ele: varre, rega, conserta. Os três da **Equipe da luz** também são robozinhos.
_Evite_: NPC, funcionário

**Casa do jogo**:
A construção de um **Lugar** com a porta de um jogo da **Conta**. A porta dela é uma **Porta acesa** ou uma **Porta apagada**.
_Evite_: casa (sozinha, é a do jogador), prédio

**Morador**:
O jogo que tem uma **Casa do jogo**. Ele fica na mesma casa mesmo quando as horas mudam ou quando sai do **Disco**.
_Evite_: endereço (é o da casa do jogador), dono

**Casa de cenário**:
Uma casa de um **Lugar** sem **Morador**: tem luz na janela, mas não tem placa nem porta que abre.
_Evite_: casa vazia, casa falsa

## O centro

**Ponta**:
Uma das cinco direções que saem do **Centro**, sempre no mesmo rumo. Cada uma tem um **Lugar**, ou os bairros que esperam por ele.
_Evite_: saída, braço, setor

**Arco**:
A passagem do **Centro** para uma **Ponta**, com o material do **Lugar** de lá e uma placa com o nome. Sem nenhum jogo na **Ponta**, ele tem um portão fechado.
_Evite_: portão (é o da entrada de um **Lugar**), pórtico (é o de néon, dos bairros)

**Fachada**:
Uma construção do **Centro**, só de cenário: tem luz na janela, mas a porta não abre.
_Evite_: loja, prédio, casa de cenário (é a de um **Lugar**)

**Campo**:
O chão verde em volta do **Centro** e das **Pontas**, com árvores e colinas, até a mata que fecha o mundo.
_Evite_: vazio, subúrbio, horizonte

## A vila

**Vila**:
O **Lugar** do RPG, na neve, entre o **Centro** e a montanha.
_Evite_: bairro medieval, aldeia

**Largo do portão**:
O espaço aberto depois do **Arco** do norte, sem prédios, de onde se entra na **Vila**.
_Evite_: praça (é só a do **Centro**), entrada

**Tabuleta**:
A placa de madeira com a capa do jogo, pendurada ao lado da porta. Colorida na **Porta acesa**, com geada na **Porta apagada**.
_Evite_: letreiro (é o de néon, da cidade), estandarte

**Castelo**:
O **Marco** da **Vila**. O caminho passa por dentro dele, e a **Estante do castelo** fica ali.
_Evite_: portão (é o da entrada), fortaleza

**Estante do castelo**:
Onde ficam os RPGs da **Conta** que não são **Moradores**.
_Evite_: biblioteca, estante (sozinha, é a da casa do jogador)

## A casa

**Casa**:
A sala onde o jogador mora, vista por dentro: as paredes, a janela, a porta e os móveis. Cada **Tema** veste a casa de um jeito.
_Evite_: interior, home, loft (loft é um **Tema**)

**Tema**:
O jeito da **Casa** que o jogador escolhe na aba CASA (hoje, o loft e a cabana). Ele decide a aparência por dentro e o **Endereço**.
_Evite_: tipo de casa, estilo

**Endereço**:
Onde a **Casa** fica no mundo, decidido pelo **Tema**: no alto da **Torre da casa** para o loft, no pé da trilha do RPG para a cabana.
_Evite_: posição, lugar, spot

**Prédio da casa**:
O que se vê da **Casa** por fora, na cidade: a **Torre da casa** ou a cabana na neve.
_Evite_: fachada (é só uma parte dele), quiosque

**Torre da casa**:
O **Prédio da casa** do loft: a torre do relógio, ao sul do **Centro**, com o saguão no térreo, o elevador e a **Casa** no alto. Com a cabana, ela continua de pé, com a porta fechada.
_Evite_: prédio do loft, cobertura (a cobertura é o andar da **Casa**, e não a torre)

## A janela

**Vidro**:
A janela de verdade da **Casa**, transparente, por onde se vê a cidade ao vivo.
_Evite_: janela transparente, janela ao vivo

**Retrato**:
Uma foto da cidade, refeita só quando a fase do dia ou o tempo mudam, e mostrada na janela no lugar do **Vidro**.
_Evite_: foto, vista, snapshot

**Vista de reserva**:
O horizonte desenhado pelo próprio shader da janela, que aparece quando ainda não há cidade para ver.
_Evite_: fallback, horizonte

**Caixilho**:
A armação que segura o **Vidro**: as bordas, os montantes e as travessas. Cada janela tem um só.
_Evite_: moldura, esquadria, grade

**Vão da janela**:
O túnel que a janela abre na espessura da parede, entre a sala e o **Vidro**. Ele fica do lado de dentro, seco.
_Evite_: nicho, buraco

## O corpo

**Corpo**:
A pessoa que se vê andar no hub: a sua, a de uma visita ou a de um **Amigo**. Os três se movem do mesmo jeito.
_Evite_: boneco, personagem, avatar (o avatar é a aparência escolhida, e não o corpo que anda)

**Amigo**:
O **Corpo** de um amigo da Steam que está online. Mostra a pessoa, mas ninguém o controla: quem vem de verdade é a visita.
_Evite_: holograma, NPC, amigo virtual, visita

**Passeio**:
O que o **Amigo** faz por conta do hub: andar, sentar, olhar, acenar. Nunca diz nada sobre a pessoa.
_Evite_: rotina, comportamento

**Parada**:
Um ponto de um **Lugar** onde o **Amigo** para durante o **Passeio**: um banco, uma vista ou um canto para conversar em dupla.
_Evite_: ponto, waypoint, estação (é a do metrô)

**Rastro**:
Os retratos ao lado da porta de um jogo, que contam quem jogou ali há pouco. Vem da Steam, e aparece mesmo com o amigo offline.
_Evite_: histórico, atividade, plaquinha (é a de cima da cabeça)

**Ficha do amigo**:
O que se abre ao falar com um **Amigo**: quem é, o que está jogando e o que jogou há pouco.
_Evite_: perfil (é o da Steam), plaquinha (é a de cima da cabeça)

**Peso**:
A sensação de que o **Corpo** tem massa: ele demora um pouco para acelerar e para frear, se inclina na curva e afunda ao pousar. Peso não é atraso: a resposta ao comando começa na hora.
_Evite_: inércia, lentidão

**Passo**:
Um ciclo dos dois pés ao andar ou correr.
_Evite_: passada, stride

**Contato**:
O trecho do **Passo** em que um pé está apoiado no chão. Nele, o pé não sai do lugar.
_Evite_: pisada, apoio

**Giro parado**:
Virar sem sair do lugar: a cabeça vai primeiro, depois o tronco e, por fim, os pés, com um passo.
_Evite_: rotação, turn

**Gesto**:
Um movimento que o jogador escolhe para se expressar, como acenar ou dançar. Andar acaba com ele.
_Evite_: emote, animação, ação

**Roda de gestos**:
O círculo que aparece enquanto se segura a tecla dos gestos, para escolher um **Gesto**.
_Evite_: menu de emotes, menu rápido

**Dançar junto**:
Dois **Corpos** próximos na mesma dança e no mesmo compasso.
_Evite_: dança em grupo, sincronizar

## O avatar

**Avatar**:
A aparência escolhida para o **Corpo**. Ela vem de um de três caminhos: um **Personagem**, um **Avatar montado** ou um **Avatar trazido**.
_Evite_: boneco, skin

**Personagem**:
Um **Avatar** pronto, que se escolhe sem montar nada: o tigre, o robô, o astronauta.
_Evite_: preset, modelo, skin

**Galeria**:
O conjunto dos **Personagens** que vêm com o hub.
_Evite_: catálogo, loja

**Avatar montado**:
O **Avatar** que o jogador faz peça por peça: o corpo, o rosto, o cabelo e a roupa.
_Evite_: customizado, avatar padrão

**Avatar trazido**:
O **Avatar** que vem de um arquivo do próprio jogador.
_Evite_: importado, VRM (é o formato do arquivo)

**Acabamento**:
O material que cobre o **Avatar** inteiro e serve em qualquer um: neon, ouro, argila ou contorno de desenho.
_Evite_: filtro, efeito, shader

**Plaquinha**:
A foto, o nome e o estado de um amigo, acima da cabeça dele.
_Evite_: bubble, balão, etiqueta

**Provador**:
O espelho da **Casa** em uso para trocar de **Avatar**.
_Evite_: guarda-roupa, editor, vestiário
