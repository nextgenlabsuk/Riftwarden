class_name BattlefieldLayout
extends Resource
## Geometry of one battlefield: grid placement, routes, Rifts and the Core.
## All positions are in metres in battlefield space (Y up, player looks
## towards -Z, columns increase towards +X).

@export var display_name: String
@export_multiline var objective: String
## World position of the centre of the 5x3 grid, at tile top height.
@export var grid_center: Vector3 = Vector3.ZERO
@export_range(0.5, 5.0) var tile_size: float = 2.0
@export_range(0.0, 2.0) var tile_gap: float = 0.25
## Each route is a polyline from a Rift to the Rift Core.
@export var routes: Array[PackedVector3Array] = []
@export_range(0.5, 6.0) var route_width: float = 2.2
@export var rift_core_position: Vector3 = Vector3.ZERO
## Area that must always be visible: grid, routes, Rifts and Core.
@export var gameplay_bounds: AABB = AABB(Vector3(-13, 0, -8), Vector3(26, 2, 16))
