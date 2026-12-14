extends SceneTree
var game
var checks=0
var failures=0
var visited={}
var clicks={}
func check(ok,msg):
	checks+=1
	if not ok:
		printerr("FAIL ",game.story.id," ",msg)
		failures+=1

func _initialize():
	call_deferred("run")

func press(key,repeat=false):
	var e=InputEventKey.new()
	e.pressed=true;e.keycode=key;e.physical_keycode=key;e.echo=repeat
	root.push_input(e,true)
	e.pressed=false;e.echo=false
	root.push_input(e,true)

func click(p):
	var e=InputEventMouseButton.new()
	e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true;root.push_input(e,true)
	e.pressed=false;root.push_input(e,true)

func spot_click(o):
	game.click_lock=0
	var p=game.object_rect(o).get_center()
	check(game.object_at(p).id==o.id,"hit "+o.id)
	click(p)
	clicks[o.id]=true

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(not game.story.restore({"version":1,"id":"trust_check"}),"invalid save")
	game.music._process(2.2);check(game.music.gains[game.music.active]==1.0,"fade in")
	game.music.transition("SCP-x1x.mp3",2);game.music._process(1.0)
	check(game.music.gains[0]==0.5 and game.music.gains[1]==0.5,"crossfade")
	game.music.paused=true;game.music._process(1.0);check(game.music.remaining==1,"pause music");game.music.paused=false
	check(game.music.players[game.music.active].stream!=null,"menu audio")
	game.confirm_control();check(game.ui_confirm.playing,"confirm audio")
	game.show_settings();check(game.panel_mode!="","settings");game.close_panel()
	check(game.font.has_char(0x401) and game.font.has_char(0x44f),"glyphs")
	for route in range(6):
		game.new_game()
		for step in range(110):
			await process_frame
			var story=game.story
			var id=story.id
			visited[id]=true
			var n=story.node()
			var kind=n.get("kind","line")
			if id=="ring":check(game.fx.playing and game.fx.stream.resource_path.ends_with("nokia_ringtone.mp3"),"ringtone")
			if id=="bridge_walk":check(game.music.file=="SCP-x1x.mp3" and game.music.players[game.music.active].playing,"bridge score")
			if id=="dawn":check(game.music.file=="afterglow_shift_main.wav","final score")
			game.age=1.2;game.fade=0;game.dialogue_delay=0;game.reveal=5000
			game._process(0.01)
			if route==0:
				game.save_slot(3,false)
				game.load_slot(3)
				check(game.story.id==id,"load")
				game.age=1.2;game.fade=0;game.dialogue_delay=0;game.reveal=5000;game._process(0.01)
			if game.body:
				check(game.body.get_content_height()<=game.body.size.y+2,"text overflow")
			match kind:
				"wait":game._process(18)
				"ending":
					game._process(2.9)
					check(game.panel_mode=="АВТОРЫ","credits");game.close_panel()
					break
				"prologue":
					check(game.music.file=="Symmetry.mp3" and game.music.players[game.music.active].stream.get_length()>60,"original prologue")
					game._process(84);press(KEY_ENTER)
					check(game.prologue.part==1,"page 2")
					game.prologue.elapsed=30;press(KEY_ENTER);game._process(4)
				"explore":
					press(KEY_ENTER);press(KEY_SPACE);press(KEY_E);click(Vector2(30,40))
					check(story.id==id,"accidental exit")
					var action
					for o in game.available_objects():
						if o.type in ["phone","progress"]:action=o
					if not game.unlocked():
						spot_click(action)
						check(story.id==id,"locked")
					for o in game.available_objects():
						if o.type in ["phone","progress"]:continue
						if route%2 and not o.get("flag","") in n.get("needs",[]):continue
						spot_click(o)
						if o.type=="document":
							check(is_instance_valid(game.viewer),"document")
							press(KEY_ESCAPE)
							if is_instance_valid(game.viewer):game.viewer._process(1)
							await process_frame
						elif o.has("flag"):check(story.flags.get(o.flag,false),"flag "+o.id)
					check(game.unlocked(),"unlock")
					game.age=2
					spot_click(action)
					click(game.object_rect(action).get_center())
					check(story.id==n.next or n.next=="answer_check","transition")
				"ring":
					for j in range(8):press(KEY_ENTER);press(KEY_SPACE);click(Vector2(30,40))
					check(story.id=="ring","answer guard")
					game.show_pause();game.answer();check(story.id=="ring","paused")
					game.close_panel();click(Vector2(240,988))
				"walk":
					game.move_walker(-1,5)
					check(story.x==20,"left edge")
					press(KEY_E);check(story.id==id,"early meeting")
					if route==0:
						await traverse(1,n)
						await traverse(-1,n)
					if route%2==0:
						for o in n.hotspots:
							story.x=o.x;game.move_walker(0,0.02);press(KEY_E);check(story.flags.has(o.flag),"inspection")
					game.move_walker(1,180);check(story.x==n.movement_limit,"right edge")
					press(KEY_E,true);check(story.id==id,"echo")
					press(KEY_E)
				_:
					if n.has("choices"):
						press(KEY_1+(2 if id=="entry" and route==4 else route%story.choices().size()))
					else:press(KEY_SPACE)
			if story.id==id:
				check(false,"stuck");break
		check(game.story.id=="credits","finish")
	for id in game.story.graph:
		if game.story.graph[id].get("kind")!="condition":check(visited.has(id),"missed "+id)
	print("PLAY ",checks," checks, ",failures," failures. Nodes ",visited.size()," objects ",clicks.size())
	game.music.stop()
	for player in [game.ambience,game.fx,game.footstep,game.inspect_sound,game.ui_select,game.ui_confirm]:player.stop();player.stream=null
	game.textures.clear()
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)

func traverse(d,n):
	var key=KEY_D if d==1 else KEY_LEFT
	var event=InputEventKey.new()
	event.physical_keycode=key
	event.keycode=key
	event.pressed=true
	Input.parse_input_event(event)
	await process_frame
	var target=n.movement_limit if d==1 else 20
	var states={}
	var paused=false
	var heard=false
	var rate=30 if d==1 else 60
	for tick in range(rate*170):
		var x=game.story.x
		game._process(1.0/rate)
		states[game.motion]=true
		heard=heard or game.footstep.playing
		check((game.story.x-x)*d>=0,"reverse")
		if n.scene=="bridge":
			check(game.bridge.scale==0.5 and game.actor_box.size.y==60.5,"half scale")
			check(absf(game.route_y(x)-game.actor_box.end.y)<10,"continuous feet")
			if game.motion=="Jump" and not paused:
				var pos=game.story.x
				game.show_pause();game._process(1.0)
				check(pos==game.story.x,"freeze jump")
				game.close_panel();game.save_slot(3,false);game.load_slot(3)
				check(absf(game.story.x-pos)<0.001,"restore jump")
				paused=true
		if game.story.x==target:break
	event.pressed=false
	Input.parse_input_event(event)
	await process_frame
	print(n.scene," direction ",d," x ",game.story.x," states ",states.keys())
	check(game.story.x==target,"held key")
	check(heard,"steps")
	if n.scene=="bridge":
		for state in ["Jump","Fall","Land","Step Up","Step Down","Ascend","Descend","Climb","Walk"]:
			check(state in states,state)
	game.age=1.5
