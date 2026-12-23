extends Node3D
## The mat of asphalt with no screen: it cools by the clock and not by the frames, presses while it is hot, and
## shows what has been done to it.
##   godot --headless --path game res://scenes/paving_mat_test.tscn -- --test

var fails := 0
var checks := 0
var world := World.new()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	world.set_process(false)
	add_child(world)
	_cooling()
	_rolling()
	_steps()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func make() -> Lay:
	var l := Lay.new()
	add_child(l)
	l.set_process(false)
	l.air = 58.0
	l.setup(PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -60)]), PackedFloat32Array([0.0, 60.0]), 10.0, world)
	return l


func _cooling() -> void:
	var at := {}
	for fps: int in [15, 24, 60, 144]:
		var l := make()
		for c in l.heat.size():
			l.pave(c, 300.0, 0.0)
		for i in 300 * fps:
			l._process(1.0 / fps)
		at[fps] = l.heat[0]
		l.free()
	var want := 58.0 + 242.0 * exp(-Lay.COOL * 300.0)
	for fps: int in at:
		check(absf(at[fps] - want) < 1.0, "after five minutes at %d frames a second it is at %.0f degrees, not %.0f" % [fps, want, at[fps]])


func _rolling() -> void:
	var l := make()
	for c in 4:
		l.pave(c, [300.0, 200.0, 120.0, 300.0][c], 0.0)
	for i in 4:
		for c in 3:
			l.press(c, true)
	l.press(3, false)
	check(l.dens[0] >= 0.92 and l.dens[0] <= 0.97, "four passes on hot mix are enough: %.3f" % l.dens[0])
	check(l.dens[1] < l.dens[0] and l.dens[2] < 0.85 and l.cold[2] == 4, "and do little once it is cold: %.3f, %.3f" % [l.dens[1], l.dens[2]])
	check(l.torn[3] > 0.0 and l.torn[0] == 0.0, "a dry drum picks the mix up")
	l.free()


## Every step has to be drawn: what is changed is painted at the next look.
func _steps() -> void:
	var l := make()
	l._process(0.2)
	check(not l._dirty, "nothing to draw at rest")
	l.fill(l.dust, 1.0)
	check(l._dirty and l.share(l.dust, 0.5) == 1.0, "dust on the lane is drawn")
	l.over(0.0, 5.0, 0.0, 2.2, l.sweep)
	check(l.dust[1 * Lay.M + 2] == 0.0 and l.dust[1 * Lay.M] == 1.0, "the broom clears its own width")
	check(l.cell(-0.1, 0.0) == -1 and l.cell(0.0, Lay.WIDE) == -1 and l.cell(Lay.LONG - 0.01, 0.0) == Lay.N * Lay.M - 3, "off the strip is nowhere")
	for c in l.heat.size():
		l.pave(c, 300.0, 0.0)
	l._paint()
	var drawn := 0
	var last := 0.0
	for i in 40:
		l._process(0.5)
		if l._faded < last:
			drawn += 1
		last = l._faded
	check(drawn in [2, 3], "hot mix that only lies there is drawn again as it cools: %d times in 20 seconds" % drawn)
	var t0 := Time.get_ticks_usec()
	l._paint()
	print("drawing it takes %.2f ms, once every %.0f s while it is hot" % [(Time.get_ticks_usec() - t0) / 1000.0, Lay.FADE / (Lay.COOL * 240.0)])
	l.free()
