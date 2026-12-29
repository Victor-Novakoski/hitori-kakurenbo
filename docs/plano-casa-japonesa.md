# Plano: o jogo na casa japonesa

De 29/12/2026. Contém spoilers. **Aprovado pelo victor em 29/12/2026**, com o trecho dos
cômodos que trocam terminando no banho, onde fica a banheira do ritual.
A casa aprovada e o estudo estão em [casa-japonesa.md](casa-japonesa.md).

## Onde parou (29/12/2026)
**Levas 1 a 4 prontas: os seis capítulos, os cinco finais, o diário e o menu funcionam na
casa japonesa.** O jogo ainda abre na antiga; `--house=new` abre na nova. Suíte: 66 ok em
cada casa (`tools/play/all.sh` e `tools/play/all.sh --house=new`). As fotos de todos os
capítulos foram olhadas. Está tudo na `feat/casa-japonesa`; nada foi para a `develop`.

**Falta o victor jogar**, sobretudo o cap. 3, antes da leva 5:
`godot --path . -- --house=new` (do começo) ou `-- --house=new --chapter=3`.
O que só jogando se sabe: o ritmo dela nas rodadas 2 e 3 (na casa nova ela anda no máximo a
1,5 m/s, `FASTEST` em `hunt.gd`), e se as oito portas cansam ou dão medo.
Confirmar também: "banheiro" ficou sendo o banho, com a banheira do ritual.

**Os cômodos que trocam de lugar (3.3 e 3.4)**
- `scripts/shuffled_rooms.gd` é só o mecanismo: recorta cópias dos cômodos da casa montada,
  a partir de `LOOSE` (em `tools/house_plan.gd`), e encosta uma na outra porta a porta.
  `scripts/rounds/lost_rooms.gd` é o que espera em cada um; a luz de cada porta está em
  `BRIGHTNESS`.
- `run.gd rooms --house=new` confere o sorteio, os cômodos fechados, a passagem de porta a
  porta com a largura de quem joga, e seis passagens inteiras. Com `--seed=N`, outro sorteio:
  foi assim que apareceu o boneco fora de vista no canto (1 em cada 20). Mexeu no trecho,
  rode umas 30 sementes.
- O rolo do tokonoma muda de 待 (esperar) para 居 (estar aqui). O boneco do 6º cômodo só
  aparece para quem não trocou de lugar com ela.

**O que as fotos e os testes ensinaram**
- Peça posta em tempo de jogo some quando um capítulo "apaga a noite": a casa nova também é
  posta assim, e já sumiu inteira duas vezes (caps. 4 e 5).
- No ofurô o boneco vai 16 cm mais para o fundo, senão a cabeça entra na borda.
- Cômodo menor: as câmeras paradas do final da troca atravessavam a parede.
- Quem joga só alcança um ponto do próprio cômodo, ou de outro sem parede no meio
  (`Game._is_behind_wall`).

**Para a leva 5**
- 5.1: `main_menu.gd` repete um pedaço de `Game._use_new_house()`; os dois saem juntos. Com a
  antiga saem os `is_new_house()`, `_japanese` e `rooms.is_empty()`, os `PATH` e `DOORWAYS`
  antigos, e `RING` em `changing_house.gd` e no teste do cap. 3.
- 5.4: medir com as cenas dos capítulos. Sem elas, o pior quadro a 1080 linhas deu 8,1 ms
  (sala de receber, com lanterna).
- Escuro demais no cap. 5, se incomodar ao jogar: "só os meus" e as mãos no rosto.
- A neve e a chuva do cap. 5 não aparecem nas fotos, nem na casa antiga: ver jogando.

## Ponto de partida, medido em 29/12/2026
- Suíte atual: 57 ok, nenhuma falha, 35 segundos.
- Casa aprovada: os 19 caminhos passam. Com 1080 linhas e as lâmpadas acesas, o pior
  quadro deu 9,0 ms (sala da família); escuro, 5,5 ms. Falta medir com o jogo dentro.
