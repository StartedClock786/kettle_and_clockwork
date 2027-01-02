# Prompts

Where every source image came from; also the record for Steam's AI disclosure
(check the current rules before release). The user generated all of them
with Google Gemini (told to Claude on 27 Dec 2026).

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

## gunslinger_walk_right_6_painted.png, gunslinger_walk_left_6_painted.png, gunslinger_left_poses.png

The prompts are in the Project's Hero Walk Prompts doc (29 Dec 2026).
`gunslinger_walk.py` repairs the two walks. Row 3 of `gunslinger_walk.png` is
only his standing picture now.

## gunslinger_moves.png, vampire_moves.png, vampire_walk_fixed.png, brute_walk_fixed.png

Not generated: `hero_poses.py` puts them together from the sheets in this folder
(Slice 5 chunk 2). The painted sheets that may replace them, with their prompts
(`gunslinger_actions.png`, `vampire_dash.png`, `brute_walk_2.png`), are in the
Project's Slice 5 Art Prompts doc; their layouts differ, so `sprites.json` changes
with them.

## walker.png

Reference: `vampire_directions.png`, `brute_directions.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A poor city militiaman: dented slate grey helmet one size too big, dark red scarf, patched brown tabard with a brass number tag, short wooden club. Tired rather than evil. Slightly shorter than the vampire woman. Sprite sheet, every frame a full-body side view facing right, all the same size. Row 1, 3 frames: standing still, left foot forward, right foot forward. Row 2, 2 frames: club raised high behind his head; club swung down in front of him. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

## Enemies, Slice 5 chunk 3 (27 Dec 2026)

In the game since 27 Dec 2026. The
prompts are the ones suggested; correct them here if the wording was changed.
Images still to be made are listed in the Project's Slice 5 Enemy Walking Prompts doc.

## walker_walk_right.png

Reference: the 24-figure sheet, `walker.png`

> The same militiaman as in the references, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the right. The six leg poses are all clearly different and form one looping walk cycle. The near leg is the one closer to the viewer. Row 1: 1 long stride, near leg stretched forward with its heel on the ground, far leg stretched back; 2 near leg straight under the body carrying his weight, far foot just lifted off the ground behind him; 3 legs together, standing on the near leg, far knee bent and passing right beside it, far foot in the air. Row 2: 4 long stride, far leg stretched forward with its heel on the ground, near leg stretched back; 5 far leg straight under the body carrying his weight, near foot just lifted off the ground behind him; 6 legs together, standing on the far leg, near knee bent and passing right beside it, near foot in the air. The club is always in his right hand, held low, and does not hide the feet. The feet in each row stand on the same height. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The bottom row repeats the top one; kept by the user. Play order by picture: 2, 3, 1, 5, 6, 4.

## walker_attack.png

Reference: `walker.png`, `walker_walk_right.png`

> The same militiaman as in the references, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Row 1: exact side view facing right. Row 2: exact side view facing left, so the club arm is the far one, partly hidden behind his body. In each row: frame 1 standing still, club held low; frame 2 club raised high behind his head; frame 3 club swung down in front of him, in the direction he is facing. The club is always in his right hand; his left hand is always empty. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Row 2 is not used: its wind-up has the club in the other hand. Left is row 1 flipped (proposed).

## walker_attack_b.png

Reference: `walker_attack.png`, `walker.png`

> The same militiaman as in the references, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Row 1: exact front view. Row 2: exact back view, no face visible. In each row: frame 1 standing still, club held low; frame 2 club raised high above his head; frame 3 the strike. The strike in row 1 comes straight down toward the viewer: the club is strongly foreshortened, its thick end large and low in the middle of the picture. The strike in row 2 goes straight ahead, away from the viewer: arm stretched forward and up, only the end of the club showing above his right shoulder. The club never points to the left or right in frame 3. The club is always in his right hand. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

## walker_walk_down_painted.png, walker_walk_down.png

Reference: `walker_attack_b.png`

> The same militiaman as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact front view, walking straight toward the viewer. Row 1, the leg on the left side of the picture steps: 1 its foot just lifted off the ground; 2 its knee raised high toward the viewer, foot clearly in the air; 3 its foot set down in front, lower in the picture and larger than the other foot. Row 2, the leg on the right side of the picture steps: 4 its foot just lifted off the ground; 5 its knee raised high toward the viewer, foot clearly in the air; 6 its foot set down in front, lower in the picture and larger than the other foot. Row 2 is not a copy of row 1. The club is in his right hand, held low, and does not hide the feet. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Picture 4 repeated picture 1. `walk_legs.py` gives it mirrored legs and writes `walker_walk_down.png`; the painted one is the original.

## walker_walk_up_painted.png, walker_walk_up.png

Reference: `walker_attack_b.png`

> The same militiaman as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact back view, walking straight away from the viewer, no face visible. Row 1, the leg on the left side of the picture steps: 1 its heel just lifted off the ground; 2 its knee bent, foot clearly in the air, the sole of the shoe visible; 3 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2, the leg on the right side of the picture steps: 4 its heel just lifted off the ground; 5 its knee bent, foot clearly in the air, the sole of the shoe visible; 6 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2 is not a copy of row 1. The club is in his right hand, held low, and does not hide the feet. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Pictures 1 and 6 had the wrong foot; repaired in the same way.

## walker_walk_left.png

Reference: `walker_walk_right.png`, `walker_attack.png`

> The same militiaman as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the left. Row 1, he stands on the near leg: 1 near leg under the body, far foot just lifted behind him; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the left, heel on the ground. Row 2, the legs are swapped, he stands on the far leg: 4 far leg under the body, near foot just lifted behind him; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the left, heel on the ground. Row 2 is not a copy of row 1. The club is in his right hand, held low, and does not hide the feet. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Not used: the club is in his left hand in pictures 1, 2, 4 and 5 and in his right hand in 3 and 6. Left is `walker_walk_right.png` flipped (proposed).

In the game with the female Walker, 29 Dec 2026:

## walker_f_attack.png

Reference: `walker_attack.png`, `vampire_directions.png` (style only)

> Same art style, outline, shading, level of detail and proportions as the reference images. A female soldier of the same poor city militia, with the same uniform and the same club as the militiaman in the first reference, but clearly a different person: a tired, sturdy woman in her forties with a weathered face, and dark hair with grey strands tied in a low, messy bun that shows below the back of her helmet. Dented slate grey helmet one size too big, dark red scarf, patched brown tabard with a brass number tag without readable digits, wrapped forearms, worn leather boots, short wooden club. Tired rather than evil. Same height as the man. Practical clothes, no make-up. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Row 1: exact side view facing right. Row 2: exact side view facing left, so the club arm is the far one, partly hidden behind her body. In each row: frame 1 standing still, club held low; frame 2 club raised high behind her head; frame 3 club swung down in front of her, in the direction she is facing. The club is always in her right hand; her left hand is always empty. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Row 2 is not used: left is row 1 flipped, as for the man (proposed).

## walker_f_attack_b.png

Reference: `walker_f_attack.png`, `walker_attack_b.png` (poses)

> The same female soldier as in the first reference, unchanged in every detail, same style and proportions, in the poses of the second reference. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Row 1: exact front view. Row 2: exact back view, no face visible. In each row: frame 1 standing still, club held low; frame 2 club raised high above her head; frame 3 the strike. The strike in row 1 comes straight down toward the viewer: the club is strongly foreshortened, its thick end large and low in the middle of the picture. The strike in row 2 goes straight ahead, away from the viewer: arm stretched forward and up, only the end of the club showing above her right shoulder. The club never points to the left or right in frame 3. The club is always in her right hand. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

## walker_f_walk_right_painted.png, walker_f_walk_right.png

Reference: `walker_f_attack.png`

> The same female soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the right. Row 1, she stands on the near leg: 1 near leg under the body, far foot just lifted behind her; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the right, heel on the ground. Row 2, the legs are swapped, she stands on the far leg: 4 far leg under the body, near foot just lifted behind her; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the right, heel on the ground. Row 2 is not a copy of row 1. The club is in her right hand, held low, and does not hide the feet. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The bottom row repeats the top one. `walker_f_steps.py` makes the far leg darker, so the legs change places. Play order by picture: 2, 3, 1, 5, 6, 4.

## walker_f_walk_left.png

Reference: `walker_f_attack.png`

> The same female soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the left. Row 1, she stands on the near leg: 1 near leg under the body, far foot just lifted behind her; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the left, heel on the ground. Row 2, the legs are swapped, she stands on the far leg: 4 far leg under the body, near foot just lifted behind her; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the left, heel on the ground. Row 2 is not a copy of row 1. The club is in her right hand, held low, and does not hide the feet. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Not used: the club is in her left hand. Left is `walker_f_walk_right.png` flipped (proposed).

## walker_f_walk_down_painted.png, walker_f_walk_down.png

Reference: `walker_f_attack_b.png`

> The same female soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact front view, walking straight toward the viewer. Row 1, the leg on the left side of the picture steps: 1 its foot just lifted off the ground; 2 its knee raised high toward the viewer, foot clearly in the air; 3 its foot set down in front, lower in the picture and larger than the other foot. Row 2, the leg on the right side of the picture steps: 4 its foot just lifted off the ground; 5 its knee raised high toward the viewer, foot clearly in the air; 6 its foot set down in front, lower in the picture and larger than the other foot. Row 2 is not a copy of row 1. The club is in her right hand, held low, and does not hide the feet. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

In pictures 3, 4 and 6 the tag, the scarf's end and the wrapped arm were on the other side. `walker_f_steps.py` gives every picture the upper body of picture 1.

## walker_f_walk_up_painted.png, walker_f_walk_up.png

Reference: `walker_f_attack_b.png`

> The same female soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact back view, walking straight away from the viewer, no face visible. Row 1, the leg on the left side of the picture steps: 1 its heel just lifted off the ground; 2 its knee bent, foot clearly in the air, the sole of the shoe visible; 3 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2, the leg on the right side of the picture steps: 4 its heel just lifted off the ground; 5 its knee bent, foot clearly in the air, the sole of the shoe visible; 6 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2 is not a copy of row 1. The club is in her right hand, held low, and does not hide the feet. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Pictures 1 and 6 had the wrong foot and 2 barely lifted it; `walker_f_steps.py` gives them the mirrored legs of 4, 3 and 5.

## digger.png

Reference: `walker.png`, a first Walker sheet with 24 small figures (not kept)

> Same art style, outline, shading and level of detail as the reference images. Draw a new character, a Digger of the city militia: a stocky, human-sized mole with dark brown fur, tiny squinting eyes and a pink nose, a dented slate grey miner's helmet with a small brass lamp, a dark red scarf, and big brass digging claws strapped over both paws. Grumpy rather than evil. Sprite sheet, exactly 5 rows of 2 pictures. Row 1, no creature visible: a low mound of fresh brown earth pushed up from below; the same mound wider and higher, clods rolling off. Rows 2 to 5 show the Digger in a hole with a ring of earth around him, all the same size. Row 2: front view. Row 3: back view. Row 4: exact side view facing right. Row 5: exact side view facing left. In each of these rows: first waist-deep, claws lowered; then bursting up out of the hole, both claws swinging in the direction he is facing. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No text, no ground shadow, no effects.

Loose clods are separate pieces: the cleanup must keep them with their picture.

## digger_rich_painted.png

Reference: `digger.png`. `digger_rich_steps.py` makes `digger_rich.png` and `digger_rich_mound.png` from it (31 Dec 2026).

> Same art style, outline, shading, level of detail and proportions as the reference image. A very rich cousin of the mole in the reference: the same kind of stocky, human-sized mole with a pink nose and tiny squinting eyes, but his dark brown fur is glossy and neatly combed, and he is spotless and snobbish. He wears a tall, shiny black silk top hat with a dark red band instead of the miner's helmet, a gold-rimmed monocle on the eye nearest to us with a thin gold chain to his waistcoat, a dark red silk cravat, a slate grey velvet waistcoat with gold buttons, and big polished golden digging claws strapped over both paws. No helmet, no lamp, no scarf. Sprite sheet, exactly 5 rows of 2 pictures, the same layout, views and poses as the reference, all at the same scale. The earth is fresh and brown, with torn pieces of neat, short green lawn and a few tiny white daisies on it. Row 1, no creature visible: a low mound of earth and lawn pushed up from below, only his top hat sitting upright on top of it; the same mound wider and higher, clods rolling off, the top hat lifted a little and tilted. Rows 2 to 5 show the mole in a hole with a ring of earth and lawn around him, all the same size. Row 2: front view, the monocle on the eye on the right side of the picture. Row 3: back view, no face and no monocle visible. Row 4: exact side view facing right. Row 5: exact side view facing left. In each of these rows: first waist-deep, claws lowered, nose in the air, looking down on everybody; then bursting up out of the hole, both golden claws swinging in the direction he is facing, hat and monocle firmly in place. The top hat is the same hat in the same size in all ten pictures and is never cut off. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No text, no ground shadow, no effects.

## digger_rich_hit.png

Reference: `digger_rich_painted.png`. He is painted larger here; `sprites.json` shows this sheet at 0.88 times the other's scale.

> The same rich mole as in the reference, unchanged in every detail, same style, same size and same proportions: black silk top hat with a dark red band, gold-rimmed monocle on a thin gold chain, dark red silk cravat, slate grey velvet waistcoat, golden digging claws, in the same hole with the same ring of brown earth and green lawn around him. Sprite sheet, exactly 3 rows of 2 pictures, 6 pictures, all at the same scale. Row 1: exact front view. Row 2: exact back view, no face and no monocle visible. Row 3: exact side view facing right. In each row: first just hit, waist-deep in the hole, head jerked back, both claws thrown up in shock; then sinking back into the hole, only his head and shoulders still above the earth, one claw pulling his hat down firmly by the brim, deeply offended. In the first picture of rows 1 and 3 his eyes are wide open, his mouth is open in outrage, and the monocle has popped out of his eye and dangles in front of his waistcoat on its gold chain. In the second picture of rows 1 and 3 the monocle is back in his eye, the same eye as in the reference, and he glares. There is only one monocle in every picture. The top hat stays on his head, the same hat in the same size in all six pictures, and is never cut off. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No text, no ground shadow, no effects, no stars, no motion lines.

## loot_runner_stand.png

Reference: `walker.png`, a first Walker sheet with 24 small figures (not kept)

> Same art style, outline, shading, level of detail and proportions as the reference images. Draw a new character, a panicked tax auditor: a small, thin office man in a tight grey suit with a dark red bow tie, round brass spectacles sliding off his nose, ink-stained fingers, clutching an overstuffed brown leather briefcase with papers sticking out. Comic and cowardly. No helmet, no weapon. Sprite sheet, exactly 4 rows of 2 full-body frames, 8 figures, all the same size. Row 1: front view. Row 2: back view, no face visible. Row 3: exact side view facing right. Row 4: exact side view facing left. In every row: frame 1 standing nervously, hugging the briefcase; frame 2 bent over, panting, one hand on his knee, briefcase hanging. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects. No loose flying papers, no sweat drops.

## shooter_attack.png

Reference: `walker.png`, a first Walker sheet with 24 small figures (not kept)

> Same art style, outline, shading, level of detail and proportions as the reference images. The references show a militiaman and the four views; draw a different soldier, a Shooter of the same poor militia: a thin, nervous man with a tall battered slate grey cap, dark red scarf, patched brown long coat, brass number tag without readable digits, a powder pouch, and a long clumsy musket with a brass clockwork lock. No club, no helmet. Sprite sheet, exactly 4 rows of 3 full-body frames, 12 figures, all the same size. Row 1: front view. Row 2: back view, no face visible. Row 3: exact side view facing right. Row 4: exact side view facing left. In every row: frame 1 standing still, musket carried across the body; frame 2 feet planted, musket at the shoulder, aiming in the direction he is facing; frame 3 the same pose just after firing, pushed back a little by the recoil. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects. No muzzle flash, no bullet, no smoke.

Rows 1 and 2, frames 2 and 3 aim sideways: use `shooter_attack_b.png` for those.

## shooter_attack_b.png

Reference: `shooter_attack.png`

> The same musket soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 2 full-body frames, 4 figures, all the same size. Row 1, exact front view: he aims the musket straight at the viewer and slightly down, strongly foreshortened, the round muzzle pointing at us in front of his chest, the barrel looking very short; then the same pose just after firing, shoulders pushed back, muzzle tipped up a little. Row 2, exact back view, no face visible: he aims straight away from the viewer, the musket mostly hidden by his body, only the end of the barrel showing above his right shoulder; then the same pose just after firing, shoulders pushed back toward us. The musket never points to the left or right. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects. No muzzle flash, no bullet, no smoke.

Aiming and firing, front and back.

## shooter_walk_left_painted.png, shooter_walk_left.png, shooter_walk_right.png

Reference: `shooter_attack.png`

> The same musket soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the left. Row 1, he stands on the near leg: 1 near leg under the body, far foot just lifted behind him; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the left, heel on the ground. Row 2, the legs are swapped, he stands on the far leg: 4 far leg under the body, near foot just lifted behind him; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the left, heel on the ground. Row 2 is not a copy of row 1. He carries the musket across his body with both hands, the same way in every frame, and it does not hide the feet. His long coat is open at the front so both legs are visible. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The bottom row repeats the top one. `shooter_steps.py` makes the far leg darker, so the legs change places, and flips it for the right side (proposed). Play order by picture: 2, 3, 1, 5, 6, 4.

## shooter_walk_down_painted.png, shooter_walk_down.png

Reference: `shooter_attack.png`, `shooter_attack_b.png`

> The same musket soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact front view, walking straight toward the viewer. Row 1, the leg on the left side of the picture steps: 1 its foot just lifted off the ground; 2 its knee raised high toward the viewer, foot clearly in the air; 3 its foot set down in front, lower in the picture and larger than the other foot. Row 2, the leg on the right side of the picture steps: 4 its foot just lifted off the ground; 5 its knee raised high toward the viewer, foot clearly in the air; 6 its foot set down in front, lower in the picture and larger than the other foot. Row 2 is not a copy of row 1. He carries the musket across his body with both hands, the same way in every frame, and it does not hide the feet. His long coat is open at the front so both legs are visible. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The musket, the pouch and the patch are on the other side than in `shooter_attack.png`; `shooter_steps.py` flips every picture.

## shooter_walk_up.png

Reference: `shooter_attack.png`, `shooter_attack_b.png`

> The same musket soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact back view, walking straight away from the viewer, no face visible. Row 1, the leg on the left side of the picture steps: 1 its heel just lifted off the ground; 2 its knee bent, foot clearly in the air, the sole of the shoe visible; 3 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2, the leg on the right side of the picture steps: 4 its heel just lifted off the ground; 5 its knee bent, foot clearly in the air, the sole of the shoe visible; 6 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2 is not a copy of row 1. He carries the musket across his body with both hands, the same way in every frame, and it does not hide the feet. His long coat is open at the front so both legs are visible. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Pictures 1 and 4 stand on both feet. No repair needed.

## shooter_f_attack.png

Reference: `shooter_attack.png`, `vampire_directions.png` (style only)

> Same art style, outline, shading, level of detail and proportions as the reference images. A female Shooter of the same poor city militia, with the same uniform and the same musket as the man in the first reference, but clearly a different person: a thin, nervous woman in her thirties with a narrow face, freckles and a long, untidy auburn braid hanging down her back from under the tall battered slate grey cap. Dark red scarf, patched brown long coat with a brass number tag without readable digits, a powder pouch, and the long clumsy musket with a brass clockwork lock. Same height as the man. Practical clothes, no make-up. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Row 1: exact side view facing right. Row 2: exact side view facing left. In each row: frame 1 standing still, musket carried across the body with both hands; frame 2 feet planted, musket at the shoulder, aiming level in the direction she is facing; frame 3 the same pose just after firing, pushed back a little by the recoil. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects. No muzzle flash, no bullet, no smoke.

The female Shooter, for looks only. Standing, aiming and firing to the sides.

## shooter_f_attack_b.png

Reference: `shooter_f_attack.png`, `shooter_attack_b.png` (poses)

> The same female musket soldier as in the first reference, unchanged in every detail, same style and proportions, in the poses of the second reference. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Row 1: exact front view. Row 2: exact back view, no face visible. In each row: frame 1 standing still, musket carried across the body with both hands; frame 2 aiming; frame 3 the same pose just after firing, shoulders pushed back. In row 1, frames 2 and 3, she aims the musket straight at the viewer and slightly down, strongly foreshortened, the round muzzle pointing at us in front of her chest, the barrel looking very short. In row 2, frames 2 and 3, she aims straight away from the viewer, the musket mostly hidden by her body, only the end of the barrel showing above her right shoulder. The musket never points to the left or right in frames 2 and 3. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects. No muzzle flash, no bullet, no smoke.

The same to the front and back. As on the man's sheet, the musket points partly to the side.

## shooter_f_walk_right_painted.png, shooter_f_walk_right.png, shooter_f_walk_left.png

Reference: `shooter_f_attack.png`

> The same female musket soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the right. Row 1, she stands on the near leg: 1 near leg under the body, far foot just lifted behind her; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the right, heel on the ground. Row 2, the legs are swapped, she stands on the far leg: 4 far leg under the body, near foot just lifted behind her; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the right, heel on the ground. Row 2 is not a copy of row 1. She carries the musket across her body with both hands, the same way in every frame, and it does not hide the feet. Her long coat is open at the front so both legs are visible. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The bottom row repeats the top one. `shooter_f_steps.py` cuts her leg into parts and poses it anew in 8 pictures, played 1 to 8, and flips them for the left side (proposed).

## shooter_f_walk_left_painted.png

Reference: `shooter_f_attack.png`

> The same female musket soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the left. Row 1, she stands on the near leg: 1 near leg under the body, far foot just lifted behind her; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the left, heel on the ground. Row 2, the legs are swapped, she stands on the far leg: 4 far leg under the body, near foot just lifted behind her; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the left, heel on the ground. Row 2 is not a copy of row 1. She carries the musket across her body with both hands, the same way in every frame, and it does not hide the feet. Her long coat is open at the front so both legs are visible. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Not used: left is the right side flipped.

## shooter_f_walk_down_painted.png, shooter_f_walk_down.png

Reference: `shooter_f_attack_b.png`

> The same female musket soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact front view, walking straight toward the viewer. Row 1, the leg on the left side of the picture steps: 1 its foot just lifted off the ground; 2 its knee raised high toward the viewer, foot clearly in the air; 3 its foot set down in front, lower in the picture and larger than the other foot. Row 2, the leg on the right side of the picture steps: 4 its foot just lifted off the ground; 5 its knee raised high toward the viewer, foot clearly in the air; 6 its foot set down in front, lower in the picture and larger than the other foot. Row 2 is not a copy of row 1. She carries the musket across her body with both hands, the same way in every frame, and it does not hide the feet. Her long coat is open at the front so both legs are visible. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

In pictures 4 to 6 the musket points to the other side. `shooter_f_steps.py` gives every picture the body of picture 1.

## shooter_f_walk_up_painted.png, shooter_f_walk_up.png

Reference: `shooter_f_attack_b.png`

> The same female musket soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact back view, walking straight away from the viewer, no face visible. Row 1, the leg on the left side of the picture steps: 1 its heel just lifted off the ground; 2 its knee bent, foot clearly in the air, the sole of the shoe visible; 3 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2, the leg on the right side of the picture steps: 4 its heel just lifted off the ground; 5 its knee bent, foot clearly in the air, the sole of the shoe visible; 6 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2 is not a copy of row 1. She carries the musket across her body with both hands, the same way in every frame, and it does not hide the feet. Her long coat is open at the front so both legs are visible. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

In pictures 1 to 3 the musket points to the other side and lies across her back. `shooter_f_steps.py` gives every picture the body of picture 4.

## shooter_rich_attack.png

Reference: the first two pictures of `shooter_f_attack.png`, on white

> Same art style, outline, shading, level of detail and proportions as the reference image. A new character, clearly a different person from the poor soldier in the reference, who only shows the style, the size and how the gun is held: a rich, haughty noblewoman in her fifties, out hunting for sport. A long, proud face with a pointed nose, thin raised eyebrows, and silver-grey hair pinned up in a neat, elaborate bun at the back of her head. A small dark red three-cornered hat with a gold edge, worn straight, with one tall white feather standing up from the middle of its back. A spotless, fitted, dark red velvet hunting coat with gold buttons and gold braid, ending just above the knees and open at the front below the belt so both legs are visible, a white lace cravat, a narrow gold belt, white gloves, cream riding breeches and high, polished black boots. Her clothes are the same on the left and right side. Her weapon is a very long, slim, absurdly precious hunting gun: polished dark wood inlaid with ivory and gold, a golden clockwork lock and a long, bright steel barrel with gold rings. No bag, no pouch, no strap, no scarf, no patches, no cape. Sprite sheet of this one woman, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall, every frame an exact side view facing right. Row 1: 1 standing very upright, chin raised, the gun carried across her body with both hands, the barrel pointing to the upper right; 2 feet planted, the gun at her shoulder, aiming level to the right, one eye closed, a confident little smile; 3 the same pose just after firing, pushed back a little by the recoil. Row 2, after a miss: 4 the gun lowered and held level in front of her belly with both hands, she looks down at it in utter disbelief, eyes wide, mouth open; 5 the gun held upright beside her in one hand, its wooden end on the ground, she turns to it and scolds it with one raised finger of the other hand, eyebrows drawn together; 6 standing very upright again, eyes closed, nose high in the air, deeply offended, the gun carried across her body as in picture 1. The gun is the same gun in the same length in every picture and never points at her own face. The hat stays on her head in every picture. Light from the upper left. Transparent background, wide empty gaps between frames and rows, nothing cut off. No text, no ground shadow, no effects. No muzzle flash, no bullet, no smoke.

The wealthy Shooter of the upper districts (31 Dec 2026). The bottom row is for after a miss.

## shooter_rich_attack_b.png

Reference: the first two pictures of `shooter_rich_attack.png`, and the two standing ones of `shooter_f_attack_b.png`, on white

> The same rich noblewoman as in the first reference, unchanged in every detail, same style and proportions, now seen from the front and from behind. The second reference shows another woman; use it only for the two views and for how the gun is held when standing, not for her clothes, hat, hair or gun. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Row 1: exact front view. Row 2: exact back view, no face visible, the silver-grey bun below the hat, the white feather in the middle. In each row: frame 1 standing very upright, the gun carried across her body with both hands; frame 2 aiming; frame 3 the same pose just after firing, shoulders pushed back. In row 1, frame 1, the barrel points to the upper right of the picture; in row 2, frame 1, to the upper left. In row 1, frames 2 and 3, she aims the gun straight at the viewer and slightly down: both hands in front of the middle of her chest, one behind the other, the round muzzle pointing at us, the barrel strongly foreshortened and looking very short. In row 2, frames 2 and 3, she aims straight away from the viewer, the gun mostly hidden by her body, only the end of the barrel showing above her right shoulder. The gun never points to the left or right in frames 2 and 3. Her clothes are the same on the left and right side. No bag, no pouch, no strap, no cape. Light from the upper left. Transparent background, wide empty gaps between frames and rows, nothing cut off. No text, no ground shadow, no effects. No muzzle flash, no bullet, no smoke.

## shooter_rich_walk_right_painted.png, shooter_rich_walk_right.png

Reference: picture 1 of `shooter_rich_attack.png`, on white

> The same rich noblewoman as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the right with calm, elegant steps, back straight, chin raised. Row 1, she stands on the near leg: 1 near leg under the body, far foot just lifted behind her; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the right, heel on the ground. Row 2, the legs are swapped, she stands on the far leg: 4 far leg under the body, near foot just lifted behind her; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the right, heel on the ground. Row 2 is not a copy of row 1. The far leg is a little darker than the near leg. She carries the gun across her body with both hands exactly as in the reference, the barrel pointing to the upper right, the same way in every frame, and it does not hide the feet. Her coat is open at the front so both legs are visible. The hat with its white feather stays straight on her head. No bag, no strap, no cape. Light from the upper left. Transparent background, wide empty gaps between frames and rows, nothing cut off. No text, no ground shadow, no effects.

The bottom row repeats the top one. `shooter_rich_steps.py` poses one boot anew in 8 pictures, played 1 to 8; the game flips them for the left side.

## shooter_rich_walk_down_painted.png, shooter_rich_walk_down.png

Reference: picture 1 of `shooter_rich_attack_b.png`, on white

> The same rich noblewoman as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact front view, walking straight toward the viewer with calm, elegant steps, chin raised. Row 1, the leg on the left side of the picture steps: 1 its foot just lifted off the ground; 2 its knee raised toward the viewer, foot clearly in the air; 3 its foot set down in front, lower in the picture and larger than the other foot. Row 2, the leg on the right side of the picture steps: 4 its foot just lifted off the ground; 5 its knee raised toward the viewer, foot clearly in the air; 6 its foot set down in front, lower in the picture and larger than the other foot. Row 2 is not a copy of row 1. She carries the gun across her body with both hands exactly as in the reference, the barrel pointing to the upper right of the picture in all six frames, never to the upper left, and it does not hide the feet. The body and the face look straight toward us and are never turned to the side. Her coat is open at the front so both legs are visible. The hat with its white feather stays straight on her head. No bag, no strap, no cape. Light from the upper left. Transparent background, wide empty gaps between frames and rows, nothing cut off. No text, no ground shadow, no effects.

`shooter_rich_steps.py` puts the steps in order (2, 1, 3, 5, 4, 6) and gives every picture the body of picture 1.

## shooter_rich_walk_up_painted.png, shooter_rich_walk_up.png

Reference: picture 4 of `shooter_rich_attack_b.png`, on white

> The same rich noblewoman as in the reference, seen from behind exactly as in the reference, same clothes, same style and proportions. Now she walks straight away from the viewer with calm, elegant steps. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. In every frame her back is flat to the viewer, never turned to the left or right, no face visible. She carries the gun in front of her body with both hands exactly as in the reference: the barrel shows at the upper left of the picture, the wooden end at the lower right, the same way in all six frames, and the gun never lies across her back. Row 1, the leg on the left side of the picture steps: 1 its heel just lifted off the ground; 2 its knee bent, foot clearly in the air, the sole of the boot visible; 3 its foot set down ahead, a little higher in the picture and smaller than the other foot. Row 2, the leg on the right side of the picture steps: 4 its heel just lifted off the ground; 5 its knee bent, foot clearly in the air, the sole of the boot visible; 6 its foot set down ahead, a little higher in the picture and smaller than the other foot. Row 2 is not a copy of row 1. Her feet stay side by side under her body, never a wide stride to the side. The hat with its white feather stays straight on her head. No bag, no strap, no cape. Light from the upper left. Transparent background, wide empty gaps between frames and rows, nothing cut off. No text, no ground shadow, no effects.

Picture 6 repeats picture 3. `shooter_rich_steps.py` mirrors its legs and gives every picture the body of picture 1.

## heavy_attack.png

Reference: `walker.png`, a first Walker sheet with 24 small figures (not kept), `brute_directions.png`

> Same art style, outline, shading and level of detail as the reference images. Draw a new character, a Heavy of the city militia: a huge, wide, slow man, bigger than the brass-gauntlet brute, in riveted slate grey boiler-plate armour with a round closed helmet, dark red scarf, thick brown leather apron, and a massive long-handled iron sledgehammer with brass bands. No brass gauntlet, no tanks, no club. Sprite sheet, exactly 4 rows of 3 full-body frames, 12 figures, all the same size. Row 1: front view. Row 2: back view. Row 3: exact side view facing right. Row 4: exact side view facing left. In every row: frame 1 hammer raised high over his head with both hands; frame 2 hammer slammed onto the ground in the direction he is facing; frame 3 dazed, leaning back, knees weak, the hammer head resting on the ground. Light from the upper left. Transparent background, wide empty gaps between frames and rows, no hammer cut off or touching another figure. No text, no ground shadow, no effects. No dust, no stars.

Rows 1 and 2, frame 2 slam sideways: use `heavy_attack_b.png` for those.

## heavy_attack_b.png

Reference: `heavy_attack.png`

> The same armoured hammer soldier as in the reference, unchanged in every detail, same style and proportions. Exactly 2 full-body figures side by side, the same size. Figure 1, exact front view: he has slammed the hammer onto the ground straight in front of him, toward the viewer; the hammer head lies at the bottom of the picture, in the middle, in front of his feet, large and close to us, the handle running up to both his hands. Figure 2, exact back view, no face visible: he has slammed the hammer onto the ground straight ahead, away from the viewer; he bends forward, his body hides most of the hammer, and only part of the hammer head shows beyond his legs. The hammer never points to the left or right. Light from the upper left. Transparent background, wide empty gap between the figures. No text, no ground shadow, no effects, no dust.

The slam, front and back.

## heavy_walk_right.png

Reference: `heavy_attack.png`, `heavy_attack_b.png`

> The same armoured hammer soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the right. Row 1, he stands on the near leg: 1 near leg under the body, far foot just lifted behind him; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the right, heel on the ground. Row 2, the legs are swapped, he stands on the far leg: 4 far leg under the body, near foot just lifted behind him; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the right, heel on the ground. Row 2 is not a copy of row 1. He walks slowly and heavily and carries the big hammer over his right shoulder with his right hand, the hammer head behind his shoulder, the same way in every frame. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Edited after generating (Claude, 27 Dec 2026): frames 3 and 6 had an open helmet and brown boots; the helmet was copied from frames 2 and 5, the toe caps recoloured.

## heavy_walk_left_painted.png, heavy_walk_sides.png

Reference: `heavy_walk_right.png`

> The same armoured hammer soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the left. Row 1, he stands on the near leg: 1 near leg under the body, far foot just lifted behind him; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the left, heel on the ground. Row 2, the legs are swapped, he stands on the far leg: 4 far leg under the body, near foot just lifted behind him; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the left, heel on the ground. Row 2 is not a copy of row 1. He walks slowly and heavily and carries the big hammer over his right shoulder with his right hand, the hammer head behind his shoulder, the same way in every frame. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects. His helmet is fully closed in every frame, no mouth or chin visible, and he wears steel-plated boots in every frame.

The bottom row repeats the top one, and the feet slide. `heavy_steps.py` poses one painted leg anew in 8 pictures and flips them for the right side, so `heavy_walk_right.png` is not used any more.

## heavy_walk_down.png

Reference: `heavy_attack_b.png`, `heavy_walk_right.png`

> The same armoured hammer soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact front view, walking straight toward the viewer. Row 1, the leg on the left side of the picture steps: 1 its foot just lifted off the ground; 2 its knee raised high toward the viewer, foot clearly in the air; 3 its foot set down in front, lower in the picture and larger than the other foot. Row 2, the leg on the right side of the picture steps: 4 its foot just lifted off the ground; 5 its knee raised high toward the viewer, foot clearly in the air; 6 its foot set down in front, lower in the picture and larger than the other foot. Row 2 is not a copy of row 1. He walks slowly and heavily and carries the big hammer over his right shoulder with his right hand, the hammer head behind his shoulder, the same way in every frame. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects. His helmet is fully closed in every frame, no mouth or chin visible, and he wears steel-plated boots in every frame.

No repair needed.

## heavy_walk_up_painted.png, heavy_walk_up.png

Reference: the back view cut out of `heavy_attack_b.png`, alone on white

> The same armoured soldier as in the reference, seen from behind exactly as in the reference, same clothes, same style and proportions: steel helmet from behind, red scarf with its end hanging down his back, large scratched steel backplate, studded brown belt, short torn cloth skirt, dark trousers, brown leather boots. No apron. Now he walks straight away from the viewer. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. In every frame his back is flat to the viewer and symmetrical as in the reference, never turned to the left or right, no visor visible. His right hand holds a big hammer over his right shoulder: the hand, the shoulder and the hammer head are all on the right side of the picture, the hammer head at the upper right, the same way in every frame. His left arm hangs down on the left side of the picture. Row 1, the leg on the left side of the picture steps: 1 its heel just lifted; 2 its knee bent, the sole of the boot facing the viewer; 3 its foot set down ahead, a little higher in the picture and smaller. Row 2, the same three steps with the leg on the right side of the picture. His feet stay side by side under his body, never a wide stride to the side. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The third try. The first two, with other prompts and references, had an apron on his back, the hammer over the wrong shoulder and a body turned to the right. Picture 6 repeats picture 3; `heavy_steps.py` gives it mirrored legs. He is painted about 10% larger than on the other sheets; `sprites.json` evens that out.

## shielded_attack.png

Reference: `walker.png`, a first Walker sheet with 24 small figures (not kept)

> Same art style, outline, shading, level of detail and proportions as the reference images. Draw a different soldier of the same militia, a shield soldier WITHOUT his shield: a sturdy man in a slate grey kettle helmet with a brass rim, dark red scarf, brass-studded leather cuirass over a brown tunic, a short iron mace in his right hand. His left forearm is held bent in front of his body with an empty leather strap on it, as if carrying a shield. Sprite sheet, exactly 4 rows of 3 full-body frames, 12 figures, all the same size. Row 1: front view. Row 2: back view, no face visible. Row 3: exact side view facing right. Row 4: exact side view facing left. In every row: frame 1 standing still, mace held low; frame 2 mace raised high behind his head; frame 3 mace swung down in the direction he is facing. The mace is always in his right hand. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects. No shield anywhere.

The mace changes hands in row 4: flip row 3 for left (proposed).

## shielded_attack_b.png

Reference: `shielded_attack.png`

> The same mace soldier as in the reference, unchanged in every detail, same style and proportions, still without a shield. Sprite sheet, exactly 2 rows of 2 full-body frames, 4 figures, all the same size. Row 1: exact front view, the mace swung straight down toward the viewer, the mace head large and low in the middle of the picture; exact back view, no face visible, the mace swung straight ahead away from the viewer, arm stretched forward and up, the mace head showing above his right shoulder. Row 2, both exact side views facing left, so we see his left side and his left arm is the near one, bent in front of his body: standing still, the mace held low in his right hand on the far side, partly hidden behind his body; the mace raised high behind his head in his right hand, that arm on the far side, partly hidden behind his helmet. His left hand is always empty. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Only the front strike (row 1, frame 1) is needed; row 2 still has the mace in the wrong hand.

## shielded_walk_right_painted.png, shielded_walk_right.png

Reference: `shielded_attack.png`

> The same mace soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, walking to the right. Row 1, he stands on the near leg: 1 near leg under the body, far foot just lifted behind him; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the right, heel on the ground. Row 2, the legs are swapped, he stands on the far leg: 4 far leg under the body, near foot just lifted behind him; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the right, heel on the ground. Row 2 is not a copy of row 1. Still without a shield. The mace is in his right hand, held low; his left forearm is bent in front of his body. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The bottom row repeats the top one, and the mace swings up in pictures 3 and 6. `shielded_steps.py` poses the painted leg anew in 8 pictures, under one body. Left is right flipped (proposed).

## shielded_walk_down.png

Reference: `shielded_attack.png`, `shielded_attack_b.png`

> The same mace soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact front view, walking straight toward the viewer. Row 1, the leg on the left side of the picture steps: 1 its foot just lifted off the ground; 2 its knee raised high toward the viewer, foot clearly in the air; 3 its foot set down in front, lower in the picture and larger than the other foot. Row 2, the leg on the right side of the picture steps: 4 its foot just lifted off the ground; 5 its knee raised high toward the viewer, foot clearly in the air; 6 its foot set down in front, lower in the picture and larger than the other foot. Row 2 is not a copy of row 1. Still without a shield. The mace is in his right hand, held low; his left forearm is bent in front of his body. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

No repair needed.

## shielded_walk_up_painted.png, shielded_walk_up.png

Reference: `shielded_attack.png`, `shielded_attack_b.png`

> The same mace soldier as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact back view, walking straight away from the viewer, no face visible. Row 1, the leg on the left side of the picture steps: 1 its heel just lifted off the ground; 2 its knee bent, foot clearly in the air, the sole of the shoe visible; 3 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2, the leg on the right side of the picture steps: 4 its heel just lifted off the ground; 5 its knee bent, foot clearly in the air, the sole of the shoe visible; 6 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2 is not a copy of row 1. Still without a shield. The mace is in his right hand, held low; his left forearm is bent in front of his body. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Picture 3 has the same foot behind as picture 6; `shielded_steps.py` gives it the legs of 6, mirrored.

## shielded_shield.png

Reference: `shielded_attack.png`

> Same art style, outline and shading as the reference image. The soldier's shield alone, with no person, no hand and no arm: a tall slate grey iron shield with a thick brass rim and a round brass boss in the middle, a few dents. Sheet of 2 rows of 3 pictures, all the same size. Row 1, whole: seen from the front; seen from behind with its wooden back and two leather straps; seen from the side, narrow, its face turned to the right. Row 2, the same three views with the shield badly broken: split from the top to the middle, a large piece missing, the brass rim bent. Light from the upper left. Transparent background, wide empty gaps around every picture, no picture touching another or running off the image. No people, no readable text, no ground shadow.

From behind, the whole shield has a grey rim and the broken one a partly brass rim.

## loot_runner_run_right.png

Reference: `loot_runner_stand.png`

> The same tax auditor as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, running in a panic, body leaning forward, to the right. Row 1, he stands on the near leg: 1 near leg under the body, far foot just lifted behind him; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the right, heel on the ground. Row 2, the legs are swapped, he stands on the far leg: 4 far leg under the body, near foot just lifted behind him; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the right, heel on the ground. Row 2 is not a copy of row 1. He hugs the overstuffed briefcase to his chest with both arms, the same way in every frame. No loose flying papers, no sweat drops. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The bottom row nearly repeats the top one, which is fine from the side.

## loot_runner_run_left.png

Reference: `loot_runner_stand.png`

> The same tax auditor as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact side view, running in a panic, body leaning forward, to the left. Row 1, he stands on the near leg: 1 near leg under the body, far foot just lifted behind him; 2 far knee bent, far foot in the air passing the near leg; 3 long stride, far leg stretched forward to the left, heel on the ground. Row 2, the legs are swapped, he stands on the far leg: 4 far leg under the body, near foot just lifted behind him; 5 near knee bent, near foot in the air passing in front of the far leg; 6 long stride, near leg stretched forward to the left, heel on the ground. Row 2 is not a copy of row 1. He hugs the overstuffed briefcase to his chest with both arms, the same way in every frame. No loose flying papers, no sweat drops. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

## loot_runner_run_down.png

Reference: `loot_runner_stand.png`

> The same tax auditor as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact front view, running in a panic straight toward the viewer. Row 1, the leg on the left side of the picture steps: 1 its foot just lifted off the ground; 2 its knee raised high toward the viewer, foot clearly in the air; 3 its foot set down in front, lower in the picture and larger than the other foot. Row 2, the leg on the right side of the picture steps: 4 its foot just lifted off the ground; 5 its knee raised high toward the viewer, foot clearly in the air; 6 its foot set down in front, lower in the picture and larger than the other foot. Row 2 is not a copy of row 1. He hugs the overstuffed briefcase to his chest with both arms, the same way in every frame. No loose flying papers, no sweat drops. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

## loot_runner_run_up.png

Reference: `loot_runner_stand.png`

> The same tax auditor as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall. Every frame is an exact back view, running in a panic straight away from the viewer, no face visible. Row 1, the leg on the left side of the picture steps: 1 its heel just lifted off the ground; 2 its knee bent, foot clearly in the air, the sole of the shoe visible; 3 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2, the leg on the right side of the picture steps: 4 its heel just lifted off the ground; 5 its knee bent, foot clearly in the air, the sole of the shoe visible; 6 its foot set down ahead, higher in the picture and smaller than the other foot. Row 2 is not a copy of row 1. He hugs the overstuffed briefcase to his chest with both arms, the same way in every frame. No loose flying papers, no sweat drops. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

## wharf_ground.png

Reference: `vampire_directions.png` (style only)

> Ground textures for a game, in the same painted style as the reference, with no characters. Seen straight from above. A grid of 8 equal squares, 4 columns and 2 rows, with clear transparent gaps between them. Row 1: four variations of brown river mud with a few small stones and faint boot prints. Row 2: four variations of worn, tarred dock planks running left to right, exactly two planks per square, with iron nails. Low contrast and fairly dark, so characters stand out on top. Every square is a seamless tile. No borders, no frames, no text.

## wharf_ground_2.png

Reference: `wharf_ground.png`

> Ground textures for a game, in the same painted style as the reference. Seen straight from above. A grid of 8 equal squares, 4 columns and 2 rows, with clear transparent gaps between them. Row 1: four variations of dark wet river mud with thin shiny puddles, small shells and faint ripples, darker and wetter than the brown mud in the reference. Row 2: four variations of old slate grey stone paving, large worn slabs with thin muddy joints. Low contrast and fairly dark, so characters stand out on top. Every square is a seamless tile. No borders, no frames, no text, no objects.

Stone picture 3 is not used: its joints do not meet the others.

## wharf_water_2.png

Reference: `wharf_water.png`, `wharf_ground.png`

> Water textures for a game, in the same painted style as the references. Seen straight from above. A grid of 8 equal squares, 4 columns and 2 rows, with clear transparent gaps between them. Row 1: four variations of clear, ankle-deep river water flowing over brown mud and pebbles, the riverbed clearly visible, so it plainly looks safe to walk through. Row 2: four variations of deep, dark blue-green river water with slow ripples, no bottom visible. Low contrast. Every square is a seamless tile. No shore, no foam edge, no borders, no text.

Used for the rivers' bed (row 1) and deep water (row 2, picture 2) in `river.gdshader`; the rest repeats too plainly.

## wharf_edges.png

Reference: `wharf_ground.png`, `wharf_water.png`

> Edge strips for a game's ground, in the same painted style as the references. Seen from above at a slight angle. Four separate long horizontal strips, one above the other, each running the full width of the image, with wide transparent gaps between them. Strip 1: the front edge of a tarred timber quay, plank ends and a dark beam, dropping a short way to mud. Strip 2: a low kerb of worn slate grey stone meeting brown mud. Strip 3: a muddy river bank, brown mud above, running out raggedly into thin white foam and transparency below. Strip 4: a dark timber beam with iron bolts, the outer edge of a wooden bridge. Each strip repeats seamlessly from left to right. No text, no objects, no plants higher than the strip.

Used: the quay's edge and the kerb. The river bank (strip 3) repeats too plainly and is drawn by the river shader instead; the bridge edge (strip 4) is not used.

## wharf_walls.png

Reference: `wharf_kit.png`, `wharf_ground.png`

> Wall strips for a game, in the same painted style as the references. Seen straight on from slightly above. Three separate long horizontal strips, one above the other, each running the full width of the image, with wide transparent gaps between them. Strip 1: a low retaining wall of slate grey blocks with tarred timber posts and iron clamps. Strip 2: a low, wet sea wall of dark stone with green algae and a flat top. Strip 3: a low edge of rough brown cliff rock. All three strips are the same height and repeat seamlessly from left to right. No text, no doors, no plants.

The cliff is turned to stand on the west side.

## wharf_stairs.png

Reference: `wharf_kit.png`, `wharf_ground.png`

> Same art style, outline, shading and level of detail as the reference images. Parts of a stone stair and a timber bridge for a game, seen from the front and above. Sheet of 2 rows. Row 1, 3 pictures: a wide straight flight of worn slate grey stone steps, all steps horizontal, repeating seamlessly from top to bottom; a low stone side wall for the left side of that stair, running straight up; the same side wall for the right side. Row 2, 3 pictures: a wide bridge deck of tarred planks lying across, repeating seamlessly from left to right; one straight section of wooden bridge railing seen from the front, repeating seamlessly from left to right; one sturdy railing end post with a brass cap. Light from the upper left. Transparent background, wide empty gaps around every picture, no picture touching another or running off the image. No people, no readable text, no ground shadow.

The flight narrows toward the top; `ground_tiles.py` straightens it step by step. Used: the steps and the end post. Not used: the two side walls (drawn at an angle), the deck (narrows; the quay planks serve) and the railing (seen from the front, but the bridge's sides run up the screen).

## great_falls_rock.png

Reference: `wharf_water.png`, `wharf_kit.png`

> Same art style, outline, shading and level of detail as the reference images. The dry rock face behind a great waterfall, seen straight on from slightly above. Wide and low: 5 units wide, 3 units tall. Dark wet cliff rock with moss on both sides. In the middle third a wide, shallow, dark alcove, closed by a row of thick iron prison bars set into the stone, with a plain barred door in the exact middle. Along the left side of the alcove a narrow, flat stone ledge that a person can walk on. An empty, damp stone basin along the bottom. No water flowing anywhere. Light from the upper left. Transparent background, wide empty gaps around every picture, no picture touching another or running off the image. No people, no readable text, no ground shadow.

In the game since 28 Dec 2026 (`falls_art.py`). Its sides are cut along the painted cracks and melt into the cliff (`cliff_art.py`); what reaches onto the quay is solid.

## great_falls_water.png

Reference: `wharf_water.png`

> Same art style, outline, shading and level of detail as the reference images. Parts of a great waterfall for a game, water only, no rock. Seen straight on. Sheet of 4 separate pictures. Picture 1, the largest: a broad rectangular curtain of falling blue-green water with white streaks, repeating seamlessly from top to bottom and with ragged left and right edges. Picture 2: a band of white foam and spray for the foot of the falls, as wide as the curtain. Picture 3: three thin, separate trickles of water falling straight down. Picture 4: a small, narrow waterfall, for a side wall, falling straight down. Light from the upper left. Transparent background, wide empty gaps around every picture, no picture touching another or running off the image. No people, no readable text, no ground shadow.

In the game since 28 Dec 2026 (`falls_art.py`). The curtain did not repeat; the script makes it.

## kit_walls_timber.png

Reference: `wharf_kit.png`

> Same art style, outline, shading and level of detail as the reference image. Building blocks for a game: wall pieces only, seen exactly straight on, flat, no perspective. A grid of 8 equal square blocks, 4 columns and 2 rows, wide empty gaps between them. Every block is a full square, completely filled from edge to edge, all exactly the same size. Row 1, dark tarred vertical planks with one horizontal beam along the top edge and one along the bottom edge: left end piece with a thick corner post on its left side; plain middle piece; second middle piece with a few patched boards; right end piece with a thick corner post on its right side. Row 2, the same four pieces in stained cream plaster with dark timber framing. In each row the beams are at the same height in all four blocks, so any block fits seamlessly beside any other. Light from the upper left. Transparent background. No doors, no windows, no roof, no ground, no shadow outside the blocks, no text.

## kit_roofs_slate.png

Reference: `wharf_kit.png`, `kit_walls_timber.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: roof pieces only, the front slope of a roof seen straight on from slightly above, no perspective. A grid of 8 equal square blocks, 4 columns and 2 rows, wide empty gaps between them, all exactly the same size. Row 1, blue-grey slate shingles with a dark wooden ridge beam along the top edge and a straight row of eaves along the bottom edge: left end piece, its left side finished with a wooden edge board and hanging over a little; plain middle piece; second middle piece with missing and patched shingles; right end piece, its right side finished with a wooden edge board. Row 2, the same four pieces in rusty corrugated tin sheets, badly nailed. The sides of the pieces are vertical, not slanted. In each row the ridge, the rows of shingles and the eaves are at the same height in all four blocks, so any block fits seamlessly beside any other. Light from the upper left. Transparent background. No walls, no windows, no chimneys, no ground, no shadow outside the blocks, no text.

