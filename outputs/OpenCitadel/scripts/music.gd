extends Node
var track=""
var music=AudioStreamPlayer.new()
var clips={}
var voices=[]
var current=0
var pending={}
var cue_thread=Thread.new()
var cues={}
var cue_voices=[]
var next_cue=0
var cues_paused=false
func _process(_dt):
	for key in pending.keys():
		if ResourceLoader.load_threaded_get_status(pending[key])!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_resolve(key)
	if cue_thread.is_started() and not cue_thread.is_alive(): _finish_cues()
	if pending.is_empty() and not cue_thread.is_started(): set_process(false)

func _resolve(key):
	if pending.has(key):
		clips[key]=ResourceLoader.load_threaded_get(pending[key])
		pending.erase(key)

func _exit_tree():
	for key in pending.keys(): _resolve(key)
	_finish_cues()

func _finish_cues():
	if cue_thread.is_started(): cues=cue_thread.wait_to_finish()

func _ready():
	for key in ["explore","battle","swing","blade_air","deflect","hit","impact1","impact2","impact3","impact4","hurt","cast","nomana","ult","level","pickup","ready","charged","forge","cleave","quake","pierce"]:
		var path="res://assets/audio/"+key+".wav"
		if key=="battle" and ResourceLoader.load_threaded_request(path,"AudioStreamWAV")==OK:
			pending[key]=path
		else:
			clips[key]=load(path)
	if DisplayServer.get_name()!="headless":
		if cue_thread.start(_make_cues)!=OK: cues=_make_cues()
	add_child(music)
	music.volume_db=-11
	for i in 5:
		var p=AudioStreamPlayer.new()
		p.volume_db=-6
		add_child(p)
		voices.append(p)
	# A player's swing and hit must never cut off a warning's second note.
	for i in 4:
		var p=AudioStreamPlayer.new()
		p.volume_db=-6
		add_child(p)
		cue_voices.append(p)

func theme(key):
	if key==track or DisplayServer.get_name()=="headless": return
	_resolve(key)
	track=key
	music.stream=clips[key]
	music.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	music.stream.loop_end=int(music.stream.get_length()*music.stream.mix_rate)
	music.play()
func fx(key, pitch:=1.):
	if DisplayServer.get_name()=="headless": return
	if key=="forge_end":
		for voice in voices:
			if voice.stream==clips.forge:voice.stop()
		return
	if key.begins_with("wind/") or key.begins_with("bell/"):
		_finish_cues()
		if not cues.has(key): return
		var p=cue_voices[next_cue]
		next_cue=(next_cue+1)%cue_voices.size()
		p.stream=cues[key]
		p.play()
		p.stream_paused=cues_paused
		return
	if key=="roll":
		key="swing"
		pitch=.64
	if not clips.has(key): return
	current=(current+1)%voices.size()
	voices[current].pitch_scale=pitch
	# Shared pool. Restore the original gain for every other cue.
	voices[current].volume_db = {"deflect":-12., "blade_air":-13., "impact1":-8., "impact2":-7.6, "impact3":-8.1, "impact4":-6.6}.get(key,-6.)
	voices[current].stream=clips[key]
	voices[current].play()

func pause_cues(paused:bool):
	if paused==cues_paused: return
	cues_paused=paused
	for p in cue_voices: p.stream_paused=paused

func reset_cues():
	for p in cue_voices: p.stop()
	pause_cues(false)

func stop_all():
	reset_cues()
	music.stop()
	for v in voices: v.stop()

# One-shot mono cues, baked once while the menu is open. A local noise
# generator keeps all random combat and loot sequences untouched.
enum {DROP,CROAK,BREATH,STRING,SNAP,METAL,HOOF,BOW,GROWL,WOOD,WINGS,CAW,ROCK,CHIME,ROAR,ECHO}
const RATE=16000
# Instrument, fundamental Hz, note seconds, optional second onset in seconds.
# 1–38 follow forest_actions.gd, 39 is the summoned spiderling.
const NOTES=[[],
	[DROP,275,.28], [DROP,504,.14,.16],
	[CROAK,153,.34], [CROAK,138,.24,.34],
	[BREATH,640,.55], [BREATH,361,.91],
	[STRING,580,.37], [SNAP,615,.09,.14],
	[METAL,377,.38], [HOOF,140,.17,.22],
	[BOW,306,.54], [BOW,428,.33],
	[GROWL,107,.55], [GROWL,162,.29],
	[WOOD,240,.46], [WOOD,150,.32,.39],
	[WINGS,234,.42], [WINGS,321,.25],
	[CAW,489,.23,.34], [BREATH,920,.31],
	[GROWL,82,.33], [METAL,246,.29,.43], [STRING,160,.49],
	[SNAP,366,.12,.21], [STRING,380,.31,.39], [DROP,146,.35,.46],
	[ROCK,132,.52], [ROCK,89,.35,.44], [ROCK,113,.73],
	[CHIME,879,.66], [CHIME,660,.48,.54], [CHIME,523,.88],
	[WOOD,98,.58], [HOOF,96,.29,.40], [ROAR,114,.79],
	[ROAR,168,1.04], [WOOD,184,.27,.34], [ECHO,294,.99],
	[SNAP,792,.12],
	[SNAP,456,.13,.26], [BREATH,555,.48], [METAL,332,.21,.34],
	[GROWL,193,.51], [WINGS,385,.39], [SNAP,497,.13,.21],
	[DROP,749,.25,.36], [STRING,704,.56], [BOW,574,.43],
	[STRING,454,.35,.42], [ROCK,91,.39,.44], [GROWL,83,.7],
	[ROAR,87,.67], [ROCK,326,.39,.46], [METAL,208,.6],
	[METAL,154,.29,.41], [CHIME,280,.46,.54], [ECHO,440,.64]
]
const BELLS=[293.66,349.23,440.,587.33]

