class_name UnitAnimState
extends RefCounted
## The attack state machine behind one unit's animation. Pure logic, no
## nodes: CardUnitView feeds it simulation events and reads back the state
## and its progress to pose the rig. Holds no gameplay rules: the simulation
## has already dealt the damage when an attack arrives here.
##
## SPAWN -> IDLE
## IDLE -> WINDUP -> STRIKE -> RECOVER -> IDLE      (each basic attack)
## IDLE -> CAST -> IDLE                             (ability went off)
## IDLE <-> CHANNEL                                 (continuous beam units)
## any -> JAMMED while a saboteur jam is on the unit (attacks still queue)
##
## The STRIKE state starts with a "release": the moment the projectile,
## slash or beam leaves the unit. advance() returns it so the view can fire
## the matching VFX in step with the pose.

enum State { SPAWN, IDLE, WINDUP, STRIKE, RECOVER, CAST, CHANNEL, JAMMED }

const SPAWN_TIME := 0.42
const CAST_TIME := 0.5
## A channel ends when no attack has arrived for this long.
const CHANNEL_HOLD := 0.6

var state: State = State.SPAWN
## Seconds spent in the current state.
var elapsed: float = 0.0
var windup: float = 0.1
var strike: float = 0.08
var recover: float = 0.2
## True for units whose basic attack is one continuous beam.
var channels: bool = false
## Total releases so far (for tests and VFX alternation).
var releases: int = 0

var _jammed: bool = false
var _pending_attacks: int = 0
var _pending_cast: bool = false
var _since_attack: float = INF


func _init(windup_sec: float = 0.1, strike_sec: float = 0.08, recover_sec: float = 0.2, is_channel: bool = false) -> void:
	windup = windup_sec
	strike = strike_sec
	recover = recover_sec
	channels = is_channel


## A basic attack happened in the simulation.
func request_attack() -> void:
	_since_attack = 0.0
	if channels:
		if state == State.IDLE:
			_enter(State.CHANNEL)
		return
	# One queued attack is enough: a fast attacker restarts from RECOVER.
	_pending_attacks = mini(_pending_attacks + 1, 1)


## The unit's ability went off.
func request_cast() -> void:
	_pending_cast = true


func set_jammed(jammed: bool) -> void:
	_jammed = jammed


## 0..1 through the current state (1 for open-ended states).
func progress() -> float:
	var length := duration_of(state)
	return clampf(elapsed / length, 0.0, 1.0) if length > 0.0 else 1.0


func duration_of(which: State) -> float:
	match which:
		State.SPAWN:
			return SPAWN_TIME
		State.WINDUP:
			return windup
		State.STRIKE:
			return strike
		State.RECOVER:
			return recover
		State.CAST:
			return CAST_TIME
	return 0.0


func is_attacking() -> bool:
	return state == State.WINDUP or state == State.STRIKE or state == State.RECOVER


## Moves time on. Returns true when a release happened during this call.
func advance(delta: float) -> bool:
	elapsed += delta
	_since_attack += delta
	var released := false
	# Loop so that a long frame can pass through several short states.
	for i in 6:
		var next := _next_state()
		if next == state:
			break
		_enter(next)
		if next == State.STRIKE:
			released = true
			releases += 1
	return released


func _next_state() -> State:
	match state:
		State.SPAWN:
			return State.IDLE if elapsed >= SPAWN_TIME else state
		State.JAMMED:
			return State.IDLE if not _jammed else state
		State.IDLE:
			if _jammed:
				return State.JAMMED
			if _pending_cast:
				return State.CAST
			if _pending_attacks > 0:
				return State.WINDUP
			return state
		State.WINDUP:
			return State.STRIKE if elapsed >= windup else state
		State.STRIKE:
			return State.RECOVER if elapsed >= strike else state
		State.RECOVER:
			if _pending_attacks > 0 and not _jammed:
				return State.WINDUP
			return State.IDLE if elapsed >= recover else state
		State.CAST:
			return State.IDLE if elapsed >= CAST_TIME else state
		State.CHANNEL:
			if _since_attack >= CHANNEL_HOLD or _jammed:
				return State.IDLE
			return state
	return state


func _enter(next: State) -> void:
	elapsed = 0.0
	match next:
		State.WINDUP:
			_pending_attacks = maxi(_pending_attacks - 1, 0)
		State.CAST:
			_pending_cast = false
	state = next
