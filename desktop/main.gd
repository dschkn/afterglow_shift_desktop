extends Node2D
const Story = preload("res://story.gd")
const INK = Color("e3e0d5")
const MUTED = Color("8eaaa9")
const AMBER = Color("d6ac75")
var story = Story.new()
var ui: Control
var overlay: Control
var body: RichTextLabel
var hint: Label
var textures = {}
var font = preload("res://assets/body.ttf")
var mode = "menu"
var panel_mode = ""
var age = 0.0
var clock_time = 0.0
var reveal = 0.0
var moving = false
var facing = 1
var chapter = "01 / ЗВОНОК"
var toast = ""
var toast_time = 0.0
var inspect_text = ""
var inspect_time = 0.0
var fade = 0.0
var last_scene = ""
var music = preload("res://components/music_fader.gd").new()
var prologue = preload("res://components/prologue.gd").new()
var viewer: Control
var inspect_sound=AudioStreamPlayer.new()
var directing=JSON.parse_string(FileAccess.get_file_as_string("res://data/direction.json"))
var room_objects=JSON.parse_string(FileAccess.get_file_as_string("res://data/room_objects.json"))
var portrait_values={}
var portrait_starts={}
var portrait_targets={}
var portrait_age=0.0
var notice_text=""
var notice_age=0.0
var notices_seen=[]
var ambience = AudioStreamPlayer.new()
var fx = AudioStreamPlayer.new()
var footstep = AudioStreamPlayer.new()
var reach=0.0
var settings = {"eco":true,"music":0.45,"effects":0.5,"fullscreen":false,"speed":42.0}
var bridge = {}
var sections = []
var room_frames = []
var audio_key = ""
var autosave_clock = 0.0
var ui_text = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui_ru.json"))
var exploration = JSON.parse_string(FileAccess.get_file_as_string("res://data/exploration.json"))
var idle_time = 0.0
var click_lock = 0.0
var skip_clock = 0.0
var ui_select=AudioStreamPlayer.new()
var ui_confirm=AudioStreamPlayer.new()
var selected_control: Control
var ui_select_count=0
var ui_confirm_count=0
var dialogue_delay=0.0

func _ready():
	get_tree().auto_accept_quit=false
	Engine.max_fps = 60
	bridge = JSON.parse_string(FileAccess.get_file_as_string("res://data/bridge.json"))
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://data/frames.json"))
	sections = manifest.sections
	room_frames = manifest.room
	for player in [music, ambience, fx, footstep,inspect_sound,ui_select,ui_confirm]: add_child(player)
	ambience.finished.connect(func(): ambience.play())
	fx.finished.connect(func():
		if mode == "game" and story.node().get("kind") == "ring": fx.play())
	ui = Control.new();ui.mouse_filter=Control.MOUSE_FILTER_IGNORE; add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay = Control.new(); add_child(overlay)
	var config = read_json("user://settings.json")
	if config is Dictionary:
		for key in settings:
			if key in ["fullscreen","eco"]: settings[key] = bool(config.get(key,settings[key]))
			elif config.get(key) is float or config.get(key) is int:
				settings[key] = clampf(float(config[key]),15,100) if key == "speed" else clampf(float(config[key]),0,1)
	apply_settings()
	if settings.fullscreen:DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	menu()
	# Deterministic renderer capture used by the QA harness.
	for arg in OS.get_cmdline_user_args():
		if arg=="--smoke":
			await get_tree().create_timer(1.0).timeout
			print("AFTERGLOW_MENU_READY")
			shutdown();return
		if arg.begins_with("--capture="):
			var target = arg.trim_prefix("--capture=")
			if target != "menu":
				var node_target="intro3" if target in ["paper","faust"] else ("start" if target=="start2" else ("bridge_walk" if target=="bridge_end" else target))
				mode = "game"; story.enter(node_target)
				var capture_scene = story.node().get("scene", "city")
				if capture_scene in ["bridge", "meeting"]: chapter = "02 / ЧЁРНЫЙ МОСТ"
				elif capture_scene in ["corridor", "archive"]: chapter = "03 / ПОД РЕЕСТРОМ"
				elif capture_scene == "dawn": chapter = "04 / ПОСЛЕСВЕЧЕНИЕ"
				enter_node(false); age = 12; reveal = 10000; fade = 0;dialogue_delay=0
				if target=="start":prologue.elapsed=84
				if target=="start2":prologue.part=1;prologue.elapsed=13
				if target=="bridge_end":story.x=10615
				if target=="bridge_walk":story.x=430;moving=true;stride=0.1
				if target=="waiting":idle_time=0
				if target in ["paper","faust"]:open_document(target+".png");viewer.opacity=1
				portrait_age=1
				for id in portrait_targets:portrait_values[id]=portrait_targets[id]
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://"+target+".png")
			shutdown()

func tex(path: String):
	if not textures.has(path): textures[path] = load(path)
	return textures[path]

func clear(control):
	for child in control.get_children(): control.remove_child(child); child.queue_free()

func label(parent, text: String, pos: Vector2, size_px=24, color=INK, width=1600) -> Label:
	var l = Label.new(); l.text=text; l.position=pos; l.size=Vector2(width,50)
	l.add_theme_font_override("font",font); l.add_theme_font_size_override("font_size",size_px); l.add_theme_color_override("font_color",color)
	parent.add_child(l); return l

func button(parent, text: String, pos: Vector2, callback: Callable, width=650, height=58) -> Button:
	var b = Button.new(); b.text=text; b.position=pos; b.size=Vector2(width,height)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font",font); b.add_theme_font_size_override("font_size",25)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var s = StyleBoxFlat.new(); s.bg_color=Color(0.025,0.047,0.06,0.78)
		s.border_width_left=3; s.border_color=AMBER if state in ["hover","focus","pressed"] else Color(0.4,0.5,0.5,0.3)
		s.content_margin_left=22; s.content_margin_right=18
		if state == "hover": s.bg_color=Color(0.12,0.18,0.19,0.95)
		b.add_theme_stylebox_override(state,s)
	b.add_theme_color_override("font_color",INK); b.add_theme_color_override("font_hover_color",AMBER)
	b.mouse_entered.connect(func(): select_control(b))
	b.focus_entered.connect(func(): select_control(b))
	b.pressed.connect(func(): confirm_control();callback.call())
	parent.add_child(b); return b

func shade(parent, rect: Rect2, color: Color):
	var p=ColorRect.new();p.position=rect.position;p.size=rect.size;p.color=color;p.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(p)

