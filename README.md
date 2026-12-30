# Hitori Kakurenbo

Terror psicológico em primeira pessoa, em português, baseado na lenda japonesa
do esconde-esconde que se brinca sozinho. Feito em Godot 4.8.

![A casa vista do jardim, de noite](docs/imagens/jardim.jpg)

A casa onde você cresceu foi vendida. Na última noite nela, às 2h58, chega uma
resposta num tópico de fórum parado desde 2007: "acorda".

São seis capítulos e cinco finais, feitos para durar entre 60 e 90 minutos.
Ninguém fala no jogo: a história vem do texto, do som e da própria casa.

| | |
|---|---|
| ![A sala com a TV, à luz do celular](docs/imagens/sala.jpg) | ![O boneco sendo costurado com linha vermelha](docs/imagens/costura.jpg) |

![Alguém visto pelas ripas de dentro do armário](docs/imagens/armario.jpg)

**Aviso:** tem sustos, sons repentinos e violência.

## Jogar

**Windows:** baixe o zip em
[Releases](https://github.com/Victor-Novakoski/hitori-kakurenbo/releases/latest),
extraia numa pasta e abra `Hitori Kakurenbo.exe`. O Windows pode mostrar um aviso,
porque o jogo não tem assinatura paga. Esta versão foi exportada no Linux e ainda
não foi testada num Windows de verdade: se algo falhar, abra uma
[issue](https://github.com/Victor-Novakoski/hitori-kakurenbo/issues).

**Pelo código**, com o [Godot 4.8](https://godotengine.org/) instalado:

```bash
godot --headless --path . --import
godot --path .
```

| Tecla | O que faz |
|---|---|
| WASD e mouse | Andar e olhar |
| E | Interagir |
| F | Luz do celular |
| Q | Segurar a água na boca, quando houver |
| Esc | Pausar |

Melhor de fone e no escuro. O jogo salva no começo de cada capítulo e guarda o nome
digitado e algumas escolhas só no seu computador.

## Como foi feito

Projeto de estudo, criado por Victor Novakoski com a ajuda do Claude, a IA da
Anthropic: ideias, decisões e testes jogando de um lado; código, modelos e pesquisa
com o auxílio da IA.

- Casa, móveis, boneco e pessoas são modelados por scripts em Python no Blender
  (`tools/blender/`).
- Quase todos os sons são gerados por código (`scripts/sfx.gd` e `scripts/sound/`).
- Um robô joga os capítulos e os cinco finais para achar defeitos (`tools/play/`):

```bash
godot --headless --path . --fixed-fps 60 --script tools/play/run.gd
```

## Documentos

**Os marcados com ⚠️ contam a história inteira, inclusive os finais.**

- ⚠️ [Pesquisa sobre terror](docs/pesquisa-terror.md)
- [A lenda](docs/lenda-hitori-kakurenbo.md)
- [Estudo da casa japonesa](docs/casa-japonesa.md) (spoilers leves)
- ⚠️ [História, finais e o que cada teste ensinou](docs/historia.md)
- ⚠️ [Plano e arquitetura do jogo](docs/plano-jogo.md)

## Licença

[MIT](LICENSE). Os passos e as risadas são gravações CC0 do Freesound, com os autores
em [passos](assets/steps/origem.md) e [risadas](assets/laughs/origem.md).
