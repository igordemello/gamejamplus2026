# Sons gerados no código (feitos por IA)

Estes sons não são arquivos: são ondas sintetizadas no próprio script pelo `gerar_som` (`scripts/interruptor.gd`), feitas por IA como placeholder. Todos podem ser trocados por um arquivo de verdade. A lista completa de sons a procurar continua no `LISTA_SFX.md`; aqui ficam só os gerados.

## Como trocar

1. Ponha o arquivo em `assets/sons/` e abra o editor do Godot uma vez (pra importar).
2. Acrescente uma linha na tabela `SONS` do `scripts/som.gd` (nome, arquivo, volume em dB e de onde começa).
3. No script do som, troque a linha que toca o gerado pela do arquivo:
   - nos inimigos: `tocar_gerado(som_xxx, volume)` vira `GameManager.som.tocar("nome")`;
   - no endless: `tocar(som_xxx, volume, tom)` vira `GameManager.som.tocar("nome")` (ou `tocar_ui`, se precisar tocar com o jogo pausado);
   - no interruptor e nas moedas o gerado é o `stream` de um player: troque o `stream` por `load("res://assets/sons/<arquivo>")`.
4. Apague a variável `som_xxx`, a linha do `gerar_som` e a função `onda_xxx` que sobrarem.

Alguns tocam com o tom mudado pelo código (coluna "Tom"): o arquivo novo continua recebendo isso, então escolha um som que aguente ficar mais agudo ou mais grave.

## Feitos nesta mudança (Infinitude)

| Nome no código | O que é | Quando toca | Onde | Tom | Arquivo sugerido |
|---|---|---|---|---|---|
| `som_critico` | "Ka-ching": duas notas agudas em onda quadrada com um chiado curto, 0,5 s | Ganho de moedas que sai crítico (x5) | `scripts/endless.gd`, `festa_critico` | sorteado entre 0,95 e 1,08 | `endless critico.mp3`: caixa registradora brilhante |
| `som_marco` | Fanfarrinha curta, 0,9 s | O total de moedas passa de um marco (250, 1K, 2,5K, 10K...) | `scripts/endless.gd`, `conferir_marcos` | sobe 3% a cada marco | `endless marco.mp3`: fanfarra curta com moedas caindo |
| `som_combo` | Varrida subindo em onda quadrada, 0,4 s | O combo acaba com 5 ou mais e paga o bônus | `scripts/endless.gd`, `acabar_combo` | sobe 2% por combo | `endless combo.mp3`: varrida subindo com moedas |

## Que já existiam (feitos antes, também por IA)

| Nome no código | O que é | Quando toca | Onde | Tom | Arquivo sugerido |
|---|---|---|---|---|---|
| `som_ganhar` | Tilintar de moeda: duas notas subindo, 0,32 s | Cada moeda que chega no saldo (campanha e endless) | `scripts/ui_main.gd`, `chegou_moeda` | sobe com moedas em sequência; 0,7 na de morte | `moeda.mp3`: curto e baixo, toca muito |
| `som_gastar` | Duas notas descendo, 0,26 s | Moedas saindo do saldo (compra de carta ou habilidade) | `scripts/ui_main.gd`, `gastar_moedas` | 0,8 na de morte | `moeda gastar.mp3`: moedas saindo da bolsa |
| `som_clique` | Estalo seco de interruptor, 0,06 s | Interruptor: ligar (tom 1), soltar (0,8), pifar (0,45), clique no pifado (0,35) e voltar a funcionar (1,4) | `scripts/interruptor.gd` (nó `estalo`) | ver "Quando toca" | `interruptor.mp3`; o pifar e o clique no pifado podem ter arquivos próprios (`interruptor pifou.mp3`, `interruptor morto.mp3`) |
| `som_zumbido` | Zumbido elétrico de lâmpada, em loop | Enquanto o interruptor é segurado | `scripts/interruptor.gd` (nó `zumbido`) | sobe até 1,5 com a carga | `lampada zumbido.mp3`: em loop |
| `som_apito` | Apito de juiz trinado, "PIIII", 0,8 s | Policial se preparando pra Prisão | `scripts/policial.gd`, `preparar` (`onda_apito`) | 1 | `policial apito.mp3` |
| `som_sino` | Sino de igreja, "DONG", 2,2 s | Padre chegando (tom 1) e no "AMÉM!" da Reza (tom 2, mais agudo) | `scripts/padre.gd`, `som_de_chegada` e `usar` (`onda_sino`) | 1 e 2 | `padre sino.mp3` |
| `som_coro` | Acorde de coro "aaah", 1,8 s | Padre se preparando pra Reza | `scripts/padre.gd`, `preparar` (`onda_coro`) | 1 | `padre coro.mp3`: uns 2 s, terminando no amém |
| `som_bips` | Bipes de aparelho, 0,5 s | Cientista chegando | `scripts/cientista.gd`, `som_de_chegada` (`onda_bips`) | 1 | `cientista bips.mp3` |
| `som_carga` | Zumbido subindo com estalos, 1 s | Cientista carregando o aparelho antes de Capturar | `scripts/cientista.gd`, `preparar` (`onda_carga`) | 1 | `cientista carga.mp3` |
| `som_vwoom` | "VWOOOMM" descendo, de aspirador sugando, 1,3 s | Cientista sugando o fantasma | `scripts/cientista.gd`, `usar` (`onda_vwoom`) | 1 | `cientista vwoom.mp3` |

## Não é gerado (fica de fora desta lista)

O teleporte da caveira toca o `vush invocação.mp3`, um arquivo que já existia (emprestado do Mover). Esse e os outros emprestados estão no `LISTA_SFX.md`.
