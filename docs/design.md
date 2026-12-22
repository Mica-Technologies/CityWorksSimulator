# Design

**The idea.** A signal is a machine with a reason for everything it does. The game lets the player find
the reason, with the tools a technician has.

**Simulation first.** The controller, the cabinet and the monitor are plain data stepped ten times a
second. What is drawn only reads them. That is why every signal near the player runs, why a test can run
every signal on the map, and why a fault behaves properly in ways nobody planned.

**Faults are physical.** A job breaks one thing: an output, a wire, a part, a value, a switch. The job
is done when the signal is right again, whichever way the player got there.

**Marking.** Out of 100: safety 35, right repair 20, true cause 20, time 15, records 10. Reading the
monitor before resetting it, killing a circuit before touching it and putting cones out all count.
Good parts changed without need cost marks. A serious safety mistake caps the stars.

**Signals.** Mast arms are the rule. Span wire is for older signals and the outskirts, posts for small
downtown corners. Lefts are protected, flashing-arrow or doghouse by the road and its age.

**Cabinets.** Three kinds: a large and a small NEMA cabinet and a 332 rack. One set of parts serves all;
a table says where each goes. Makers' names are invented.

**World.** Generated ahead of time, stored in 200 m squares, read on worker threads around the player.
At the edge of the map a position is only good to half a millimetre. Lettering and other thin layers
must stand off more than that.

**Adding a job.** In `jobs.gd`: a line in `KINDS` and `CAUSES`, a case in `suits`, `inject` and
`mended`. In `job_test.gd`: how it shows and how it is mended.
