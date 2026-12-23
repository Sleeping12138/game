extends "res://tests/movement_test.gd"
## Run with --fixed-fps 60. Set MERCHANT_SHOTS to an existing directory for real window captures.
func capture(label: String):
	var folder := OS.get_environment("MERCHANT_SHOTS")
	if folder.is_empty() or DisplayServer.get_name()=="headless": return
	app.ui.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,label)

func approach(site: Vector3, offset: Vector3, ticks: int):
	app.player.position = site + offset + Vector3.UP*.04
	app.player.velocity = Vector3.ZERO
	app.player.face = -offset.normalized()
	app.follow(0,true)
	await frames(ticks)

func touch_action(action: String):
	await frames(3)
	for pair in app.ui.actions:
		if pair[1] == action:
			var point: Vector2 = pair[0].get_center()
			finger(3,point,true)
			finger(3,point,false)
			return
	check(false,"missing touch button "+action)

func play():
	app.action("choose")
	app.start(354)
	await frames(8)
	var d: Dictionary = app.run.d
	var site: Vector3 = d.objects.shop.pos
	var front := Vector3(2.12,0,-.45)
	app.lasting = 0
	app.toast = ""
	await approach(site,front.normalized()*4.8,12)
	var shop: Node3D = app.world._props.shop
	var actor := shop.get_node_or_null("TravelingMerchant")
	check(actor != null and not shop.has_node("Stall"),"no merchant counter")
	if not actor: return
	var anim: AnimationPlayer = actor.player
	var rig: Skeleton3D = actor.find_children("*","Skeleton3D",true,false)[0]
	check(actor.is_visible_in_tree() and site.is_equal_approx(actor.global_position),"feet at shop location")
	check(actor.find_children("*","CollisionObject3D",true,false).is_empty(),"visual only")
	check(rig.find_bone("flask_socket")>=0 and rig.find_bone("weapon_socket")>=0,"both hand sockets")
	check(anim.current_animation=="idle" and anim.current_animation_position>0,"idle runs outside sanctuary")
	check("shop" not in app.nearby and not app.world.is_safe(app.player.position),"no remote trade or safety")
	check(app.ui._npc_label("shop").is_finite(),"merchant nameplate")
	await approach(site,front,31)
	check(anim.current_animation=="greet" and actor.global_basis.z.dot(front.normalized())>.99,"turn and offer flask")
	check("shop" in app.nearby and app.world.is_safe(app.player.position),"shop reachable and safe")
	await capture("in-game")
	app.set_zoom(.55)
	await frames(19)
	await capture("close-up")
	tap(KEY_E)
	if app.page()=="nearby": app.action("object/shop")
	check(app.page()=="shop" and app.current=="shop" and app.source=="stock","E opens stock")
	check(app.ui._npc_label("shop")==Vector2.INF,"hide name on trade panel")
	var hold := anim.current_animation_position
	await frames(8)
	check(hold==anim.current_animation_position,"pause gesture during trade")
	await capture("trade")
	app.run.earn(1500)
	app.action("refresh")
	check(d.gold==1500 and d.refreshes==1,"one free refresh")
	var price: int = app.run.price(d.stock[3])
	var refund: int = app.run.sale_price(d.stock[3])
	app.action("select/3")
	app.action("buy")
	check(d.stock.size()==5 and d.bag.size()==1 and d.gold==1500-price,"buy equipment")
	app.action("source/bag")
	app.action("select/0")
	app.action("sell")
	check(d.bag.is_empty() and d.gold==1500-price+refund,"sell bag equipment")
	app.back()
	await frames(150)
	check(anim.current_animation=="idle","greet once then idle")
	await approach(site,front.normalized()*4.6,8)
	await approach(site,front,10)
	check(anim.current_animation=="greet","return visit")
	var stock: Array = d.stock.duplicate(true)
	check(app.save(),"save near merchant")
	app.start(354,true)
	app.back()
	await frames(6)
	check(app.run.d.objects.shop.pos==site and app.run.d.stock==stock and app.run.d.refreshes==1,"load location, stock and refreshes")
	check(app.world._props.shop.has_node("TravelingMerchant") and "shop" in app.nearby,"visual and interaction restored")
	if DisplayServer.get_name()!="headless":
		app.pad.mobile = true
		app.ui.queue_redraw()
		await capture("touch")
		await touch_action("use")
		check(app.page()=="shop","touch opens merchant")
		var balance: int = app.run.d.gold
		await touch_action("refresh")
		check(app.run.d.refreshes==2 and app.run.d.gold==balance-25,"paid refresh after reload")
		await touch_action("back")
		check(app.page()=="","return to field by touch")
		app.pad.mobile = false
	await approach(app.run.d.objects.forge.pos,front,12)
	var forge: Node3D = app.world._props.forge
	check(forge.has_node("Stall") and not forge.has_node("TravelingMerchant"),"blacksmith keeps separate stall")
	completed = true
