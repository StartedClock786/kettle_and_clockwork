class_name ArtTuning
extends Resource
## How the art is shown (Slice 5 plan section 4.9). None of it changes a hit, a
## speed or a position.

## Bullets are drawn this far above their real path, in world px.
@export var bullet_lift: float = 36.0
## How long the shooting pose is held after a shot, in seconds.
@export var shoot_pose_time: float = 0.15
## Opacity of a building or tall prop while a hero is behind it.
@export var behind_alpha: float = 0.35
## Radius of the arc on the floor that shows what a drawn shield blocks, in
## world px (a placeholder's arc keeps 15).
@export var shield_arc_radius: float = 28.0
## Opacity of the plain shape under an effect that shows where something hits.
@export var effect_shape_alpha: float = 0.5
