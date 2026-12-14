extends Node
var players=[AudioStreamPlayer.new(),AudioStreamPlayer.new()]
var gains=[0.0,0.0]
var starts=[0.0,0.0]
var targets=[0.0,0.0]
var active=0
var file=""
var remaining=0.0
var duration=2.0
var volume_db=-12.0
var envelope=1.0
var paused=false
func _ready():
	tree_exiting.connect(func():
		for p in players:
			if is_instance_valid(p):p.stop();p.stream=null)
	for p in players:add_child(p)
func transition(next:String,seconds=2.0,force=false):
	if next==file and not force:return
	file=next;duration=maxf(0.01,seconds);remaining=duration;starts=gains.duplicate();targets=[0.0,0.0]
	if not file.is_empty():
		active=1-active
		players[active].stop()
		if file=="Symmetry.mp3":
			var bytes=FileAccess.get_file_as_bytes("res://assets/audio/Symmetry.part00")
			bytes.append_array(FileAccess.get_file_as_bytes("res://assets/audio/Symmetry.part01"))
			players[active].stream=AudioStreamMP3.load_from_buffer(bytes)
		else:players[active].stream=load("res://assets/audio/"+file)
		gains[active]=0.0;starts[active]=0.0;players[active].volume_db=-80
		players[active].play();targets[active]=1.0
func _process(dt):
	for p in players:p.stream_paused=paused
	if paused:return
	if remaining>0:
		remaining=maxf(0,remaining-dt)
		for i in range(2):
			gains[i]=lerpf(starts[i],targets[i],1.0-remaining/duration)
			if remaining==0 and targets[i]==0:players[i].stop()
	for i in range(2):players[i].volume_db=volume_db+linear_to_db(maxf(0.00001,gains[i]*envelope))
	if not file.is_empty() and remaining==0:
		var p=players[active]
		if p.stream and (not p.playing or p.stream.get_length()-p.get_playback_position()<0.75):transition(file,0.75,true)
func stop():
	for p in players:p.stop();p.stream=null
	file="";gains=[0.0,0.0];targets=[0.0,0.0];remaining=0