func menu():
	mode="menu"; panel_mode=""; clear(ui);clear(overlay);overlay.size=Vector2.ZERO; body=null; hint=null
	fade=0;ui.modulate.a=1;fx.stream_paused=false;fx.stop();footstep.stop();ambience.stop();audio_key="menu"
	music.envelope=1;music.transition("afterglow_shift_main.wav",directing.music_transition)
	label(ui,tr_ui("A   N I G H T   O N   T H E   R I V E R"),Vector2(110,150),20,MUTED)
	label(ui,"AFTERGLOW",Vector2(100,205),105)
	label(ui,"S H I F T",Vector2(110,335),44,AMBER)
	label(ui,tr_ui("A record that should not exist."),Vector2(113,424),25,MUTED)
	var cont=button(ui,tr_ui("Continue"),Vector2(110,550),func(): load_slot(0),470)
	cont.disabled=not FileAccess.file_exists(save_path(0))
	button(ui,tr_ui("New game"),Vector2(110,620),new_game,470)
	button(ui,tr_ui("Load game"),Vector2(110,690),func(): show_slots(false),470)
	button(ui,tr_ui("Settings"),Vector2(110,760),show_settings,470)
	button(ui,tr_ui("Credits"),Vector2(110,830),show_credits,470)
	button(ui,tr_ui("Quit"),Vector2(110,900),func(): shutdown(),470)
	label(ui,tr_ui("HEADPHONES RECOMMENDED     /     DESKTOP EDITION"),Vector2(110,1012),18,MUTED)
	if not cont.disabled: cont.grab_focus()
	else:ui.get_child(5).grab_focus()

func new_game():
	facing=1;reach=0;story=Story.new(); story.enter("start");mode="game";last_scene="";notices_seen=[];enter_node()

func enter_node(save=true):
	clear(ui);clear(overlay);overlay.size=Vector2.ZERO;ui.modulate.a=1;panel_mode="";fx.stop();footstep.stop();inspect_text="";inspect_time=0
	age=0;reveal=0;body=null;hint=null;idle_time=0;click_lock=0;moving=false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	var n=story.node(); var scene=n.get("background",n.get("scene","city"))
	if n.has("chapter"):chapter=n["chapter"]
	if scene!=last_scene:textures.clear()
	fade=0.8 if scene!=last_scene else 0.0
	last_scene=scene
	dialogue_delay=fade+directing.room_pause if story.id=="intro3" else 0.0
	var key="outside" if scene in ["city","room","call","bridge","meeting","roof"] else "inside"
	if scene=="dawn" or story.id in ["cut","notch"]:key="quiet"
	if key!=audio_key:
		audio_key=key;ambience.stop();ambience.pitch_scale=1.0
		if key=="outside":play(ambience,"street_rain.mp3")
		elif key=="inside":play(ambience,"archive_hum.wav")
	var music_file={"city":"Symmetry.mp3","bridge":"SCP-x1x.mp3","dawn":"afterglow_shift_main.wav"}.get(scene,"")
	music.envelope=1;music.transition(music_file,directing.music_transition)
	update_speaker_targets(n)
	notice_text="";notice_age=0
	if n.has("notice") and not story.id in notices_seen:
		notice_text=n.notice;notices_seen.append(story.id)
	var kind=n.get("kind","line")
	if kind=="walk":
		story.x=clampf(story.x,20,n.get("movement_limit",n.length))
		reset_walk()
	if story.id in ["cut","notch"]:play(fx,"bell.ogg")
	if story.id in ["transmit","glass_walk"]:play(fx,"print.ogg")
	if kind=="ring":play(fx,"nokia_ringtone.mp3")
	apply_settings()
	if scene!="pump":ambience.pitch_scale=1.0
	if kind=="prologue":
		prologue.reset()
		if save:save_slot(0,false)
		return
	button(ui,tr_ui("II   Menu"),Vector2(1650,35),show_pause,200,50)
	if kind=="ending":
		shade(ui,Rect2(0,0,1920,1080),Color(0.02,0.03,0.04,0.6))
		label(ui,tr_ui("THE MORNING SHIFT"),Vector2(330,300),62,INK)
		label(ui,tr_ui("Forty-three names. Outside now."),Vector2(335,400),30,MUTED)
		button(ui,tr_ui("Credits"),Vector2(335,560),show_credits,550)
		button(ui,tr_ui("Return to title"),Vector2(335,640),menu,550)
		story.mark_read()
	elif kind in ["explore","walk"]:
		hint=label(ui,"",Vector2(75,990),26,Color("eae8da"))
	else:
		var top=570 if n.has("choices") else (510 if n.get("layout")=="long" else 750)
		shade(ui,Rect2(48,top,1824,1080-top),Color(0.025,0.04,0.052,0.94))
		shade(ui,Rect2(75,top,80,3),AMBER)
		label(ui,n.get("speaker",""),Vector2(80,top+23),21,AMBER)
		body=RichTextLabel.new();body.mouse_filter=Control.MOUSE_FILTER_IGNORE;body.position=Vector2(80,top+66);body.size=Vector2(1735,420 if n.get("layout")=="long" else (155 if n.has("choices") else 190))
		body.add_theme_font_override("normal_font",font);body.add_theme_font_size_override("normal_font_size",28 if n.get("layout")=="long" else 31)
		body.add_theme_color_override("default_color",INK);body.text=n.get("text","");body.scroll_active=false
		body.visible_characters=0
		ui.add_child(body)
		if n.has("choices"):
			body.visible_characters=-1
			var choices=story.choices()
			for i in range(choices.size()):
				var index=i
				button(ui,str(i+1)+"   "+choices[i]["text"],Vector2(80,800+i*72),func(): choose_answer(index),1740,62)
		elif kind=="ring":button(ui,tr_ui("Answer the call"),Vector2(80,960),answer,600)
		else:
			pass # Keyboard shortcuts remain active without permanent instructions.
	if save: save_slot(0,false)

func answer():
	if story.id=="ring" and age>0.6 and panel_mode=="":
		story.advance()
		enter_node()

func choose_answer(index):
	if age<0.45 or panel_mode!="" or not story.node().has("choices"):return
	story.choose(index)
	enter_node()

