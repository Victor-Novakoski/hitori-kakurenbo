Siga também `~/projects/AGENTS.md`.

# Jogo de terror (Godot 4.8, GDScript)

- Cenas em `scenes/`, scripts em `scripts/`, imagens e sons em `assets/`.
- Conferir sem abrir janela:
  `godot --headless --path . --import` e `godot --headless --path . --quit-after 5`.
- Cenas geradas por `tools/build_scenes.gd` (sobrescreve `scenes/*.tscn`).
- Boneco: `blender --background --factory-startup --python tools/blender/doll.py`
  gera `assets/doll/doll.glb` (feito por código, sem material de terceiros);
  depois rode o `--import`. Com `-- <pasta>` no fim, tira fotos.
- Móveis: igual, com `tools/blender/furniture.py`, que gera `assets/furniture/`.
  O resto da casa (lavanderia, cozinha, jardim, sapatos) sai de
  `tools/blender/props.py`, na mesma pasta e com as mesmas regras.
  `scripts/furniture_import.gd` põe os materiais da casa; móvel novo precisa dele
  em `import_script/path` no `.glb.import`. O Godot não nota mudança só no
  `.import` nem nesse script: apague `.godot/imported/<móvel>.glb-*` e importe.
- Fotos dos cômodos e tempo de quadro: `tools/photo.gd` (uso no topo).
- Teste da história inteira: `tools/play_story.gd` (uso no topo do arquivo). Com
  janela e uma pasta, tira fotos: olhe as imagens, o teste não enxerga.
- Todo apagão usa `_blackout()` e devolve a luz com `_set_mood()`.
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
