class_name UnitView2D
extends Node2D
## A unit on an ArenaMap slot: its card portrait on a faction-coloured disc,
## the merge-rank badge (RankBadge tier colours) and glow rings for selected
## and merge-twin states. Pops in on summon and merge, lunges when it attacks.

const SIZE := 96.0

var unit_id: int = 0
var card_id: String = ""
var faction: String = ""
var rank: int = 1
var selected: bool = false
var twin: bool = false
var stunned: bool = false

var _portrait: Texture2D
var _pulse: float = 0.0


func setup(unit: CardUnit) -> UnitView2D:
	unit_id = unit.unit_id
	card_id = unit.card_id
	faction = str(unit.card.get("faction", ""))
	rank = unit.merge_rank
	name = "Unit_%d" % unit.unit_id
	_portrait = CardPortraits.get_portrait(card_id)
	return self


func sync(unit: CardUnit, is_selected: bool, is_twin: bool, is_stunned: bool) -> void:
	if unit.merge_rank != rank or is_selected != selected or is_twin != twin or is_stunned != stunned:
		rank = unit.merge_rank
		selected = is_selected
		twin = is_twin
		stunned = is_stunned
		queue_redraw()


func _process(delta: float) -> void:
	if twin:
		_pulse = fmod(_pulse + delta * 4.0, TAU)
		queue_redraw()


func get_rank_text() -> String:
	return str(rank)


func play_summon() -> void:
	scale = Vector2(0.2, 0.2)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_merge_in() -> void:
	scale = Vector2(1.35, 1.35)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func play_remove() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(0.1, 0.1), 0.15)
	tween.tween_callback(queue_free)


## A short hop toward the target.
func play_attack(toward: Vector2) -> void:
	var nudge := (toward - global_position).normalized() * 8.0
	var tween := create_tween()
	tween.tween_property(self, "position", position + nudge, 0.06)
	tween.tween_property(self, "position", position, 0.1)


func _draw() -> void:
	var r := SIZE * 0.5
	var colour := MenuTheme.faction_color(faction)
	if twin:
		draw_circle(Vector2.ZERO, r + 6.0 + sin(_pulse) * 2.0, Color(1.0, 0.85, 0.3, 0.75))
	if selected:
		draw_circle(Vector2.ZERO, r + 7.0, Color("#57c4e5"))
	draw_circle(Vector2.ZERO, r, Color("#2b241b"))
	draw_circle(Vector2.ZERO, r - 3.0, colour)
	if _portrait != null:
		draw_texture_rect(_portrait, Rect2(-r + 4.0, -r + 2.0, SIZE - 8.0, SIZE - 8.0), false)
	else:
		draw_string(ThemeDB.fallback_font, Vector2(-r, 10), card_id.get_slice("_", 1).capitalize(),
			HORIZONTAL_ALIGNMENT_CENTER, SIZE, 18, Color.WHITE)
	if stunned:
		draw_circle(Vector2.ZERO, r - 3.0, Color(1.0, 0.6, 0.15, 0.4))
	_draw_badge(Vector2(r - 14.0, r - 14.0))


func _draw_badge(at: Vector2) -> void:
	var tier := RankBadge.tier_color(rank)
	draw_circle(at, 17.0, Color("#2b241b"))
	draw_circle(at, 14.0, tier)
	var font := ThemeDB.fallback_font
	draw_string_outline(font, at + Vector2(-17, 7), str(rank), HORIZONTAL_ALIGNMENT_CENTER, 34, 20, 4, Color("#2b241b"))
	draw_string(font, at + Vector2(-17, 7), str(rank), HORIZONTAL_ALIGNMENT_CENTER, 34, 20, Color.WHITE)
