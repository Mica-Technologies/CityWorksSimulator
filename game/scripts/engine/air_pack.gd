class_name AirPack
extends RefCounted
## The air a firefighter carries: a bottle with 45 minutes on its label, which is about 20 of hard work. Its bell
## starts when a third is left, and that third is for the way out.

const FULL := 4500.0                 # pounds per square inch
const BELL := 1500.0
const REST := 2.4                    # psi a second, standing still
const WORK := 5.2                    # and with a charged line or somebody in your arms

var psi := FULL
var worn := false
var mask := false


## A mask that gives air: with the bottle empty it is only a window.
func good() -> bool:
	return worn and mask and psi > 0.0


func low() -> bool:
	return worn and psi <= BELL


func ringing() -> bool:
	return low() and mask and psi > 0.0


## Breathes for `dt` seconds; `effort` from 0 at rest to 1 at hard work. True when the bell has just started.
func breathe(dt: float, effort: float) -> bool:
	if not worn or not mask or psi <= 0.0:
		return false
	var was := psi
	psi = maxf(0.0, psi - lerpf(REST, WORK, clampf(effort, 0.0, 1.0)) * dt)
	return was > BELL and psi <= BELL


func minutes(effort := 0.7) -> float:
	return psi / lerpf(REST, WORK, effort) / 60.0


func refill() -> void:
	psi = FULL


func text() -> String:
	return "%d psi" % (roundi(psi / 50.0) * 50)
