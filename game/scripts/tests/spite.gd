class_name Spite
extends Logger
## For tests of what comes over the network: makes a sound message unsound in ways that are easy to miss, and counts
## every error that the engine or a script reports meanwhile.

static var _lock := Mutex.new()
var errors: Array = []


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
	# What is no more than rubbish cannot be unpacked, and the engine says so.
	if "ompression" in rationale + code + file or kind == ERROR_TYPE_WARNING:
		return
	_lock.lock()
	errors.append("%s %s (%s:%d, %s)" % [code, rationale, file, line, function])
	_lock.unlock()


static func watch() -> Spite:
	var s := Spite.new()
	OS.add_logger(s)
	return s


## What came up since the last time, each once.
func since() -> Array:
	_lock.lock()
	var out := {}
	for e: String in errors:
		out[e] = true
	errors = []
	_lock.unlock()
	return out.keys()


static func junk(r: RandomNumberGenerator) -> Variant:
	var l: Array = [null, true, -1, 0, 9, 99, 1 << 40, -(1 << 40), 0.5, NAN, INF, -INF, 1e30, "", "x", "../../x", "res://scripts/game.gd", "x".repeat(9000), [], [[]], {}, {"script": 1}, [null, null], {5: {}}, Vector3.INF, Vector3(1e9, 0, 0), Vector2i(-5, 999999), Color(NAN, 0, 0),
		Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO), Transform3D(Basis.IDENTITY, Vector3(NAN, 0, 0)), PackedByteArray(), PackedByteArray([1, 2, 3]), PackedFloat32Array([NAN]), PackedInt32Array([-1, 1 << 30]), PackedVector3Array([Vector3.INF]), ["@s", 5], ["@p", 5], ["@k", 7]]
	return l[r.randi() % l.size()]


## The same thing with one to three places in it changed.
static func twist(v: Variant, r: RandomNumberGenerator) -> Variant:
	var box := [v.duplicate(true) if v is Array or v is Dictionary else v]
	for i in r.randi_range(1, 3):
		_change(box, r)
	return box[0] if not box.is_empty() else null


static func _change(at: Variant, r: RandomNumberGenerator) -> void:
	var keys: Array = range(at.size()) if at is Array else at.keys()
	if keys.is_empty():
		return
	var k: Variant = keys[r.randi() % keys.size()]
	var v: Variant = at[k]
	if at is Array and at.is_typed() or at.is_read_only():
		return
	# Mostly farther in: most of what can go wrong is there.
	if (v is Array or v is Dictionary) and not v.is_empty() and r.randf() < 0.85:
		_change(v, r)
		return
	match r.randi() % 5:
		0:
			if at is Dictionary:
				at.erase(k)
			else:
				at.remove_at(k)
		1:
			if at is Dictionary:
				at[junk(r)] = junk(r)
			else:
				at.append(junk(r))
		2:
			# The same kind of value, but one that there cannot be.
			match typeof(v):
				TYPE_INT: at[k] = [-1, -7, 17, 300, 1 << 31, 1 << 62][r.randi() % 6]
				TYPE_FLOAT: at[k] = [NAN, INF, -1.0, 1e30][r.randi() % 4]
				TYPE_STRING: at[k] = ["", "nothing", "x".repeat(6000)][r.randi() % 3]
				TYPE_BOOL: at[k] = not v
				TYPE_VECTOR3: at[k] = [Vector3(NAN, 0, 0), Vector3(1e12, 0, 0)][r.randi() % 2]
				TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_COLOR_ARRAY:
					v = v.duplicate()
					v.resize([0, 1, v.size() + 1, maxi(0, v.size() - 1)][r.randi() % 4])
					at[k] = v
				_: at[k] = junk(r)
		_: at[k] = junk(r)
