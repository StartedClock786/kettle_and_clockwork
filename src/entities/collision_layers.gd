class_name CollisionLayers
extends RefCounted
## Bitmask values for the physics layers named in Project Settings.
## Layer N has value 1 << (N - 1). Filter with layers and masks only.

const WORLD: int = 1
const PLAYERS: int = 2
const ENEMIES: int = 4
const PLAYER_ATTACKS: int = 8
const ENEMY_ATTACKS: int = 16
const PICKUPS: int = 32
const TRIGGERS: int = 64
## Slice 3: citizens and talkable NPCs. Enemies and player attacks never mask it.
const NPCS: int = 128
## Low rails ([BridgeSide]): everyone on foot masks it; bullets and Flyers pass over.
const LOW_RAIL: int = 256
