# Prompts

Where every source image came from; also the record for Steam's AI disclosure
(check the current rules before release). The user generated all of them; the
tool's name is still to be filled in here: *(tool)*.

The prompts below are the ones suggested for Slice 5 chunk 1 (26 Dec 2026). If
the wording was changed when generating, correct it here.

A figure's first walking frame is the standing one: the game shows it when a
figure stops.

## gunslinger_walk.png

Reference: `vampire_directions.png`, `brute_directions.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A lean gunslinger in his forties: wide-brimmed slate grey hat, long dark red duster coat with brass buttons, worn leather gloves, an oversized brass clockwork revolver in his right hand, spare gears on his belt. Much slimmer than the armoured brute, about as tall as the vampire woman. Sprite sheet, 3 rows of 3 full-body frames, all the same size. Row 1: facing the viewer. Row 2: seen from behind. Row 3: side view facing right. In every row: frame 1 standing still, frame 2 left foot forward, frame 3 right foot forward. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no steam, no effects.

## gunslinger_shoot.png

Reference: `gunslinger_walk.png`

> The same gunslinger as in the reference, unchanged in every detail, same size and style. Sprite sheet, 1 row of 2 full-body frames. Frame 1: standing relaxed, facing the viewer, revolver lowered. Frame 2: side view facing right, arm stretched straight out, aiming the revolver to the right. Light from the upper left. Transparent background, wide empty gap between the frames. No muzzle flash, no bullet, no smoke, no text, no ground shadow.

## gunslinger_moves.png, vampire_moves.png, vampire_walk_fixed.png, brute_walk_fixed.png

Not generated: `hero_poses.py` puts them together from the sheets in this folder
(Slice 5 chunk 2). To replace one with a painted sheet, keep the name and layout.
Prompts for that (proposed, not used yet):

`gunslinger_moves.png`, reference `gunslinger_walk.png` and `gunslinger_shoot.png`:

> The same gunslinger as in the reference, unchanged in every detail, same size and style. Sprite sheet, 2 rows of 3 full-body frames. Row 1: standing relaxed facing the viewer, revolver lowered; facing the viewer, arm stretched toward the viewer, aiming the revolver down the screen; seen from behind, arm stretched away from the viewer, aiming the revolver up the screen. Row 2, sprinting low with the coat flying behind: toward the viewer; away from the viewer; to the right. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No muzzle flash, no bullet, no text, no ground shadow.

`vampire_moves.png`, reference `vampire_walk.png` and `vampire_directions.png`:

> The same vampire woman as in the reference, unchanged in every detail, with her hair bow, same size and style. Sprite sheet, 4 rows. Row 1, 3 frames: standing facing the viewer; lunging toward the viewer, hair and skirt flying up behind her, dark red streaks behind; lunging away from the viewer, seen from behind, dark red streaks behind. Row 2, 2 frames: lunging right; lunging left. Row 3, 2 frames: claw swipe with a red arc toward the viewer; away from the viewer. Row 4, 2 frames: claw swipe to the right; to the left. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow.

## walker.png

Reference: `vampire_directions.png`, `brute_directions.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A poor city militiaman: dented slate grey helmet one size too big, dark red scarf, patched brown tabard with a brass number tag, short wooden club. Tired rather than evil. Slightly shorter than the vampire woman. Sprite sheet, every frame a full-body side view facing right, all the same size. Row 1, 3 frames: standing still, left foot forward, right foot forward. Row 2, 2 frames: club raised high behind his head; club swung down in front of him. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

## wharf_ground.png

Reference: `vampire_directions.png` (style only)

> Ground textures for a game, in the same painted style as the reference, with no characters. Seen straight from above. A grid of 8 equal squares, 4 columns and 2 rows, with clear transparent gaps between them. Row 1: four variations of brown river mud with a few small stones and faint boot prints. Row 2: four variations of worn, tarred dock planks running left to right, exactly two planks per square, with iron nails. Low contrast and fairly dark, so characters stand out on top. Every square is a seamless tile. No borders, no frames, no text.

## wharf_kit.png, wharf_props.png, wharf_water.png

The user's own sheets: building and quay pieces, props, water. Prompts not
recorded. The Leaky Ledger's front is put together from `wharf_kit.png`.

## brute_*.png, vampire_*.png

December 2026, before prompts were recorded.
