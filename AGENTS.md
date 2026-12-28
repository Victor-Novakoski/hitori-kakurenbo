Siga também `~/projects/AGENTS.md`.

# Jogo de terror (Godot 4.8, GDScript)

- Cenas em `scenes/`, scripts em `scripts/`, imagens e sons em `assets/`.
- Conferir sem abrir janela:
  `godot --headless --path . --import` e `godot --headless --path . --quit-after 5`.
- Assets só com licença livre; anote a origem e a licença de cada um.

## Git e PR
- Trabalhar a partir da `develop`; PR vai para a `develop`, nunca para a `main`.
- Conventional Commits, branch com o tipo (`feat/…`, `fix/…`, `docs/…`).
- Sem assinatura de IA em commits e PRs.

## Segurança e custo
- Segredo só em variável de ambiente, nunca no repositório.
- Repositório público: nada pessoal nem do trabalho.
- Nada pago.