## carriage.png

Reference: `wharf_props.png`, `brute_directions.png`

> Same art style, outline, shading and level of detail as the reference images. A black lacquered city coach with polished brass trim, brass lamps, dark red curtains and big spoked wheels, with one sturdy brown horse harnessed in front. Exact side view, the horse on the left, facing left. Standing still. The driver's seat is empty. Light from the upper left. Transparent background, wide empty gaps around every picture, no picture touching another or running off the image. No people, no readable text, no ground shadow.

In the game as `citadel_coach`, at every stop in the Citadel.

## kit_walls_stone.png

Reference: `wharf_kit.png`, `kit_walls_timber.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: wall pieces only, seen exactly straight on, flat, no perspective. A grid of 8 equal square blocks, 4 columns and 2 rows, wide empty gaps between them. Every block is a full square, completely filled from edge to edge, all exactly the same size. Row 1, large old slate grey cut stones: left end piece with big corner stones on its left side; plain middle piece; second middle piece with cracks and a little moss; right end piece with big corner stones on its right side. Row 2, poor crooked walls nailed together from mismatched boards of different colours and patches of rusty tin, with one straight horizontal beam along the top edge: left end piece with a corner post on its left side; middle piece; a different middle piece; right end piece with a corner post on its right side. In each row the joints and beams meet, so any block fits seamlessly beside any other. Light from the upper left. Transparent background. No doors, no windows, no roof, no ground, no shadow outside the blocks, no text.

## kit_roofs_2.png

Reference: `wharf_kit.png`, `kit_roofs_slate.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: roof pieces only, seen straight on from slightly above, no perspective. A grid of 8 separate pieces, 4 columns and 2 rows, wide empty gaps between them. Row 1, four equal square blocks of an old green copper sheet roof with a ridge along the top edge and straight eaves along the bottom edge: left end piece with a finished left side; plain middle piece; second middle piece with dents and dark streaks; right end piece with a finished right side. The sides are vertical, and any block fits seamlessly beside any other. Row 2: a triangular gable front with dark timber and a blue-grey slate edge, as wide as one block; a small slate dormer with one dark window; a crooked brick chimney; a thin bent tin stovepipe with a little hat. Light from the upper left. Transparent background. No walls, no smoke, no ground, no shadow outside the pieces, no text.

