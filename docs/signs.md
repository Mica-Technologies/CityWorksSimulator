# Road signs

Every road sign in the game is made from the drawings in *Standard Highway Signs*, 2024, the book of the Federal Highway
Administration that goes with the 11th edition of the MUTCD. Both cities follow that edition.

## Where things are

| | |
| --- | --- |
| `game/textures/signs.png` | all faces, the letters and the bus, 2048 by 3584 |
| `game/textures/buttons.png` | the signs at push buttons, 2048 by 1792 |
| `game/data/signs.json` | where each face is in it, how large the sign is, the outline of its plate; where each letter is and how far it reaches |
| `game/scripts/world/sign_board.gd` | puts a sign together: face, plate, edges, bare back, bolts, or words on a panel |
| `game/scripts/world/sign_art.gd`, `transit/stop_art.gd`, `zone/zone_models.gd` and others | which sign goes where |
| `game/fonts/MicaOpenHighway-*.ttf` | the Standard Alphabets, Series B, C, D, E and E Modified |
| `tools/signs/shs.py`, `faces.py` | read the drawings and make the first three |
| `tools/world/parking.mjs`, `parking_shapes.json` | the faces of the parking signs, which the map build draws into each map's `parking.png` |

A sign is one draw and all signs share two materials, one of them for street names with a lamp behind them. The ground color of a
piece is in its vertex color and the ink in `CUSTOM0`; the picture says how much of which. A face that is a picture has
black for ground and white for ink, so what comes out is the picture itself. `CUSTOM0.a` is the dirt on it. 
**Light at night.** Signs, the borders of backplates, road paint, and the bands of cones, drums and barricades send light back
to where it came from by one rule, in `sheeting.gdshaderinc`; a shader only says how well it does so (`SENT_BACK`). There are
two limits. All lamps together light a thing no more than `LAMPS`, and what each beam sends back adds at most `BEAM`, for two
beams at most. So a white face stays below white, red stays red, and a legend can be read in headlights from 5 m as from 40 m.
With no light on it a sign is dark. The sun has no limit. `Solid.banded` gives such bands to a thing made of `Solid`.

With graphics on Low the game keeps only the picture's first mipmap, a quarter of the memory. On the others it takes
9.8 MB, and that of the push buttons 4.9 MB.

## Making the faces again

The three files are in the repository, so building the game needs none of this. To change one, with Python 3.9 or later:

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

- **Street names** are laid out by `tools/world/names.mjs`, and the plate grows to fit the words. By section 2D.45 letters
  are 12 in over the road; on a post 8 in toward a street of more lanes and more than 40 mph, 6 in toward most others and 4 in only
  toward a two-lane side street of 25 mph or less. `St`, `Ave` and `N` are three quarters of that. The words are shortened
  as in Table 2D-3. On an arm the plate hangs beside the pole or between two heads, 17 ft up or more; where it
  would cover a head it goes on the pole, in the letters of a post. On a STOP sign's post it moves along itself until its end
  is off the pavement. The build stops when a plate touches a wire or a head. Exit ramps have no name: it would send somebody up
  the wrong way.
- **Street names, bus stops, a closed stop** follow the manual's rules, not one drawing: letters, spacing and borders do.
  Letters go from Series D to C to B before a name is ever squeezed.
- **The board with the railroad's number to call** (I-13) is not in the book. It is set in Series C.
- **R2-1 comes in two sizes**, 24 by 30 in and, for streets of more lanes, 30 by 36 in. The second has a table of its own in
  the book; it is not the first one stretched.
- **School signs** (Part 7) come in two sizes by Table 7B-1, and where these have different proportions each is a face of its own:
  `S4-3P`, `S5-3`, `W16-9P`. The page draws one of the two and `other_size()` sets the other from its table. S4-5 is drawn with 20;
  `school_ahead()` puts in another number. W16-9P is yellow in the book and yellow-green at a school.
- **Signs at a crossing in the middle of a block:** W11-2 is yellow in the book and yellow-green here, as 2C.55 allows for all of them on a street
  alike. W16-7P has its arrow both ways, `W16-7P:L` and `W16-7P:R`, for whoever sees it. YIELD HERE TO is R1-5
  where people walk and R1-5d where a trail crosses.
- **Words on the pavement** have the letters of the federal book's pavement markings, cut into bands by `tools/signs/pavement.py` into
  `tools/world/letters.json`. A new word may need a new letter there. Old paint loses flakes, and never a whole stroke
  (`paint.gdshader`). The word at a school is never very old.
- **BUS LANE ENDS** is R3-12g. R3-12a to 12d have the diamond of a lane for shared cars, which a bus lane does not have.
- **Street cleaning** is an R7-2a on a narrow plate, with the day and the hours of the street.
- **R7-8** has its words 2 in tall and in Series B, where the drawing has 1.75 in and C, for `mutcd.mjs` asks for 2 in.
- **The signs at push buttons** (R10-3, 3a, 3b, 3e, 24, 25, 26) are in a picture of their own, `buttons.png`, at 40 pixels an
  inch, because they are read from an arm's length. The book draws each with its arrow one way. `button()` turns the hand and the
  arrow round for the other, and words that stand beside them change sides (2B.58 wants the finger and the arrow to agree).
  `PushButtons.sign_of` says which hangs where; every head in the game counts down, so R10-3b is not used yet, nor are
  the bicycle signs or R10-25, which is for warning lights. `push_button.gdshader` weathers them by the age of the signal.

## What it goes by

*Standard Highway Signs*, 2024 edition, Federal Highway Administration: a work of the United States government, in the
public domain. The fonts are MicaOpenHighway, SIL Open Font License 1.1, whose text is in `game/fonts` and in the
`THIRD-PARTY.txt` of every copy of the game.
