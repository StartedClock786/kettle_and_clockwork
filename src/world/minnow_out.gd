class_name MinnowOut
extends PhaseOnly
## Lets the mud kid's sister walk the Wharf (Mud Kid Plan, section 4b): by day, once
## she is well, which is from his stage 4 on ([MudKid]). Before that she sits at the
## boat ([Minnow]), and at night she is at home. He moves up only in a rest, so she
## never appears in front of anybody.

func shows(phase: StringName) -> bool:
	var region: Region = Region.of(self)
	return super.shows(phase) and region != null and region.game_state != null \
		and (region.game_state.get(&"data") as SaveData).mud_kid.has_house()
