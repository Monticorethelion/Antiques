extends Node
## A list that scrolls fades out at the edge where it goes on, so a line cut in half by the edge reads as
## "there's more" and not as a mistake. Drawn over the list's own children, in the color of its paper:
##   preload("res://ui/scroll_fade.gd").on(scroll)                     # on Palette.PAPER
##   preload("res://ui/scroll_fade.gd").on(scroll, Palette.WOOD_DARK)  # on wood
## It also makes the list scroll from anywhere a finger lands (ui/touch_scroll.gd).

const DEPTH := 26.0

var paper := Palette.PAPER
var _list: ScrollContainer
var _item: RID

static func on(list: ScrollContainer, col := Palette.PAPER) -> void:
	var f = load("res://ui/scroll_fade.gd").new()
	f.paper = col
	list.add_child(f)
	preload("res://ui/touch_scroll.gd").on(list)

func _ready() -> void:
	_list = get_parent()
	_item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_item, _list.get_canvas_item())
	RenderingServer.canvas_item_set_draw_index(_item, 1000)
	var bar := _list.get_v_scroll_bar()
	bar.value_changed.connect(func(_v): _paint())
	bar.changed.connect(_paint)
	_list.resized.connect(_paint)
	_paint()

func _exit_tree() -> void:
	if _item.is_valid():
		RenderingServer.free_rid(_item)
		_item = RID()

func _paint() -> void:
	if not _item.is_valid():
		return
	RenderingServer.canvas_item_clear(_item)
	var bar := _list.get_v_scroll_bar()
	var w := _list.size.x - (bar.size.x if bar.visible else 0.0)
	var h := _list.size.y
	var below := bar.max_value - bar.page - bar.value
	_edge(0.0, DEPTH, w, clampf(bar.value / DEPTH, 0.0, 1.0))
	_edge(h, h - DEPTH, w, clampf(below / DEPTH, 0.0, 1.0))

func _edge(y_edge: float, y_in: float, w: float, a: float) -> void:
	if a <= 0.0 or w <= 0.0:
		return
	var solid := Color(paper, a)
	var clear := Color(paper, 0.0)
	RenderingServer.canvas_item_add_polygon(_item, PackedVector2Array([Vector2(0, y_edge), Vector2(w, y_edge), Vector2(w, y_in), Vector2(0, y_in)]),
		PackedColorArray([solid, solid, clear, clear]))