- Cerca de 270 posições da casa escritas à mão em `scripts/` e 120 em `tools/`. As demais
  são relativas à mesa de costura, à mão ou ao boneco, e não mudam.

## A ideia que evita quebrar tudo
1. **Lugares com nome, primeiro na casa antiga.** Os scripts passam a pedir
   `game.house.at("banheira", desvio)`, e não um `Vector3`. O desvio é medido a partir do
   móvel e gira com ele: se o móvel muda de parede, a cena inteira vai junto.
   Nada muda para quem joga, e a suíte prova isso.
2. **As duas casas lado a lado.** A nova tem os mesmos nomes. `--house=new` joga nela, e a
   antiga continua sendo a normal até todos os capítulos passarem. Assim todo commit fica
   verde e o jogo nunca para de abrir. A chave some no fim, junto com a casa antiga.

A planta sai de `scripts/trial/trial_house.gd` para `tools/house_plan.gd`, chamada por
`tools/build_scenes.gd`, que grava a cena pronta, como hoje. A casa não é montada ao abrir.

## Decisões (com a recomendação)

### 1. A casa que muda: os cômodos trocam de lugar (ideia do victor)
Você sai da cozinha e está na entrada. Volta pela mesma porta, e é o escritório. Sempre
termina no banho. Só acontece depois da primeira rodada, quando já se aprendeu a casa.
- **As portas aparecem fechadas**, e quem joga abre cada uma com [E]. O cômodo de trás é
  escolhido antes de a folha correr: o que se vê pela porta é onde se entra. Ninguém é
  teletransportado, e nada muda à vista.
- **Passou, a porta se fecha** quando você não está olhando. Abrir de novo dá em outro cômodo.
- **Oito portas.** Cada uma conta, inclusive voltar; a oitava é o banho. Não há beco nem
  jeito de ficar preso. Quem para ouve batidas atrás de uma porta.
- **Cresce a cada porta**, com o que já existe nas mesmas vezes: passos atrás (2), pegadas
  molhadas (3), o seu nome no papel (4), arroz e "eu não me chamo..." (5), o boneco parado
  (6). Desde a 3ª, menos luz e os cantos dos tatames juntos; na 7ª, nenhum som.
- **Pegadas molhadas no lugar dos sapatos** (ideia do victor, 29/12/2026): pés pequenos e
  descalços, que atravessam o cômodo e passam por baixo da porta fechada. Voltam mais
  frescas na 7ª, e no banho acabam na borda da banheira. Usar `wet_foot_left` e `_right`,
  que já existem. Nada explica: quem joga liga uma coisa à outra só no fim.
- **No banho**, a banheira cheia, como no começo. A luz falha, e a casa volta ao normal com
  você ainda no banho.

**A confirmar com o victor:** "banheiro" é o banho, com a banheira do ritual, e não um dos
dois sanitários? Recomendo o banho: é onde a história começou.

Por dentro: entram nove cômodos (cozinha, família, entrada, escritório, pais, costura,
altar, crianças e visitas). A mesma planta gera a casa e cada cômodo avulso, com as quatro
paredes dele; na casa montada, a parede é dividida por dois. Só existem à vista o cômodo
atual e o que a porta aberta mostra. Móveis e objetos copiam o estado da casa (futon
dobrado, itens já pegos). Esconderijos e pontos ficam desligados no trecho, como hoje; o
som do piso segue o cômodo.

### 2. Esconderijos: os nomes internos ficam, os lugares mudam
| Nome guardado | Na casa nova | Texto |
|---|---|---|
| `KidsWardrobe` | Armário embutido do quarto das crianças | igual |
| `GuestWardrobe` | Armário embutido da sala da família | "no armário da sala" |
| `ParentsWardrobe` | Guarda-roupa que já está no quarto dos pais | igual |
| `StoreWardrobe` | Armário que já está no depósito | igual |
| `LaundryWardrobe` | Quartinho da roupa, atrás de um varal menor | igual |
| `TubSpot` | Banheira | igual |

