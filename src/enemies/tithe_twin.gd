class_name TitheTwin
extends Shielded
## One of the Tithe Twins (Slice 4 plan section 4.9; Side Quests doc, Side
## Quest 7, bout 1): a quest enemy on the Shielded base (its stats and
## matchups), chained to its twin at the waist. The twist:
##
## - **Chained:** the two stay within [constant CHAIN_LENGTH] of each other
##   (each closes half of any slack on its own tick);
## - **Same way:** the lead twin turns its shield toward its target like any
##   Shielded and the other always faces the way the lead faces, so the twin
##   behind shows an open back.
##
## Once its twin is down it fights as a plain Shielded.

## The chain's length at the waist.
const CHAIN_LENGTH: float = 48.0
const CHAIN_COLOR: Color = Color(0.55, 0.55, 0.6)

## Its twin (null once freed or gone).
var partner: TitheTwin = null
## The lead twin decides which way both face.
var lead: bool = false


## Chains [param a] and [param b] together, [param a] leading.
static func chain_pair(a: TitheTwin, b: TitheTwin) -> void:
	a.partner = b
	b.partner = a
	a.lead = true
	b.lead = false


## Its twin while that twin is alive, else null.
func live_partner() -> TitheTwin:
	if partner == null or not is_instance_valid(partner) or not partner.alive:
		return null
	return partner


func step(delta: float) -> void:
	super.step(delta)
	if not alive:
		return
	var mate: TitheTwin = live_partner()
	if mate == null:
		return
	if not lead and mate.shield != null:
		shield.facing = mate.shield.facing
	hold_chain(mate)


## Closes half of the slack past [constant CHAIN_LENGTH] toward [param mate].
func hold_chain(mate: TitheTwin) -> void:
	var to: Vector2 = mate.global_position - global_position
	var excess: float = to.length() - CHAIN_LENGTH
	if excess > 0.0:
		BodyMotion.move(self, to.normalized() * excess * 0.5)


func _body_color() -> Color:
	return Color(0.62, 0.55, 0.3)


func _draw() -> void:
	super._draw()
	if not alive or not lead:
		return
	var mate: TitheTwin = live_partner()
	if mate != null:
		draw_line(Vector2(0, 2), to_local(mate.global_position) + Vector2(0, 2), CHAIN_COLOR, 2.0)
