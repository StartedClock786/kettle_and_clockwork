class_name ChallengeDef
extends Resource
## One mini challenge placed on a cluster. Slice 2 plan section 4.5. The rules
## live in the pure [ChallengeRules]; this is only its data.

enum Template { TIME_LIMIT, HERO_ONLY, NO_DAMAGE }

## Saved in challenges_completed, so it must be unique and stable.
@export var challenge_id: StringName = &""
@export var region_id: StringName = &""
## The cluster_name of the cluster it is placed on.
@export var cluster_name: StringName = &""
@export var template: Template = Template.TIME_LIMIT
## TIME_LIMIT only: seconds from cluster aggro to clear.
@export var seconds: float = 0.0
## HERO_ONLY only: the hero that must be active.
@export var hero_id: StringName = &""
## The text of the Audit Notice card.
@export var notice_text: String = ""


## The pure rules for this challenge ([ChallengeRules]; same template order).
func to_rules() -> ChallengeRules:
	return ChallengeRules.new(template as ChallengeRules.Template, seconds, hero_id)
