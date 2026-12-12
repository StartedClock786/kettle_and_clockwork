class_name ClusterSubGroup
extends Node2D
## A sub-group of an [EncounterCluster] (Slice 3 plan section 2 "Linked
## wake"): its enemies are this node's children, and the node is a child of
## the cluster. It wakes on its own (a player within the aggro radius of one
## of its members, or a hit on one), or when the sub-group named in
## [member wake_link] has lost [member GlobalTuning.link_wake_fraction] of its
## members ([WakeLink]). The whole cluster is still one cluster: one
## [signal EncounterCluster.cluster_aggroed] (the first wake), one
## [signal EncounterCluster.cluster_cleared], one Audit Notice.

## The id the cluster's [WakeLink] uses. Empty = the node name.
@export var group_id: StringName = &""
## The sub-group whose losses wake this one. Empty = none (a lead group).
@export var wake_link: StringName = &""


func _ready() -> void:
	y_sort_enabled = true
	add_to_group(&"poi")


func sub_id() -> StringName:
	return group_id if group_id != &"" else StringName(name)