func advance():
	if mode!="game" or panel_mode!="" or is_instance_valid(viewer): return
	var n=story.node();var kind=n.get("kind","line")
	if age<0.42 or fade>0:return
	if kind=="ring":return
	if kind=="prologue":
		if prologue.ready_for_click() and not prologue.exiting:play(inspect_sound,"inspect.wav")
		prologue.advance();return
	if dialogue_delay>0:return
	if kind in ["walk","explore","ending","wait"] or n.has("choices"):return
	if body and reveal < body.text.length() and kind!="ring":reveal=body.text.length();return
	play(inspect_sound,"inspect.wav")
	story.advance();enter_node()

func _unhandled_input(event):
	if is_instance_valid(viewer):return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F11:
			toggle_fullscreen();return
		if event.keycode==KEY_ESCAPE:
			if panel_mode!="":close_panel()
			elif mode=="game":show_pause()
			return
		if panel_mode!="":return
		if mode=="game":
			if event.keycode==KEY_H or event.physical_keycode==KEY_H:show_history()
			elif event.keycode==KEY_E or event.physical_keycode==KEY_E:interact()
			elif event.keycode in [KEY_ENTER,KEY_SPACE]:advance()
			elif event.keycode>=KEY_1 and event.keycode<=KEY_3 and story.node().has("choices"):
				var i=event.keycode-KEY_1
				if i<story.choices().size():choose_answer(i)
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and panel_mode=="":
		if mode=="game" and (story.node().get("kind")=="explore" or not object_at(event.position).is_empty()):click_object(event.position)
		else:advance()

func _process(dt):
	clock_time+=dt;toast_time=maxf(0,toast_time-dt)
	music.paused=panel_mode!="" or is_instance_valid(viewer)
	ambience.stream_paused=music.paused
	if panel_mode=="" and not is_instance_valid(viewer):fade=maxf(0,fade-dt)
	if panel_mode!="" or is_instance_valid(viewer):footstep.stop()
	if is_instance_valid(viewer):queue_redraw();return
	if mode=="game" and panel_mode=="":
		reach=maxf(0,reach-dt);age+=dt;notice_age+=dt;portrait_age+=dt;inspect_time=maxf(0,inspect_time-dt)
		for id in portrait_targets:portrait_values[id]=lerpf(portrait_starts[id],portrait_targets[id],minf(1,portrait_age/directing.speaker_transition))
		var n=story.node();var kind=n.get("kind","line")
		if kind=="ending" and age>=4 and age-dt<4:show_credits()
		if kind=="prologue":
			var old_time=prologue.elapsed
			var finished=prologue.tick(dt);music.envelope=1-prologue.opacity()
			var interval=prologue.config.line_seconds if prologue.part==0 else prologue.config.block_seconds
			if not prologue.ready_for_click() and floori(old_time/interval)!=floori(prologue.elapsed/interval):
				play(inspect_sound,"inspect.wav")
			if finished:music.stop();story.advance();enter_node()
			queue_redraw();return
		var text_dt=maxf(0,dt-dialogue_delay)
		dialogue_delay=maxf(0,dialogue_delay-dt)
		reveal+=text_dt*float(settings.speed)*directing.dialogue_speed_factor
		if story.id=="intro3":ui.modulate.a=1.0 if dialogue_delay<=0 else 0.0
		else:ui.modulate.a=1.0
		if body and not n.has("choices"):
			body.visible_characters=int(reveal)
			if reveal>=body.text.length():story.mark_read()
		if kind=="wait" and age>=maxf(n.get("seconds",0),body.text.length()/(settings.speed*directing.dialogue_speed_factor)+1.2):story.advance();enter_node()
		click_lock=maxf(0,click_lock-dt)
		if kind=="explore" and hint:
			hint.text=n.ready if unlocked() else n.goal
			var focus=object_at(get_viewport().get_mouse_position())
			if not focus.is_empty():hint.text+="     /     "+focus.name
		if kind=="explore":
			if (kind=="explore" or kind=="ring") and fade<=0:idle_time+=dt
			var hovered=object_at(get_viewport().get_mouse_position())
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if not hovered.is_empty() else Input.CURSOR_ARROW)
		if kind=="walk":
			var direction=int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
			move_walker(direction,dt)
			if moving:reach=0
			if n.scene=="bridge":
				music.envelope=0.62+0.38*absf(sin(story.x/1480.0))
				ambience.volume_db=linear_to_db(settings.effects*(0.26+0.21*sin(story.x/650.0)))
			elif n.scene=="pump":
				ambience.pitch_scale=0.83+0.13*sin(story.x/470.0)
			else:ambience.volume_db=linear_to_db(settings.effects*(0.33+0.08*sin(story.x/235.0)))
			autosave_clock+=dt
			if autosave_clock>4:save_slot(0,false);autosave_clock=0
			if hint:
				hint.text="E   Заговорить с Роем" if near_exit() else ("←   →     Идти по мосту" if story.x<700 else "")
				if n.scene!="bridge":hint.text=("E   "+("Спуститься к мосту" if n.scene=="roof" else "К лифту")) if near_exit() else "←   →     "+n.text
				hint.modulate.a=0.70+0.20*sin(clock_time*1.4)
				for spot in n.get("hotspots",[]):
					if absf(story.x-spot.x)<(65 if n.scene=="bridge" else 115) and not committed:hint.text="E   "+spot.name
		if Input.is_physical_key_pressed(KEY_TAB) and story.id in story.seen and kind=="line" and not n.has("choices") and dialogue_delay<=0:
			skip_clock+=dt
			if skip_clock>0.25:story.advance();enter_node();skip_clock=0
	queue_redraw()

func interact():
	if mode!="game" or panel_mode!="" or story.node().get("kind")!="walk":return
	var n=story.node()
	for spot in n.get("hotspots",[]):
		if absf(story.x-spot.x)<(65 if n.scene=="bridge" else 115) and not committed:
			if not story.flags.get(spot.flag,false):story.history.append({"speaker":"НАБЛЮДЕНИЕ","text":spot.text})
			reach=0.85;play(inspect_sound,"inspect.wav");story.flags[spot.flag]=true;inspect_text=spot.text;inspect_time=8;save_slot(0,false);return
	if near_exit() and age>0.4:play(inspect_sound,"inspect.wav");story.advance();enter_node()

