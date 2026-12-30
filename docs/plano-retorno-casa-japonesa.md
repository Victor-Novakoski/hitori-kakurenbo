# Retorno da casa japonesa e o que fazer

De 29/12/2026, depois de o victor jogar até o fim. Contém spoilers. As três
partes estão feitas. Regras que continuam valendo: ela nunca mente e nunca pede para terminar o ritual
([historia.md](historia.md)).

| O que ele viu | Causa | Situação |
|---|---|---|
| Preso na fresta do armário, na procura | Olhou o armário certo antes de a procura começar | Corrigido, com teste |
| Ela fala dos sapatos dos pais, e só há os dela | Na casa nova, os dois pares ficaram dentro do degrau | Corrigido, com teste |
| Nada explica estar ali às 3 da manhã, nem fazer o ritual | Só uma frase: "Amanhã ela é de outra pessoa." | Feito, falta ele jogar |
| Por que ela escreveu em japonês? | 私の勝ち aparece uma vez só, sem ter sido mostrada antes | Feito: agora é "eu venci" |
| Mão e unha estranhas | Unhas claras demais e saltadas, dedos em gomos | Refeitas; o victor viu as fotos e aprovou |
| Casas da rua pouco realistas | Paredes lisas, janelas coladas, nada em volta | Refeitas; o victor viu as fotos e aprovou |
| Passos ainda não agradam | Eram sintetizados por código | Trocados por gravações que ele escolheu; falta ouvir no jogo |

## Parte 1. O motivo (feita)
Ver "O motivo de estar ali" em [historia.md](historia.md). Mudou da proposta: em vez de dormir
na casa, você chegava às 3h por causa da mensagem. O victor estranhou (dormindo, e na entrada, com
a porta destrancada), e valeu a proposta: você acorda no quarto, com a porta já trancada.

## Parte 2. Mãos e rua (feita em 29/12/2026)
- Mãos e unhas de quem joga e dela, refeitas com medida real e unha encaixada no dedo:
  `tools/blender/people.py` (`hand`), `ritual.py` (`Digit`, `nails`), `endings.py`. Fotos de perto
  do armário (cap. 5) e da borda da banheira (cap. 6).
- Casas da rua: esquadria funda, beiral, calha, varal, ar-condicionado, medidor, manchas,
  plantas, carro ou bicicleta. `scripts/endings/outside.gd` e `tools/blender/street.py`. Até 10 ms.

## Parte 3. Passos e sons
- Trocar os passos sintetizados por gravações de licença CC0, com origem e licença anotadas:
  meia no tatame, na madeira, no azulejo e na terra; e os dela, descalços e molhados. Outros
  sons que incomodarem seguem o mesmo caminho. `scripts/sound/steps.gd`, `assets/`.
- Só o ouvido do victor aprova: mandar amostras antes de trocar tudo.
- Feito em 29/12/2026, com a escolha dele: `assets/steps/`, fontes em `assets/steps/origem.md`. Não
  achamos passo descalço em tatame nem meia em azulejo: o dela no tatame é carpete com molhado, e o
  de quem joga no azulejo é chinelo.

## Parte 4. Esconderijo e sustos (pedido em 29/12/2026; feito em 30/12, falta ele jogar)
- **Só armários para se esconder.** Decidido pelo victor: não faz sentido se esconder na banheira,
  que é onde ela está. `TubSpot` saiu; o nome fica em `game.gd` só para partidas salvas de antes.
  A banheira do ritual, do labirinto e dos finais fica. Na rodada 3, sempre sobram 2 armários.
- **Faltou susto.** Ele jogou e só sentiu a agonia dos passos e de não a ver. A ideia dele: ela
  aparecer no canto, como vulto, ou simplesmente estar lá.
- **Por que ele não viu os vultos:** em 80 partidas do robô, 44% dos 305 vultos não entraram na
  tela ou duraram menos de 0,3 s, muitos no escuro, e contavam mesmo sem ninguém ver.
- **Feito em 30/12/2026, falta ele jogar** (`hunt.gd`, `round.gd`):
  - Ela já está lá: uma vez por partida, parada na luz para quem sai do armário depois de uma visita.
    A TV se cala; some quando se desvia o olhar. Sem lugar à frente, fica de lado.
  - Vulto: um por rodada, de 0,6 a 0,95 s na luz da lanterna, e um passo depois. Só conta se foi visto.
  - Nunca as duas em menos de 10 s, nem a primeira logo antes do susto do armário.
- **O looping parecia castigo:** começava no instante em que ele saía do armário na rodada 1. Agora
  ele pensa "Ela não me achou.", e os cômodos só trocam depois de 7 s e a 3 m do armário (ou 20 s).
- **Avisos:** nas rodadas 2 e 3, com ela a caminho, o primeiro [E] só avisa. Sem água, ele fica
  sabendo que ser achado troca os papéis.
- **Armário da mamãe:** ela ficava presa no canto sem porta, e a TV pulsava o tempo todo, até antes do
  susto do armário. Agora volta por onde veio.
- **Capítulo 5 sem direção (30/12):** no fim, "achar quem está respirando" não dizia nada na tela, e
  a respiração se ouve na casa toda. Agora há objetivo, e depois de 20 s ele diz o armário. Quem já
  está no cômodo para onde a casa chama (costura, quarto, altar) não precisa mais sair e voltar.
- **A fazer:** na rodada 3, em 6 de 80 partidas de teste o vulto ficou menos de 0,45 s à vista
  (quem joga vira na hora em que ele cruza). O ramo `r3_escondido` falha nessas; nada trava.
- **A fazer:** a vista da sala com a lanterna acesa passa de 10 ms (10,5 a 10,7 sem ela; 11,5 com ela).