static func _make_cues() -> Dictionary:
	var clips_out:={}
	for id in range(1,NOTES.size()):
		clips_out["wind/%d"%id]=_render_note(NOTES[id],id)
	for i in BELLS.size():
		clips_out["bell/%d"%(i+1)]=_render_note([CHIME,BELLS[i],1.64],100+i)
	return clips_out

static func _render_note(note:Array,id:int) -> AudioStreamWAV:
	var rng:=RandomNumberGenerator.new()
	rng.seed=3637+id
	var voice:int=note[0]
	var seconds:float=note[2]
	var count:=roundi(seconds*RATE)
	var second:=roundi(note[3]*RATE) if note.size()>3 else 0
	var data:=PackedByteArray()
	data.resize(2*(count+second))
	for onset in ([0,second] if second else [0]):
		var hz:float=note[1]*(.921 if onset else 1.)
		var low:=0.
		for i in count:
			var t:=float(i)/RATE
			var u:=t/seconds
			var p:=TAU*hz*t
			var noise:=rng.randf_range(-1.,1.)
			low=lerpf(low,noise,.16)
			var swell:=sin(PI*u)
			var decay:=exp(-4.*u)
			var value:=0.
			match voice:
				DROP: value=sin(p*(.65+u*.83))*swell*.65
				CROAK: value=sin(p+sin(2.*p)*2.6)*swell*(.54+.2*sin(93.*t))
				BREATH: value=(low+.42*(noise-low)*sin(p)+.17*sin(p*(.55+.42*u)))*u*sqrt(swell)*2.7
				STRING: value=(sin(p*(.92-.22*u))+.52*sin(p*2.05))*decay
				SNAP: value=(noise+sin(p*(1.7-.4*u))*.63)*decay
				METAL: value=(.51*sin(p)+.42*sin(2.31*p)+.34*sin(4.17*p)+noise*.52*decay)*decay
				HOOF: value=(.80*sin(p*(1.6-.52*u))+.4*sin(3.2*p)+noise*.51)*decay
				BOW: value=(low+sin(p*(.6+.28*u)+.73*sin(t*147.))*.41)*swell
				GROWL: value=(sin(p+1.6*sin(.52*p)+low)+low)*swell*(.54+.17*sin(t*78.))
				WOOD: value=(sin(p*(1.3-u*.31)+2.*low)+noise*.4)*decay*(.88+.52*sin(141.*t))
				WINGS: value=(sin(p+sin(2.*p))+.23*noise)*(.36+.15*sin(77.*t))
				CAW: value=(sin(p*(1.22-.26*u)+1.81*sin(p*.51)+.62*sin(t*168.))+.72*low+.23*noise)*sqrt(swell)*.72
				ROCK: value=(2.1*low+.45*sin(p*(1.-.21*u)))*sqrt(swell)*(.86+.36*sin(92.*t))
				CHIME: value=(.55*sin(p)+.33*sin(2.01*p)+.25*sin(2.76*p)+.14*sin(5.44*p)*decay+.14*noise*decay)*exp(-3.*u)
				ROAR: value=(sin(p*(1.+.30*u)+.55*sin(t*32.)+sin(2.*p))+low)*swell*.62
				ECHO: value=(sin(1.01*p)+sin(1.51*p)+sin(2.02*p)+low)*swell*u*.52
			var fade:=minf(1.,minf(t,seconds-t)*320.)
			data.encode_s16(2*(onset+i),roundi(14300.*clampf(value,-1.,1.)*fade))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=RATE
	stream.data=data
	return stream
