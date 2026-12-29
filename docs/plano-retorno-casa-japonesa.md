# Retorno da casa japonesa e o que fazer

De 29/12/2026, depois de o victor jogar até o fim. Contém spoilers. As propostas esperam o
ok dele. Regras que continuam valendo: ela nunca mente e nunca pede para terminar o ritual
([historia.md](historia.md)).

| O que ele viu | Causa | Situação |
|---|---|---|
| Preso na fresta do armário, na procura | Olhou o armário certo antes de a procura começar | Corrigido, com teste |
| Ela fala dos sapatos dos pais, e só há os dela | Na casa nova, os dois pares ficaram dentro do degrau | Corrigido, com teste |
| Nada explica estar ali às 3 da manhã, nem fazer o ritual | Só uma frase: "Amanhã ela é de outra pessoa." | Parte 1 |
| Por que ela escreveu em japonês? | 私の勝ち aparece uma vez só, sem ter sido mostrada antes | Parte 1 |
| Mão e unha estranhas | Unhas claras demais e saltadas, dedos em gomos | Parte 2 |
| Casas da rua pouco realistas | Paredes lisas, janelas coladas, nada em volta | Parte 2 |
| Passos ainda não agradam | Eram sintetizados por código | Trocados por gravações que ele escolheu; falta ouvir no jogo |

## Parte 1. O motivo (proposta)
Contado por objetos e poucas falas, nos primeiros minutos do capítulo 1.
- **Por que ali:** você veio esvaziar a casa e dorme nela a última noite. O contrato está na
  mesa: entrega das chaves às 9h. Depois disso, não há mais como voltar.
- **Por que às 3h:** o celular acorda você. "Nova resposta no tópico que você segue", um
  tópico parado desde 2007. A hora é 3h00, a mesma em que vocês começaram naquela noite.
- **Por que o ritual:** naquela noite ela sumiu e a brincadeira nunca foi encerrada. O jogo já
  mostra isso, mas só no capítulo 4. No começo basta: "Ela sumiu nesta casa, brincando disso."
  E, quando ela escreve "me encontra": "Se eu brincar de novo, ela tem que aparecer."
  O que você fez a ela continua guardado para o capítulo 4.
- **O japonês:** é a frase que encerra o ritual, "eu venci". A página que ensina o ritual passa
  a mostrá-la antes, com a tradução, e no fim quem joga a reconhece na letra dela.
- Arquivos: `scripts/chapters/c1_return.gd`, `c2_your_turn.gd`, `scripts/game.gd` (notas),
  `scripts/chapters/c4_night_2007.gd`, um modelo de contrato. Teste: `run.gd c1_return
  c2_your_turn c4_who_writes` e a suíte.

## Parte 2. Mãos e rua
- Mãos e unhas de quem joga e dela, refeitas com medida real e unha encaixada no dedo:
  `tools/blender/people.py` (`hand`), `ritual.py` (`nail_plate`), `endings.py`. Fotos de perto
  do armário (cap. 5) e da borda da banheira (cap. 6).
- Casas da rua: esquadria funda, beiral, calha, varal, ar-condicionado, medidor, manchas,
  plantas, carro ou bicicleta. `scripts/endings/outside.gd` e o modelo da rua. Até 10 ms.

## Parte 3. Passos e sons
- Trocar os passos sintetizados por gravações de licença CC0, com origem e licença anotadas:
  meia no tatame, na madeira, no azulejo e na terra; e os dela, descalços e molhados. Outros
  sons que incomodarem seguem o mesmo caminho. `scripts/sound/steps.gd`, `assets/`.
- Só o ouvido do victor aprova: mandar amostras antes de trocar tudo.
- Feito em 29/12/2026, com a escolha dele: `assets/steps/`, fontes em `assets/steps/origem.md`. Não
  achamos passo descalço em tatame nem meia em azulejo: o dela no tatame é carpete com molhado, e o
  de quem joga no azulejo é chinelo.
