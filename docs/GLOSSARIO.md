# Glossário do Game Hub

As palavras do mundo do hub, como o dono e os agentes as usam. Cada palavra tem um sentido só. Este arquivo não guarda decisão nem detalhe de código: isso mora nos planos (`docs/plans/`) e nas [invariantes](INVARIANTES.md).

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
