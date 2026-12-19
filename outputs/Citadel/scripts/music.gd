extends Node
var track=""
var music=AudioStreamPlayer.new()
var clips={}
var voices=[]
var current=0
var pending={}
func _process(_dt):
	for key in pending.keys():
		if ResourceLoader.load_threaded_get_status(pending[key])!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_resolve(key)
	if pending.is_empty(): set_process(false)

func _resolve(key):
	if pending.has(key):
		clips[key]=ResourceLoader.load_threaded_get(pending[key])
		pending.erase(key)

func _exit_tree():
	for key in pending.keys(): _resolve(key)

func _ready():
	for key in ["explore","battle","boss","swing","hit","hurt","cast","nomana","ult","level","pickup","ready","charged"]:
		var path="res://assets/audio/"+key+".wav"
		if key in ["battle","boss"] and ResourceLoader.load_threaded_request(path,"AudioStreamWAV")==OK:
			pending[key]=path
		else:
			clips[key]=load(path)
	add_child(music)
	music.volume_db=-11
	for i in 5:
		var p=AudioStreamPlayer.new()
		p.volume_db=-6
		add_child(p)
		voices.append(p)
func theme(key):
	if key==track or DisplayServer.get_name()=="headless": return
	_resolve(key)
	track=key
	music.stream=clips[key]
	music.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	music.stream.loop_end=int(music.stream.get_length()*music.stream.mix_rate)
	music.play()
func fx(key):
	var pitch=1.
	if key=="roll":
		key="swing"
		pitch=.64
	if not clips.has(key) or DisplayServer.get_name()=="headless": return
	current=(current+1)%voices.size()
	voices[current].pitch_scale=pitch
	voices[current].stream=clips[key]
	voices[current].play()

func stop_all():
	music.stop()
	for v in voices: v.stop()
