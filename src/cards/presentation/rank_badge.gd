class_name RankBadge
extends Node3D
## The floating merge-rank badge over a unit's head: a dark circle base with
## a coloured star and the rank number on top. Rank 7 also wears a crown.
##
## Tiers: 1 Bronze, 2 Silver, 3 Gold, 4 Cyan, 5 Purple, 6 Ruby, 7 Crown.
## Textures are drawn in code once per rank and shared, so the web build
## needs no image files and no symbol glyphs from the font.

const TIER_NAMES: PackedStringArray = ["Bronze", "Silver", "Gold", "Cyan", "Purple", "Ruby", "Crown"]
const TIER_COLORS: Array[Color] = [
	Color(0.8, 0.5, 0.24),   # Bronze
	Color(0.82, 0.86, 0.92), # Silver
	Color(1.0, 0.8, 0.22),   # Gold
	Color(0.25, 0.9, 0.96),  # Cyan
	Color(0.7, 0.42, 1.0),   # Purple
	Color(0.93, 0.16, 0.32), # Ruby
	Color(1.0, 0.9, 0.45),   # Crown (white gold)
]
const TEXTURE_SIZE := 160
const PIXEL_SIZE := 0.0105
## Where the circle's centre sits in the texture (the crown uses the top).
const CIRCLE_CENTER := Vector2(80, 92)
const CIRCLE_RADIUS := 60.0

static var _cache: Dictionary = {}  # rank -> ImageTexture

var rank: int = 1
var _sprite: Sprite3D
var _label: Label3D


static func tier_color(for_rank: int) -> Color:
	return TIER_COLORS[clampi(for_rank, 1, 7) - 1]


static func tier_name(for_rank: int) -> String:
	return TIER_NAMES[clampi(for_rank, 1, 7) - 1]


func _init(start_rank: int = 1) -> void:
	name = "RankBadge"
	rank = clampi(start_rank, 1, 7)


func _ready() -> void:
	_sprite = Sprite3D.new()
	_sprite.name = "Star"
	_sprite.pixel_size = PIXEL_SIZE
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.no_depth_test = true
	_sprite.render_priority = 1
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Offset so the circle's centre (not the texture's) sits on the node.
	_sprite.offset = Vector2(TEXTURE_SIZE * 0.5 - CIRCLE_CENTER.x, CIRCLE_CENTER.y - TEXTURE_SIZE * 0.5)
	add_child(_sprite)
	_label = Label3D.new()
	_label.name = "Number"
	_label.font_size = 64
	_label.outline_size = 14
	_label.pixel_size = PIXEL_SIZE
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.render_priority = 3
	_label.outline_render_priority = 2
	_label.modulate = Color(1, 1, 1)
	_label.outline_modulate = Color(0.12, 0.07, 0.03)
	_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_label)
	set_rank(rank)


func set_rank(new_rank: int) -> void:
	rank = clampi(new_rank, 1, 7)
	if _sprite == null:
		return
	_sprite.texture = texture_for(rank)
	_label.text = str(rank)


func get_text() -> String:
	return _label.text if _label != null else str(rank)


## A quick scale punch, used when the rank arrives after a merge.
func pop() -> void:
	scale = Vector3.ONE * 0.2
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 1.35, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector3.ONE, 0.2)


# --- Texture -------------------------------------------------------------------

static func texture_for(for_rank: int) -> ImageTexture:
	var key := clampi(for_rank, 1, 7)
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var texture := ImageTexture.create_from_image(_draw(key))
	_cache[key] = texture
	return texture


