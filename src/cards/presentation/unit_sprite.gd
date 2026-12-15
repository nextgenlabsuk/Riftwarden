class_name UnitSprite
extends Sprite3D
## A painted unit standing on its tile: a camera-facing sprite that picks one
## of the four directional views from where the unit is turned, and acts out
## the same UnitAnimState as the procedural figure (idle bob, wind-up, lunge,
## cast pulse, jam shake). A light layer over CardUnitView: the UnitRig still
## runs underneath (hidden) for facing and the muzzle point.

## Painted figure height in the view's local units (CardUnitView scales by
## MODEL_SCALE), matched to the procedural figures.
const FIGURE_HEIGHT := 1.85
const S := UnitAnimState.State

var card_id: String = ""
var view: String = "down"
var _textures: Dictionary = {}


func _init(id: String = "") -> void:
	card_id = id
	name = "PaintedSprite"
	for direction in UnitArt.DIRECTIONS:
		_textures[direction] = UnitArt.texture(card_id, direction)
	texture = _textures.get("down") as Texture2D
	pixel_size = FIGURE_HEIGHT / 360.0
	offset = UnitArt.feet_offset_3d()
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shaded = false
	double_sided = false
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Shows the view for this yaw and poses the sprite for this frame.
func animate(time: float, yaw: float, anim: UnitAnimState) -> void:
	set_view(UnitArt.view_for_yaw(yaw))
	var bob := 0.025 * sin(time * 2.6)
	var stretch := 1.0 + 0.02 * sin(time * 2.6 + 0.6)
	var lean := 0.0
	var glow := 0.0
	var p := anim.progress()
	match anim.state:
		S.WINDUP:
			stretch -= 0.08 * ease(p, 0.6)       # crouch
			lean = -0.12 * ease(p, 0.6)          # pull back
		S.STRIKE:
			stretch += 0.1 * sin(PI * p)          # spring up
			lean = lerpf(-0.12, 0.22, ease(p, 0.4))
		S.RECOVER:
			lean = 0.22 * (1.0 - ease(p, 1.6))
		S.CAST:
			var pulse := sin(PI * p)
			bob += 0.12 * pulse
			stretch += 0.06 * pulse
			glow = pulse
		S.CHANNEL:
			bob += 0.06 + 0.02 * sin(time * 18.0)
			glow = 0.8
		S.JAMMED:
			lean = 0.04 * sin(time * 38.0)
	# Lunge toward where the unit faces on screen: sideways or up/down the
	# board (local x is screen right, local z toward the camera).
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	position = forward * lean + Vector3(0.0, bob, 0.0)
	scale = Vector3(1.0 / sqrt(stretch), stretch, 1.0)
	modulate = Color(1, 1, 1).lerp(Color(1.35, 1.3, 1.15), glow * 0.6)


func set_view(next: String) -> void:
	if next == view or not _textures.has(next):
		return
	view = next
	texture = _textures[next] as Texture2D
