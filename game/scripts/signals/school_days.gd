class_name SchoolDays
extends RefCounted
## When there is school: which days, from when to when, and so when the beacons of a school zone ought to flash. A day is
## counted from the first Monday, as `Career.day` does, so everybody in a city has the same days without being told.

const LEAD := 40                  # minutes before the first bell from which children come
const AFTER := 10                 # and after it, for the late ones
const OUT_LEAD := 10              # before the last bell, and after it
const OUT_AFTER := 30
const FULL := "school"
const EARLY := "early"
const HOLIDAY := "holiday"
const TEACHERS := "teachers"
const WEEKEND := "weekend"
const SAYS := {FULL: "School day", EARLY: "Early release", HOLIDAY: "Holiday, no school", TEACHERS: "Teachers' day, no classes", WEEKEND: "Weekend"}


## What kind of day it is. Every third week has a Wednesday with early release, every sixth a Monday off and every sixth a
## Friday on which only the teachers are there.
static func kind(day: int) -> String:
	var wd := posmod(day, 7)
	var week := floori(day / 7.0)
	if wd >= 5:
		return WEEKEND
	if wd == 0 and posmod(week, 6) == 4:
		return HOLIDAY
	if wd == 4 and posmod(week, 6) == 2:
		return TEACHERS
	if wd == 2 and posmod(week, 3) == 1:
		return EARLY
	return FULL


## The bells of a school, in minutes of the day: `start`, `out`, and `early` for a day of early release.
static func bells(id: String) -> Dictionary:
	var h := hash("bells of " + id)
	var out := 870 + 15 * (h / 4 % 3)
	return {"start": 480 + 10 * (h % 4), "out": out, "early": out - 165}


## From when to when the beacons flash on such a day, in minutes: [[from, to], …].
static func hours(id: String, what: String) -> Array:
	if what not in [FULL, EARLY]:
		return []
	var b := bells(id)
	var out: int = b.early if what == EARLY else b.out
	return [[b.start - LEAD, b.start + AFTER], [out - OUT_LEAD, out + OUT_AFTER]]


## Whether children come or go at this minute, and which way: 1 to school, -1 home, 0 neither.
static func rush(id: String, day: int, minute: float) -> int:
	var list := hours(id, kind(day))
	for i in list.size():
		if minute >= list[i][0] and minute < list[i][1]:
			return 1 if i == 0 else -1
	return 0


## A minute of the day as it is said: 7:20 AM.
static func said(minute: float) -> String:
	var m := posmod(floori(minute), 1440)
	return "%d:%02d %s" % [(m / 60 + 11) % 12 + 1, m % 60, "AM" if m < 720 else "PM"]


## The next day after this one on which school isn't as always: how many days from now. Weekends don't count.
static func next_special(day: int) -> int:
	for i in range(1, 43):
		if kind(day + i) not in [FULL, WEEKEND]:
			return i
	return 0