static func _draw(for_rank: int) -> Image:
	var size := TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var tier := tier_color(for_rank)
	var star := _star_polygon(CIRCLE_CENTER + Vector2(0, 2), CIRCLE_RADIUS * 0.86, CIRCLE_RADIUS * 0.4)
	var star_outline := _star_polygon(CIRCLE_CENTER + Vector2(0, 2), CIRCLE_RADIUS * 0.86 + 5.0, CIRCLE_RADIUS * 0.4 + 4.0)
	var crown := _crown_polygon() if for_rank == 7 else PackedVector2Array()
	var crown_outline := _scaled(crown, Vector2(80, 30), 1.12) if for_rank == 7 else PackedVector2Array()
	var gems: Array[Vector2] = [Vector2(48, 14), Vector2(80, 4), Vector2(112, 14)]
	# 2×2 supersampling for smooth edges.
	var offsets: Array[Vector2] = [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]
	for y in size:
		for x in size:
			var sum := Color(0, 0, 0, 0)
			for o in offsets:
				sum += _shade(Vector2(x, y) + o, for_rank, tier, star, star_outline, crown, crown_outline, gems)
			image.set_pixel(x, y, sum / 4.0)
	image.generate_mipmaps()
	return image


static func _shade(p: Vector2, for_rank: int, tier: Color, star: PackedVector2Array, star_outline: PackedVector2Array,
		crown: PackedVector2Array, crown_outline: PackedVector2Array, gems: Array[Vector2]) -> Color:
	var d := p.distance_to(CIRCLE_CENTER)
	var out := Color(0, 0, 0, 0)
	# Circle base: dark enamel with a rim in the tier colour.
	if d <= CIRCLE_RADIUS:
		var shade := 0.1 + 0.06 * (1.0 - (p.y - (CIRCLE_CENTER.y - CIRCLE_RADIUS)) / (CIRCLE_RADIUS * 2.0))
		out = Color(shade * 1.2, shade, shade * 0.85, 0.96)
		if d > CIRCLE_RADIUS - 9.0:
			out = tier.darkened(0.25).lerp(tier.lightened(0.2), clampf((CIRCLE_CENTER.y - p.y) / CIRCLE_RADIUS * 0.5 + 0.5, 0.0, 1.0))
		elif d > CIRCLE_RADIUS - 12.0:
			out = Color(0.06, 0.04, 0.03, 1.0)
	elif d <= CIRCLE_RADIUS + 2.5:
		out = Color(0.08, 0.05, 0.03, 1.0)
	# The star: dark outline, then a tier-coloured body lit from the top.
	if Geometry2D.is_point_in_polygon(p, star_outline):
		out = Color(0.08, 0.05, 0.03, 1.0)
	if Geometry2D.is_point_in_polygon(p, star):
		var t := clampf((p.y - (CIRCLE_CENTER.y - CIRCLE_RADIUS)) / (CIRCLE_RADIUS * 2.0), 0.0, 1.0)
		out = tier.lightened(0.35).lerp(tier.darkened(0.2), t)
		out.a = 1.0
	if for_rank == 7:
		if Geometry2D.is_point_in_polygon(p, crown_outline):
			out = Color(0.08, 0.05, 0.03, 1.0)
		if Geometry2D.is_point_in_polygon(p, crown):
			var t2 := clampf((p.y - 2.0) / 40.0, 0.0, 1.0)
			out = Color(1.0, 0.95, 0.6).lerp(Color(0.9, 0.6, 0.15), t2)
		for i in gems.size():
			var gd := p.distance_to(gems[i])
			if gd <= 6.5:
				out = Color(0.08, 0.05, 0.03, 1.0)
			if gd <= 4.5:
				out = Color(0.95, 0.2, 0.35) if i != 1 else Color(0.3, 0.95, 1.0)
	return out


static func _star_polygon(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var angle := -PI / 2.0 + i * PI / 5.0
		var r := outer if i % 2 == 0 else inner
		points.append(center + Vector2(cos(angle), sin(angle)) * r)
	return points


static func _crown_polygon() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(40, 44), Vector2(44, 12), Vector2(60, 30), Vector2(80, 2),
		Vector2(100, 30), Vector2(116, 12), Vector2(120, 44),
	])


static func _scaled(points: PackedVector2Array, around: Vector2, factor: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in points:
		out.append(around + (point - around) * factor)
	return out
