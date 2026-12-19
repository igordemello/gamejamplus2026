# Lista definitiva de SFX pendentes — Resident Haunter

Lista de produção dos efeitos sonoros que ainda precisam ser gravados, obtidos ou substituídos. Os nomes de arquivo são sugestões para salvar em `assets/sons/` e cadastrar em `scripts/som.gd`. As durações são referências para a criação.

- **Mudo**: o evento já existe e precisa de um som próprio.
- **Emprestado**: existe um som provisório de outro evento; substituí-lo quando o novo arquivo estiver pronto.
- **Opcional**: camada de ambientação ou detalhe para dar personalidade após os sons essenciais.

Entregar efeitos isolados, sem trilha musical, com ataque claro e sem silêncio longo no início. Mixar para conviver com a música e as vozes de susto. Os sons marcados como loop precisam de emenda contínua.

## 1. Prioridade — sons sintetizados por IA removidos

Os 13 sons da captura de referência foram retirados da geração e reprodução no código. Os marcados [x] já têm arquivo ligado, do Pixabay (licença do Pixabay: uso comercial livre, sem crédito obrigatório; só não pode revender o som sozinho); os outros estão mudos e aguardam arquivos próprios. O antigo estalo do interruptor atendia cinco eventos; eles estão discriminados para permitir efeitos distintos.

| Evento / arquivo sugerido | Quando toca e descrição sonora | Script / ponto de integração |
|---|---|---|
| [x] Crítico — `endless critico.mp3` | Ao ganhar moedas com crítico (x5). Um "ka-ching" brilhante de caixa registradora, ataque metálico, duas notas ascendentes e brilho curto no final (0,4–0,6 s). **Ligado:** Cash Register Kaching, de DRAGON-STUDIO (Pixabay). | `endless.gd` · `festa_critico` (era `som_critico`) |
| [x] Marco de moedas — `endless marco.mp3` | Ao superar 250, 1K, 2,5K, 10K etc. Uma fanfarra curta e triunfal subindo de tom, com chuva de moedas e resolução perceptível (0,8–1,2 s). **Ligado:** Level Up, de Universfield (Pixabay). | `endless.gd` · `conferir_marcos` (era `som_marco`) |
| [x] Bônus de combo — `endless combo.mp3` | Quando um combo de 5 ou mais termina e paga o bônus. Uma varrida aguda crescente, seguida de uma batida que confirme o pagamento (0,4–0,7 s). **Ligado:** Game Bonus 02, de Universfield (Pixabay). | `endless.gd` · `acabar_combo` (era `som_combo`) |
| [x] Ganhar moeda — `moeda.mp3` | Quando cada moeda voadora chega ao saldo, inclusive na renda passiva e na chuva de moedas. Tilintar metálico curto, leve e satisfatório (0,15–0,3 s). Precisa suportar repetição rápida e variações de tom, mais grave para a moeda de morte. **Ligado:** Drop Coin, de freesound_gamestudio (Pixabay). | `ui_main.gd` · `chegou_moeda` (era `som_ganhar`) |
| [x] Gastar moedas — `moeda gastar.mp3` | Ao pagar uma carta ou habilidade. Um punhado de moedas que sai da bolsa ou desliza sobre metal, com queda curta de tom (0,2–0,4 s). **Ligado:** Coin and Money Bag 3, de floraphonic (Pixabay). | `ui_main.gd` · `gastar_moedas` (era `som_gastar`) |
| [ ] Acionar interruptor — `interruptor ligar.mp3` | No primeiro clique. Estalo mecânico seco da alavanca de luz, com um pequeno toque elétrico (0,05–0,15 s). | `interruptor.gd` · `ligar` (era `som_clique`) |
| [ ] Soltar interruptor — `interruptor soltar.mp3` | Ao soltar o botão do mouse, a alavanca retorna. Estalo mecânico curto, um pouco mais abafado que o de ligar (0,05–0,15 s). | `interruptor.gd` · `desligar` |
| [ ] Zumbido da lâmpada — `lampada zumbido.mp3` | Enquanto o jogador mantém o interruptor pressionado. Ronco elétrico de lâmpada defeituosa com chiado e oscilações; permite subir intensidade e tom à medida que se aproxima da pane. Loop limpo de 1–3 s. | `interruptor.gd` · `ligar` / `_process` / `desligar` (era `som_zumbido`) |
| [ ] Interruptor pifando — `interruptor pifou.mp3` | Ao completar 6 s de desgaste. Curto-circuito: faísca estalada, "pzzt-pof", seguida de um pequeno ruído de queimado (0,3–0,7 s). | `interruptor.gd` · `pifar` |
| [ ] Interruptor avariado — `interruptor morto.mp3` | Ao clicar durante os 20 s de recarga. Um "tec" seco, falho e abafado, que indica tentativa sem resultado (0,1–0,2 s). | `interruptor.gd` · `negar` |
| [ ] Interruptor recuperado — `interruptor voltou.mp3` | Quando zera a recarga. Estalo elétrico leve e ascendente, sinalizando retorno da energia (0,1–0,3 s). | `interruptor.gd` · `voltou` |
| [ ] Apito do policial — `policial apito.mp3` | Ao se preparar para prender um fantasma. Apito policial agudo, forte e curto, com trilo e um pouco de sopro (0,6–0,9 s). | `policial.gd` · `preparar` (era `som_apito`) |
| [ ] Sino de chegada do padre — `padre sino.mp3` | Quando ele entra na festa. Uma badalada de igreja grave e ressonante, com cauda natural (1,5–2,5 s). | `padre.gd` · `som_de_chegada` (era `som_sino`) |
| [ ] Coro da reza — `padre coro.mp3` | No início da reza, enquanto o círculo de luz se acende. Pequeno coro humano "aaah", solene e sobrenatural, crescendo até a conclusão da habilidade (1,5–2 s). | `padre.gd` · `preparar` (era `som_coro`) |
| [ ] Sino do amém — `padre amem.mp3` | No "AMÉM!", quando a barra de medo dos NPCs diminui. Badalada mais aguda, luminosa e curta, com sensação de conclusão (0,5–1 s). | `padre.gd` · `usar` (era o mesmo `som_sino` em tom agudo) |
| [ ] Bipes de chegada do cientista — `cientista bips.mp3` | Quando o cientista entra. Sequência "bip bip biiip" de detector eletrônico, com a terceira nota mais alta (0,4–0,6 s). | `cientista.gd` · `som_de_chegada` (era `som_bips`) |
| [ ] Carga do cientista — `cientista carga.mp3` | Ao preparar o aparelho antes da captura. Zumbido eletrônico crescente, com estalos de energia e sensação de tensão (0,8–1,2 s). | `cientista.gd` · `preparar` (era `som_carga`) |
| [ ] Sucção do cientista — `cientista vwoom.mp3` | Quando o raio prende o fantasma e o puxa girando para dentro do aparelho. "VWOOOMM" de aspirador sobrenatural, grave, oscilante e com cauda de sucção (1,2–1,5 s). | `cientista.gd` · `usar` (era `som_vwoom`) |