## kit_doors.png

Reference: `wharf_kit.png`, `kit_walls_timber.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: closed doors only, each with its own frame, seen exactly straight on, no perspective. A grid of 8 separate doors, 4 columns and 2 rows, wide empty gaps between them, all the same height and standing on the same line in each row. Row 1: a plain tarred plank door with iron hinges; a neat green-painted door with a brass knob; a dark door in an arched grey stone surround; a crooked door patched with boards and tin. Row 2: a heavy official double door with iron studs; a plain, perfectly straight, well-made light wooden door; a narrow red door that is a little too small; a narrow blue door hanging askew in its frame. Light from the upper left. Transparent background. No wall around the frames, no steps, no ground, no shadow outside the doors, no text.

## kit_windows.png

Reference: `wharf_kit.png`, `kit_walls_timber.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: windows only, each with its own wooden or stone frame, seen exactly straight on, no perspective. A grid of 8 separate windows, 4 columns and 2 rows, wide empty gaps between them. Row 1: a small square window with four panes, warm yellow light inside; the same window, unchanged, dark; a wide window with open wooden shutters, warm light inside; the same window with its shutters closed. Row 2: a tiny crooked window with warm light; a tiny round window, dark; a tall official window in a grey stone frame with closed green shutters; a barred window, dark. Light from the upper left. Transparent background. No wall around the frames, no ground, no glow or shadow outside the windows, no text.