func _draw():
	draw_rect(Rect2(0,0,1920,1080),Color("081218"))
	var scene="meeting" if mode=="menu" else background_scene()
	if scene=="city":draw_city(clock_time,false)
	elif scene=="bridge":draw_bridge()
	elif scene in ["roof","pump","dawn"]:draw_place(scene)
	elif scene=="room":
		draw_cover(tex("res://assets/art/room.png"),Rect2(0,0,1920,1080))
		draw_city_lights()
		if story.id=="waiting":
			var slip=tex("res://assets/art/paper.png")
			draw_texture_rect(slip,Rect2(474,430,54,93),false,Color(0.69,0.66,0.58))
	elif scene in ["glass","echo"]:
		draw_cover(tex("res://assets/art/glass.png"),Rect2(0,0,1920,1080),Color(0.67,0.75,0.87) if scene=="echo" else Color.WHITE)
		if scene=="echo":
			var a=clampf(age*2,0,1)
			var active=story.node().speaker.begins_with("ЛИЗА") or story.id in ["voice","ask"]
			var light=1.0 if active else 0.73
			var pos=Vector2(980+26*(1-a),64+sin(clock_time*2)*4)
			var portrait=tex("res://assets/art/lisa.png")
			if story.id in ["voice","ask"]:
				for j in range(64):
					var dx=sin(j*3.1+clock_time*13)*2 if j%5 else 0.0
					draw_texture_rect_region(portrait,Rect2(pos+Vector2(dx,j*15),Vector2(640,15)),Rect2(0,j*24,1024,24),Color(0.59,0.85,0.99,a*0.86))
			else:draw_texture_rect(portrait,Rect2(pos,Vector2(640,960)),false,Color(light,light,light,a))
	elif scene=="call":
		draw_cover(tex("res://assets/art/call.png"),Rect2(0,0,1920,1080))
	elif scene=="corridor":
		draw_cover(tex("res://assets/art/lift.png"),Rect2(0,0,1920,1080))
	elif scene in ["archive","meeting"]:
		var path="res://assets/art/archive.png" if scene=="archive" else "res://assets/art/meeting.png"
		if ResourceLoader.exists(path):
			var zoom=1.0 if scene=="archive" else 1.0+0.014*sin(clock_time*0.08)
			draw_cover(tex(path),Rect2(-1920*(zoom-1)/2,-1080*(zoom-1)/2,1920*zoom,1080*zoom),Color(1.14,1.07,0.92) if scene=="dawn" else Color.WHITE)
		if mode=="game":
			if story.node().get("kind")=="walk":
				draw_actor(Vector2(160+story.x,880),false,moving)
				for spot in story.node().get("hotspots",[]):draw_circle(Vector2(160+spot.x,750),5,AMBER)
			elif scene in ["meeting","dawn"] and story.node().get("kind")!="ending":
				draw_portraits()
	if mode=="game" and scene=="archive" and story.node().get("kind") not in ["walk","explore"]:draw_portraits()
	if scene in ["bridge","meeting","city","room","call"]:
		for i in range(38 if settings.eco else 85):
			var x=fmod(i*157.9-clock_time*75+100000,1920);var y=fmod(i*89.1+clock_time*430,1080)
			draw_line(Vector2(x,y),Vector2(x-6,y+22),Color(0.58,0.7,0.75,0.13),1)
	if mode=="game" and story.node().get("kind")=="prologue":
		prologue.draw(self,font)
		return
	# Subtle bottom scrim; never obscures the dialogue layer.
	for i in range(12):draw_rect(Rect2(0,780+i*25,1920,25),Color(0.015,0.025,0.035,0.03+i*0.045))
	if mode=="menu":draw_rect(Rect2(0,0,880,1080),Color(0.02,0.035,0.045,0.83))
	if mode=="game" and panel_mode=="":
		draw_exploration_hint()
		if hint and hint.text!="":
			draw_rect(Rect2(54,984,minf(1780,font.get_string_size(hint.text,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x+48),62),Color(0.018,0.036,0.05,0.88))
	if mode=="game" and inspect_time>0:
		draw_rect(Rect2(220,780,1480,118),Color(0.02,0.04,0.05,0.96))
		draw_multiline_string(font,Vector2(250,825),inspect_text,HORIZONTAL_ALIGNMENT_LEFT,1420,26,-1,INK)
	if mode=="game" and panel_mode=="":draw_notice()
	if toast_time>0:draw_string(font,Vector2(1450,1040),toast,HORIZONTAL_ALIGNMENT_LEFT,420,22,AMBER)
	if fade>0:draw_rect(Rect2(0,0,1920,1080),Color(0.02,0.03,0.04,fade/0.8))

func draw_cover(t, rect: Rect2, color=Color.WHITE):
	var size=t.get_size();var ratio=maxf(rect.size.x/size.x,rect.size.y/size.y);var source=rect.size/ratio
	draw_texture_rect_region(t,rect,Rect2((size-source)/2,source),color)

const AIR=["vault","drop"]
const LADDER=["rungs","ladder"]
var motion="Idle"
var committed=0
var landing=0.0
var stride=0.0
var still=0.0
var phase=0.0
var last_step=0
var actor_box=Rect2()

func segment(x:float,d:int=1)->int:
	for i in range(1,bridge.route.size()):
		var end=bridge.route[i][0]
		if x<end or (d<0 and x==end):return i
	return bridge.route.size()-1

func route_y(x:float)->float:
	var i=segment(x)
	var a=bridge.route[i-1]
	var b=bridge.route[i]
	var t=clampf(inverse_lerp(a[0],b[0],x),0,1)
	var y=lerpf(a[1],b[1],t)
	if b[2] in AIR:
		return y-4.0*t*(1-t)*(24+absf(b[1]-a[1])*0.32)
	if b[2]=="step":return lerpf(a[1],b[1],smoothstep(0.0,1.0,t))
	if b[2]=="stairs":
		var steps=maxi(1,roundi(absf(b[1]-a[1])/bridge.step_height))
		var u=t*steps
		return lerpf(a[1],b[1],(floorf(u)+smoothstep(0.18,0.82,u-floorf(u)))/steps)
	return y

func reset_walk():
	motion="Idle";committed=0;landing=0;stride=0;still=0;phase=0;last_step=0
	if story.node().scene=="bridge":
		var i=segment(story.x)
		if bridge.route[i][2] in AIR and story.x>bridge.route[i-1][0]:committed=facing
		move_walker(0,0)

func move_walker(direction:int,dt:float):
	var n=story.node()
	var on_bridge=n.scene=="bridge"
	var before=story.x
	var remaining=dt
	var distance=0.0
	var landed=false
	motion="Idle"
	while remaining>0.000001:
		if landing>0:
			var hold=minf(remaining,landing)
			landing-=hold;remaining-=hold;motion="Land"
			continue
		var d=committed if committed!=0 else direction
		if d==0:break
		facing=d
		if not on_bridge:
			story.x=clampf(story.x+d*remaining*165,20,n.movement_limit)
			distance=absf(story.x-before)
			if distance>0:motion="Walk"
			break
		var index=segment(story.x,d)
		var a=bridge.route[index-1]
		var b=bridge.route[index]
		var kind=b[2]
		var target=clampf(b[0] if d>0 else a[0],20,n.movement_limit)
		if target==story.x:break
		var span=Vector2(b[0]-a[0],b[1]-a[1])
		var factor=span.length()/span.x
		var speed=bridge.movement_speed
		if kind in AIR:
			committed=d
			speed=span.length()/0.84
		elif kind in LADDER:speed=68
		elif kind in ["stairs","step"]:speed=76
		var travel=minf(absf(target-story.x)*factor,speed*remaining)
		remaining-=travel/speed
		distance+=travel
		story.x=move_toward(story.x,target,travel/factor+0.0000001)
		phase=inverse_lerp(a[0],b[0],story.x)
		var dy=span.y*d
		motion="Walk"
		if kind in AIR:
			var slope=span.y-(4-8*phase)*(24+absf(span.y)*0.32)
			motion="Jump" if slope*d<0 else "Fall"
			if story.x==target:
				committed=0;landing=0.14;motion="Land";landed=true
		elif kind in LADDER:motion="Climb"
		elif kind in ["stairs","step"]:motion="Step Up" if dy<0 else "Step Down"
		elif absf(span.y)>5:motion="Ascend" if dy<0 else "Descend"
	moving=distance>0
	still=0 if moving else still+dt
	if on_bridge:
		var s=float(bridge.scale)
		actor_box=Rect2(Vector2(story.x,route_y(story.x))-Vector2(17,121)*s,Vector2(34,121)*s)
		if motion=="Idle" and bridge.route[segment(story.x)][2] in LADDER and story.x>bridge.route[segment(story.x)-1][0]:motion="Climb"
		if committed!=0 and motion=="Idle":motion="Jump"
	if motion not in ["Jump","Fall","Land"]:
		stride+=distance/(29.0 if motion=="Climb" else (51.0 if on_bridge else 137.0))
	var beat=floori(stride*2)
	if landed or (moving and beat!=last_step and motion not in ["Jump","Fall"]):
		play(footstep,"steps.mp3")
	elif motion in ["Idle","Jump","Fall"]:footstep.stop()
	last_step=beat

func draw_ladders(camera:float,scale_world:float):
	for i in range(1,bridge.route.size()):
		var a=bridge.route[i-1]
		var b=bridge.route[i]
		if b[2]!="ladder":continue
		var x=(a[0]+b[0])*0.5*scale_world-camera
		if x< -40 or x>1960:continue
		var top=145+minf(a[1],b[1])*scale_world
		var bottom=145+maxf(a[1],b[1])*scale_world
		for side in [-16,16]:
			draw_line(Vector2(x+side,top-23),Vector2(x+side,bottom),Color("171620"),6)
			draw_line(Vector2(x+side-1,top-23),Vector2(x+side-1,bottom),Color("a98058"),2)
		for y in range(int(bottom)-7,int(top)-20,-12):
			draw_line(Vector2(x-15,y),Vector2(x+15,y),Color("29222a"),5)
			draw_line(Vector2(x-15,y-2),Vector2(x+15,y-2),Color("b09069"),2)

func draw_bridge():
	var scale_world=1.35;var camera=clampf(story.x*scale_world-620,0,10860*scale_world-1920)
	draw_city(camera,true)
	draw_supports(camera,scale_world)
	for i in range(sections.size()):
		var x=i*2172*scale_world-camera
		if x<1920 and x+2172*scale_world>0:draw_texture_rect(tex(sections[i]),Rect2(x-23,145+bridge.offsets[i]*scale_world,2172*scale_world+46,724*scale_world),false)
	draw_ladders(camera,scale_world)
	draw_actor(Vector2(story.x*scale_world-camera,145+route_y(story.x)*scale_world),false,moving,bridge.scale)
	var roy_x=10710*scale_world-camera
	if roy_x<2000:draw_actor(Vector2(roy_x,145+route_y(10710)*scale_world),true,false,bridge.scale)
	for spot in story.node().get("hotspots",[]):
		var x=spot.x*scale_world-camera
		if x>0 and x<1920:draw_circle(Vector2(x,145+route_y(spot.x)*scale_world-97),4,AMBER)

const POSES=[
	Rect2(68,62,215,252),Rect2(453,8,194,253),Rect2(780,27,246,275),Rect2(1164,105,203,209),
	Rect2(111,330,147,345),Rect2(461,327,154,348),Rect2(799,340,190,335),Rect2(1168,410,191,267),
	Rect2(66,690,253,385),Rect2(440,686,175,385),Rect2(791,689,194,380),Rect2(1138,688,260,382)
]
func pose_at(pos:Vector2,index:int,s:float,dir:int):
	var src=POSES[index]
	var size=src.size*s*(0.46 if index>=8 else 0.455)
	draw_set_transform(pos,0,Vector2(dir,1))
	draw_texture_rect_region(tex("res://assets/art/poses.png"),Rect2(Vector2(-size.x*0.5,-size.y),size),src)
	draw_set_transform(Vector2.ZERO)

func draw_place(scene:String):
	var row=0 if scene=="dawn" else (1 if scene=="roof" else 2)
	var src=Rect2(60,512*row+2,904,508)
	draw_texture_rect_region(tex("res://assets/art/places.png"),Rect2(0,0,1920,1080),src)
	if row==0:
		if story.id=="dawn":
			var opacity=1.0-smoothstep(0.0,3.8,age)
			if opacity>0:draw_cover(tex("res://assets/art/glass.png"),Rect2(0,0,1920,1080),Color(1,1,1,opacity))
		if story.id=="sit":pose_at(Vector2(1290,854),7,1.32,1)
		return
	var floor_y=880 if row==1 else 888
	var p=Vector2(120+story.x,floor_y)
	draw_set_transform(p,0,Vector2(1,0.12))
	draw_circle(Vector2.ZERO,62,Color(0,0,0,0.48))
	draw_set_transform(Vector2.ZERO)
	draw_actor(p,row==2,moving,1.36)
	for spot in story.node().hotspots:
		if not story.flags.has(spot.flag):
			var point=Vector2(120+spot.x,floor_y-246)
			draw_arc(point,10+sin(clock_time*3)*2,0,TAU,24,AMBER,2)
			draw_circle(point,4,INK)

func draw_actor(pos:Vector2,roy:bool,walk:bool,actor_scale=1.0):
	if roy:
		if walk or reach>0:
			pose_at(pos,10 if reach>0 else [8,9,11,10][int(stride*4)%4],actor_scale,facing)
		else:
			var dims=Vector2(118,175)*actor_scale
			draw_texture_rect(tex("res://assets/art/roy_coat.png"),Rect2(pos-Vector2(dims.x/2,dims.y),dims),false)
		return
	var extra=-1
	match motion:
		"Climb":extra=4+int(stride*2)%2
		"Jump":extra=0 if (phase if facing>0 else 1-phase)<0.14 else 1
		"Fall":extra=2
		"Land":extra=3
		"Step Up","Ascend","Step Down","Descend":
			if int(stride*8)%4 in [1,2]:extra=6
	if not walk and motion=="Idle" and still>5 and fmod(still,9.0)>7.8:extra=0
	if extra>=0:
		pose_at(pos,extra,actor_scale,facing)
		return
	var frame=[0,1,2,3,4,5][int(stride*6)%6] if walk else (7 if reach>0 else 6)
	var origin=Vector2([224,642,1090,1558,229,665,1094,1582][frame],420 if frame<4 else 871)
	var size=Vector2(165,165)*actor_scale
	var sole=[418,418,418,409,420,416,416,417][frame]
	# Anchor the bearing boot to the surface under it, including on ramps.
	if story.node().scene=="bridge" and motion in ["Ascend","Descend","Step Up","Step Down","Idle","Walk"]:
		var dx=[-99,34,14,-69,-94,18,0,-38][frame]*size.x/416.0*facing/1.35
		var boot_x=story.x+dx
		if bridge.route[segment(boot_x)][2] not in AIR+LADDER:
			pos.y+=clampf(route_y(boot_x)-route_y(story.x),-6,6)*1.35
	draw_set_transform(pos,0,Vector2(facing,1))
	draw_texture_rect_region(tex("res://assets/art/walk.png"),Rect2(-size.x*.5,-size.y*sole/420.0,size.x,size.y),Rect2(origin-Vector2(208,420),Vector2(416,420)))
	draw_set_transform(Vector2.ZERO)

func play(player: AudioStreamPlayer, file: String):
	var path="res://assets/audio/"+file
	if ResourceLoader.exists(path):player.stream=load(path);player.play()

func apply_settings():
	Engine.max_fps=30 if settings.eco else 60
	music.volume_db=linear_to_db(float(settings.music)*0.5)
	ambience.volume_db=linear_to_db(float(settings.effects)*0.4)
	fx.volume_db=linear_to_db(float(settings.effects)*0.18)
	footstep.volume_db=linear_to_db(float(settings.effects)*0.5)
	inspect_sound.volume_db=linear_to_db(float(settings.effects)*0.18)
	ui_select.volume_db=linear_to_db(float(settings.effects)*0.18)
	ui_confirm.volume_db=linear_to_db(float(settings.effects)*0.22)

func read_json(path):
	if not FileAccess.file_exists(path):return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func write_json(path, data) -> bool:
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(data));f.flush();f.close()
	return DirAccess.rename_absolute(path+".tmp",path)==OK