## 2. Fantasmas

Ações que já usam arquivos próprios estão na tabela `SONS` de `scripts/som.gd`. As pendências abaixo incluem ações mudas e sons provisórios que podem ser substituídos. Os efeitos de ação devem ficar abaixo da música e das vozes.

| Fantasma | Ação | Som hoje |
|---|---|---|
| Morcego | Bater asas | `morcego flap flap.mp3` |
| Morcego | Direcionar voo | **nenhum** |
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
| Caveira | Mover | emprestado: `vush invocação.mp3` |
| Palhaço | Música / Balão | `musica palhaço.mp3` / `palhaço balao inflando.mp3` + `estourando.mp3` |
| Palhaço | Contar uma piada | **nenhum** |
| Assassinada | Gritar | emprestado: `sustos/susto1.mp3` |
| Assassinada | Enforcar | emprestado: `objeto levitado (sme loop).mp3` e `caveira pow.mp3` |
| Pessoa Possuída | Atacar | emprestado: `cavaleiro shing.mp3` mais agudo, a cada facada |
| Pessoa Possuída | Manipular | emprestado: `vush invocação.mp3` grave, na troca de corpo |
| Pessoa Possuída | Cantar | sem som (a música do palhaço emprestada saiu: não combinava) |

### Ações mudas

- [ ] Geleia, Lambidão: língua gosmenta atingindo a vítima, "slurp" curto e úmido (0,2–0,5 s, `geleia lambida.mp3`).
- [ ] Morcego, Direcionar voo: pequeno sopro ou batida rápida de asas na mudança de direção (0,2–0,4 s, `morcego direcionar voo.mp3`).
- [ ] Palhaço, Contar uma piada: uma fala curta de comediante sobrenatural seguida de risada caricata e um brilho sonoro ascendente que confirme o bônus no outro fantasma (0,8–1,5 s, `palhaco piada.mp3` e `palhaco buff.mp3`). Hoje a aproximação e a aplicação do bônus têm apenas feedback visual.
- [ ] Pessoa Possuída, Cantar: cantoria desafinada e assustadora, em loop (aprox. 12 s, `possuida cantando.mp3`), e respiração ofegante para o descanso (`possuida ofegante.mp3`).