## kit_parts.png

Reference: `wharf_kit.png`, `kit_walls_timber.png`, `kit_walls_stone.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game, seen exactly straight on, no perspective. 8 separate pieces in 2 rows, wide empty gaps between them. Row 1, four long low horizontal strips, each repeating seamlessly from left to right: a thick straight dark timber beam; a low base of rough grey stones for the foot of a wall; a sagging striped cloth awning in faded dark red; a band of wet mud and green algae with a ragged upper edge, to lie over the foot of a wall. Row 2: a small round grey stone pillar with a square top and foot; a thick dark timber post; a tiny crooked wooden staircase going up to the right; a short straight wooden ladder. Light from the upper left. Transparent background. No walls, no doors, no people, no ground, no shadow outside the pieces, no text.

## kit_signs.png

Reference: `wharf_kit.png`, `wharf_props.png`

> Same art style, outline, shading and level of detail as the reference images. Details to hang on or stand against house fronts in a game, seen straight on, no perspective. A grid of 8 separate pieces, 4 columns and 2 rows, wide empty gaps between them. Row 1: a blank wooden sign hanging from an iron rod; a blank notice board; a blank stone coat of arms; one perfect rope knot in a gilded picture frame. Row 2: a row of dried eels hanging from a wooden rail; a wooden barrel with eel tails poking out; a row of thick rope coils on iron hooks; a washing line with a sock and a shirt. Light from the upper left. Transparent background. No walls, no people, no ground, no shadow outside the pieces, no readable text.

## citizen_eel_seller_painted.png, citizen_eel_seller.png

Reference: `walker.png`, `walker_attack_b.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A stout old woman who sells eels, poor but proud: faded blue headscarf, wet grey apron over a brown dress that ends above her ankles, rolled-up sleeves, wooden clogs. She balances a wide, flat basket full of eels on top of her head and steadies it with both hands, the same way in every frame. Sprite sheet of this one woman, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other shoe visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long stride, the near leg stretched forward, the far leg back; 3 a long stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The left row's third picture faced right, and both strides from the side were the same. Repaired by `people_steps.py`.

