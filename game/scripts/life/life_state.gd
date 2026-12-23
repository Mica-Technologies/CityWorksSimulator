class_name LifeState
## What the buildings, their alarm systems and the people in them need to know of the game round them.

## Seconds from an alarm to the fire department when nothing drives there: a city engine that really
## has to come (Premises.engine) replaces this.
const FIRE_DEPT_DELAY := [300.0, 480.0, 600.0]
## [name, shortest and longest seconds between fires that start by themselves].
const FIRE_FREQUENCIES := [["Off", 0.0, 0.0], ["Rare", 900.0, 1800.0], ["Normal", 240.0, 900.0], ["Frequent", 60.0, 240.0]]
const BUSY := -1.0

## What the technician does about a fire: 0 leaves it to the fire department.
static var sim_level := 0
## Extinguishers and hoses can be taken down and used: only while something burns.
static var in_sim := false
## The buildings run: people come and go, systems answer.
static var live := true
static var on_job := false
static var town_clock := 36000.0
static var day_pace := 1.0
static var fire_speed := 1.0
static var fire_frequency := 0
static var start_hour := BUSY
static var weather := 0
static var people := true
static var reduce_flashing: bool:
	get:
		return GameState.reduce_flashing


static func mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
