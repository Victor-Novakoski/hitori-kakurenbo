# Jogo de terror (nome provisório)

Terror psicológico curto em primeira pessoa, feito em Godot 4.8, baseado na
lenda japonesa Hitori Kakurenbo. Por enquanto existe um trecho de cerca de 10
minutos da história.

## Rodar

    godot --path .

WASD anda, mouse olha, E interage, F liga a luz do celular, Esc duas vezes sai. Melhor com fone.

O jogo guarda o nome digitado e algumas escolhas em `user://memory.json`, só no
seu computador. Apague o arquivo para começar do zero.

Cada capítulo é salvo quando começa. Para continuar da última partida:

    godot --path . -- --continue

## Abrir no editor

    godot -e --path .

## Docs

- [Pesquisa sobre terror](docs/pesquisa-terror.md)
- [A lenda](docs/lenda-hitori-kakurenbo.md)
- [História e finais, com spoilers](docs/historia.md)