## citizen_mudlark_painted.png, citizen_mudlark.png

Reference: `walker.png`, `walker_attack_b.png`, `citizen_eel_seller.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A skinny teenage boy who searches the river mud for things to sell: messy sandy hair, patched shirt far too big for him, trousers rolled up to the knees, bare feet, mud up to his knees. A big round sieve is strapped flat on his back like a shield; from the front only its rim shows behind his shoulders. Both hands are empty. Sprite sheet of this one boy, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other foot visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long stride, the near leg stretched forward, the far leg back; 3 a long stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The second step repeated the first in every row. Repaired by `people_steps.py`.

## citizen_bargee_painted.png, citizen_bargee.png

Reference: `walker.png`, `walker_attack_b.png`, `citizen_eel_seller.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A broad, bearded bargeman: dark red knitted cap, thick grey beard, striped shirt, wide brown trousers with braces, heavy boots. A thick coil of rope hangs around his neck and lies on his chest, the same way in every frame. Both hands are empty, his arms swing a little as he walks. Sprite sheet of this one man, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other shoe visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long stride, the near leg stretched forward, the far leg back; 3 a long stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The second step turned to the side from the front and repeated the first from the back; from the side only the arms changed. Repaired by `people_steps.py`.

## citizen_net_mender_painted.png, citizen_net_mender.png

Reference: `walker.png`, `walker_attack_b.png`, `citizen_eel_seller.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A tall, thin woman who mends nets: long face, grey hair in a tight bun with a big wooden net needle stuck through it, plain slate blue dress that ends above her ankles, worn boots. A heavy brown fishing net with cork floats lies over both her shoulders like a short cape. Both hands hold its front edges together, the same way in every frame. Sprite sheet of this one woman, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other shoe visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long stride, the near leg stretched forward, the far leg back; 3 a long stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Both strides from the side had the same leg in front. Repaired by `people_steps.py`.

## citizen_dock_clerk_painted.png, citizen_dock_clerk.png

Reference: `walker.png`, `walker_attack_b.png`, `citizen_eel_seller.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A small, stiff dock clerk: black bowler hat, small moustache, white shirt with black sleeve garters, dark waistcoat, narrow grey trousers, polished shoes. He holds a wooden clipboard with both hands close in front of his nose and reads while he walks, the same way in every frame; from behind only his elbows show. Sprite sheet of this one man, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other shoe visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a short, stiff stride, the near leg forward, the far leg back; 3 the same stride with the far leg forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No readable text, no ground shadow, no effects.

The second step turned to the side from the front and repeated the first in the other rows. Repaired by `people_steps.py`.

## citizen_night_wanderer_painted.png, citizen_night_wanderer.png

Reference: `walker.png`, `walker_attack_b.png`, `citizen_eel_seller.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A lost old man at night: long white nightshirt that ends below the knees, open brown overcoat, drooping nightcap, bare thin shins, slippers. An unlit brass lantern hangs on a cord on his chest and gives no light. He stretches both arms out in front of him to feel his way, eyes squinting, the same way in every frame. Sprite sheet of this one man, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other slipper visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a small, careful stride, the near leg forward, the far leg back; 3 the same stride with the far leg forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

The second step turned to the side from the front, and both strides from the side were the same. Repaired by `people_steps.py`.

## whipple_painted.png, whipple.png

Reference: `walker.png`, `walker_attack_b.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A dignified coachman: very tall black top hat, grey side whiskers, long black coat with brass buttons and a dark red collar, white gloves, polished black boots. He holds a long, thin coach whip upright in front of him with both hands, the same way in every picture except the last one. Sprite sheet of this one man, unchanged in every picture, 2 rows, 5 full-body figures, all the same size, each at least 300 pixels tall, always standing still, feet together. Row 1, 3 figures: exact front view; exact back view, no face visible; exact side view facing right. Row 2, 2 figures: exact side view facing left; exact front view again, one arm raised high and waving, the whip in the other hand. Light from the upper left. Transparent background, wide empty gaps between figures and rows. No text, no ground shadow, no effects.

From the front and back he holds the whip in his right hand only, which is fine. `whipple_wave.py` adds two more waving pictures.

## dossie.png

Reference: `walker.png`, `brute_directions.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A cheerful, small tour-guide automaton made of brass: round head with a painted smile, barrel-shaped body with a dark red sash, two thin arms spread in welcome, and one single wheel instead of legs. A small plain red flag on a thin pole is fixed upright to the middle of her back. Sprite sheet of this one automaton, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, rolling toward the viewer: 1 standing still, upright; 2 rolling, leaning into the movement; 3 rolling, leaning, the spokes of the wheel turned further. Row 2: exact back view, no face visible, rolling away: the same three poses. Row 3: exact side view facing right: 1 standing still, upright; 2 rolling, leaning forward; 3 rolling, leaning forward, the spokes of the wheel turned further. Row 4: exact side view facing left, the same three poses. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

In the game through `dossie_art.py`, which writes `dossie_roll.png`, `dossie_truth.png` and `dossie_lies.png`. The wheel is the same in all three pictures from the side, so the script turns it. From the front and back picture 3 turns the wheel to the side, as if she steered; it is not used, and she tilts from side to side instead. After the tour her flag is black, or she winks. `target_height` counts the flag.

## miller_painted.png

Reference: `walker.png`, `walker_attack_b.png`, `citizen_eel_seller.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A stooped old miller: flat cap, floury white beard, flour-white apron over a brown shirt, heavy shoes, flour dust all over him. Both hands are empty. Sprite sheet of this one man, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other shoe visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long stride, the near leg stretched forward, the far leg back; 3 a long stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

In the game. From the side both strides had the same leg in front: repaired by `people_steps.py`, which writes `miller.png`.

## wharf_travel.png

Reference: `wharf_props.png`, `wharf_kit.png`

> Same art style, outline, shading and level of detail as the reference images. Parts of a clockwork funicular railway and a goods lift for a game, seen from the front and slightly above. Sheet of 2 rows of 3 pictures. Row 1: a small funicular station, a timber platform with a brass-trimmed canopy and a big gear wheel; an ornate dark red and brass funicular car with windows; one straight upright section of double rail track on timber sleepers, repeating seamlessly from top to bottom. Row 2: one tall timber trestle that holds the track up; a rough timber goods hoist with ropes and pulleys, its iron gate shut; the same hoist, unchanged, with its gate open and the platform empty. Light from the upper left. Transparent background, wide empty gaps around every picture, no picture touching another or running off the image. No people, no readable text, no ground shadow.

Pictures: station, car, track; trestle, hoist shut, hoist open. In the game: the station and the track (`funicular_art.py`). The car and the trestle run diagonally and are replaced by `wharf_travel_2.png`. The two hoists are in the game too (`quay_art.py`).

## wharf_travel_2.png

Reference: `leaky_ledger_front_idle.png` (its straight view), `wharf_travel.png` (colours and design only)

> Same art style, outline, shading and level of detail as the reference images. Two separate pictures for a game, side by side, both seen exactly from the front, straight on, like the house front in the first reference, only slightly from above. No perspective and not turned: the left and right sides of both objects are never visible, all posts are exactly vertical, all beams, floors and roof edges are exactly horizontal, and both objects are symmetrical. Do not copy the slanted angle of the second reference, only its colours and design. Picture 1: the narrow front end of an ornate funicular railway car, dark red with brass trim: a gently curved dark red roof with a brass edge, of which a narrow strip of the top is visible, three front windows with dark glass, one round brass lamp in the middle below them, a small open front platform with a low brass railing, and a dark iron bumper beam with two round buffers at the bottom. Below it only the lower edges of two wheels, one on the left and one on the right, as far apart as the rails of a track running straight toward the viewer. The car is a little taller than wide. Picture 2: one tall timber trestle that will carry a railway track: two thick upright posts, joined by three horizontal beams with crossed braces between them, iron plates and bolts at the joints, each post standing on a grey stone block, and one wide, flat, heavy beam lying across the top. No rails, no sleepers and no track on it. The trestle is about one and a half times as tall as wide, and the gaps between its timbers are completely empty and transparent. Both objects are equally wide and stand on the same line. Light from the upper left. Transparent background, wide empty gaps around both pictures, not touching each other or running off the image. No people, no readable text, no ground, no ground shadow.

In the game (`funicular_art.py`). The trestle's lower storey is taken out, or the track would hang half a screen high.

## kit_posts.png

Reference: `kit_signs.png`, `kit_parts.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: single pieces to fix onto wooden posts, seen exactly straight on, flat, no perspective. A grid of 8 separate pieces, 4 columns and 2 rows, wide empty gaps between them. Row 1: one blank wooden direction board, its right end cut to a point; one framed city map, only faint shapes without letters; one blank sheet of official paper with a red wax seal, held by two nails; one tiny gabled shingle roof that sits on top of a post. Row 2: one blank rectangular wooden board hanging from two short iron chains; one long low horizontal wooden barrier bar; one iron bracket that joins a post to a beam; one straight upright length of heavy brass clockwork chain, repeating seamlessly from top to bottom. One single object in every cell. Light from the upper left. Transparent background. No posts, no people, no ground, no shadow outside the pieces, no readable text.

In the game: all 8 pieces. The hanging board and the barrier bar at the funicular's closed lower station; the rest, and the board again, in the signs, the camp gate and the Tally's chains (`quay_art.py`).

## kit_track_end.png

Reference: `wharf_travel_2.png`, `kit_parts.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: one low, heavy railway buffer stop that stands across the end of a track and stops a funicular car, shown in two views side by side. Both are seen exactly straight on, only slightly from above, so that a narrow strip of the top is visible. No perspective and not turned: the left and right side faces are never visible, all posts are exactly vertical, all beams are exactly horizontal, and both pictures are symmetrical. The buffer stop: one thick horizontal beam of dark timber, painted dark red and worn, with brass bands at both ends, bolted to two short, thick, dark timber posts with iron plates and big bolts, standing on one long, low sill of slate grey stone blocks with a straight lower edge. Low and wide: about two and a half times as wide as it is tall. Picture 1, the back, the side away from the car: the plain back of the beam with a row of iron bolts, and behind each post a short, thick timber support coming straight toward the viewer, ending in an iron shoe on the stone sill. No buffers visible. Picture 2, the front, the side that faces the car: two large round iron buffers with brass rims on short thick springs, fixed to the beam, one on the left and one on the right, as far apart as the two round buffers of the car in the first reference. Both pictures show the same object, exactly the same size, standing on the same line. Light from the upper left. Transparent background, wide empty gap between the pictures, not touching each other or running off the image. No car, no rails, no sleepers, no lamp, no sign, no people, no readable text, no ground, no ground shadow.

In the game: both (`funicular_art.py`). The painted original is `kit_track_end_painted.png`; Claude took away its stone base and slanted supports, shortened its legs and made the red beam brown, a version the user chose (31 Dec 2026).

## wharf_kit.png, wharf_props.png, wharf_water.png

The user's own sheets: building and quay pieces, props, water. Prompts not
recorded. The driftwood, lilies, flotsam and weed in the rivers are from `wharf_water.png`, and so is
the bank on both sides of them (second row, first picture). The Leaky Ledger's front is put together from `wharf_kit.png`.

## The Brute: brute_stand_*.png, brute_walk_<direction>_6_painted.png, brute_punch_*_new.png

29 Dec 2026, all twelve poses in one style. The prompts are in the Project's "Brute
Redraw Prompts" (front, back, three punches) and "Brute Side Redraw Prompts" (sides,
left punch). `brute_steps.py` repairs the walks; the rest is used as painted.

## vampire_walk_<direction>_6_painted.png, vampire_walk_<direction>_6.png

29 Dec 2026. The prompts are in the Project's "Hero Walk Prompts". Repaired by
`vampire_steps.py` (its head says what was wrong). The standing pictures are still
those of `vampire_walk_fixed.png`.

## brute_*.png, vampire_*.png

December 2026, before prompts were recorded.

## eel_seller_empty_painted.png, eel_seller_empty.png

Reference: `citizen_eel_seller.png`

> The same old woman as in the reference, unchanged in every detail, same style, same size, same proportions and the same poses. Only one thing is different: the wide, flat basket on top of her head is completely empty, no eels in it and none hanging over its edge, only the bare woven wicker and its low rim. She steadies it with both hands, the same way in every frame. Sprite sheet of this one woman, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other shoe visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long stride, the near leg stretched forward, the far leg back; 3 a long stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No eels, no fish, no text, no ground shadow, no effects.

The left row's third picture faced right, and both strides from the side were the same. Repaired by `people_steps.py`: the left row is the right one flipped.

## eel_seller_catch.png

Reference: `citizen_eel_seller.png`, `eel_seller_empty.png`

> The same old woman as in the references, unchanged in every detail, same style and proportions, but without the basket on her head: her faded blue headscarf is fully visible. She catches fish with her bare hands, but no fish is ever visible: her hands are empty in every picture. Sprite sheet, exactly 3 rows, 7 separate pictures. Rows 1 and 2, 3 pictures each, six full-body figures of this one woman, all at the same scale, exact side view facing right, feet planted apart and on the same line in each row. Row 1: 1 standing upright, looking down at the ground in front of her, hands ready; 2 bent forward at the hips, both hands stretched down to the ground in front of her feet, waiting, fingers open; 3 the same bent pose, both hands snapped shut, elbows pulled up a little, gripping. Row 2: 4 half upright, both arms stretched forward to the right at belly height, clear of her body, one hand a little above the other, both closed as if gripping something slippery; 5 the same grip in the same place, she leans back and squints as if it were wriggling; 6 standing upright, both hands raised together in front of her at chest height, closed as if holding something up by its end, with a proud little smile. Nothing in her hands, and empty space below them. Row 3, no person, 1 picture: her wide, flat wicker basket alone, standing on the ground, completely empty, seen from the front and slightly above, so that its inside is clearly visible behind the front rim. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No fish, no eels, no water, no splashes, no text, no ground shadow, no effects.

