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

## What the city rolls that has no generator of its own. Nothing of the game asks the engine's randi and shuffle: the engine rolls
## those as well, for itself and when it likes.
static var city := RandomNumberGenerator.new()

## For how things look and sound: the pitch of a noise, a spark, how somebody stands, the last digit of a meter. It falls alike each time
## too, but has nothing to do with what the city rolls. A new puff of smoke must not send the traffic another way.
static var looks := RandomNumberGenerator.new()

## For what goes on as long as a sound is heard, and for that alone. The sound card has a clock of its own, which nothing here can hold,
## so how often this one is asked is never the same twice. It must not decide anything.
static var heard := RandomNumberGenerator.new()

static var _made := {}               # name: how many of it there are
static var _all: Array = []          # [name, generator], to tell two runs apart
static var _live := false            # --dice-live: the clock is the real one all the same
static var _clock := 5000.0          # ms of the game's own, up to which step
static var _steps := 0
static var _trace := 0               # --dice-trace=<frames>: says that often what has become of them


static func _static_init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dice="):
			fixed = true
			number = a.trim_prefix("--dice=").to_int()
		elif a == "--dice-live":
			_live = true
		elif a.begins_with("--dice-trace="):
			_trace = maxi(1, a.trim_prefix("--dice-trace=").to_int())


## Before anything rolls: the first of the autoloads calls it, if there is a --dice.
static func begin() -> void:
	if fixed:
		seed(hash("everybody %d" % number))
		shake(city, "city")
		shake(looks, "looks")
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


## For a test that wants the city to roll the same from here on, as often as it likes.
static func again(n: int) -> void:
	seed(n)
	city.seed = n


static func shuffle(l: Array) -> void:
	for i in range(l.size() - 1, 0, -1):
		var j := city.randi_range(0, i)
		var was: Variant = l[i]
		l[i] = l[j]
		l[j] = was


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
## A test may change how long that is on the way, so they are added up. What two games on a network tell each other takes real time.
static func msec() -> int:
	if not fixed or _live:
		return Time.get_ticks_msec()
	var n := Engine.get_physics_frames()
	_clock += (n - _steps) * 1000.0 / Engine.physics_ticks_per_second
	_steps = n
	return int(_clock)


# ---------------------------------------------------------------- whether two runs were the same

## Each frame, from the first of the autoloads.
static func tick() -> void:
	msec()
	var n := Engine.get_process_frames()
	if _trace > 0 and n % _trace == 0:
		print("DICE at %d: %s" % [n, " ".join(_all.map(func(q: Array) -> String: return "%s=%x" % [q[0].replace(" ", "_"), hash(q[1].state) & 0xffff]))])


static func end() -> void:
	if fixed:
		print("DICE end: %d frames, %x" % [Engine.get_process_frames(), hash(_all.map(func(q: Array) -> int: return q[1].state))])
