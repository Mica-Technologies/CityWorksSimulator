class_name DeviceTest
extends RefCounted
## The phone, the truck's tablet and the desk computer, worked with a pointer and the keys as a player does.
## Run with --auto=devices --devices.

var t: Node
var game: Game


func _init(test: Node) -> void:
	t = test
	game = test.game


func call_() -> void:
	var d := game.devices
	await t.frames(30)
	t.ok(d.by_truck(), "the day starts beside the truck")
	await t.key(KEY_TAB)
	await t.frames(30)
	t.ok(d.slate.up and game.windows.into == d.slate.screen and not game.windows.visible, "the tablet comes out by the truck")
	await t.pic("dev_slate")
	await tap("Map")
	t.ok(game.windows._tab == "Map", "its tabs work with a finger")
	await t.frames(10)
	await t.pic("dev_slate_map")
	await tap("Jobs")
	await t.key(KEY_TAB)
	await t.frames(30)
	t.ok(not d.slate.up and not game.player.frozen and game.windows.open_ == "", "and it is put away again")
	# Away from the truck it is the phone.
	game.player.global_position += Vector3(0, 0, 14)
	await t.frames(20)
	await t.key(KEY_TAB)
	await t.frames(30)
	t.ok(d.phone.up and not d.slate.up, "farther off it is the phone")
	await t.pic("dev_phone")
	for app: String in ["Jobs", "Map", "Messages", "Calls", "Weather", "Money", "Camera"]:
		d.phone.show_app(app)
		await t.frames(12)
		await t.pic("dev_phone_" + app.to_lower())
		var wide := d.phone.screen.root.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree() and not c is StreetMap and c.get_global_rect().end.x > Phone.PIXELS.x + 1.0)
		t.ok(wide.is_empty(), "%s fits the phone: %s" % [app, wide.slice(0, 3)])
	d.phone.show_app("Jobs")
	await t.frames(6)
	await tap("Take it")
	t.ok(not game.work.active.is_empty(), "a call can be taken on the phone")
	await t.frames(6)
	await t.pic("dev_phone_job")
	await t.key(KEY_ESCAPE)
	t.ok(d.phone.app == "", "Escape goes home first")
	await t.key(KEY_ESCAPE)
	await t.frames(30)
	t.ok(not d.phone.up and not d.busy(), "and then to the pocket")
	game.work.give_up()
	# The computer at the shop.
	await game.go_to_base()
	await t.frames(60)
	t.ok(not d.desks.is_empty(), "the shop has a computer")
	if d.desks.is_empty():
		return
	await t.pic("dev_lot")
	var pc := d.desks[0]
	game.player.global_position = pc.global_transform * Vector3(-0.1, 0, -1.25) * Vector3(1, 0, 1) + Vector3(0, pc.global_position.y - 0.74, 0)
	var to := pc.global_transform * Vector3(-0.07, 0.28, 0) - game.player.global_position - Vector3(0, Player.EYE, 0)
	game.player.face(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await t.frames(20)
	await t.pic("dev_desk")
	t.ok(game.player.target == pc.seat, "it can be pointed at: %s" % [game.player.target])
	game.player.use()
	await t.frames(60)
	t.ok(d.pc == pc and game.windows.into == pc.screen, "it can be sat at")
	await t.pic("dev_pc")
	t.ok(pc.screen._over != null, "its picture is sharp: fov %.2f" % game.player.cam.fov)
	await tap("Guide")
	await t.frames(6)
	await t.pic("dev_pc_guide")
	await t.key(KEY_ESCAPE)
	await t.frames(40)
	t.ok(d.pc == null and game.player.close_up == null, "and stood up from")


## Presses the button with this on it through the glass.
func tap(text: String) -> void:
	var s := game.devices.screen()
	var l := s.root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and (b.text == text or b.tooltip_text == text))
	t.ok(not l.is_empty(), "there is a %s button" % text)
	if l.is_empty():
		return
	var at: Vector2 = (l[0] as Button).get_global_rect().get_center() / Vector2(s.logical)
	var w := s.global_transform * Vector3((at.x - 0.5) * s.size_m.x, (0.5 - at.y) * s.size_m.y, 0)
	var p := game.player.cam.unproject_position(w)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		game.devices._input(e)
		await t.frames(2)