func save_path(slot: int) -> String:return "user://echo_%d.json"%slot

func save_slot(slot: int, notify=true):
	var data=story.snapshot();data["chapter"]=chapter;data["date"]=Time.get_datetime_string_from_system(false,true)
	data["notices_seen"]=notices_seen.duplicate()
	data["face"]=facing
	if story.node().get("kind")=="prologue":data["prologue"]=prologue.snapshot()
	var ok=write_json(save_path(slot),data)
	if notify or not ok:toast=tr_ui("Saved") if ok else tr_ui("Could not save");toast_time=3

func load_slot(slot: int):
	var data=read_json(save_path(slot))
	if not story.restore(data):toast=tr_ui("Save unavailable or invalid");toast_time=4;return
	var legacy=read_json("res://data/legacy_ru.json")
	chapter=legacy.chapters.get(data.get("chapter",""),data.get("chapter","AFTERGLOW SHIFT"))
	for entry in story.history:
		entry.text=legacy.texts.get(entry.text,entry.text)
		entry.speaker=legacy.speakers.get(entry.speaker,entry.speaker)
	notices_seen=data.get("notices_seen",[]).duplicate()
	fx.stream_paused=false;facing=-1 if data.get("face",1)==-1 else 1;reach=0;mode="game";last_scene="";enter_node(false)
	if story.node().get("kind")=="prologue":prologue.restore(data.get("prologue",{}))

