extends StyleBox
# Телеграфна стрічка: рвані кінці й шматок середини без розтягування за будь-якої довжини.
var tex: Texture2D
const END := 60.0

func _draw(ci: RID, r: Rect2) -> void:
	if tex == null:
		RenderingServer.canvas_item_add_rect(ci, r, Color(0.925, 0.885, 0.79))
		return
	var s := tex.get_size()
	var e := minf(END, r.size.x * 0.5)
	var rid := tex.get_rid()
	var mid := maxf(r.size.x - e * 2.0, 0.0)
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(r.position, Vector2(e, r.size.y)), rid, Rect2(0, 0, e, s.y))
	if mid > 0.0:
		RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(r.position + Vector2(e, 0), Vector2(mid, r.size.y)), rid, Rect2(e, 0, minf(mid, s.x - e * 2.0), s.y))
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(r.position + Vector2(r.size.x - e, 0), Vector2(e, r.size.y)), rid, Rect2(s.x - e, 0, e, s.y))
