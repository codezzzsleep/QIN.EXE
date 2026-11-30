class_name SimClock
extends RefCounted
## Single simulation clock. 10 ticks = 1 sim-second.
## 1x speed = 10 ticks/real-second; 2x = 20 ticks/real-second.
## Nothing reads real time for resource generation.

signal tick_fired(tick: int)

const TICKS_PER_SECOND := 10
const MAX_CATCHUP_TICKS := 50  ## cap per frame to avoid spiral

var tick: int = 0
var speed: int = 1          ## 1 or 2
var paused: bool = true     ## start paused; UI explicitly unpauses
var _accumulator: float = 0.0

## Called from ConquestCore._process(delta). Returns ticks fired this frame.
func advance(delta: float) -> int:
	if paused:
		return 0
	_accumulator += delta * TICKS_PER_SECOND * speed
	var fired := 0
	while _accumulator >= 1.0 and fired < MAX_CATCHUP_TICKS:
		_accumulator -= 1.0
		tick += 1
		tick_fired.emit(tick)
		fired += 1
	return fired

func set_speed(s: int) -> void:
	speed = clampi(s, 1, 2)

func pause() -> void:
	paused = true
	_accumulator = 0.0

func resume() -> void:
	paused = false

func export_save() -> Dictionary:
	return {"tick": tick, "speed": speed}

func restore(d: Dictionary) -> void:
	tick = int(d.get("tick", 0))
	speed = clampi(int(d.get("speed", 1)), 1, 2)
	paused = true  ## always restore paused
	_accumulator = 0.0
