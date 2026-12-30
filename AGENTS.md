Siga também `~/projects/AGENTS.md`.

# Jogo de terror (Godot 4.8, GDScript)

- Cenas em `scenes/`, scripts em `scripts/`, imagens e sons em `assets/`.
- Conferir sem abrir janela:
  `godot --headless --path . --import` e `godot --headless --path . --quit-after 5`.
- Cenas geradas por `tools/build_scenes.gd` (sobrescreve `scenes/*.tscn`).
- Posição na casa se pede pelo nome: `game.house.at("tub", desvio)` e `facing("tub", giro)`.
  Os nomes ficam em `PLACES`, em `tools/house_plan.gd`. Nunca escreva a coordenada no script.
- A planta da casa é `tools/house_plan.gd`, chamada por `build_scenes.gd`, e os modelos só
  dela, `tools/blender/house.py`. Ver "Onde parou" em `docs/plano-casa-japonesa.md`.
- Boneco: `blender --background --factory-startup --python tools/blender/doll.py`
  gera `assets/doll/doll.glb` (feito por código, sem material de terceiros);
  depois rode o `--import`. Com `-- <pasta>` no fim, tira fotos.
- Móveis: igual, com `tools/blender/furniture.py`, que gera `assets/furniture/`.
  O resto da casa (lavanderia, cozinha, jardim, sapatos) sai de
  `tools/blender/props.py`, na mesma pasta e com as mesmas regras.
  A base da casa, as plantas e os vizinhos por cima do muro saem de `yard.py`; o chão de
  fora é `shaders/ground.gdshader`, que repete o contorno da casa.
  O que se põe no chão pede a altura a `game.house.ground_under(ponto)`: o jardim é mais baixo.
  O que é de um capítulo só tem script próprio ali (`ritual.py`, `rounds.py`,
  `night_2007.py`, `diary.py`, `endings.py`). A rua sai de `street.py`. As pessoas (a irmã
  e quem joga) saem de `people.py`. Mãos: `Digit`, `skin` e `nails`, em `ritual.py`; a pele
  usa `shaders/skin.gdshader`, que não é StandardMaterial3D.
  `scripts/furniture_import.gd` põe os materiais da casa; móvel novo precisa dele
  em `import_script/path` no `.glb.import`. O Godot não nota mudança só no
  `.import` nem nesse script: apague `.godot/imported/<móvel>.glb-*` e importe.
- Fotos dos cômodos e tempo de quadro: `tools/photo.gd` (uso no topo).
- Núcleo em `scripts/game.gd` (`scenes/game.tscn`), um arquivo por capítulo em
  `scripts/chapters/`. Antes de mexer num capítulo, leia "Como escrever um
  capítulo" em `docs/plano-jogo.md`.
- Começar num capítulo: `godot --path . -- --chapter=3 --flag=swapped:true`
  (memória de teste). Sem isso, abre o menu (`scripts/menu/`). Continuar do que foi salvo: `-- --continue`.
- Testes: `godot --headless --path . --fixed-fps 60 --script tools/play/run.gd`
  joga tudo (`tools/play/all.sh` faz o mesmo em paralelo); `-- c3_its_turn:achado` joga só um ramo. `--seed=N`
  sorteia outra partida, para caçar falha rara. Com janela e
  `--shots=<pasta>`, tira fotos: olhe as imagens, o teste não enxerga.
  Com janela, `--fixed-fps 60` também acelera as fotos.
  Tempo de quadro das cenas (até 10 ms): some `--measure`, um ramo e uma cópia por vez.
- Sons são gerados por código (`scripts/sfx.gd` e `scripts/sound/`), menos passos e risadas, que são
  gravações CC0 em `assets/steps/` e `assets/laughs/` (origem e licença em `origem.md`, ali). Som novo entra no
  catálogo de `tools/sound_report.gd` e em `_warm()` de `scripts/sound/ambience.gd`; confira com
  `godot --headless --path . --script tools/sound_report.gd -- <pasta>`.
- Exportar: `mkdir -p build/linux && godot --headless --path . --export-release Linux`
  (precisa dos modelos de exportação do Godot instalados). Para Windows, `build/windows` e
  `--export-release Windows`. Uma exportação por vez: as duas usam o mesmo arquivo em `/tmp`.
- Todo apagão usa `blackout()` e devolve a luz com `set_mood()`. Espera é
  `game.wait()` ou `game.next_frame()`, que param na pausa.
- História, regras e o que cada teste ensinou: `docs/historia.md` (spoilers).
- O que falta, arquitetura e ordem do trabalho: `docs/plano-jogo.md` (spoilers).
- Assets só com licença livre; anote a origem e a licença de cada um.

## Git e PR
- Trabalhar a partir da `develop`; PR vai para a `develop`, nunca para a `main`.
- Conventional Commits, branch com o tipo (`feat/…`, `fix/…`, `docs/…`).
- Sem assinatura de IA em commits e PRs.

## Segurança e custo
- Segredo só em variável de ambiente, nunca no repositório.
- Repositório público: nada pessoal nem do trabalho.
- Nada pago.