Used as painted. The game puts the fish into her hands and flips her for the left.

## eel_seller_dip.png

Reference: `eel_seller_catch.png`

> The same old woman as in the reference, unchanged in every detail, same style and proportions: faded blue headscarf, brown dress, grey apron, rolled-up sleeves, wooden clogs, no basket on her head. She catches fish with her bare hands, but no fish is ever visible: her hands are empty in every picture. Sprite sheet, exactly 1 row of 3 full-body figures of this one woman, all at the same scale, each at least 300 pixels tall, exact side view facing right, feet planted apart, all soles on the same horizontal line. In pictures 1 and 2 she squats low, knees deeply bent, back leaning forward, head low, both arms stretched straight down in front of her clogs. Her hands are the lowest part of the picture: they are clearly lower than her ankles and reach down to the line of her soles, a hand's width in front of her toes. 1 waiting, both hands on that line, fingers open and spread, looking down at them; 2 the same squat, both hands on that line, snapped shut and gripping, shoulders tense; 3 rising, knees still bent, both closed hands pulled up to the height of her knees, close together, arms straight, leaning back a little against a weight. Nothing in her hands, and empty space around them. Light from the upper left. Transparent background, wide empty gaps between the figures. No fish, no eels, no water, no splashes, no text, no ground shadow, no effects.

Used as painted, at the size of `eel_seller_catch.png`. The game draws the water over her hands.

## fish_held.png

Reference: `fish_eel.png`, `fish_trout.png`, `fish_roach.png`, `eel_seller_catch.png`

> Same art style, outline, shading and level of detail as the reference images. The three river fish from the references, with the same colours and markings, but now taken out of the water and seen exactly from the side, no longer from above: one eye, one side of the body, the pale belly and the closed fins are visible. Each fish hangs straight down as if an invisible hand held it just behind the head: head at the top, tail at the bottom, heavy and wet, with a few small highlights. Sprite sheet, exactly 3 rows of 3 separate pictures, 9 fish, each at least 250 pixels long. Row 1: the long, thin olive green eel. Row 2: the plump brown trout with dark spots. Row 3: the slim silver roach with orange-red fins. In each row all three are the same size, with the head in the same place and pointing up, and the belly to the left: 1 hanging limp and almost straight; 2 struggling, the lower half of the body bent strongly to the left, the tail flicked up, mouth open; 3 struggling, the lower half of the body bent strongly to the right, the tail flicked up, mouth open. Pictures 2 and 3 of a row are never copies of each other. Bold, simple shapes, easy to recognise at a very small size. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No hands, no hook, no line, no water, no drops, no text, no shadow, no effects.

Used as painted; `eel_lady_art.py` cuts it into one strip per fish.

## eel_seller_net_painted.png, eel_seller_net.png

Reference: `eel_seller_catch.png`, `citizen_net_mender.png` (the net)

> The same old woman as in the first reference, unchanged in every detail, same style and proportions, no basket on her head. She fishes with a small round brown throwing net with cork floats, made like the net in the second reference. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all at the same scale, exact side view facing right, feet planted apart and on the same line in each row. Row 1: 1 standing, the net gathered in both hands in front of her; 2 body turned back, the net swung behind her, ready to throw; 3 the throw, both arms stretched forward to the right, the net just leaving her hands and opening. Row 2: 4 leaning back, both hands pulling a tight rope that leads down to the ground in front of her, the net not visible; 5 hauling, the heavy, closed net halfway up in front of her; 6 standing upright, holding up the closed, bulging net, very pleased. The net is so thick and folded that nothing inside it can be seen; no fish is visible anywhere. Nothing touches the edge of the image. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No water, no splashes, no text, no ground shadow, no effects.

Used as painted. `eel_lady_art.py` moves the flying net of picture 3 to a row of its own, so the game can move it (`eel_net`). The game flips her for the left.

## fish_trout.png

Reference: `citizen_eel_seller.png` (style), `wharf_water_2.png` (colours)

> Same art style, outline, shading and level of detail as the reference images. A plump brown river trout, seen from straight above, looking down on its back: olive brown back with dark spots, paler golden sides just visible, two small side fins spread out, a broad tail. A little lighter than the dark river water in the reference, so it stands out on it. Bold, simple shape, easy to recognise at a very small size. Sprite sheet of this one fish, exactly 4 rows of 3 pictures, 12 fish, all the same size, each at least 200 pixels long. Row 1: the head points exactly to the right. Row 2: the head points exactly to the left. Row 3: the head points exactly to the top of the picture. Row 4: the head points exactly to the bottom of the picture. In each row: 1 body straight; 2 swimming, the tail bent to one side; 3 swimming, the tail bent to the other side. Pictures 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No water, no ripples, no bubbles, no text, no shadow, no effects.

Used as painted.

## fish_roach.png

Reference: `fish_trout.png`, `wharf_water_2.png` (colours)

> Same art style, outline, shading, level of detail and view from above as the fish in the first reference, but a clearly different kind of fish. A small, slim silver roach, seen from straight above, looking down on its back: blue-grey back, bright silver sides, small orange-red fins, a forked tail. Bold, simple shape, easy to recognise at a very small size. Sprite sheet of this one fish, exactly 4 rows of 3 pictures, 12 fish, all the same size, each at least 200 pixels long. Row 1: the head points exactly to the right. Row 2: the head points exactly to the left. Row 3: the head points exactly to the top of the picture. Row 4: the head points exactly to the bottom of the picture. In each row: 1 body straight; 2 swimming, the tail bent to one side; 3 swimming, the tail bent to the other side. Pictures 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No water, no ripples, no bubbles, no text, no shadow, no effects.

Used as painted.

## fish_eel_painted.png, fish_eel.png

Reference: `citizen_eel_seller.png` (her eels), `fish_trout.png`

> Same art style, outline, shading, level of detail and view from above as the fish in the second reference. A long, thin river eel like the ones in the basket in the first reference, seen from straight above, looking down on its back: smooth olive green back, a thin yellowish edge along both sides, a small pointed head, a tail that ends in a point. Light enough to stand out on dark river water. Bold, simple shape, easy to recognise at a very small size. Sprite sheet of this one eel, exactly 4 rows of 3 pictures, 12 eels, all the same size, each at least 200 pixels long, never curled up. Row 1: the head points exactly to the right. Row 2: the head points exactly to the left. Row 3: the head points exactly to the top of the picture. Row 4: the head points exactly to the bottom of the picture. In each row: 1 body almost straight; 2 swimming, the body in a gentle S-shaped wave; 3 swimming, the same wave mirrored, bending the other way. Pictures 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No water, no ripples, no bubbles, no text, no shadow, no effects.

Both swimming pictures in the left row bent the same way, and the eel was as dark as the river. `eel_lady_art.py` flips the right row for it and makes the eel lighter.

## kit_cliff.png

Reference: `great_falls_rock.png` (the rock itself), `kit_walls_stone.png` (only the grid)

> Same art style, outline, shading, colours and level of detail as the rock in the first reference image. Building blocks for a game: pieces of a high natural cliff that divides a lower city from an upper city, seen exactly straight on, only slightly from above, no perspective, never turned to the side. A grid of 8 equal square blocks, 4 columns and 2 rows, wide empty gaps between them, all exactly the same size. The rock is dark grey-brown stone in large, angular, cracked slabs with a little brown and green moss. Row 1, the upper half of the cliff: along the top edge a narrow, nearly level strip of flat ground is visible, trodden earth with a few tufts of short grass, ending in a broken rocky brink, and below the brink the steep rock face. Left end piece, its left side a rough, natural broken edge; plain middle piece; a clearly different second middle piece with a deep vertical crack and one jutting ledge; right end piece, its right side a rough, natural broken edge. Row 2, the lower half of the same cliff, the same four pieces in the same order: steep rock face that gets a little darker toward the bottom, standing on a nearly straight foot with a few boulders and loose stones in front of it. The middle pieces are completely filled with rock from the left edge to the right edge. The brink is at the same height in all four blocks of row 1 and the foot is at the same height in all four blocks of row 2. Rock of the same brightness and the same size of slabs meets at every joining edge, so any block fits seamlessly beside any other in its row, and every block of row 1 fits seamlessly on top of the block below it. No single stone stands out so much that a repeat would be noticed. Light from the upper left. Transparent background. No water, no caves, no buildings, no walls of cut stone, no stairs, no trees, no people, no ground in front of the cliff, no shadow outside the blocks, no text.

In the game since 29 Dec 2026 (`cliff_art.py`). The painted earth at the foot fades out by script.

## kit_cliff_2.png

Reference: `kit_cliff.png`, `great_falls_rock.png`

> Same art style, outline, shading, colours and level of detail as the cliff in the first reference image. Building blocks for a game: single pieces to place on and in front of that cliff, seen exactly straight on, only slightly from above, no perspective, never turned to the side. A grid of 8 separate pieces, 4 columns and 2 rows, wide empty gaps between them. Row 1, four bare rock peaks that rise from the top of the cliff, each with a broad, ragged foot: one tall, pointed peak; one double peak with a deep notch between its two tips; one low, broad, jagged peak; one slender rock needle leaning a little to the right. Row 2: one large pile of fallen boulders; one long, low row of loose stones; one square block of cliff face, completely filled from edge to edge, dark and wet with thin trickles of water and green algae; one square block of cliff face, completely filled from edge to edge, shored up with old tarred timber beams, iron clamps and a patch of grey cut stone. Light from the upper left. Transparent background. No snow, no waterfall, no buildings, no trees, no people, no ground, no shadow outside the pieces, no text.

In the game since 29 Dec 2026, but for the pile of boulders and the row of stones. The peaks came with a ledge under them; the script takes it off.

## kit_gates.png

Reference: `kit_cliff.png` (the rock around it), `kit_doors.png` (stone and wood)

> Same art style, outline, shading, colours and level of detail as the reference images. Building blocks for a game: city gates built into a natural cliff, seen exactly straight on, only slightly from above, no perspective, never turned to the side. 4 separate pictures in 2 rows, wide empty gaps between them. Row 1, the great main gate of a proud old clockwork city, twice: a wide, high round arch of large grey cut stones, flanked by two short, strong square stone towers with flat tops, a big brass gear wheel set into the stone above the arch, two small brass lanterns with warm light beside the opening. First picture: both heavy timber gate wings, with iron bands and brass studs, standing wide open against the inside walls, and behind them a dark tunnel in which the first broad stone steps lead upward. Second picture: exactly the same gate, unchanged, with both wings closed. Row 2, a small side gate, twice: a simple round arch of worn grey stones just wide enough for a cart, one small brass lantern above it. First picture: its single heavy timber door standing open inward, and behind it a dark tunnel in which narrow stone steps lead upward. Second picture: exactly the same small gate, unchanged, with its door closed. A few rough natural rocks of the cliff overlap the outer edges of the stonework, so that every gate looks built into the rock. Every gate stands on an exactly horizontal line. The great gate is about one and a half times as wide as it is high; the small gate is a little higher than it is wide. Light from the upper left. Transparent background. No people, no flags, no coats of arms, no trees, no ground in front of the gates, no shadow outside the pictures, no text.

In the game since 29 Dec 2026 without doors and without the dark tunnel (user): the script cuts the arch open and the steps of `wharf_stairs.png` show behind it. The closed gates are not used.

## kit_cave.png

Reference: `kit_cliff.png`, `kit_cliff_2.png`

> Same art style, outline, shading, stone shapes, grey colours and level of detail as the reference images. Building blocks for a game: pieces of a wide natural cave mouth in a grey, angular cliff, seen exactly straight on, flat, no perspective. A grid of 8 equal square blocks, 4 columns and 2 rows, wide empty gaps between them, all exactly the same size. Row 1, the upper edge of the opening: left corner, rock above and to the left, the opening curving away to the lower right; plain middle piece, rock in the upper half with a broken, uneven lower edge; second middle piece, the same with a crack and one hanging block of stone; right corner, rock above and to the right, the opening curving away to the lower left. Row 2: left side of the opening, rock on the left half, fallen stones at its foot; right side of the opening, rock on the right half, fallen stones at its foot; the back wall of the cave, a full square of very dark, wet rock, almost black at the top; the foot of the back wall, a full square, very dark wet rock above and a wet stone floor with gravel along the bottom. In the first six pieces the opening itself is completely empty and transparent. All rock is filled right up to the outer edges of its block, and the edges of the opening meet at the same height and depth, so the pieces fit together without gaps and the middle pieces and both back wall pieces repeat from left to right. The rock near the opening is wet and darker, with a little moss. Light from the upper left. Transparent background. No bars, no door, no water, no people, no shadow outside the blocks, no text.

Put together by `cave_art.py`. Not used yet: the middle piece with the hanging stone.

## kit_overgrown.png

Reference: `kit_cliff.png`, `kit_parts.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: single pieces that will be laid over a dark cave mouth, seen exactly straight on, flat, no perspective. A grid of 12 separate pieces, 4 columns and 3 rows, wide empty gaps between them. Row 1, very old iron, thin, crooked and eaten by brown rust, the gaps between the bars completely empty and transparent: a square section of upright bars with one crossbar, fitting side by side with itself; the same section with two bars broken off and one bent; one low, narrow barred door with a rusty lock; one long, crooked, rusty horizontal bar. Row 2, plants and stone that hang down from above, each with a straight upper edge: a wide, thick curtain of dark green moss with a ragged lower edge; a narrow, long strand of hanging moss; a bundle of thin, wet, brown roots; pale lime that has run down like candle wax, with small stone icicles. Row 3: one flat cushion of moss to lie over a stone edge; one small, crooked, rotten wooden sign, completely blank, moss over its upper corner; one low heap of small wet fallen stones; one small fern growing out of a crack. One single object in every cell. Light from the upper left. Transparent background. No cave, no wall, no water, no people, no ground shadow, no readable text.

Put together by `cave_art.py`. Not used yet: the single long bar.

## kit_gaol.png

Reference: `kit_details.png`, `kit_cliff.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: single things from the cell of a very tidy gentleman who was forgotten in a cave for two hundred years, seen exactly straight on, only slightly from above, never turned to the side. A grid of 8 separate pieces, 4 columns and 2 rows, wide empty gaps between them. Row 1: a wide field of hundreds of small tally marks scratched into stone in neat rows, pale scratches only, no wall behind them; an old round stone seal with a crown on a coin purse, cracked and half covered in moss; one heavy, rusty iron chain hanging straight down, repeating seamlessly from top to bottom; one long narrow wooden shelf with a row of empty porcelain teacups, perfectly lined up. Row 2: one small elegant dark wooden chair with a worn red velvet seat, seen from the front; one clean white cravat, neatly folded over a nail; one old brass candlestick with a huge frozen waterfall of melted wax and a tiny burning flame; one old, faded paper contract with a red wax seal and a ribbon, only faint lines instead of writing. One single object in every cell. Light from the upper left. Transparent background. No cave, no wall, no people, no ground, no ground shadow, no glow around the flame, no readable text.

