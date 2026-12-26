class_name First
## Work for other threads that several of them may begin at the same moment. The first of each kind goes by itself, and
## the rest wait for that one only.
##
## The engine keeps, with each sum of values whose type is not written down, how to work it out: it finds that the first
## time a line runs. Two threads that come to a line for the first time together can get in each other's way there, and
## then the game is gone. After one has been through, what the others find is already there.

static var _lock := Mutex.new()
static var _kinds := {}              # kind: a Mutex, held by the first of them
static var _over := {}               # kind: true once the first is done


## What to hand to the WorkerThreadPool in place of `work`.
static func of(kind: String, work: Callable) -> Callable:
	return _go.bind(kind, work)


static func _go(kind: String, work: Callable) -> void:
	_lock.lock()
	var over: bool = _over.has(kind)
	if not over and not _kinds.has(kind):
		_kinds[kind] = Mutex.new()
	var mine: Mutex = null if over else _kinds[kind]
	_lock.unlock()
	if over:
		work.call()
		return
	mine.lock()
	_lock.lock()
	over = _over.has(kind)
	_lock.unlock()
	if over:
		# Whoever was first is through: these need not wait for each other.
		mine.unlock()
		work.call()
		return
	work.call()
	_lock.lock()
	_over[kind] = true
	_lock.unlock()
	mine.unlock()
