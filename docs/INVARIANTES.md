# Invariantes: o que a revisão de risco confere primeiro

O revisor de risco lê esta lista antes do diff e confere cada item. Quem implementa uma subetapa grande recebe a mesma lista no prompt e diz, na entrega, como tratou cada uma. A retro das fases 1 a 21 achou que a revisão pegava sempre os mesmos tipos de erro; eles estão aqui, cada um com um caso real.

O que uma máquina já confere (o gancho de commit, o `check_theme`, o `check_platform`) não se repete aqui: esta lista é só o julgamento.

## Os padrões

### 1. Um estado com várias portas de entrada
Liste **todos** os caminhos que levam ao estado e teste cada um, e não só o caminho que a subetapa criou.
- **Caso real, 21.8 (a voz):** o microfone devia fechar quando o hub dorme. O hub dorme por um jogo aberto pela porta, mas também por um jogo aberto por fora da Steam, por um app aberto pela mesa e pelo menu. A implementação cobriu só a porta; a revisão achou o microfone aberto nos outros caminhos (grave). A correção (21.8.1) passou a perguntar ao próprio estado (`HubWindow.is_sleeping`), e não ao caminho.
- **Pergunta:** de onde mais esse estado pode vir? O código pergunta pelo estado ou pelo evento que eu imaginei?

### 2. O teste roda numa configuração só
A bateria roda numa qualidade, sem horas de jogo e numa vista. Pense na matriz **qualidade (Leve/Média/Alta) × horas de jogo (sem/com) × vista (1ª/3ª pessoa)** e diga quais combinações a mudança toca.
- **Caso real, 19.3 (as árvores):** os pinheiros do RPG trocavam de modelo a 70 m, a distância da Alta, também na Leve e na Média, e não ouviam o menu. A bateria não pegou porque rodava na Alta.
- **Caso real, 19.9 (o bairro cresce com as horas):** os testes sem horas davam a planta de antes, e só com horas apareceu que o anel e a montanha mudavam junto (dois achados graves).
- **Pergunta:** o que muda na Leve, com horas e na 3ª pessoa? Algum teste roda nessa combinação?
- **A matriz (E.5):** `bash tests/run_tests.sh --matriz` roda o grupo nas 8 combinações; ela roda antes do merge de quem mexe em qualidade, horas, vista, montanha, casa ou espelho.

### 3. A UI nova passa pelas conferências que já existem
Tela, aviso ou camada nova usa o tema do hub e respeita o HUD escondido, como o resto.
- **Caso real, 21.8.1 (o aviso do microfone):** o aviso saía branco, fora do tema, e sumia junto com o HUD; e a tecla do microfone valia com o HUD escondido. Virou `ui/mic_badge.gd`, numa camada própria e com o tema.
- **Pergunta:** a UI nova aparece no `check_theme`? O que acontece com ela quando o HUD some, num painel aberto e com o hub dormindo?

### 4. Teste fraco
Um teste que passaria com o código errado não prova nada. Procure a conferência **sempre verdadeira** (ela confere algo que nunca falha, ou uma lista vazia) e a **contagem mínima** ("pelo menos 1") onde o certo é um valor exato ou uma propriedade.
- **Caso real, 20.3 (`check_mirror`):** uma conferência vazia, que passava sem olhar o que o espelho via; passou a conferir a camada que a câmera do espelho vê.
- **Caso real, 21.3.1 (`check_meeting`):** duas checagens fracas e casos que faltavam (`leave()` dentro de um sinal, abrir e fechar de novo, o limite de poses, o `MAX_ID`), além de nenhum teste com uma casa mal-intencionada.
- **Pergunta:** este teste falha se eu quebrar o código de propósito? Quando der, sabote uma cópia e veja o teste ficar vermelho.

## As invariantes do produto
Nenhuma subetapa quebra estas. O revisor confere cada uma que o diff toca.
- **O microfone nunca fica aberto sem um aviso visível** na tela.
- **Dado de fora (rede) é sempre conferido campo a campo**: tipo, tamanho e faixa, com o excesso jogado fora. Ele nunca é passado a `load()`, `str_to_var()` nem a qualquer coisa que monte objeto a partir dele.
- **Nada pessoal em log, teste ou doc:** e-mail, SteamID real, nome de amigo, caminho do usuário. Teste usa valores falsos (ver [tests/README.md](../tests/README.md)).
- **A chave da Steam Web API só existe no `config.cfg`**: fora de log, aviso, captura, teste e doc.
- **O hub só toca o `config.cfg` pelo `AppConfig`.** Nenhum outro sistema abre o arquivo direto.
