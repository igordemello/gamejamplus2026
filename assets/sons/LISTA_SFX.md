# Lista de SFX pra procurar

Os nomes de arquivo são só sugestão: com eles é só ligar no `scripts/som.gd`.

Os sons sintetizados no código (placeholder feito por IA, sem arquivo) estão separados em `SONS_GERADOS.md`, com o que cada um é, onde toca e como trocar.

## Fantasmas

Quase todas as ações já têm som: 23 das 25 tocam algo (9 das novas com som emprestado; o Cantar da possuída está mudo) (tabela `SONS` em `scripts/som.gd`). Se no jogo parece que não tem, é o volume: elas estão baixas de propósito, e morcego, cavaleiro, latido, arranhão e risada ficam entre -15 e -18 dB.

| Fantasma | Ação | Som hoje |
|---|---|---|
| Morcego | Bater asas | `morcego flap flap.mp3` |
| Morcego | Mordida sanguinária | emprestado: `caveira mordida.mp3` mais agudo |
| Cavaleiro | Susto de Espada | `cavaleiro shing.mp3` |
| Cavaleiro | Levitação | emprestado: `cavaleiro shing.mp3` grave + `caveira pow.mp3` grave |
| Criança Medonha | Chorar | `criança buaaa.mp3` |
| Criança Medonha | Berrar | emprestado: `criança buaaa.mp3` mais agudo e curto |
| Diabrete | Quebrar Objetos | `diabrete quebrando.mp3` (só na quebra) |
| Diabrete | Cutucada | emprestado: `caveira pow.mp3` bem agudo |
| Geleia | Comer e regorfar | `geleia nhac.mp3` + `geleia regurgitar.mp3` |
| Geleia | Lambidão | **nenhum** |
| Cão | Mastigar / Latido | `cao nhac nhac.mp3` / `cao latido.mp3` |
| Zumbi | Bafo / Arranhão | `zumbi bafo.mp3` / `zumbi scratch.mp3` |
| Caveira | Risada / Mordida / Cabeçada | `caveira ahhaha.mp3` / `caveira mordida.mp3` / `caveira pow.mp3` |
| Palhaço | Música / Balão | `musica palhaço.mp3` / `palhaço balao inflando.mp3` + `estourando.mp3` |
| Palhaço | Se Repartir ao Meio | emprestado: `caveira mordida.mp3` grave (rachando), `geleia nhac.mp3` grave (engolindo) e `estourando.mp3` (fechando) |
| Assassinada | Gritar | emprestado: `sustos/susto1.mp3` |
| Assassinada | Enforcar | emprestado: `objeto levitado (sme loop).mp3` e `caveira pow.mp3` |
| Pessoa Possuída | Atacar | emprestado: `cavaleiro shing.mp3` mais agudo, a cada facada |
| Pessoa Possuída | Manipular | emprestado: `vush invocação.mp3` grave, na troca de corpo |
| Pessoa Possuída | Cantar | sem som (a música do palhaço emprestada saiu: não combinava) |

### Falta (a ação fica muda)

- [ ] Geleia, Lambidão: lambida molhada, "slurp" (`geleia lambida.mp3`)

### Emprestados: habilidades novas

- [ ] Morcego, Mordida sanguinária: mordida aguda (`morcego mordida.mp3`), sucção em goles, "slurp" curto pra tocar a cada gole (`morcego sugando.mp3`) e um arroto ou "plop" quando ele morre (`morcego morre.mp3`). Hoje a mordida é a da caveira mais aguda, e os goles e a morte ficam mudos
- [ ] Criança Medonha, Berrar: grito agudo de criança, curto, uns 0,8 s (`crianca berro.mp3`). Hoje é o choro mais agudo
- [ ] Diabrete, Cutucada: espetada curta, "tuc" (`diabrete cutucada.mp3`). Hoje é o POW da caveira bem agudo
- [ ] Pessoa Possuída, Atacar: facada curta e molhada (`possuida facada.mp3`), três seguidas. Hoje é a espada do cavaleiro mais aguda
- [ ] Pessoa Possuída, Manipular: sussurro na conversa (`possuida sussurro.mp3`), o corpo caindo no chão (`possuida queda.mp3`) e um "vush" grave de troca de corpo (`possuida troca.mp3`). Hoje só a troca toca (o VUUSH da invocação grave)
- [ ] Pessoa Possuída, Cantar: cantoria desafinada e assustadora, em loop, uns 12 s (`possuida cantando.mp3`) e uma respiração ofegante pro descanso (`possuida ofegante.mp3`). Hoje a corrida e o descanso ficam mudos
- [ ] Palhaço, Se Repartir ao Meio: corpo rasgando ao meio, "craaack" molhado (`palhaco rachando.mp3`), uma bocarra engolindo, "glup" grave (`palhaco engolindo.mp3`), mastigada abafada em loop enquanto a pessoa está dentro (`palhaco mastigando.mp3`) e um cuspe, "ptui" (`palhaco cuspindo.mp3`). Hoje é a mordida da caveira grave, o nhac da geleia grave e o estouro do balão ao fechar; a mastigada e o cuspe ficam mudos
- [ ] Cavaleiro, Levitação: armadura chacoalhando e subindo (`cavaleiro levitando.mp3`) e as peças caindo de volta no lugar, "clank" metálico (`cavaleiro clank.mp3`). Hoje é a espada mais grave e o POW da caveira mais grave
- [ ] Caveira, Teleportar: labareda roxa sumindo e reaparecendo, um "fwoosh" de fogo com chocalho de ossos (`caveira teleporte.mp3`). Hoje é o `vush invocação.mp3` (o mesmo do Mover)
- [ ] Assassinada, Gritar: grito de fantasma (`assassinada grito.mp3`). Enforcar: fios tensos e sufocamento (`assassinada enforcar.mp3`), seguido da queda (`assassinada queda.mp3`). Hoje usa os sons emprestados da tabela.