### Emprestados: habilidades novas

- [ ] Morcego, Mordida sanguinária: mordida aguda (`morcego mordida.mp3`), sucção em goles, "slurp" curto pra tocar a cada gole (`morcego sugando.mp3`) e um arroto ou "plop" quando ele morre (`morcego morre.mp3`). Hoje a mordida é a da caveira mais aguda, e os goles e a morte ficam mudos
- [ ] Criança Medonha, Berrar: grito agudo de criança, curto, uns 0,8 s (`crianca berro.mp3`). Hoje é o choro mais agudo
- [ ] Diabrete, Cutucada: espetada curta, "tuc" (`diabrete cutucada.mp3`). Hoje é o POW da caveira bem agudo
- [ ] Pessoa Possuída, Atacar: facada curta e molhada (`possuida facada.mp3`), três seguidas. Hoje é a espada do cavaleiro mais aguda
- [ ] Pessoa Possuída, Manipular: sussurro na conversa (`possuida sussurro.mp3`), o corpo caindo no chão (`possuida queda.mp3`) e um "vush" grave de troca de corpo (`possuida troca.mp3`). Hoje só a troca toca (o VUUSH da invocação grave)
- [ ] Cavaleiro, Levitação: armadura chacoalhando e subindo (`cavaleiro levitando.mp3`) e as peças caindo de volta no lugar, "clank" metálico (`cavaleiro clank.mp3`). Hoje é a espada mais grave e o POW da caveira mais grave
- [ ] Caveira, Mover: labareda roxa sumindo e reaparecendo, um "fwoosh" de fogo com chocalho de ossos (`caveira teleporte.mp3`). Hoje é o `vush invocação.mp3` (o mesmo do Mover)
- [ ] Assassinada, Gritar: grito de fantasma (`assassinada grito.mp3`). Enforcar: fios tensos e sufocamento (`assassinada enforcar.mp3`), seguido da queda (`assassinada queda.mp3`). Hoje usa os sons emprestados da tabela.

### Opcional: um som de aparecer pra cada fantasma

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

### Opcional: pedaços de ação sem som

- [ ] Diabrete pegando o objeto (risadinha) e o objeto caindo (assobio de queda): hoje só a quebra toca
- [ ] Caveira indo na cabeçada (whoosh): hoje só o POW da batida
- [ ] Zumbi perseguindo: gemido ou pé arrastando, curto, pra tocar de vez em quando
- [ ] Mover (criança, diabrete, palhaço): "puf" de fumaça (hoje usa o VUUSH da invocação)
- [ ] Comida da geleia: "splat" quando alguém pisa (hoje repete o regurgitar da geleia)

### Opcional: interface e feedback de grupo

- [ ] Abrir o menu de ações (entra a câmera lenta): whoosh grave de slow motion
- [ ] Ação negada (em recarga ou sem alvo): "tum" abafado, bem baixo
- [ ] Recarga pronta: brilho curtinho, bem baixo (vai tocar muito)
- [ ] Susto em grupo: confirmação curta de acerto múltiplo, com mais brilho quanto maior o grupo. Hoje usa `desbloquear carta.mp3` em tom crescente.

### Falta: desbloquear habilidade

Segurar uma habilidade trancada no menu de ações enche o círculo e compra (`scripts/menu_acoes.gd`, `Fantasma.comprar`).

- [ ] Liberou: cadeado abrindo e caindo, "clack" metálico (`desbloquear habilidade.mp3`). Hoje fica mudo: o `desbloquear carta.mp3` soava como porta e saiu
- [ ] Enchendo: carga subindo, que dê pra tocar em degraus ou em loop com o tom subindo (`habilidade enchendo.mp3`). Hoje são 5 tiques do `hover generico de ui.mp3`, cada um mais agudo
- [ ] Sem moedas de morte pra comprar: "não" grave, moeda faltando (`sem moedas.mp3`). Hoje é o `hover generico de ui.mp3` bem grave

## 3. NPCs

Hoje todo NPC usa os mesmos sons: 6 gritos sorteados (`sustos/susto1..6.mp3`), um "socorro" ao fugir e o infarto. Por isso homem sai com grito de mulher e vice-versa.

### Vozes

Separei pelo sprite. Se algum estiver errado, é só trocar:

