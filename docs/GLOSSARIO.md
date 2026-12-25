# Glossário do Game Hub

As palavras do mundo do hub, como o dono e os agentes as usam. Cada palavra tem um sentido só. Este arquivo não guarda decisão nem detalhe de código: isso mora nos planos (`docs/plans/`) e nas [invariantes](INVARIANTES.md).

## A cidade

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
Os robozinhos que instalam a luz numa **Porta apagada** enquanto o jogo baixa. Quando terminam, ela vira **Porta acesa**.
_Evite_: obra, andaime, NPC

**Prédio gigante**:
A maior construção de um bairro, visível de longe, onde ficam os jogos da **Conta** que não têm casa própria.
_Evite_: castelo (é só o da vila), marco (o marco é outra peça, e cresce com as horas)

## A casa

**Casa**:
A sala onde o jogador mora, vista por dentro: as paredes, a janela, a porta e os móveis. Cada **Tema** veste a casa de um jeito.
_Evite_: interior, home, loft (loft é um **Tema**)

**Tema**:
O jeito da **Casa** que o jogador escolhe na aba CASA (hoje, o loft e a cabana). Ele decide a aparência por dentro e o **Endereço**.
_Evite_: tipo de casa, estilo

**Endereço**:
Onde o **Prédio da casa** fica na cidade, decidido pelo **Tema**: a **Torre da casa** para o loft, o pé da trilha do RPG para a cabana.
_Evite_: posição, lugar, spot

**Prédio da casa**:
O que se vê da **Casa** por fora, na cidade: a **Torre da casa** ou a cabana na neve.
_Evite_: fachada (é só uma parte dele), quiosque

**Torre da casa**:
O **Prédio da casa** do loft: uma torre na beira da praça, com o saguão no térreo, o elevador e a **Casa** no alto.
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
A pessoa que se vê andar no hub: a sua, a de uma visita ou a de um **Holograma**. Os três se movem do mesmo jeito.
_Evite_: boneco, personagem, avatar (o avatar é a aparência escolhida, e não o corpo que anda)

**Holograma**:
O **Corpo** translúcido de um amigo da Steam, na praça ou na porta do jogo que ele está jogando. Não é um amigo no encontro: ninguém controla o holograma.
_Evite_: NPC, amigo virtual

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