Put together by `cave_art.py`. The contract's writing came out as scribbles that look like filler text; at its size in the game it cannot be read.

## kit_mill.png

Reference: `kit_parts.png`, `kit_walls_timber.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: parts of a very old wooden mill waterwheel and its water channel, seen exactly straight on, flat, no perspective. 9 separate pieces in 3 rows, wide empty gaps between them. Row 1, 3 pieces: exactly one quarter of a large round waterwheel seen from its round side, the centre of the wheel at the lower left corner of the piece, with a thick curved double rim of dark wet timber, iron bands, wooden paddles along the outside and one spoke in the middle, both straight ends cut cleanly so that four turned copies make one whole wheel; one round wheel hub of dark timber with a heavy brass axle cap; one single wet wooden paddle. Row 2, 3 pieces: a straight open wooden water channel seen from the front, old mossy planks with an iron band, empty, repeating seamlessly from left to right; the open end of that channel, from which water can fall; one thick timber trestle that holds the wheel, green with algae at its foot. Row 3, 3 pieces: one big wooden brake shoe with an iron lever; one brass gear wheel with a little green tarnish; one long, wide patch of green algae and moss to lie over wet timber. One single object in every cell. Light even, only slightly from the upper left. Transparent background. No water, no building, no people, no ground, no shadow outside the pieces, no text.

Put together by `cave_art.py`. Not used yet: the paddle, both water channel pieces, the gear and the algae.

## mudlark_dig.png

Reference: `citizen_mudlark.png`, `eel_seller_catch.png` (style of the poses only)

> The same skinny teenage boy as in the first reference, unchanged in every detail, same style and proportions: messy sandy hair, patched shirt far too big for him, trousers rolled up to the knees, bare feet, mud up to his knees. The big round sieve is no longer on his back: his back is bare and he holds the sieve in his hands. There is only one sieve in every picture. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all at the same scale, exact side view facing right, feet planted apart and on the same line in each row. Row 1: 1 standing upright, looking down at the ground in front of him, the empty sieve held flat in front of his belly with both hands; 2 bent forward at the hips, both hands pushing the front rim of the sieve down to the ground in front of his feet, scooping; 3 half upright, knees bent, lifting the sieve with effort, a heap of wet brown mud in it. Row 2: 4 standing, the sieve held level in front of his belly, tilted a little to the right, only a thin layer of mud and pebbles left in it, shaking it; 5 the same pose, the sieve tilted a little the other way and his elbows higher; 6 standing upright, the empty sieve held against his hip with one hand, the other hand raised in front of his face, thumb and finger closed as if holding up something tiny, looking at it with wide, hopeful eyes. Nothing is visible between his fingers. Pictures 4 and 5 are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No water, no splashes, no falling mud, no coins, no text, no ground shadow, no effects.

In the game: digging (`CitizenDig`).

## mudlark_boat.png

Reference: `leaky_ledger_front_idle.png` (its straight view), `wharf_props.png` (style)

> Same art style, outline, shading and level of detail as the reference images. One old wooden rowing boat lying upside down on land, used as a tiny home by two poor children. One single picture. Seen exactly from its long side, straight on, like the house front in the first reference, only slightly from above so that a narrow strip along the keel is visible. No perspective and not turned: the ends of the boat are never seen from the front, and its lower edge is exactly horizontal. A long, low, rounded hull of dark tarred planks with the keel on top, patched with pieces of light wood, rusty tin and one patch of sailcloth. In the middle of the long side some planks are missing and leave a low, wide opening, dark inside, big enough for a small child to sit in. A faded, patched cloth hangs beside the opening as a curtain, pulled to the left. A short bent tin stovepipe sticks out near the right end. A small tin cup hangs on a nail to the right of the opening. Poor, but looked after with care. About two and a half times as wide as it is tall. Light from the upper left. Transparent background, wide empty gap around the picture, nothing running off the image. No people, no smoke, no light inside, no readable text, no ground, no ground shadow.

In the game: `mudlark_art.py`, `MudlarkBoat`.

## mudlark_bare_painted.png, mudlark_bare.png

Reference: `citizen_mudlark.png`, `mudlark_dig.png`

> The same skinny teenage boy as in the references, unchanged in every detail, same style, same size, same proportions and the same poses as in the first reference: messy sandy hair, patched shirt far too big for him, trousers rolled up to the knees, bare feet, mud up to his knees. Only one thing is different: he has no sieve. There is nothing on his back, no rim behind his shoulders, and no ropes or straps across his chest or back. From behind, the whole back of his patched shirt is visible. Both hands are empty and he carries nothing. Sprite sheet of this one boy, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other foot visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long stride, the near leg stretched forward, the far leg back; 3 a long stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No sieve, no ropes, no bag, no text, no ground shadow, no effects.

From the side both strides had the same leg in front. Repaired by `people_steps.py`.

## mudlark_sieve.png

Reference: `citizen_mudlark.png`, `mudlark_dig.png`

> The same skinny teenage boy as in the references, unchanged in every detail, same style and proportions: messy sandy hair, patched shirt far too big for him, trousers rolled up to the knees, bare feet, mud up to his knees, and his one big round wooden sieve. He takes the sieve off his back. Sprite sheet, exactly 2 rows, 4 separate pictures. Row 1, 3 full-body figures of this one boy, one continuous movement, all at the same scale, each at least 300 pixels tall, exact side view facing right, feet planted a little apart, in the same place and on the same line in every picture. There is only one sieve in every picture, always the same size. 1 standing, the sieve still on his back, both hands at his chest pulling the crossed ropes up over his head, head bowed; 2 the sieve swung round to his near side, held by its rim with one hand at the height of his hip, its round side facing the viewer, the ropes hanging loose, his back and chest bare; 3 standing upright, the empty sieve held flat in front of his belly with both hands, exactly as in the first picture of the second reference, no ropes on his body. Row 2, no person, 1 picture: the empty sieve alone, standing on its rim and leaning back a little, seen from the front, its mesh see-through, its two ropes hanging down loosely. Light from the upper left. Transparent background, wide empty gaps between pictures and rows, nothing touches the edge of the image. No mud in the sieve, no text, no ground shadow, no effects, no motion lines.

The sieve alone is a prop (`sieve`), cut by `mudlark_art.py`.

## minnow_painted.png, minnow.png

Reference: `citizen_mudlark.png`, `citizen_eel_seller.png` (style)

> Same art style, outline, shading and level of detail as the reference images. A small, cheerful girl of about eight, the little sister of the boy in the first reference and clearly related to him: the same messy sandy hair, tied in two short, crooked plaits, one on each side of her head, a round freckled face, curious eyes. She wears one of his old patched shirts as a dress, far too big for her, reaching below her knees, the sleeves rolled up, a piece of rope tied around her waist, and bare feet. She is clean, with no mud on her legs. She has the proportions of a child, clearly smaller and younger than the boy. Both hands are empty and she carries nothing. Sprite sheet of this one girl, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other foot visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long, lively stride, the near leg stretched forward, the far leg back; 3 the same stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No sieve, no text, no ground shadow, no effects.

The second step repeated the first in every row. Repaired by `people_steps.py`. Not in the game yet.

## minnow_sick.png

Reference: `minnow.png`

> The same small girl as in the reference, unchanged in every detail, same style and proportions, with her two crooked sandy plaits and the patched shirt that is far too big for her. Here she is ill, but not in pain: a little pale, with tired eyes and a red nose. Sprite sheet, exactly 2 rows of 3 full-body figures, 6 figures, all at the same scale, each at least 280 pixels tall, exact front view, always sitting on the ground in exactly the same place in every picture of a row. Row 1, sitting with her knees pulled up and her arms around them, no blanket: 1 looking at the viewer, tired and curious; 2 coughing, eyes squeezed shut, one fist in front of her mouth, shoulders pulled up; 3 just after the cough, head resting on her knees, eyes half open. Row 2, looking a little better and wrapped up to her chin in a thick, patched, faded blue blanket, only her head and bare toes showing: 4 sitting calmly with a small smile; 5 one arm out of the blanket, the hand raised beside her head, waving, a happy smile; 6 the same pose, the waving hand tilted to the other side. Pictures 5 and 6 are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between figures and rows. No other objects, no text, no ground shadow, no effects.

She is painted larger than in `minnow.png`, so she has a scale of her own. In the game: `Minnow`, in front of the boat.

## mudlark_things.png

Reference: `mudlark_sieve.png`, `minnow_sick.png`

The prompt is in the project doc "Mud Kid Plan", section 7. The half-full blue bottle was painted without its label; `mudlark_art.py` takes it from the full one, and cuts the eight things apart (`mudlark_things`). In the game: in front of the boat (`MudlarkBoat`), and the tonic in his hand (`CitizenDig`).

## cache.png

Reference: `wharf_props.png`, `wharf_kit.png`

> Same art style, outline, shading and level of detail as the reference images. One small wooden box, shown in four states, same size, same angle, seen from the front and above. Sheet of 2 rows of 2 pictures. Row 1: closed, with an iron clasp, plain and easy to miss; open and empty, the lid tipped back. Row 2: closed with nailed-on wooden shutters and a bolt; the same shuttered box with a small grey cat asleep on top. Light from the upper left. Transparent background, wide empty gaps around every picture, no picture touching another or running off the image. No people, no readable text, no ground shadow.

Put together by `cat_art.py`. The fourth picture is not used: the cat of `cat_actions.png` lies on the shut box instead, so that it is the same cat, in the same size, that walks about at night.

## cat_walk_painted.png, cat_walk.png

Reference: `cache.png` (the cat only), `woolsworth.png` (the layout and the steps)

> Same art style, outline, shading and level of detail as the reference images. The small grey tabby cat from the first reference, awake and walking: grey fur with darker grey stripes, pink nose, yellow-green eyes, a long striped tail held up in a relaxed curve. A slim, slightly scruffy harbour cat. No collar, nothing in its mouth. Sprite sheet of this one cat, exactly 4 rows of 3 full-body pictures, 12 cats, all the same size, each at least 180 pixels long in the side views. Row 1: exact front view, walking toward the viewer: 1 standing still on all four legs; 2 one front leg lifted; 3 the other front leg lifted. Row 2: exact back view, no face visible, walking away: 1 standing still on all four legs; 2 one hind leg lifted; 3 the other hind leg lifted. Row 3: exact side view facing right: 1 standing still on all four legs; 2 walking, the legs stretched apart; 3 walking, the legs gathered under the body. Row 4: exact side view facing left, the same three poses. Pictures 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No box, no other objects, no text, no ground shadow, no effects.

From the side both strides were the same. Repaired by `cat_art.py`, which also makes the ginger, black, cream and brown cats from the grey one.

## cat_actions.png

Reference: `cat_walk.png`

> The same grey tabby cat as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 3 rows of 3 separate full-body pictures, 9 cats, all at the same scale, each at least 180 pixels long when stretched out, exact side view facing right, all pictures of a row standing on the same line. Row 1: 1 sitting upright, tail around its paws, looking ahead; 2 sitting and washing, licking one raised front paw; 3 curled up asleep, eyes closed. Row 2, hunting: 4 crouched flat to the ground, staring ahead, hindquarters raised a little; 5 leaping forward in the air, front paws stretched out; 6 just landed, both front paws pressed on the ground, looking down at them in surprise because there is nothing under them. Row 3: 7 crouched and eating, head down at the ground, mouth at the ground, nothing visible there; 8 sitting, one front paw raised and batting at something in front of it that is not in the picture; 9 lying on its back, all four paws in the air, playing. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No mouse, no fish, no toy, no other objects, no text, no ground shadow, no effects.

Painted larger than `cat_walk.png`, so it has a scale of its own in `sprites.json`.

## mouse_gull.png

Reference: `cat_walk.png`

> Same art style, outline, shading and level of detail as the reference image. Two small animals for a game, bold, simple shapes, easy to recognise at a very small size. Sprite sheet, exactly 2 rows of separate pictures, every picture an exact side view facing right. Row 1, 3 pictures of one small brown mouse with big round ears and a long thin tail, each at least 150 pixels long: 1 sitting up on its hind legs, looking around; 2 running, the legs stretched apart; 3 running, the legs gathered under the body. Row 2, 4 pictures of one plump white and grey seagull with a yellow beak and a cheeky look, all at the same scale, each at least 180 pixels tall when standing: 1 standing with folded wings; 2 standing, beak wide open, screeching; 3 flying, wings raised high; 4 flying, wings pushed down. Pictures 2 and 3 of the mouse and pictures 3 and 4 of the gull are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between pictures and rows. No other objects, no text, no ground shadow, no effects.

The mouse is in the game, the gull not yet.

## citizen_queuer_painted.png, citizen_queuer.png

Reference: `walker.png`, `walker_attack_b.png`, `citizen_eel_seller.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A thin, patient man in his fifties who loves to queue: neatly parted grey hair, small round spectacles, hopeful eyebrows, a buttoned sage green overcoat that ends at the knees and is a little too short in the sleeves, a brown knitted scarf, dark trousers, well-polished old shoes. He holds a small blank paper ticket with both hands in front of his chest, the same way in every frame; from behind only his elbows show. Sprite sheet of this one man, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other shoe visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long stride, the near leg stretched forward, the far leg back; 3 a long stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No readable text, no ground shadow, no effects.

From the side both strides had the same leg in front; `people_steps.py` makes the far leg darker. 168 picture px tall.

## citizen_market_shopper_painted.png, citizen_market_shopper.png