| Voz | NPCs |
|---|---|
| Mulher | Gótica, Hippie, Bea |
| Homem | Atleta, Psicopata, Cientista, Advogado, Adulto religioso, Policial, Padre, Linguiça, Dr. Vicodin, Allan, O Químico, Estrategista |
| Idoso | Idoso |
| Criança | Criança |

### Mínimo (resolve o grito trocado)

Pra cada uma das 4 vozes:

- [ ] 3 gritos de susto, curtos (tocam ao subir de nível 2, 3 e 4) (`sustos/<voz>_grito1.mp3`...)
- [ ] 1 "socorro!" fugindo (nível 5) (`sustos/<voz>_socorro.mp3`). Hoje é um arquivo só pra todo mundo

São 16 arquivos. Dá pra começar já: ouça os 6 que existem (`sustos/susto1..6.mp3`) e separe quais são de homem e quais de mulher.

### Opcional, por voz

- [ ] Grito histérico ou riso nervoso no nível 4 (Insano, "PIROU!")
- [ ] Engasgo de dor antes de cair no infarto (o `infarto.mp3` com o coração continua o mesmo pra todos)
- [ ] Cochicho do medo passivo ("PSST!", "VOCE VIU?"), bem baixo
- [ ] Vômito ao pisar na comida da geleia ("BLERGH!"), hoje toca o regurgitar da geleia
- [ ] Esforço se debatendo, preso pelo ímã ("PRESO!")
- [ ] "Ai!" curto ao ficar atordoado (bater na parede, espadada)

### Gerais

- [ ] Murmúrio de festa ao fundo, em loop, que vai sumindo conforme a casa esvazia
- [ ] Campainha da onda nova no endless ("DING DONG!"): hoje toca o som de objetivo

## 4. Inimigos — sons complementares

Apito, sino, coro, bipes, carga e sucção estão na seção 1. Os seguintes eventos ainda usam arquivos provisórios.

- [ ] Policial, Prisão: corrente sendo jogada e travando no fantasma (`policial corrente.mp3`). Hoje é o `cavaleiro shing.mp3`, e a marca do ímã toca o POW da caveira e a quebra do diabrete
- [ ] Cientista, Capturar: fantasma engolido, "shlup" ou "plop" (`cientista captura.mp3`). Hoje é o `vush invocação.mp3` mais grave

## 5. Hub, cenário e interface — complementares

- [ ] Hub, botão Jogar: estouro grave do pentagrama, um "BWOOM" com ar (`hub jogar.mp3`). Hoje é o VUUSH da invocação. E os fantasmas aparecendo em volta, uma risadinha ou sussurro (`hub fantasmas.mp3`), hoje o BUU da invocação
- [ ] Hub, intro: o pentagrama se desenhando usa o `invocação ritual.mp3`, o Jogar se formando das faíscas usa o `vush invocação.mp3` e, formado, o `desbloquear carta.mp3`. Bom ter um som próprio do Jogar se juntando, um chiado de brasa ao contrário ou um "shhhhIN" sugando (`hub jogar surgindo.mp3`). Faltam as velas surgindo: um "fup" de chama acendendo, curto, uma por vela (`vela acendendo.mp3`), hoje mudas
- [ ] Hub, conversa com os fantasmas (`scripts/dialogo_hub.gd`): a carta entrando usa o `carta pegar.mp3` e passar a fala usa o `hover generico de ui.mp3`. Faltam as vozes: um bipe ou murmúrio curto por letra, um timbre por fantasma (`voz <fantasma>.mp3`), hoje as falas aparecem mudas
- [ ] Ímã: corrente puxando, corrente travando e corrente arrebentando (hoje usa VUUSH, BUU, a espada, o POW da caveira e a quebra do diabrete)
- [ ] Objeto quebrável reaparecendo: pequeno estalo sobrenatural, poeira ou material se recompondo (opcional, `objeto reaparecendo.mp3`).
- [ ] Levitação do vaso: manter o arquivo de loop existente para a levitação e procurar um estalo específico para a quebra do material, se necessário; o susto do vaso já tem áudio próprio.

## Implementação

Quando o efeito estiver disponível, importar o arquivo no Godot, cadastrar a chave em `scripts/som.gd`, ligar no ponto indicado e ajustar o volume em jogo. Os efeitos do mundo usam `GameManager.som.tocar`; os que precisam continuar durante a pausa usam `tocar_ui`. Para o zumbido, manter um player com loop enquanto o interruptor estiver pressionado e parar ao soltar ou pifar. Marcar o item como concluído quando o arquivo estiver ligado e testado.
