extends Control
signal dismissed
var picture:Texture2D
var rect=Rect2()
var duration=0.25
var opacity=0.0
var closing=false
func _ready():
	size=Vector2(1920,1080);mouse_filter=Control.MOUSE_FILTER_STOP
	var scale_factor=minf(730.0/picture.get_width(),930.0/picture.get_height())
	var dimensions=picture.get_size()*scale_factor
	rect=Rect2((size-dimensions)/2,dimensions)
func _process(dt):
	opacity=move_toward(opacity,0.0 if closing else 1.0,dt/duration)
	queue_redraw()
	if closing and opacity<=0:
		dismissed.emit();queue_free()
func close():closing=true
func _input(event):
	# Capture before GUI buttons, including the menu beneath this modal.
	if event is InputEventKey:
		if event.pressed and event.keycode==KEY_ESCAPE:close()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and rect.has_point(event.position):close()
		get_viewport().set_input_as_handled()
func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.01,0.02,0.03,0.62*opacity))
	draw_texture_rect(picture,rect,false,Color(1,1,1,opacity))