### Bom ter: um som de aparecer pra cada fantasma

Hoje todos aparecem com o mesmo VUUSH + BUU da invocação. Um som próprio dá personalidade:

- [ ] Morcego: guincho agudo
- [ ] Cavaleiro: armadura rangendo, clank de metal
- [ ] Criança Medonha: risadinha de criança, sinistra
- [ ] Diabrete: risada aguda de diabinho
- [ ] Geleia: "blub" gosmento
- [ ] Cão: rosnado grave
- [ ] Zumbi: gemido "uuurgh"
- [ ] Caveira: chocalho de ossos
- [ ] Palhaço: buzina de palhaço ou risada
- [ ] Assassinada: suspiro sobrenatural
- [ ] Pessoa Possuída: o convidado sendo possuído, um gemido ou estalo de ossos

### Bom ter: pedaços de ação sem som

- [ ] Diabrete pegando o objeto (risadinha) e o objeto caindo (assobio de queda): hoje só a quebra toca
- [ ] Caveira indo na cabeçada (whoosh): hoje só o POW da batida
- [ ] Zumbi perseguindo: gemido ou pé arrastando, curto, pra tocar de vez em quando
- [ ] Mover (criança, diabrete, palhaço): "puf" de fumaça (hoje usa o VUUSH da invocação)
- [ ] Comida da geleia: "splat" quando alguém pisa (hoje repete o regurgitar da geleia)

### Bom ter: interface dos fantasmas

- [ ] Abrir o menu de ações (entra a câmera lenta): whoosh grave de slow motion
- [ ] Ação negada (em recarga ou sem alvo): "tum" abafado, bem baixo
- [ ] Recarga pronta: brilho curtinho, bem baixo (vai tocar muito)

### Falta: desbloquear habilidade

Segurar uma habilidade trancada no menu de ações enche o círculo e compra (`scripts/menu_acoes.gd`, `Fantasma.comprar`).

- [ ] Liberou: cadeado abrindo e caindo, "clack" metálico (`desbloquear habilidade.mp3`). Hoje fica mudo: o `desbloquear carta.mp3` soava como porta e saiu
- [ ] Enchendo: carga subindo, que dê pra tocar em degraus ou em loop com o tom subindo (`habilidade enchendo.mp3`). Hoje são 5 tiques do `hover generico de ui.mp3`, cada um mais agudo
- [ ] Sem moedas de morte pra comprar: "não" grave, moeda faltando (`sem moedas.mp3`). Hoje é o `hover generico de ui.mp3` bem grave

## NPCs

Hoje todo NPC usa os mesmos sons: 6 gritos sorteados (`sustos/susto1..6.mp3`), um "socorro" ao fugir e o infarto. Por isso homem sai com grito de mulher e vice-versa.

### Vozes

Separei pelo sprite. Se algum estiver errado, é só trocar:

| Voz | NPCs |
|---|---|
| Mulher | Gótica, Hippie |
| Homem | Atleta, Psicopata, Cientista, Advogado, Adulto religioso, Policial, Padre |
| Idoso | Idoso |
| Criança | Criança |

### Mínimo (resolve o grito trocado)

Pra cada uma das 4 vozes:

- [ ] 3 gritos de susto, curtos (tocam ao subir de nível 2, 3 e 4) (`sustos/<voz>_grito1.mp3`...)
- [ ] 1 "socorro!" fugindo (nível 5) (`sustos/<voz>_socorro.mp3`). Hoje é um arquivo só pra todo mundo

São 16 arquivos. Dá pra começar já: ouça os 6 que existem (`sustos/susto1..6.mp3`) e separe quais são de homem e quais de mulher.

### Bom ter, por voz