- O armário do escritório fica fechado. Ele não serve para os pais: do lado deles o vão
  tem 0,91 m, e o esconderijo precisa de 1,18 m.
- **Espiar pela fresta:** os embutidos ganham porta de correr de madeira com ripas, nas
  medidas das atuais. Ver o vulto cruzar as ripas foi o que funcionou; uma porta só
  entreaberta mostraria ela por um instante. Antes de seguir, mando uma foto de dentro.
- Mudam dois textos: o da tabela e a dica do cap. 5 "falta o quarto das visitas".

### 3. Banheira: modelo novo, do tamanho certo
Um ofurô de 1,25 × 0,95 m por fora, no lugar do atual encolhido. A borda sobe para 50 cm
e a água sobe junto, para o rosto continuar à vista. O teste confere `Doll.is_seen()` de
onde o jogador para, e olho a foto. A mão do final principal usa a borda como lugar com nome.

### 4. Capítulo 5: o que vira "quina"
Os meses passam a cada quina do quadrado, que deixa de existir. Passam a contar quando ela
**muda de parte da casa**: frente, fundos, banho, salas do sul, varanda.

### 5. Salvamentos
Guardam só escolhas, nomes e hora, nunca posições. Com os nomes mantidos, abrem sem
conversão. Entra um teste com um salvamento de antes da mudança.

## Levas
Uma por sessão. Cada parte é um commit. Teste de todas: `tools/play/all.sh`, mais o indicado
(`run.gd` é `godot --headless --path . --fixed-fps 60 --script tools/play/run.gd --`).

**Leva 1. Lugares com nome (casa antiga, nada muda na tela)**
| Parte | Arquivos | Teste |
|---|---|---|
| 1.1 Marcadores, `at()`, cômodo, piso e caminho entre cômodos | `tools/build_scenes.gd`, `scripts/changing_house.gd`, novo `tools/play/places.gd` | `run.gd places` |
| 1.2 Núcleo, diário e caps. 1 a 3 | `game.gd`, `diary.gd`, `chapters/c1` a `c3`, `rounds/`, `sound/ambience.gd`, `sound/steps.gd` | `run.gd core diary c1_return c2_your_turn c3_its_turn` |
| 1.3 Cap. 4 e 2007 | `chapters/c4_*.gd`, `night_2007/` | `run.gd c4_who_writes` |
| 1.4 Cap. 5 | `chapters/c5_doll_eyes.gd`, `doll_eyes/house_then.gd` | `run.gd c5_doll_eyes` |
| 1.5 Cap. 6 e finais | `chapters/c6_ending.gd`, `endings/` | `run.gd c6_ending` |

Depois da 1.1, as outras quatro andam em paralelo: não dividem arquivos.

**Leva 2. A casa nova existe no jogo (`--house=new`)**
| Parte | Arquivos | Teste |
|---|---|---|
| 2.1 Planta em cômodos, móveis, luzes, lugares e folha em toda porta | `tools/house_plan.gd`, `tools/build_scenes.gd`, `scenes/`, `game.gd` | `run.gd places --house=new` |
| 2.2 Porta de ripas, ofurô, varal menor | novo `tools/blender/house.py` | fotos |
| 2.3 Esconderijos: entrar, espiar, vê-la passar | `tools/house_plan.gd`, `rounds/round.gd` | `run.gd places --house=new` e fotos de dentro |
| 2.4 Ela anda por portas e cômodos; o robô também | `rounds/hunt.gd`, `rounds/search.gd`, `tools/play/bot.gd` | `run.gd places --house=new` e `tools/trial_walk.gd -- --house=new` |
| 2.5 Vidro que abre para o jardim, beiral, frente e rua | `tools/house_plan.gd`, `endings/outside.gd`, `night_2007/past.gd` | fotos do jardim e da rua |

