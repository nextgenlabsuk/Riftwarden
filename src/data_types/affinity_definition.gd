class_name AffinityDefinition
extends Resource
## An elemental affinity (Flame, Frost, Storm, Nature, Light, Void).
## New affinities are added as new .tres files in data/affinities/.

@export var id: StringName
@export var display_name: String
@export var color: Color = Color.WHITE
@export_multiline var description: String
