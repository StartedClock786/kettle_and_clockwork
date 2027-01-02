# Sprites, ground and buildings

`source/` holds the original AI-generated sheets; `source/PROMPTS.md` says how
they were made. One command turns them into the game's art in `assets/`
(Godot ignores this folder, `.gdignore`):

```bash
pip install pillow numpy scipy
python3 tools/sprites/build_art.py
```

The art is **high-res**: 2 picture px to a world px, 4 to an "art px". Every size
in the configs and in `ArtCatalog` is in art px (1 art px = 2 world px).

- `sprite_cleanup.py` with `sprites.json`: figures. Cuts a sheet into frames
  along its empty gaps (or at fixed lines, `"cuts"`), takes out a painted ground
  shadow, brings all of a character to one height, sets the feet on one line.
  `"mirror": true` makes the `_left` strips from the `_right` ones (not for the
  Brute: his gauntlet would change arms); `"folder"` is where it goes
  (`enemies`, `people`, `props`, `fx`; heroes by default). Slices named `x_...`
  or listed in `"unused"` are not copied. For walks, `"align": true` keeps the
  body from jittering sideways and `"order"` changes the pictures' order;
  `"anchor"` says where a picture stands when its lowest part is not its feet
  (the Heavy's hammer, the Digger's hole). `"waiting": true` leaves a figure out
  until its sheet is in `source/`: it is wired in already, so put the sheet
  there (repaired by `people_steps.py` if need be), run `build_art.py`, import,
  and take its name out of `ArtCatalog.WAITING`.
- `hero_poses.py`: puts the heroes' missing poses (the Gunslinger's shots up and
  down and his dashes, the Vampire's dashes up and down) and fixed walks together
  from the user's sheets, and writes them to `source/` as `gunslinger_moves.png`,
  `vampire_moves.png`, `vampire_walk_fixed.png` and `brute_walk_fixed.png`. Run it
  **before** `build_art.py`, and only after changing it. To use a painted sheet
  instead, save it under the same name with the same layout and take its line out
  of `SHEETS` in the script.
- `gunslinger_walk.py`: repairs the Gunslinger's side walks, where the generator
  repeated half of the steps: the wrong pictures get the other sheet's legs,
  flipped, and the far leg is darker. Reads
  `source/gunslinger_walk_<side>_6_painted.png`. Run it **before** `build_art.py`,
  and only after changing it.
- `walk_legs.py`: gives three pictures of the Walker's front and back walks the
  right foot, by mirroring the legs of another picture. Reads the painted sheets
  `source/walker_walk_down_painted.png` and `..._up_painted.png`. Run it **before**
  `build_art.py`, and only after changing it.
- `walker_f_steps.py`: the same for the female Walker's three walks: the tag, scarf
  and wrapped arm on one side from the front, the right foot from the back, the far
  leg darker from the side. Reads `source/walker_f_walk_*_painted.png`. Run it
  **before** `build_art.py`, and only after changing it.
- `shooter_steps.py`: the Shooter's walks: the far leg darker from the side, right is
  left flipped, and the front flipped so that the musket is on the side it is on when
  he stands and aims. Reads `source/shooter_walk_left_painted.png` and
  `..._down_painted.png`. Run it **before** `build_art.py`, and only after changing it.
- `shooter_f_steps.py`: the female Shooter's walks. Right: her painted leg, cut into
  thigh, shin and boot, posed anew in 8 pictures, so that a planted foot moves with
  the ground (`ROUND` there = `SHOOTER_F_SIDE_STRIDE` in `ArtCatalog`); left is right
  flipped. Front and back: one body for all pictures, so the musket stays on one side.
  Reads `source/shooter_f_walk_<right|down|up>_painted.png`. Run it **before**
  `build_art.py`, and only after changing it.
- `shooter_rich_steps.py`: the rich Shooter's walks. Right: one painted boot posed anew
  in 8 pictures under one body, with new breeches (`ROUND` there =
  `SHOOTER_RICH_SIDE_STRIDE` in `ArtCatalog`); the game flips it for left. Front and
  back: one body for all pictures, the front's steps in the right order, the back's last
  step mirrored. Reads `source/shooter_rich_walk_<right|down|up>_painted.png`. Run it
  **before** `build_art.py`, and only after changing it.
- `heavy_steps.py`: the Heavy's walks: from the side one painted leg, cut into shin and
  boot and posed anew in 8 pictures under one body, right is left flipped; the right
  foot ahead in one picture from the back. Reads `source/heavy_walk_left_painted.png` and
  `..._up_painted.png`. Run it **before** `build_art.py`, and only after changing it.
- `heavy_rich_steps.py`: the rich Heavy's walks, like the Heavy's: from the side one
  painted leg posed anew in 8 pictures (`STRIDE` there, at the size he is drawn, is
  `HEAVY_RICH_STRIDE` in `ArtCatalog`); front and back one body for all pictures, and
  the right foot in picture 1. Reads `source/heavy_rich_walk_<right|down|up>_painted.png`.
  Run it **before** `build_art.py`, and only after changing it.
- `shielded_steps.py`: the Shielded's walks: from the side the painted leg is cut
  into trousers, shin and boot and posed anew in 8 pictures, so the foot on the
  ground stands still with `SHIELDED_STRIDE` in `ArtCatalog`; from the back picture 3
  gets the other foot. Reads `source/shielded_walk_right_painted.png` and
  `..._up_painted.png`. Run it **before** `build_art.py`, and only after changing it.
