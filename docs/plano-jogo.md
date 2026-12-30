# Plano do jogo completo

De 28/12/2026. Contém spoilers. Leia junto [historia.md](historia.md): as regras de
lá (ela nunca mente, sem vozes, o boneco nunca persegue, o susto esperado não vem,
nada de susto repetido igual) valem para tudo.

O victor pediu para só ser chamado com o jogo pronto. O que está marcado com
**[proposta]** foi decidido sem ele: precisa ser fácil de trocar, e a lista vai
para ele no fim.

## Meta
Jogar do começo a um dos cinco finais, entre 60 e 90 minutos, sem travar, a
1920x1080 em até 10 ms por quadro na Radeon 780M. Melhor 60 minutos densos do que
90 com enrolação: nenhum trecho existe só para durar.

## Capítulos
Relógio da história: a noite vai das 3h às 5h. Anda por acontecimentos e pelo
tempo nas rodadas; pausar não prejudica.

**1. A volta (~10).** O que já existe até a primeira conversa, com mais casa para
olhar. O diário dela está no quarto das crianças, com páginas arrancadas.

**2. A sua vez (~15).** Costura feita com as mãos: segurar para encher de arroz,
abrir o lenço e escolher a unha, puxar a linha ponto por ponto (o último ponto se
dá sozinho), dar o nome. Depois banheira, TV, contagem, facadas e segunda conversa,
como já é.

**3. A vez dele (~25).** Três rodadas, cada uma com uma regra nova:
- *Primeira:* a que existe (três desfechos, ou a troca de papéis) e a casa que muda.
- *Segunda:* a TV vira radar (o chiado muda conforme ele chega) e aparece o copo de
  água salgada: poucos goles; com ela na boca, ele passa direto por você; soltar
  cedo gasta. Usar o sal contra ele o afasta, e isso fica guardado.
- *Terceira:* o radar indica segurança e ele já está ao seu lado (susto grande 1,
  uma vez só na partida). Quem trocou de papel procura por ela em vez de se
  esconder, com a mesma tensão e sem perseguição.
- Entre as rodadas, respiro na sala da TV e uma página do diário ou desenho achado
  na casa. São seis no total e contam o que houve com ela, fora de ordem.

**4. Quem está escrevendo (~15).** Última conversa e reflexo, que deixam de ser o
fim. Do reflexo se passa para **a noite de 2007**, jogada: você criança, a irmã do
seu lado, sem rosto à mostra. O jogador repete com as próprias mãos o que fez:
pega a unha dela no lenço, sem contar, costura, conta, se esconde, ouve as três
batidas, tem medo e sai pela porta da frente. Não há como ficar. A porta fecha.

**5. Os olhos do boneco (~10).** Você é ela: câmera baixa, braços do boneco na tela,
passos leves. Procura em cada esconderijo e não há ninguém. A cada quina passam
meses: a mãe recolhe os sapatos, a costura para, a foto não vai para o altar, a
casa esvazia. No fim há alguém no armário: é você, adulto, visto pelas ripas. Quem
assusta é o jogador.

**6. O encerramento (~10).** Volta a você. O tópico diz só "ainda estou
brincando". O jogador decide o que fazer, sem menu de finais: pela banheira, pelo
sal, pela costura, pela porta e pelo relógio.

## Finais
| Final | Como se chega |
|---|---|
| Eu venci (principal) | Sal na boca, jogar o copo e escrever "eu venci" três vezes; na terceira, a frase se escreve na letra dela, e ela diz "eu achei você." (susto grande 3: a mão segura seu pulso) |
| Queimar | Depois de vencer, voltar e queimar o boneco na lanterna do jardim |
| Trocar de lugar | Saber da unha (cap. 4) e pôr a sua no lugar da dela |
| Passou das 2 horas | O relógio chega às 5h sem encerrar |
| Não brincar (secreto) | Achar as seis páginas, nunca ter usado o sal nela, desfazer a costura ponto por ponto, tirar a unha e escrever o nome dela |

Depois do primeiro final, o menu deixa recomeçar do capítulo 6 e mostra "Finais": os já
vistos e uma pista para cada um que falta.
**[proposta]** Ela se chama Akari. O nome nunca é dito: só dá para montar com as
páginas do diário. O nome de quem joga é o digitado.
Título: *Hitori Kakurenbo* (o provisório era *Mou ii kai?*).

