class_name Unfinished
## A job half done, as plain values that can be written down and put back. The trades use this in `pack_job` and
## `unpack_job`; `Keeper` decides when.


## A job without what only this session has: models, cars, whatever stands in the street because of it.
static func slim(j: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in j:
		if k in ["uid", "desk"]:
			continue
		var v: Variant = Party._wrap(j[k])
		if _is(k, "info"):
			var info := {}
			for q: Variant in v:
				if Share.plain(q) and Share.plain(v[q]):
					info[q] = v[q]
			out[k] = info.duplicate(true)
		elif Share.plain(v):
			out[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	return out


## Lays what was saved over the job as it has just been set up. What the scene made for itself stays. `bare`: there was no
## scene yet when it was saved, so what is missing from it has not been taken away.
static func lay_over(j: Dictionary, saved: Dictionary) -> void:
	var s: Dictionary = Party._unwrap(saved)
	for k: Variant in s:
		if _is(k, "info") and j.get(k) is Dictionary:
			var now: Dictionary = j[k]
			for q: Variant in now.keys() if not s.has("bare") else []:
				if not s.info.has(q) and Share.plain(Party._wrap(now[q])):
					now.erase(q)
			for q: Variant in s.info:
				now[q] = _own(s.info[q])
		elif not _is(k, "bare"):
			j[k] = _own(s[k])


## A key that was set as `job.info` is no String but a StringName, also after it was saved.
static func _is(k: Variant, name_: String) -> bool:
	return (k is String or k is StringName) and k == name_


static func _own(v: Variant) -> Variant:
	return v.duplicate(true) if v is Dictionary or v is Array else v


## What a trade has changed in the city, from its `shared` tables: {table: {key: value}}.
static func tables(list: Array) -> Dictionary:
	var out := {}
	for q: Array in list:
		var now: Dictionary = q[1].call()
		if not now.is_empty() and Share.plain(now):
			out[q[0]] = now.duplicate(true)
	return out


## Makes the city as it was then: what is changed now and was not then is put right.
static func set_tables(list: Array, saved: Dictionary) -> void:
	for q: Array in list:
		var then: Dictionary = saved.get(q[0], {})
		for k: Variant in (q[1].call() as Dictionary).keys():
			if not then.has(k):
				q[2].call(k, null)
		for k: Variant in then:
			q[2].call(k, _own(then[k]))


## Some of what a thing has in it, by name.
static func props(o: Object, names: Array) -> Dictionary:
	var out := {}
	for k: String in names:
		var v: Variant = o.get(k)
		out[k] = squeeze(v) if v is PackedFloat32Array else _own(v)
	return out


static func set_props(o: Object, d: Dictionary) -> void:
	for k: String in d:
		var now: Variant = o.get(k)
		if now is Array and (now as Array).is_typed():
			(now as Array).assign(d[k])
		elif now is PackedFloat32Array:
			o.set(k, spread(d[k]))
		else:
			o.set(k, _own(d[k]))


## A long row of numbers, small enough for the save.
static func squeeze(a: PackedFloat32Array) -> String:
	return "" if a.is_empty() else "%d %s" % [a.size(), Marshalls.raw_to_base64(a.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD))]


static func spread(s: String) -> PackedFloat32Array:
	var q := s.split(" ")
	return PackedFloat32Array() if q.size() < 2 else Marshalls.base64_to_raw(q[1]).decompress(int(q[0]) * 4, FileAccess.COMPRESSION_ZSTD).to_float32_array()
