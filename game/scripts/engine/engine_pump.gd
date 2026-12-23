class_name EnginePump
extends RefCounted
## The pump in the middle of the engine. Water comes from its own tank or from a hydrant, the throttle gives it
## pressure, and hose takes some of that away again: by the square of the flow, and for every foot.

const TANK := 750.0                  # gallons
const TOP := 250.0                   # psi with the throttle wide open
const RATED := 1500.0                # gallons a minute
const NOZZLE_FT := 200.0             # the hose laid across behind the cab
const NOZZLE_C := 15.5               # friction in 1 3/4 inch hose
const NOZZLE_K := 21.2               # 150 gallons a minute at 50 psi
const FDC_C := 2.0                   # 2 1/2 inch hose, 100 feet of it
const HEAD_GPM := 25.0               # an open sprinkler
const RIGHT := [100.0, 160.0]        # discharge pressure for the nozzle line: weak under it, wild over it
const FDC_PSI := 125.0               # what a sprinkler connection wants at the least

var tank := TANK
var engaged := false
var throttle := 0.0                  # 0 to 1
var tank_valve := false              # tank to pump
var refill := false                  # pump to tank
var line_gate := false
var fdc_gate := false
var intake_open := false
var main_gpm := 0.0                  # what the hydrant can give through the supply line, 0 with none
var main_psi := 0.0
var psi := 0.0                       # at the discharge
var intake := 0.0
var flow := 0.0                      # all that leaves the pump, gallons a minute
var nozzle_gpm := 0.0
var used := 0.0                      # gallons put out in all
var starved := false                 # asked for more than comes in


## What a hose lets through at a pump pressure: nozzle and friction in one.
static func through(pdp: float, feet: float, c: float, k: float, lift_ft := 0.0) -> float:
	var p := pdp - lift_ft * 0.434
	return sqrt(p / (1.0 / (k * k) + c * feet / 1000000.0)) if p > 0.0 else 0.0


## Psi lost in a hose at a flow.
static func friction(gpm: float, feet: float, c: float) -> float:
	return c * pow(gpm / 100.0, 2.0) * feet / 100.0


func has_water() -> bool:
	return tank_valve and tank > 0.5 or intake_open and main_gpm > 5.0


func on_hydrant() -> bool:
	return intake_open and main_gpm > 5.0


## What the nozzle would throw if it were opened now.
func could() -> float:
	return through(psi, NOZZLE_FT, NOZZLE_C, NOZZLE_K) if line_gate and has_water() else 0.0


func turn(up: bool) -> void:
	throttle = clampf(throttle + (0.04 if up else -0.04), 0.0, 1.0)


func step(dt: float, nozzle_open: bool, heads := 0) -> void:
	var from_main := main_gpm if intake_open else 0.0
	intake = main_psi if from_main > 0.0 else 0.0
	var wet := has_water()
	# A pump adds to what the hydrant already brings.
	var want := (maxf(throttle * TOP, intake * 0.9) if engaged else 0.0) if wet else 0.0
	var ask := 0.0
	var line := 0.0
	if engaged and wet:
		if line_gate and nozzle_open:
			line = through(want, NOZZLE_FT, NOZZLE_C, NOZZLE_K)
			ask += line
		if fdc_gate and want >= 40.0:
			ask += heads * HEAD_GPM
	var have := minf(ask, from_main)
	var from_tank := minf(ask - have, RATED) if tank_valve and tank > 0.5 else 0.0
	starved = ask > 1.0 and have + from_tank < ask * 0.9
	var share := (have + from_tank) / ask if ask > 1.0 else 1.0
	want *= share
	psi = move_toward(psi, want, dt * (90.0 if want > psi else 160.0))
	flow = have + from_tank
	nozzle_gpm = line * share
	tank = maxf(0.0, tank - from_tank * dt / 60.0)
	used += flow * dt / 60.0
	if refill and from_main > flow:
		tank = minf(TANK, tank + minf(from_main - flow, 500.0) * dt / 60.0)
	if from_main > 0.0:
		intake = maxf(5.0, main_psi * (1.0 - 0.5 * pow(clampf(flow / maxf(from_main, 1.0), 0.0, 1.0), 1.85)))


## Seconds of water left in the tank at the flow of one nozzle line.
func seconds() -> float:
	return tank / 150.0 * 60.0


func feeds_fdc() -> bool:
	return engaged and fdc_gate and psi >= 100.0 and has_water()


func text() -> String:
	return "Discharge %d psi, intake %d psi, tank %d gallons" % [roundi(psi), roundi(intake), roundi(tank)]
