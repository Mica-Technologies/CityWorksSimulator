class_name BeforeAfter
extends Node
## Two small pictures of a signal for the report of an upgrade: as it was when the work began, and as it is now. Each is one
## picture from in front of the first head that was worked on, and nothing is drawn in between.

const SIZE := Vector2i(300, 210)

var game: Game
var before: Texture2D
var after: Texture2D
var _of := -1                       # the signal
var _head := -1


## When the technician gets there, before the truck stands in the picture.
func _process(_delta: float) -> void:
	var j := game.jobs.active
	if j.is_empty() or int(j.info.get("show", -1)) < 0 or not game.signals.views.has(j.site.id):
		return
	if (_of != j.site.id or after) and game.player.perch.is_empty() and game.player.global_position.distance_to(j.site.at) < 60.0:
		_begin(game.signals.views[j.site.id], j.info.show)


func _begin(v: SiteView, h: int) -> void:
	drop()
	_of = v.site.id
	_head = h
	after = null
	before = _take(v)


func end(v: SiteView) -> void:
	if v and _of == v.site.id and before:
		after = _take(v)


func drop() -> void:
	_of = -1
	before = null
	after = null
	for c in get_children():
		c.queue_free()


func _take(v: SiteView) -> Texture2D:
	if DisplayServer.get_name() == "headless" or _head < 0 or _head >= v.head_at.size():
		return null
	var q: Array = v.site.d.heads[_head].h
	var way := Vector3(q[0], 0, q[1])
	var at := v.to_global(v.head_at[_head])
	var port := SubViewport.new()
	port.size = SIZE
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.fov = 21.0
	cam.far = 400.0
	port.add_child(cam)
	add_child(port)
	cam.look_at_from_position(at - way * 6.0 + Vector3(0, -0.8, 0), at)
	return port.get_texture()
