# Lista de SFX pra procurar

Os nomes de arquivo são só sugestão: com eles é só ligar no `scripts/som.gd`.

## Fantasmas

Quase todas as ações já têm som: 14 das 15 tocam algo (tabela `SONS` em `scripts/som.gd`). Se no jogo parece que não tem, é o volume: elas estão baixas de propósito, e morcego, cavaleiro, latido, arranhão e risada ficam entre -15 e -18 dB.

| Fantasma | Ação | Som hoje |
|---|---|---|
| Morcego | Bater asas | `morcego flap flap.mp3` |
| Cavaleiro | Susto de Espada | `cavaleiro shing.mp3` |
| Criança Medonha | Chorar | `criança buaaa.mp3` |
| Diabrete | Quebrar Objetos | `diabrete quebrando.mp3` (só na quebra) |
| Geleia | Comer e regorfar | `geleia nhac.mp3` + `geleia regurgitar.mp3` |
| Geleia | Lambidão | **nenhum** |
| Cão | Mastigar / Latido | `cao nhac nhac.mp3` / `cao latido.mp3` |
| Zumbi | Bafo / Arranhão | `zumbi bafo.mp3` / `zumbi scratch.mp3` |
| Caveira | Risada / Mordida / Cabeçada | `caveira ahhaha.mp3` / `caveira mordida.mp3` / `caveira pow.mp3` |
| Palhaço | Música / Balão | `musica palhaço.mp3` / `palhaço balao inflando.mp3` + `estourando.mp3` |

### Falta (a ação fica muda)

- [ ] Geleia, Lambidão: lambida molhada, "slurp" (`geleia lambida.mp3`)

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
- [ ] Sem sustos pra comprar: "não" grave, moeda faltando (`sem sustos.mp3`). Hoje é o `hover generico de ui.mp3` bem grave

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

- [ ] Ímã: corrente puxando, corrente travando e corrente arrebentando (hoje usa VUUSH, BUU, a espada, o POW da caveira e a quebra do diabrete)
- [ ] Interruptor: estalo de interruptor e zumbido elétrico de lâmpada (hoje são gerados no código, placeholder)