func open_panel(title: String):
	footstep.stop()
	clear(overlay);overlay.size=Vector2(1920,1080);panel_mode=title
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	fx.stream_paused=true
	shade(overlay,Rect2(0,0,1920,1080),Color(0.015,0.025,0.035,0.96))
	label(overlay,title,Vector2(170,110),48,INK)
	button(overlay,tr_ui("Back   /   Esc"),Vector2(1450,110),close_panel,300)

func close_panel():
	clear(overlay);overlay.size=Vector2.ZERO;panel_mode="";fx.stream_paused=false

func show_pause():
	open_panel(tr_ui("PAUSED"))
	button(overlay,tr_ui("Resume"),Vector2(170,260),close_panel)
	button(overlay,tr_ui("Save game"),Vector2(170,340),func():show_slots(true))
	button(overlay,tr_ui("Load game"),Vector2(170,420),func():show_slots(false))
	button(overlay,tr_ui("Dialogue history"),Vector2(170,500),show_history)
	button(overlay,tr_ui("Settings"),Vector2(170,580),show_settings)
	button(overlay,tr_ui("Return to title"),Vector2(170,660),func():save_slot(0,false);menu())
	button(overlay,tr_ui("Quit"),Vector2(170,740),func():save_slot(0,false);shutdown())

func show_slots(saving: bool):
	open_panel(tr_ui("SAVE GAME") if saving else tr_ui("LOAD GAME"))
	for i in range(4):
		var slot=i;var data=read_json(save_path(slot));var valid=data is Dictionary
		var name=tr_ui("Autosave") if i==0 else tr_ui("Slot %d")%i
		var legacy=read_json("res://data/legacy_ru.json")
		var description=legacy.chapters.get(data.get("chapter",""),data.get("chapter",""))+"   /   "+data.get("date","") if valid else tr_ui("Empty")
		label(overlay,name,Vector2(170,260+i*155),25,AMBER)
		var b=button(overlay,description,Vector2(170,310+i*155),func():
			if saving:save_slot(slot);show_slots(true)
			else:load_slot(slot),1550)
		b.disabled=(saving and slot==0) or (not saving and not valid)