**Leva 3. Capítulos 1 a 3 na casa nova**
| Parte | Arquivos | Teste (todos com `--house=new`) |
|---|---|---|
| 3.1 Caps. 1 e 2, costura e diário | `c1`, `c2`, `ritual/sewing.gd`, `diary.gd` | `run.gd c1_return c2_your_turn diary` |
| 3.2 Primeira rodada | `rounds/round_1.gd`, `rounds/round.gd` | `run.gd c3_its_turn --half=0` e `--half=1` |
| 3.3 Cômodos avulsos, portas que abrem e o sorteio | `tools/house_plan.gd`, novo `scripts/shuffled_rooms.gd`, novo `tools/play/rooms.gd` | `run.gd rooms`: 500 sequências, com idas e voltas; toda porta dá num cômodo e a oitava no banho |
| 3.4 O trecho no cap. 3, até a casa voltar | `scripts/changing_house.gd`, `c3_its_turn.gd`, `tools/photo.gd` | `run.gd c3_its_turn`, e fotos das 8 portas |
| 3.5 Rodadas 2 e 3 | `rounds/round_2.gd`, `round_3.gd`, `hunt.gd`, `search.gd` | o mesmo |

**Aqui o victor joga até o fim do cap. 3**, antes de o resto ser passado.

**Leva 4. Capítulos 4 a 6 na casa nova**
| Parte | Arquivos | Teste (todos com `--house=new`) |
|---|---|---|
| 4.1 Reflexo e 2007 | `c4_*.gd`, `night_2007/` | `run.gd c4_who_writes` |
| 4.2 Olhos do boneco | `c5_doll_eyes.gd`, `house_then.gd` | `run.gd c5_doll_eyes` |
| 4.3 Encerramento e cinco finais | `c6_ending.gd`, `endings/` | `run.gd c6_ending` |
| 4.4 Menu visto do jardim novo | `menu/main_menu.gd`, `tools/build_scenes.gd` | `run.gd menu` |

**Leva 5. Troca e acabamento**
| Parte | Arquivos | Teste |
|---|---|---|
| 5.1 A nova vira a única; saem a antiga, `--house` e a cena de teste | `scenes/`, `scripts/trial/`, `tools/` | suíte inteira e salvamento antigo |
| 5.2 Modelos no lugar das caixas: armário de louça, sanitário, sapateira, prateleiras | `tools/blender/house.py` | fotos |
| 5.3 Acabamento das folhas estreitas; porta dos fundos na cozinha, fechada | `tools/house_plan.gd` | `run.gd places` e fotos |
| 5.4 Desempenho a 1920x1080 com o jogo dentro, em todos os cômodos | conforme a medição | `tools/photo.gd`, até 10 ms |
| 5.5 Partida inteira pelos cinco finais, fotos olhadas, `docs/` | `docs/`, `AGENTS.md` | `run.gd full` e suíte |

## Ideias de medo: quais entram
- **Entram:** tatames com os cantos juntos (3.4); o rolo do tokonoma, outro depois que a
  casa muda (3.4). **Se sobrar espaço:** os chinelos do sanitário virados para dentro (5.2).
- **Fica de fora:** a sombra pelas ripas acima das portas; ela já é vista de três formas.
- Itens **[S]** do estudo que o jogo vai usar são conferidos em fonte antes: a grade dos
  tatames de velório e a porta de correr com ripas.

## Riscos
- **Rodadas 2 e 3:** ela dava a volta pelo anel; agora passa por portas. É a parte mais
  delicada para o medo, e só jogando se sabe.
- **Cômodos que trocam:** é a parte nova maior. Se uma porta mostrar emenda ou parede
  trocada, o truque aparece; por isso só uma porta fica aberta por vez.
- **Lugar apertado:** na sala da família e no quarto das crianças, a mesa e o futon saem um
  pouco do lugar para ela passar diante do armário.
- **Vista de fora:** a casa aprovada só tem forro. O menu, a fuga de 2007 e o final de
  queimar mostram a casa por fora, e por isso o beiral entra na 2.5.
- **Perder-se continua:** nenhuma seta, nenhum mapa, nenhuma porta a mais aberta.
