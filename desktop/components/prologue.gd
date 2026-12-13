extends RefCounted
var config=JSON.parse_string(FileAccess.get_file_as_string("res://data/prologue.json"))
var part=0
var elapsed=0.0
var exiting=false
var exit_age=0.0
func reset():
	part=0;elapsed=0;exiting=false;exit_age=0
func ready_for_click() -> bool:
	return elapsed>=config.first_lines.size()*config.line_seconds if part==0 else elapsed>=config.second_blocks.size()*config.block_seconds
func advance():
	if exiting or not ready_for_click():return
	if part==0:part=1;elapsed=0
	else:exiting=true;exit_age=0
func tick(dt:float) -> bool:
	if exiting:
		exit_age+=dt
		return exit_age>=config.exit_seconds
	elapsed+=dt
	return false
func opacity() -> float:return clampf(exit_age/config.exit_seconds,0,1) if exiting else 0.0
func snapshot() -> Dictionary:return {"part":part,"elapsed":elapsed,"exiting":exiting,"exit_age":exit_age}
func restore(s):
	if not s is Dictionary:return
	part=clampi(int(s.get("part",0)),0,1);elapsed=maxf(0,float(s.get("elapsed",0)));exiting=bool(s.get("exiting",false));exit_age=maxf(0,float(s.get("exit_age",0)))
func draw(canvas:CanvasItem,font:Font):
	canvas.draw_rect(Rect2(0,0,1920,1080),Color(0.015,0.024,0.035,0.69))
	if part==0:
		var y=160.0
		for i in range(config.first_lines.size()):
			var a=clampf((elapsed-i*config.line_seconds)/config.line_fade,0,1)
			canvas.draw_string(font,Vector2(270,y),config.first_lines[i],HORIZONTAL_ALIGNMENT_LEFT,1450,30,Color(0.87,0.87,0.84,a))
			y+=43
			if float(i) in config.paragraph_ends:y+=25
	elif elapsed<config.block_seconds*3:
		var index=mini(2,int(elapsed/config.block_seconds));var local=fmod(elapsed,config.block_seconds)
		var a=minf(clampf(local/config.block_fade,0,1),clampf((config.block_seconds-local)/config.block_fade,0,1))
		var lines=config.second_blocks[index];var y=480-lines.size()*24
		for line in lines:
			canvas.draw_string(font,Vector2(200,y),line,HORIZONTAL_ALIGNMENT_CENTER,1520,34,Color(0.87,0.87,0.84,a));y+=56
	if ready_for_click():canvas.draw_string(font,Vector2(0,980),config.prompt,HORIZONTAL_ALIGNMENT_CENTER,1920,24,Color(0.65,0.68,0.69,0.75+0.15*sin(elapsed*1.2)))
	if exiting:canvas.draw_rect(Rect2(0,0,1920,1080),Color(0,0,0,opacity()))