func show_settings():
	settings.fullscreen=is_fullscreen()
	open_panel(tr_ui("SETTINGS"))
	var keys=["music","effects","speed"]
	var titles=[tr_ui("Music"),tr_ui("Environment & effects"),tr_ui("Text speed")]
	for i in range(keys.size()):
		var key=keys[i];label(overlay,titles[i],Vector2(170,270+i*125),28)
		var slider=HSlider.new();slider.position=Vector2(650,280+i*125);slider.size=Vector2(850,40)
		slider.min_value=15 if key=="speed" else 0;slider.max_value=100 if key=="speed" else 1
		slider.step=1 if key=="speed" else 0.01;slider.value=settings[key];overlay.add_child(slider)
		slider.mouse_entered.connect(func():select_control(slider))
		slider.focus_entered.connect(func():select_control(slider))
		slider.value_changed.connect(func(value):settings[key]=value;apply_settings();write_json("user://settings.json",settings))
	button(overlay,"Графика    /    "+("Экономная · 30 к/с" if settings.eco else "Плавная · 60 к/с"),Vector2(170,710),func():settings.eco=not settings.eco;apply_settings();write_json("user://settings.json",settings);show_settings(),1000)
	button(overlay,tr_ui("Fullscreen: ")+(tr_ui("ON") if settings.fullscreen else tr_ui("OFF"))+"   /   F11",Vector2(170,820),func():toggle_fullscreen();show_settings(),1000)
	label(overlay,tr_ui("A / D or arrows: move    E: interact    Enter / Space: advance    1–3: choose"),Vector2(170,950),23,MUTED)

func show_history():
	open_panel(tr_ui("DIALOGUE HISTORY"))
	var scroll=ScrollContainer.new();scroll.position=Vector2(170,230);scroll.size=Vector2(1580,740);overlay.add_child(scroll)
	var list=VBoxContainer.new();list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",25);scroll.add_child(list)
	for entry in story.history:
		var l=Label.new();l.text=entry.speaker+"\n"+entry.text;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.custom_minimum_size.x=1500
		l.add_theme_font_override("font",font);l.add_theme_font_size_override("font_size",26);l.add_theme_color_override("font_color",INK);list.add_child(l)
	await get_tree().process_frame
	if is_instance_valid(scroll):scroll.scroll_vertical=int(scroll.get_v_scroll_bar().max_value)

func show_credits():
	open_panel("");panel_mode="АВТОРЫ"
	var credits=[["Идея и мир",185,23],["dschkn",235,34],["Создано с помощью",340,23],["OpenAI / ChatGPT · Python",390,28],["Движок",490,23],["Godot 4.7.2",540,28]]
	for item in credits:
		var l=label(overlay,item[0],Vector2(0,item[1]),item[2],INK,1920);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for item in [["https://github.com/dschkn","https://github.com/dschkn",665],["YouTube: @dschkn","https://www.youtube.com/@dschkn",725]]:
		var link=LinkButton.new();link.text=item[0];link.position=Vector2((1920-font.get_string_size(item[0],HORIZONTAL_ALIGNMENT_LEFT,-1,26).x)/2,item[2]);link.size=Vector2(0,46)
		link.add_theme_font_override("font",font);link.add_theme_font_size_override("font_size",26);link.add_theme_color_override("font_color",MUTED)
		var url=item[1];link.mouse_entered.connect(func():select_control(link));link.focus_entered.connect(func():select_control(link));link.pressed.connect(func():confirm_control();OS.shell_open(url));overlay.add_child(link)
	var thanks=label(overlay,"Спасибо, что остались до утра",Vector2(0,900),28,INK,1920);thanks.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func shutdown():
	set_process(false);set_process_unhandled_input(false)
	if mode=="game" and not Array(OS.get_cmdline_user_args()).any(func(a):return a.begins_with("--capture=")):save_slot(0,false)
	music.stop()
	for player in [ambience,fx,footstep,inspect_sound,ui_select,ui_confirm]:player.stop();player.stream=null
	textures.clear()
	await get_tree().create_timer(0.25).timeout
	await get_tree().process_frame
	get_tree().quit()

func draw_portraits():
	for actor in directing.characters:
		var r=actor.rect;var strength=portrait_values.get(actor.id,directing.speaker_dim)
		draw_texture_rect(tex("res://assets/art/"+actor.image),Rect2(r[0],r[1]+3*sin(clock_time*1.8+r[0]),r[2],r[3]),false,Color(strength,strength,strength,1))

func tr_ui(key: String) -> String:
	return ui_text.get(key,key)

func near_exit() -> bool:
	var n=story.node()
	if n.scene=="bridge":return actor_box.end.x>=n.interaction_start
	return story.x>=float(n.get("interaction_start",n.get("length",0)-95))


func available_objects() -> Array:
	if mode!="game":return []
	var n=story.node()
	var spots=room_objects if story.id=="waiting" else (n.get("hotspots",[]) if n.get("kind")=="explore" else [])
	return spots.filter(func(spot):
		return (not spot.has("requires") or story.flags.get(spot.requires,false)) and (not spot.has("hide_when") or not story.flags.get(spot.hide_when,false)) and (not spot.has("requires_kind") or spot.requires_kind==n.get("kind")))

func object_rect(spot) -> Rect2:
	var r=spot.rect
	return Rect2(r[0],r[1],r[2],r[3])

func object_at(point: Vector2) -> Dictionary:
	for spot in available_objects():
		if object_rect(spot).has_point(point):return spot
	return {}

func unlocked():
	for flag in story.node().get("needs",[]):
		if not story.flags.get(flag,false):return false
	return true

func click_object(point: Vector2):
	if panel_mode!="" or is_instance_valid(viewer) or fade>0 or click_lock>0:return
	var spot=object_at(point)
	if spot.is_empty():return
	idle_time=0
	click_lock=exploration.click_cooldown
	inspect_sound.stop()
	play(inspect_sound,"inspect.wav")
	if spot.type=="document":open_document(spot.image);return
	if spot.type in ["phone","progress"]:
		if age<0.55 or not unlocked():
			inspect_text=story.node().goal;inspect_time=3;return
		if spot.type=="phone":
			story.advance();enter_node();return
		idle_time=0
		story.mark_read();story.enter(spot.to);enter_node();return
	inspect_text=spot.text;inspect_time=exploration.comment_seconds
	if spot.has("flag") and not story.flags.get(spot.flag,false):
		story.flags[spot.flag]=true
		story.history.append({"speaker":"НАБЛЮДЕНИЕ","text":spot.text})
		idle_time=0;save_slot(0,false)