Reference: `walker.png`, `walker_attack_b.png`, `citizen_eel_seller.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A round, flustered woman in her forties on her way to the market: rosy cheeks, wide worried eyes, a cream linen bonnet, a mustard yellow shawl crossed over her chest, a plain terracotta dress that ends above her ankles, brown laced boots. She holds a large, empty wicker shopping basket in front of her belly with both hands, the same way in every frame; from behind only its two edges show. Sprite sheet of this one woman, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other shoe visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long stride, the near leg stretched forward, the far leg back; 3 a long stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Repaired like the Queuer. 168 picture px tall.

## kit_goods.png

Reference: `kit_parts.png`, `kit_signs.png`, `wharf_props.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: single small pieces that will be stacked and combined, seen exactly from the front, only slightly from above, no perspective, never turned to the side. A grid of 12 separate pieces, 4 columns and 3 rows, wide empty gaps between them. Row 1: one closed square wooden crate; one open wooden crate filled with wet straw; one upright wooden barrel; one full, tied sack. Row 2: one long weathered loose plank lying exactly horizontal; one long freshly sawn light timber beam lying exactly horizontal; one short thick mooring post; one length of slack rope hanging in a gentle curve, both its ends at the same height. Row 3: one wide rectangular piece of brown fishing net hanging straight down, its holes see-through; one small folded bundle of net with cork floats; one straight panel of rough wooden hurdle fence, its left and right edges made so that panels fit side by side; one spoked wooden cart wheel seen exactly from the side. One single object in every cell, never a pile or a group. Light from the upper left. Transparent background. No people, no fish, no ground, no ground shadow, no text.

Used as painted. In the game: everything but the slack rope and the hurdle, in the quay's clutter ("things" in `houses.json`), the hoist's crate and the barge's cargo; the barrel also beside the eel lady's rack and in her shop.

## eel_seller_basket_painted.png, eel_seller_basket.png

The prompt is in the project doc "Slice 5 Missing Art and Prompts". The picture came with a white background, which was made see-through by script. The basket was painted too small: `eel_lady_art.py` puts the one from `eel_seller_catch.png` in its place, behind her hands.

## eel_seller_bare.png

The prompt is in the same doc. White background made see-through by script; otherwise used as painted.

## eel_net_parts.png

The prompt is in the same doc. White background made see-through by script; `eel_lady_art.py` cuts it into the folded and the hanging net.

## drawbridge.png

Reference: `wharf_props.png`, `wharf_kit.png`

> Same art style, outline, shading and level of detail as the reference images. Parts of a large timber drawbridge that crosses a river from left to right, for a game, seen from the front and above. Sheet of 2 rows. Row 1: a straight section of the lowered bridge deck, heavy tarred planks with iron bands, repeating seamlessly from left to right; the raised deck standing upright, seen from its narrow side, tall and thin. Row 2: one massive stone and timber gate post with a brass pulley; one straight length of thick iron chain, repeating seamlessly; one blank official paper notice with a red wax seal, nailed to a small board. Light from the upper left. Transparent background, wide empty gaps around every picture, no picture touching another or running off the image. No people, no readable text, no ground shadow.

In the game: only the iron chain and the notice. The deck, the raised deck and the gate post were replaced by the three `kit_bridge_*` sheets (31 Dec 2026).

## kit_boats.png

Reference: `kit_walls_timber.png`, `wharf_kit.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: pieces of the side of a wooden river boat, seen exactly straight on from its long side, flat, no perspective. A grid of 8 separate blocks, 4 columns and 2 rows, wide empty gaps between them, all exactly the same height and width. Every block shows horizontal hull planks with one thick, straight rail along the top edge. Row 1, dark tarred planks: left end piece, its left side curving up into a blunt bow; plain middle piece; second middle piece, mended with boards of light new wood and one patch of rusty tin; right end piece, its right side curving up into a blunt stern. Row 2: middle piece of the dark tarred hull with a big ragged hole and broken planks, completely dark inside; then the same hull freshly painted dark green with one straight cream stripe: left end piece, plain middle piece, right end piece. The middle pieces are completely filled from edge to edge. The rail, the planks, the stripe and the bottom edge are at the same height in all blocks, so any piece fits seamlessly beside any other. Light from the upper left. Transparent background. No whole boat, no deck, no mast, no ropes, no people, no water, no shadow outside the blocks, no text.

In the game so far: the dark left end and the plain dark piece. The dark right end has half a tin patch on it, so the two boats have the left end twice, once turned (`quay_art.py`).

## kit_details.png

Reference: `kit_signs.png`, `eel_seller_catch.png` (the wicker of the basket)

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: single small details to place on counters, tables and posts, seen exactly from the front, only slightly from above, never turned to the side. A grid of 10 separate pieces, 5 columns and 2 rows, wide empty gaps between them. Row 1: one wide, shallow, empty wicker tray; one round brown loaf of bread; one fish sandwich, two thick slices of bread with a silver fish tail sticking out at one end; one sandwich completely wrapped in white cloth and tied with string; one small brass scale with two pans. Row 2: one small brass lantern with warm light in it, hanging from a short hook; one narrow wooden flower box with small red and white flowers; one tiny, elegant, empty round table; one porcelain teacup on a saucer; one low heap of loose straw. One single object in every cell. Bold, simple shapes, easy to recognise at a very small size. Light from the upper left. Transparent background. No people, no ground, no ground shadow, no glow around the lantern, no text.

In the game so far: the lantern at the camp gate, the table and the teacup in the cave behind the falls.

## bridge_keeper.png

Reference: `walker.png`, `walker_attack_b.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A stout old bridge-keeper: white beard, yellow oilskin hat, long grey-green oilskin coat, rubber boots, and one huge iron key that hangs on a cord on his chest. Sprite sheet of this one man, unchanged in every picture, exactly 2 rows of 2 full-body figures, 4 figures, all the same size, each at least 400 pixels tall, always standing still, feet together, arms relaxed, hands empty. Row 1: exact front view; exact back view, no face visible. Row 2: exact side view facing right; exact side view facing left. Light from the upper left. Transparent background, wide empty gaps between figures and rows. No text, no ground shadow, no effects.

Used as painted.

## agnes_painted.png, agnes.png

Reference: `walker.png`, `walker_attack_b.png`, `citizen_eel_seller.png`

> Same art style, outline, shading, level of detail and proportions as the reference images. A broad, calm woman carpenter in her fifties: short grey-brown hair, a pencil behind each ear, sawdust in her eyebrows, rolled-up sleeves, brown trousers, sturdy boots, a leather apron with a folded wooden ruler in the middle of its chest pocket. Both hands are empty. She walks without any hurry. Sprite sheet of this one woman, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 280 pixels tall. Row 1: exact front view, walking toward the viewer: 1 standing still, both feet together; 2 a clear step, the leg on the left side of the picture in front, its foot lower and larger; 3 the same step with the other leg, the one on the right side of the picture in front. Row 2: exact back view, no face visible, walking away: 1 standing still, both feet together; 2 a clear step away from us, the leg on the left side of the picture ahead, the sole of the other shoe visible; 3 the same step with the other leg ahead. Row 3: exact side view facing right: 1 standing still, both feet together; 2 a long stride, the near leg stretched forward, the far leg back; 3 a long stride, the far leg stretched forward, the near leg back. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

From the side both strides had the same leg in front: repaired by `people_steps.py`.

## agnes_idle.png

Reference: `agnes.png`

> The same woman carpenter as in the reference, unchanged in every detail, same style and proportions. Sprite sheet, exactly 2 rows of 3 full-body frames, 6 figures, all the same size, each at least 300 pixels tall, feet planted on the ground. Row 1, exact front view, resting: 1 standing calmly, both hands on her hips; 2 the same pose, head tilted to one side, one eye squeezed shut, judging whether something is level; 3 the same pose, head upright, eyes closed, a small satisfied nod. Row 2, exact side view facing right, straightening something in front of her that is not in the picture: 1 leaning forward a little, both hands stretched out in front of her at chest height, palms facing each other, as if holding the two sides of a small box; 2 the same pose, both hands moved a tiny bit higher, eyes narrowed in concentration; 3 standing upright again, arms folded, looking pleased at where her hands were. No object in her hands and nothing in front of her. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Used as painted, at camp. She is painted larger than on `agnes.png`; `sprites.json` evens that out.

## woolsworth.png

Reference: `walker.png`, `brute_directions.png`

> Same art style, outline, shading and level of detail as the reference images. A round, fluffy white sheep with a black face, thin black legs and a worried look. No bell, no collar. Sprite sheet of this one sheep, exactly 4 rows of 3 full-body frames, 12 figures, all the same size, each at least 150 pixels tall. Row 1: exact front view, trotting toward the viewer: 1 standing still on all four legs; 2 one front leg lifted; 3 the other front leg lifted. Row 2: exact back view, no face visible, trotting away: 1 standing still on all four legs; 2 one hind leg lifted; 3 the other hind leg lifted. Row 3: exact side view facing right: 1 standing still on all four legs; 2 trotting, the legs stretched apart; 3 trotting, the legs gathered under the body. Row 4: exact side view facing left, the same three poses. Frames 2 and 3 of a row are never copies of each other. Light from the upper left. Transparent background, wide empty gaps between frames and rows. No text, no ground shadow, no effects.

Used as painted, 112 picture px tall (56 world px).

## heavy_rich_attack.png, heavy_rich_attack_b.png, heavy_rich_walk_right / down / up

The rich Heavy, the Heirloom Knight of Gilded Heights and the Outer Ward. The prompts are in the project doc "Slice 5 Missing Art and Prompts", section "The Rich Heavy". The painted walks are `heavy_rich_walk_*_painted.png`; `heavy_rich_steps.py` repairs them. In `heavy_rich_attack_b.png` picture 4 was flipped by script. Not used: picture 6 of `heavy_rich_attack.png` (the strongbox has become a chest) and pictures 1 and 4 of `heavy_rich_attack_b.png`; from the front and back he stands on pictures of his walks.

## kit_bridge_posts.png

Reference: `kit_parts.png`, `kit_walls_stone.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: parts of a drawbridge tower, seen exactly straight on from the front, only slightly from above, no perspective, never turned to the side: no left or right side faces visible, all posts exactly vertical, all beams exactly horizontal. 6 separate pieces in 2 rows, wide empty gaps between them. Row 1, 3 pieces: one tall, sturdy, symmetrical drawbridge tower of dark tarred timber, two thick upright posts close together joined by a heavy beam at the top and one in the middle, iron bands and bolts, the gap between the posts empty and transparent, about twice as tall as wide, its foot cut off in a straight horizontal line; one square stone pier for that tower to stand on, a little wider than the tower, a narrow strip of its flat top visible, its front a flat wall of old slate grey cut stones, darker and wet towards the bottom with green algae, its lower edge straight; one large round brass pulley wheel with spokes, seen exactly from its round side. Row 2, 3 small pieces: one heavy iron plate with a thick iron ring, bolted flat, for a chain to hook into; one iron bracket that holds the axle of the pulley wheel; one short iron hook with two chain links hanging straight down. Soft, even light from above, the same on the left and right side, so every piece can be mirrored. Transparent background. No chains on the tower, no diagonal braces, no bridge deck, no water, no people, no ground, no ground shadow, no text.

In the game: tower, pier, wheel and ring plate. Not used: the axle bracket and the hook.

## kit_bridge_deck.png

Reference: `wharf_ground.png`, `kit_parts.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: pieces of a heavy timber drawbridge that crosses a river from left to right. A grid of 8 separate pieces, 4 columns and 2 rows, wide empty gaps between them, no perspective, all edges exactly horizontal or vertical. Row 1, four equal square blocks of the bridge floor, seen from straight above, completely filled from edge to edge: thick, dark, tarred planks lying side by side, each plank running from the top edge to the bottom edge of the block, slightly different in width and brown tone, with thin dark gaps and a few iron nails. A broad, paler, worn track from feet and cart wheels runs from left to right through the middle of all four blocks at the same height, and the planks get darker and damper towards the top and bottom edges. Block 1: plain; block 2: plain, with different planks; block 3: two planks replaced with lighter new wood; block 4: the place where two bridge halves meet, a narrow dark gap from top to bottom in the middle, an iron edge on both sides of it and two flat iron locking plates across it. Row 2, four low, wide pieces, each as wide as a block and about one third as tall, the front side of the same bridge, seen straight on: a thick dark timber beam with iron straps along the top, below it the square sawn ends of the cross timbers, and deep shadow between them. Piece 1: plain; piece 2: plain, a little moss; piece 3: with one heavy iron ring bolted to the beam; piece 4: the place where the two bridge halves meet, with a narrow gap and an iron lock in the middle. Blocks 1 to 3 and pieces 1 to 3 fit seamlessly beside each other in any order. Low contrast, so characters stand out on top. Soft, even light from above. Transparent background. No railing, no chains, no water, no people, no shadow outside the pieces, no text.

The second of two versions; the first had wider planks and moss at every corner. `quay_art.py` joins the blocks to one floor and one front side.

## kit_bridge_bank.png

Reference: `wharf_ground.png`, `kit_walls_stone.png`, `wharf_water_2.png`

> Same art style, outline, shading and level of detail as the reference images. Building blocks for a game: pieces that join a timber drawbridge to a muddy river bank. 6 separate pieces in 2 rows, wide empty gaps between them, no perspective. Row 1, 3 pieces, seen from straight above: one upright rectangular stone landing, twice as tall as wide, large worn slate grey slabs with muddy joints, its left edge ragged and half covered by brown mud, its right edge a straight, clean row of heavy edge stones; one tall, narrow iron hinge strip running from top to bottom, with three big hinges and bolts, straight on both sides; one tall patch of brown trodden mud with a few small stones and faint cart tracks, twice as tall as wide, all its edges ragged and fading out into transparency, to lie over the end of a floor. Row 2, 3 pieces, seen straight on from slightly above: one wide piece of river wall, old slate grey cut stones, dark and wet with green algae towards the bottom, both sides straight, repeating seamlessly from left to right; one long, low, thin line of pale foam and small ripples, curving up a little at both ends, to lie where still water meets the foot of a stone pier; one low heap of wet stones and river weed, to hide the corner between a wall and the bank. Colours of the mud, stone and foam exactly as in the references. Soft, even light from above, the same on the left and right side, so every piece can be mirrored. Transparent background. No bridge, no planks, no posts, no chains, no people, no shadow outside the pieces, no text.

In the game: landing, hinge and mud. Not used: the river wall, the foam and the wet stones.