- `digger_rich_steps.py`: the Rich Digger: the monocle on the right eye when he bursts
  out to the right, and his top hat gliding along on the mound (6 pictures). Reads
  `source/digger_rich_painted.png` and `source/digger.png`. Run it **before**
  `build_art.py`, and only after changing it.
- `people_steps.py`: makes the citizens', the Miller's and Agnes's second step where
  the generator repeated
  the first or turned the figure: mirrored legs from the front and back, the other
  leg darker (so it is the far one) from the side. Reads
  `source/<name>_painted.png`. Run it **before** `build_art.py`, and only after
  changing it. Who a citizen is: `CITIZEN_ART` in `tools/citadel/make_citadel.py`.
- `vampire_steps.py`: repairs the Vampire's six-picture walks: from the side the
  second step gets the other leg as the far one, her arms swing a little and her hair
  blows alike to both sides. Her bow is on the left: never seen from the right in
  any picture. Reads `source/vampire_walk_*_6_painted.png`. Run it **before**
  `build_art.py`, and only after changing it.
- `brute_steps.py`: the same for the Brute's four walks: one still upper body per
  direction with a small, even arm swing, on repaired legs. Reads
  `source/brute_walk_*_6_painted.png` and `brute_stand_sides.png`, writes
  `source/brute_walk_*_6.png`. Run it **before** `build_art.py`, and only after
  changing it. The older `brute_walk.png`, `brute_walk_fixed.png` and
  `brute_directions.png` are not in the game any more.
- `dossie_art.py`: makes Dossie roll: from the side her wheel turns, from the front
  and back she tilts from side to side; and how she stands after the tour, with a
  black flag or winking. Reads `source/dossie.png`. Run it **before**
  `build_art.py`, and only after changing it.
- `whipple_wave.py`: makes two more waving pictures for Coachman Whipple by swinging
  his forearm. Reads `source/whipple_painted.png`. Run it **before** `build_art.py`,
  and only after changing it.
- `ground_tiles.py` with `wharf_ground.json`: ground. Evens out the light and
  makes variants fit beside each other. Look at the `_repeat.png` previews.
  Also cuts the edges, banks and walls out of long strips (`"strips"`: one repeat
  of each), fades the mud into the wet
  mud, and straightens the painted steps. It prints each band's row in the atlas;
  `ArtCatalog.TILES` must say the same. `"rivers"` makes the bed, the deep water,
  the painted bank and the floating things that `src/world/river.gdshader` draws the rivers with;
  their course and banks are in the shader.
- `house_kit.py` with `houses.json`: puts houses together from building blocks
  (`kit_*.png`). A new house is a new recipe there, no code; the file's head
  explains the recipe. `python3 tools/sprites/house_kit.py out/` shows them all.
  `"things"` there are small props before a house, of one piece or several (the
  eel lady's net rack, without the net, and her barrel).
- `eel_lady_art.py`: the river fish, the eel lady's basket on the ground, and the
  front of the basket on her head, which hides half of the fish in it. Run it by
  itself after a new `fish_eel_painted.png`, `eel_seller_net_painted.png` or
  `eel_seller_basket_painted.png`. It also makes the front of the basket she sets
  down, picture by picture, and her folded and hanging net.
- `cave_art.py`: the forgotten cave behind the Great Falls and the mill wheel over it,
  put together from building blocks (`kit_cave`, `kit_overgrown`, `kit_gaol`,
  `kit_mill`). `falls_art.py` calls it.
- `falls_art.py`: the Great Falls and the little fall on the wall. Paints the
  ground round the pool and the ends of the quay, and makes the falling water
  repeat. `src/world/falls_art.gd` puts them together,
  `falls.gdshader` and `trickle.gdshader` move them.
- `cliff_art.py`: the cliff between the Wharf and Baker's Row, the open gates in it
  with their stairs, and the rocks on its brink. `src/world/cliff_face.gd` lays the
  stretches; `make_citadel.py` (`raise_cliff`, `CLIFF_GATES`) decides what is solid.
- `funicular_art.py`: the Grand Funicular's car, trestle (shortened to one storey),
  station, track, the stop block at both ends of it and the barrier of its closed
  lower station.
  `src/world/funicular_art.gd` lays the track along the shortcut's path.
- `quay_art.py`: the signs, the camp gate's arch, the Tally's chain, the drawbridge,
  the Goods Hoist with its crate, and the two boats in the east river. The quay's
  piles of crates and nets are recipes in `houses.json` ("things"); where they lie,
  and the check that they are in nobody's way, is in `tools/citadel/make_citadel.py`.
- `camp_art.py`: paints the camp's fire and the flat kettle pad that leads to camp.

Chunk 3's enemies are all in. When another sheet arrives, add it to `sprites.json`
and its strips to `ArtCatalog`.

A new animation or material also needs its line in `src/data/art_catalog.gd`. To
check sizes, open `scenes/debug/sprite_preview.tscn` and press F6.

`wharf_props.png` is for later chunks of Slice 5.

Also here and not in the game yet (28 Dec 2026): `dossie.png`,
`miller_painted.png`, the hoists of `wharf_travel.png` and most of
`kit_posts.png`. What to watch for with each is at its
prompt in `source/PROMPTS.md`.

## Tests

`python3 tools/sprites/test_tools.py` (the game's test suite does not run it).
