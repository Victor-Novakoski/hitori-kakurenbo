# Origem e licença dos passos

Gravações do Freesound, todas em CC0 1.0 (domínio público, <http://creativecommons.org/publicdomain/zero/1.0/>),
com a licença conferida na página de cada uma em 29/12/2026. A CC0 não exige crédito; fica aqui
por respeito e para achar a fonte. O victor escolheu ouvindo, ao lado do som antigo.

| Arquivos | Gravação | Autor |
|---|---|---|
| `yours_tatami_*` | [Footsteps Carpet](https://freesound.org/people/LewisEmmott5/sounds/732573/) | LewisEmmott5 |
| `yours_wood_*` | [01-33 Footsteps, Wood, Socks, Medium Pace](https://freesound.org/people/SpliceSound/sounds/369836/) | SpliceSound |
| `yours_tile_*` | [01-20 Footsteps, Tile, Slippers, Slow Pace](https://freesound.org/people/SpliceSound/sounds/260120/) | SpliceSound |
| `yours_earth_*` | [Footsteps Dirt 01](https://freesound.org/people/aglinder/sounds/264469/) | aglinder |
| `hers_tatami_*` | [Footsteps Carpet](https://freesound.org/people/LewisEmmott5/sounds/732573/), com o molhado de [Footsteps, barefoot on wet tile](https://freesound.org/people/SpliceSound/sounds/338106/) | LewisEmmott5, SpliceSound |
| `hers_wood_*` | [01-27 Footsteps, Wood, Barefoot, Slow Pace](https://freesound.org/people/SpliceSound/sounds/369641/), com o molhado de [Footsteps, barefoot on wet tile](https://freesound.org/people/SpliceSound/sounds/338106/) | SpliceSound |
| `hers_tile_*` | [Footsteps, barefoot on wet tile](https://freesound.org/people/SpliceSound/sounds/338106/) | SpliceSound |
| `hers_earth_*` | [Mud Footsteps](https://freesound.org/people/Ultra-Edward/sounds/840086/) | Ultra-Edward |

Partiram da prévia pública em MP3. Tratamento: um passo por arquivo, oito por chão, em mono a
44,1 kHz; corte dos graves abaixo de 45 Hz; volume acertado pela curva A, com metade da
diferença natural entre os passos; pico arredondado acima de 0,6 só nos que passariam de 0,9.
O molhado somado é a parte acima de 900 Hz da gravação dele.

A importação é sem compressão (`compress/mode=0`): `tools/sound_report.gd` lê as amostras.