func hint_strength() -> float:
	if mode!="game" or panel_mode!="" or is_instance_valid(viewer) or fade>0 or story.node().get("kind") not in ["explore","ring"] or idle_time<exploration.hint_after:return 0.0
	var strong=idle_time>=exploration.strong_after
	var start=exploration.strong_after if strong else exploration.hint_after
	var period=exploration.strong_period if strong else exploration.hint_period
	var phase=fmod(idle_time-start,period)
	if phase>exploration.pulse_duration:return 0.0
	return sin(PI*phase/exploration.pulse_duration)*(exploration.strong_alpha if strong else exploration.hint_alpha)

func draw_exploration_hint():
	var strength=0.9 if Input.is_physical_key_pressed(KEY_SHIFT) else hint_strength()*3.0
	if strength<=0:return
	for spot in available_objects():
		if unlocked() and spot.type not in ["progress","phone"]:continue
		if not unlocked() and (spot.get("flag","") not in story.node().needs or story.flags.get(spot.flag,false)):continue
		var r=object_rect(spot)
		# Small highlight on existing glass/metal, never an object outline.
		var center=r.position+Vector2(r.size.x*0.70,r.size.y*0.36)
		for i in range(5):
			draw_line(center+Vector2(-9-i*2,i),center+Vector2(9+i*2,i),Color(0.95,0.78,0.46,strength*(1.0-i*0.15)),1)

func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

func toggle_fullscreen():
	settings.fullscreen=not is_fullscreen()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	write_json("user://settings.json",settings)

func open_document(path:String):
	if is_instance_valid(viewer):return
	viewer=preload("res://components/object_viewer.gd").new();viewer.picture=tex("res://assets/art/"+path);viewer.duration=directing.object_transition
	fx.stream_paused=true
	viewer.dismissed.connect(func():viewer=null;fx.stream_paused=false;click_lock=0.2)
	add_child(viewer)

func update_speaker_targets(n):
	var speaker="ТОНИ" if n.has("choices") else n.get("speaker","")
	portrait_age=0
	for actor in directing.characters:
		portrait_starts[actor.id]=portrait_values.get(actor.id,directing.speaker_dim)
		portrait_targets[actor.id]=1.0 if actor.id==speaker else directing.speaker_dim

func draw_notice():
	if notice_text.is_empty() or notice_age>=directing.notice_seconds:return
	if story.node().get("kind")=="explore" and inspect_time>0:return
	var a=minf(notice_age/0.7,(directing.notice_seconds-notice_age)/1.2)
	a=clampf(a,0,1)*(0.72+0.13*sin(notice_age*2))
	draw_string(font,Vector2(75,940),notice_text,HORIZONTAL_ALIGNMENT_LEFT,1720,23,Color(0.66,0.68,0.68,a))

func parallax_rect(index:int,scroll:float,bridge_scene:bool) -> Rect2:
	var factor=float(directing.parallax_overscan[index])
	var texture=tex("res://assets/art/"+directing.parallax[index].image)
	var scale=maxf(1920.0/texture.get_width(),1080.0/texture.get_height())*factor
	var size=texture.get_size()*scale
	var travel=maxf(0,size.x-1920)
	var progress=clampf(scroll/(10860*1.35-1920),0,1) if bridge_scene else 0.5+0.5*sin(scroll*float(directing.parallax[index].speed)/600.0)
	return Rect2(-travel*progress,1080-size.y,size.x,size.y)

func draw_city(scroll:float,bridge_scene:bool):
	for i in range(directing.parallax.size()):
		if bridge_scene and i==2:continue
		var path="res://assets/art/"+directing.parallax[i].image
		var layer=tex(path)
		if bridge_scene:
			var key=path+"-mist"
			if not textures.has(key):
				var source=layer.get_image()
				source.resize(430+i*210,242+i*118,Image.INTERPOLATE_LANCZOS)
				textures[key]=ImageTexture.create_from_image(source)
			layer=textures[key]
		draw_texture_rect(layer,parallax_rect(i,scroll,bridge_scene),false)
		if bridge_scene:draw_rect(Rect2(0,0,1920,1080),Color(0.23,0.33,0.42,0.40 if i==0 else 0.34))

func draw_supports(camera:float,world_scale:float):
	var src=directing.support_source
	var texture=tex("res://assets/art/support.png")
	for support in directing.supports:
		var x=support[0]*world_scale-camera
		var width=support[2]*world_scale
		if x>1920 or x+width<0:continue
		var y=145+(support[1]+bridge.offsets[clampi(int(support[0]/2172),0,4)])*world_scale
		var count=maxi(1,int(ceil(width/70)))
		var column_width=width/count
		var scale=column_width/(src[2]-src[0])
		for i in range(count):
			var height=1240-y
			draw_texture_rect_region(texture,Rect2(x+i*column_width,y,column_width,height),Rect2(src[0],src[1],src[2]-src[0],height/scale))

func background_scene() -> String:
	var n=story.node()
	return str(n.get("background",n.get("scene","city")))

func select_control(control:Control):
	if control==selected_control or (control is BaseButton and control.disabled):return
	selected_control=control;ui_select_count+=1;play(ui_select,"menu_choise.mp3")

func confirm_control():
	ui_confirm_count+=1;play(ui_confirm,"menu_click.mp3")

func draw_city_lights():
	for light in directing.lights:
		var r=light.rect
		var a=(0.5+0.32*sin(clock_time/float(light.period)*TAU+light.phase)+0.18*sin(clock_time/float(light.period)*2.31+light.phase*2))*directing.light_strength
		draw_rect(Rect2(r[0],r[1],r[2],r[3]),Color(0.98,0.63,0.24,a))

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		get_tree().auto_accept_quit=false
		shutdown()
	if what==NOTIFICATION_EXIT_TREE:
		if is_instance_valid(music):music.stop()
		for player in [ambience,fx,footstep,inspect_sound,ui_select,ui_confirm]:
			if is_instance_valid(player):
				player.stop()
				player.stream=null