- [ ] Grito histérico ou riso nervoso no nível 4 (Insano, "PIROU!")
- [ ] Engasgo de dor antes de cair no infarto (o `infarto.mp3` com o coração continua o mesmo pra todos)
- [ ] Cochicho do medo passivo ("PSST!", "VOCE VIU?"), bem baixo
- [ ] Vômito ao pisar na comida da geleia ("BLERGH!"), hoje toca o regurgitar da geleia
- [ ] Esforço se debatendo, preso pelo ímã ("PRESO!")
- [ ] "Ai!" curto ao ficar atordoado (bater na parede, espadada)

### Gerais

- [ ] Murmúrio de festa ao fundo, em loop, que vai sumindo conforme a casa esvazia
- [ ] Campainha da onda nova no endless ("DING DONG!"): hoje toca o som de objetivo

## Inimigos

Hoje são gerados no código (`gerar_som`, placeholder) ou emprestados. Com o arquivo, é só trocar o `tocar_gerado(...)` por `GameManager.som.tocar(...)` no script de cada um.

- [ ] Policial, Prisão: apito de juiz "PIIII" (`policial apito.mp3`). Hoje é gerado (`policial.gd`, `onda_apito`)
- [ ] Policial, Prisão: corrente sendo jogada e travando no fantasma (`policial corrente.mp3`). Hoje é o `cavaleiro shing.mp3`, e a marca do ímã toca o POW da caveira e a quebra do diabrete
- [ ] Padre chegando: sino de igreja, "DONG" (`padre sino.mp3`). Hoje é gerado (`padre.gd`, `onda_sino`), e o mesmo sino mais agudo toca no amém
- [ ] Padre, Reza: coro "aaah" curto, uns 2 s, terminando no "amém" (`padre coro.mp3`). Hoje é um acorde gerado (`onda_coro`)
- [ ] Cientista chegando: bipes de aparelho (`cientista bips.mp3`). Hoje é gerado (`onda_bips`)
- [ ] Cientista, Capturar: aparelho carregando, zumbido subindo (`cientista carga.mp3`). Hoje é gerado (`onda_carga`)
- [ ] Cientista, Capturar: o "VWOOOMM" de aspirador sugando (`cientista vwoom.mp3`). Hoje é gerado (`onda_vwoom`)
- [ ] Cientista, Capturar: fantasma engolido, "shlup" ou "plop" (`cientista captura.mp3`). Hoje é o `vush invocação.mp3` mais grave

## Outros que estão emprestados

- [ ] Moedas (`scripts/ui_main.gd`): tilintar de moeda chegando no saldo (`moeda.mp3`; toca muito: curto e baixo, o código sobe o tom quando chegam várias seguidas e toca mais grave na de morte) e o de gastar, moedas saindo da bolsa (`moeda gastar.mp3`). Hoje os dois são gerados no código, placeholder
- [ ] Hub, botão Jogar: estouro grave do pentagrama, um "BWOOM" com ar (`hub jogar.mp3`). Hoje é o VUUSH da invocação. E os fantasmas aparecendo em volta, uma risadinha ou sussurro (`hub fantasmas.mp3`), hoje o BUU da invocação
- [ ] Hub, intro: o pentagrama se desenhando usa o `invocação ritual.mp3`, o Jogar se formando das faíscas usa o `vush invocação.mp3` e, formado, o `desbloquear carta.mp3`. Bom ter um som próprio do Jogar se juntando, um chiado de brasa ao contrário ou um "shhhhIN" sugando (`hub jogar surgindo.mp3`). Faltam as velas surgindo: um "fup" de chama acendendo, curto, uma por vela (`vela acendendo.mp3`), hoje mudas
- [ ] Hub, conversa com os fantasmas (`scripts/dialogo_hub.gd`): a carta entrando usa o `carta pegar.mp3` e passar a fala usa o `hover generico de ui.mp3`. Faltam as vozes: um bipe ou murmúrio curto por letra, um timbre por fantasma (`voz <fantasma>.mp3`), hoje as falas aparecem mudas
- [ ] Ímã: corrente puxando, corrente travando e corrente arrebentando (hoje usa VUUSH, BUU, a espada, o POW da caveira e a quebra do diabrete)
- [ ] Interruptor: estalo de interruptor e zumbido elétrico de lâmpada (hoje são gerados no código, placeholder)
- [ ] Infinitude, economia (`scripts/endless.gd`): o crítico, um "ka-ching" de caixa registradora brilhante (`endless critico.mp3`); o marco de moedas (250, 1K, 2,5K...), uma fanfarrinha curta com moedas caindo (`endless marco.mp3`); e o bônus de fim de combo, uma varrida subindo com moedas (`endless combo.mp3`). Hoje os três são gerados no código, placeholder. Também a chuva de moedas do marco e as moedas da renda usam o tilintar gerado do saldo
- [ ] Interruptor pifando (segurou 6 s): estouro elétrico com chiado, "pzzt-pof" (`interruptor pifou.mp3`). Hoje é o estalo gerado bem grave. E o clique sem efeito no pifado, um "tec" seco (`interruptor morto.mp3`), hoje também o estalo gerado mais grave
