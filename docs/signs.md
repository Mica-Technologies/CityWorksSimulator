# Road signs

Every road sign in the game is made from the drawings in *Standard Highway Signs*, 2024, the book of the Federal Highway
Administration that goes with the 11th edition of the MUTCD. Both cities follow that edition.

## Where things are

| | |
| --- | --- |
| `game/textures/signs.png` | all faces, the letters and the bus, 2048 by 3072 |
| `game/data/signs.json` | where each face is in it, how large the sign is, the outline of its plate; where each letter is and how far it reaches |
| `game/scripts/world/sign_board.gd` | puts a sign together: face, plate, edges, bare back, bolts, or words on a panel |
| `game/scripts/world/sign_art.gd`, `transit/stop_art.gd`, `zone/zone_models.gd` and others | which sign goes where |
| `game/fonts/MicaOpenHighway-*.ttf` | the Standard Alphabets, Series B, C, D, E and E Modified |
| `tools/signs/shs.py`, `faces.py` | read the drawings and make the first two |
| `tools/world/parking.mjs`, `parking_shapes.json` | the faces of the parking signs, which the map build draws into each map's `parking.png` |

A sign is one draw and all signs share two materials, one of them for street names with a lamp behind them. The ground color of a
piece is in its vertex color and the ink in `CUSTOM0`; the picture says how much of which. A face that is a picture has
black for ground and white for ink, so what comes out is the picture itself. `CUSTOM0.a` is the dirt on it. `sign.gdshader`
sends light back to where it came from as sheeting does, with a limit: one lamp gives at most `SENT_BACK`, all others together
`LAMPS`, so a white face stays below white and a legend can be read in headlights from 10 m as from 40 m. The sun has no limit.

With graphics on Low the game keeps only the picture's first mipmap, a quarter of the memory. On the others it takes
8.4 MB.

## Making the faces again

The two files are in the repository, so building the game needs none of this. To change one, with Python 3.9 or later:

```
python3 -m venv .tmp/signs/venv
.tmp/signs/venv/bin/pip install -r tools/signs/requirements.txt
.tmp/signs/venv/bin/python tools/signs/faces.py
```

On Windows the programs are in `.tmp\signs\venv\Scripts`. The first run fetches the book, chapter by chapter, into
`.tmp/signs/cache`, which git ignores. The same versions give the same bytes each time; `--check` makes everything again
and only says whether it differs.

## Adding a sign

1. Find its page in the book and add a line to `CELLS` in `faces.py`: the code, the sheet and the size in inches.
2. Run `faces.py`, then `godot --headless --path game --import`.
3. Put it up with `SignBoard.sign_("R1-1")`, or `SignBoard.sign_mesh` where only the mesh is wanted.
4. Look at it: `godot --path game res://scenes/sign_shots.tscn` takes pictures of every face and of the things that carry
   them, into `.tmp/a`; `--studio=wall` only the faces, `--hour=23` at night in the light of headlights.

`tools/sign_views.json` and `tools/sign_views_mesaquieta.json` have views of signs in the two cities, for `--auto=shots`.

## Pitfalls of the drawings

- Pages hold more than the sign: lines that give measures, white marks around a diamond, a white pad under it.
  `shs.py` leaves them out, and `faces.py` stops at a color that is not the color of any sheeting.
- A left version is often not drawn, only mentioned. It is the right one mirrored, words never.
- The printed colors are not those of sheeting. `PRINTED` has what each becomes.

## Where a sign is ours

- **Street names, bus stops, a closed stop** follow the manual's rules, not one drawing: letters, spacing and borders do.
  Letters go from Series D to C to B before a name is ever squeezed.
- **The board with the railroad's number to call** (I-13) is not in the book. It is set in Series C.
- **Street cleaning** is an R7-2a on a narrow plate, with the day and the hours of the street.
- **R7-8** has its words 2 in tall and in Series B, where the drawing has 1.75 in and C, for `mutcd.mjs` asks for 2 in.
- **R10-3 and R10-3e** at the push buttons are cut from outlines, since they are read from an arm's length. R10-3 has the
  walking person where the drawing has a finger on a button.

## What it goes by

*Standard Highway Signs*, 2024 edition, Federal Highway Administration: a work of the United States government, in the
public domain. The fonts are MicaOpenHighway, SIL Open Font License 1.1, whose text is in `game/fonts` and in the
`THIRD-PARTY.txt` of every copy of the game.