## Arquitetura
- `scripts/game.gd` e `scenes/game.tscn`: o núcleo. Jogador, casa, boneco, terminal,
  luz (`Mood`), textos, pontos de interação, esconderijos, relógio, `flags` e
  salvamento. Capítulo nenhum mexe nele durante uma leva; pedido de mudança vai
  para a sessão que coordena.
- `scripts/chapters/chapter.gd`: classe base `Chapter`, com `game`, `play()` (termina
  com `await` quando o capítulo acaba) e `fake_flags()` (o que supor quando se começa
  direto nele). Um arquivo por capítulo, em ordem numa lista em `game.gd`.
- Começar em qualquer capítulo: `godot --path . -- --chapter=3`, com escolhas por
  `--flag=swapped:true`. Usa memória de teste, nunca a do jogador.
- Objeto que só um capítulo usa nasce no código dele ou em cena própria, não em
  `tools/build_scenes.gd`. Modelo novo vai em arquivo próprio em `tools/blender/`
  (importando `Kit` de `furniture.py`).
- Salvamento em `user://`: começo de cada capítulo, com as `flags`.
- Som gerado por código, um arquivo por tema em `scripts/sound/`, ou de licença livre
  anotada. Nada pago.
- Testes: `tools/play/bot.gd` tem o que é comum (andar, mirar, conversar, fotografar);
  cada capítulo tem `tools/play/<capítulo>.gd`, que o joga até o fim sem janela, em
  segundos, cobrindo cada ramo. Memória sempre em arquivo temporário.

## Como escrever um capítulo
Um capítulo é uma história contada de cima para baixo em `play()`, com `await`. Os
serviços estão em `scripts/game.gd`, comentados: o que não começa com `_` é público.

```gdscript
extends Chapter
## 5. Os olhos do boneco.

func play() -> void:
	game.advance_clock_to(90.0)
	game.step = "ela_procura"                 # etiqueta para os testes
	game.set_notes("- procurar")
	await game.wait_for_spot("armario", Vector3(5, 1, -3), "Abrir")
	await game.blackout(0.3)
	game.set_mood(Game.Mood.DARK)             # todo apagão devolve a luz
	await run_part("res://scripts/chapters/c5_mother.gd")  # parte em outro arquivo

func fake_flags() -> Dictionary:              # só o que o capítulo 4 decidiria
	return {"hideouts": ["KidsWardrobeSpot"]}

func settle() -> void:                        # a casa como este capítulo a deixa
	game.set_mood(Game.Mood.RITUAL)
```

- **Fim:** o capítulo acaba quando `play()` termina. Esperas, sinais e pontos que ele
  deixou acabam junto; o que mudou na casa, na luz e no som fica para o seguinte.
- **`settle()`** repete em um instante, sem `await`, o que `play()` deixa mudado. Ao
  abrir o capítulo N ou continuar nele, o núcleo soma as flags e chama o `settle()`
  de 1 a N-1. Mudou o fim de um capítulo, mude o `settle()` dele.
- **Escolhas** ficam em `game.flags`: `DEFAULT_FLAGS` lista e explica cada uma. Chave
  própria pode, com valor que caiba em JSON. Só o começo de cada capítulo é salvo.
- **Esperas:** `game.wait()`, `game.next_frame()` e `terminal.pause()`, que param na
  pausa. Nunca `create_timer()` direto.
- **Relógio:** `advance_clock_to()` no começo do capítulo e `run_clock()` nas rodadas.
  Às 5h sai `clock_ran_out`.
- **Teste:** em `tools/play/<capítulo>.gd`, `BRANCHES` diz os ramos (com `flags` de
  partida) e `play()` joga com `use()`, `route()`, `talk()` e `check()`.

Encaixes já chamados pelo jogo, cada um terminado só no próprio arquivo:

| Arquivo | Quem chama | O que entrega |
|---|---|---|
| `scripts/ritual/sewing.gd` | cap. 2, na mesa com os três itens | flags `used_own_nail` e `doll_name` |
| `scripts/rounds/round_2.gd`, `round_3.gd` | cap. 3 (`--flag=round:2`) | jogador livre e caminho até o computador |
| `scripts/diary.gd` | núcleo (`prepare`, todo capítulo) e cap. 3 (`rest`, entre rodadas) | flag `pages` |
| `scripts/chapters/c4_night_2007.gd` | cap. 4, na tela preta depois do reflexo | tela preta no fim |

**[proposta]** Decidido na fundação:
- Hora em que cada capítulo começa: 3h, 3h10, 3h30, 4h15, 4h30 e 4h40. Nas rodadas,
  um minuto jogado é um minuto da história. A hora aparece no canto do fórum.
