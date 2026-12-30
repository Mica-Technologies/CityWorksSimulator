class_name Dice
## Where every number that is left to chance comes from. In play they are as good as thrown: each generator begins somewhere
## else each time. With --dice=<n> all of them begin where that number says, so a test sees the same day every time:
## the same cars, places and calls.
##
## Chance is not the only thing that makes two runs differ. Which piece of the city another thread has ready first, and how
## much fits into a millisecond, depends on the computer. So under --dice work that goes to another thread is waited for on the spot,
## no piece of work is cut short by the clock, and the clock itself is the game's. Nothing of this changes play.

static var fixed := false            # --dice was given
static var number := 0

## For what goes on as long as a sound is heard, and for that alone. The sound card has a clock of its own, which nothing here can hold,
## so how often this one is asked is never the same twice. It must not decide anything.
static var heard := RandomNumberGenerator.new()

static var _made := {}               # name: how many of it there are
static var _all: Array = []          # [name, generator], to tell two runs apart
static var _sum := 0
static var _trace := 0               # --dice-trace=<frames>: says that often what has become of them
const EVERY := 60


static func _static_init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dice="):
			fixed = true
			number = a.trim_prefix("--dice=").to_int()
		elif a.begins_with("--dice-trace="):
			_trace = maxi(1, a.trim_prefix("--dice-trace=").to_int())


## Before anything rolls: the first of the autoloads calls it.
static func begin() -> void:
	if fixed:
		seed(hash("everybody %d" % number))
		print("DICE --dice=%d" % number)


## A generator of one's own. The name says which: what others roll in between changes nothing for it, and the second of the same
## name rolls otherwise than the first.
static func of(name: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	shake(r, name)
	return r


## The same for one that is there already.
static func shake(r: RandomNumberGenerator, name: String) -> void:
	r.seed = start(name)
	if fixed:
		_all.append([name, r])


## A number to begin with that is another one each time, for what keeps its own.
static func start(name: String) -> int:
	if not fixed:
		return RandomNumberGenerator.new().seed
	var n: int = _made.get(name, 0)
	_made[name] = n + 1
	return hash("%s %d %d" % [name, n, number])


# ---------------------------------------------------------------- what depends on the computer

## Work for another thread, as WorkerThreadPool.add_task has it.
static func task(work: Callable, urgent := false) -> int:
	if not fixed:
		return WorkerThreadPool.add_task(work, urgent)
	# Never at the back of the line: one that is waited for by another on a small computer would not get its turn.
	var id := WorkerThreadPool.add_task(work, true)
	while not WorkerThreadPool.is_task_completed(id):
		OS.delay_usec(20)
	return id


## Whether so many microseconds have gone since `from`, which is Time.get_ticks_usec of then.
static func spent(from: int, usec: int) -> bool:
	return not fixed and Time.get_ticks_usec() - from >= usec


## Time.get_ticks_msec, or under --dice how long the game has been going: a step is always as long.
static func msec() -> int:
	return Time.get_ticks_msec() if not fixed else 5000 + Engine.get_physics_frames() * 1000 / Engine.physics_ticks_per_second


# ---------------------------------------------------------------- whether two runs were the same

## Each frame, from the first of the autoloads. The more often it asks, the more it would change what is rolled, so it asks
## as often whether anybody wants to know or not.
static func tick() -> void:
	var n := Engine.get_process_frames()
	if fixed and n % EVERY == 0:
		_sum = hash([_sum, randi()])
	if _trace > 0 and n % _trace == 0:
		print("DICE at %d: %x %s" % [n, _sum, " ".join(_all.map(func(q: Array) -> String: return "%s=%x" % [q[0].replace(" ", "_"), hash(q[1].state) & 0xffff]))])


static func end() -> void:
	if fixed:
		print("DICE end: %d frames, %x" % [Engine.get_process_frames(), hash([_sum, randi(), _all.map(func(q: Array) -> int: return q[1].state)])])
