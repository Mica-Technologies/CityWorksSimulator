class_name EngineMarks
## Marks of a run out of a hundred: safety 35, right work 20, the cause 20, the time 15, the report 10.
## Kept apart from the scene, so that the sums can be tested.

## `r`: {blames: [[points, text]], wrong: [[points, text]], cause: bool or null, minutes, limit, records: 0 to 10, why}
static func sum(r: Dictionary) -> Dictionary:
	var notes := []
	var care := 35
	for b: Array in r.blames:
		care -= int(b[0])
		notes.append([-int(b[0]), b[1]])
	care = maxi(0, care)
	var right := 20
	for b: Array in r.wrong:
		var n := mini(right, int(b[0]))
		right -= n
		if n > 0:
			notes.append([-n, b[1]])
	var total := care + right
	# A run with nothing to find out gives those marks for free.
	if r.cause == null:
		total += 20
	elif r.cause:
		total += 20
		notes.append([20, "Named the cause: %s" % str(r.true_cause).to_lower()])
	else:
		notes.append([-20, "The cause was: %s" % str(r.true_cause).to_lower()])
	var time := maxi(0, 15 - int(maxf(0.0, float(r.minutes) / float(r.limit) - 1.0) * 20.0))
	if time < 15:
		notes.append([time - 15, "Took %d minutes; the target was %d" % [int(r.minutes), int(r.limit)]])
	total += time + int(r.records)
	if int(r.records) < 10:
		notes.append([int(r.records) - 10, r.why])
	var stars := mini(2 if care < 18 else 5, 5 if total >= 95 else (4 if total >= 85 else (3 if total >= 70 else (2 if total >= 55 else 1))))
	return {"total": total, "stars": stars, "notes": notes}
