extends "res://tests/ember_encounters.gd"
## Run at the game's normal camera distance with an isolated seed.
func capture(label:String):
	app.lasting=0.
	app.follow(0.,true)
	app.ui.queue_redraw()
	app.draw_once()
	await frames(6)
	await shot("OpenCitadel-ember-"+label)

func approach(e:Dictionary,offset:Vector3):
	var at:Vector3=e.home+offset
	at.y=app.world.ground(at)
	app.player.face=-offset.normalized()
	d.face=app.player.face
	visit(at)
	app.player.pose(.02,false,-1.,false)
	app.find_nearby()
	print(e.kind,"  ",e.pos," player=",app.player.position," face=",e.face," visible=",c.actors[e.id].body.visible)
	check(c.actors[e.id].body.visible,"on screen "+e.kind)

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	await boot()
	for i in range(1,25):
		var row=Book.stats(Book.slug(i))
		for ch in row.name+row.zone+row.features+"".join(row.moves):
			if not app.ui.font.has_char(ch.unicode_at(0)):check(false,"glyph "+ch)
	var dog=d.enemies.kiln_04
	approach(dog,Vector3(2.94,0,.2))
	tick(43)
	await capture("cerberus-desktop")
	tick(6)
	check(dog.previous!=0,"dog aggro")
	var horse=d.enemies.kiln_05
	approach(horse,Vector3(-3.8,0,-1.1))
	tick(41)
	await capture("foal-desktop")
	check(horse.previous==1,"horse charge")
	approach(horse,Vector3(-2.7,0,-3.1))
	tick(49)
	check(not kiln.field.zones.is_empty() and kiln.dist(horse.pos,horse.home)>1.,"hoof fire")
	var twins=d.enemies.kiln_23
	approach(twins,Vector3(2.2,0,-2.35))
	tick(29)
	await capture("twins-desktop")
	c._damage_enemy(d.enemies.kiln_25,9999.)
	tick(76)
	check(c.actors.kiln_23.model.twin_gear.visible and not c.actors.kiln_23.model.right_hand.visible,"shield brother inherits blade")
	await capture("inherit-desktop")
	app.push("pause")
	app.action("bestiary")
	await frames()
	app.action("field_note/4")
	await capture("bestiary-desktop")
	check(app.ui.field_note==4 and app.page()=="bestiary","guide")
	app.pad.mobile=true
	app.ui.refresh_insets()
	await frames(4)
	await touch("field_note/24")
	check(app.ui.field_note==24,"boss guide on mobile")
	await capture("bestiary-touch")
	app.back()
	app.back()
	app.pad.mobile=false
	app.ui.refresh_insets()
	var boss=d.enemies.ember_boss
	approach(boss,Vector3(.14,0,-3.56))
	tick(112)
	check(d.locked and boss.previous==1,"fight")
	await capture("phoenix-desktop")
	c._damage_enemy(boss,boss.max_hp*.75)
	tick(126)
	check(boss.phase==3 and boss.previous==9,"cross phases")
	await capture("inferno-desktop")
	c._damage_enemy(boss,9999.)
	tick(102)
	check(d.locked and boss.egg and boss.remaining==3,"three feathers")
	app.pad.mobile=true
	app.ui.refresh_insets()
	await capture("egg-touch")
	app.sound.stop_all()
	if graphics:
		# As in abyss_play, let the audio thread release the final cue before exit.
		var until:=Time.get_ticks_msec()+400
		while Time.get_ticks_msec()<until:await process_frame
	app.free()
	await frames()
	print("Ember field HUD checks=",checks," failures=",failed)
	quit(int(failed>0))