- Abrir o jogo começa sempre do capítulo 1, como hoje, para ela perguntar "por que
  você saiu?". Continuar é pedido (`--continue`; depois, o menu, com `Game.start`).
- O começo de cada capítulo jogado fica guardado em `memory.json`, e o do 6 continua
  lá depois do fim: é por ele que o menu recomeça o encerramento.
- A casa que muda vem logo depois da primeira rodada, e o respiro e a segunda rodada
  recebem a casa ainda mudada, com as portas abertas.

**[proposta]** Decidido nas levas, para o victor rever jogando:
- *Costura:* o lenço tem barra vermelha; cortar a própria unha nunca mostra sangue.
- *Rodadas:* [Q] segura a água, 3 goles. Achado com água custa o copo; sem água, os
  papéis trocam. Cuspir o sal nela fica guardado para o final. Quem trocou de papel
  não vê o susto grande 1: encontra ela pela fresta.
- *2007:* ela lembra do oito quando você esquece. Você dá três facadas no boneco e a
  criança dá mais oito. A página dizia uma. O papai estava vivo.
- *Diário:* cinco folhas trazem uma letra do nome e, em flores, a posição dela. A folha
  do lenço é um segredo que você prometeu guardar. Ler pausa o jogo.
- *Finais:* o encerramento começa às 4h40 e deixa uns 12 minutos com a casa livre. A
  primeira vez na porta só avisa; a segunda decide. Quem não achou as folhas ainda as
  acha ali. Ter cuspido o sal nela fecha o final secreto. Ela conta até nove, e o dez
  vem na porta. O nome certo só é conferido por código, nunca mostrado.
- *Sons:* a casa tem vento, relógio e geladeira, e a madrugada de abril (primavera) tem
  paquinha, tordo-dourado, coruja e um trem longe. Tudo se cala antes da tensão; depois
  do capítulo 3 não volta. Os sapos ficam só para 2007. O passo muda com o chão.
- *Menu:* o título fica em `MainMenu.TITLE`. O nome do projeto não muda, porque ele
  define a pasta da memória salva.

## Onde parou (28/12/2026)
**Mais novo:** a casa japonesa, em "Onde parou" de
[plano-casa-japonesa.md](plano-casa-japonesa.md). O que segue é de antes dela.

**O jogo está completo e junto em `feat/casa-e-escolhas`**, só em git local; a `develop`
continua em `f60d86b`. O victor jogou duas vezes, e o que ele apontou foi corrigido em
`fix/primeira-partida-final` (ver "Segunda partida" em `docs/historia.md`). Falta ele
jogar de novo. Só com o ok dele a branch vai para a `develop`.

**Conferido por máquina:** a partida inteira pelos cinco finais, com o robô achando as
seis folhas sozinho; a suíte (`tools/play/all.sh`) com 57 ok; 67 sons sem defeito em
`tools/sound_report.gd`; por foto, a costura, o corte da unha, o braço no corredor e os
textos da procura. O tempo de quadro (até 7,9 ms a 1920x1080 na Radeon 780M) é de antes
destas correções.

**Só uma pessoa responde:** se dá medo, se os sons refeitos agradam (linha, agulha, passo na
terra, copo) e quanto dura cada capítulo (só há tempo de robô).

**Fica para depois:** o executável de Linux, que precisa dos modelos de exportação 4.8
do Godot; `feat/tres-bonecas`, sem uso decidido; a qualidade gráfica média e baixa, que
não foram medidas.

## Ordem do trabalho
Cada parte numa sessão com worktree próprio, a partir de `feat/casa-e-escolhas`.
A sessão que coordena confere, junta ali e só então abre a leva seguinte. Nada vai
para a `develop` sem o ok do victor; nada de push.

1. **Fundação** (sozinha): núcleo, capítulos, salvamento, testes, sem mudar o que se
   joga hoje.
2. **Leva 1** (em paralelo): costura com as mãos; rodadas 2 e 3, com radar e sal; a
   noite de 2007; diário, páginas e desenhos.
3. **Leva 2** (em paralelo): os olhos do boneco; encerramento e finais; som; menu,
   opções e pausa.
4. **Junção**: partida inteira pelos cinco finais, ritmo, desempenho.
5. **Revisão final**: jogar tudo olhando as fotos, corrigir e exportar para Linux em
   `build/` (fora do git).

O que nenhum teste daqui prova é se dá medo. Isso só se sabe com alguém que nunca
jogou.
