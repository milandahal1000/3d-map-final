extends SceneTree

var game
var failures := 0
var checks := 0


func check(ok,reason):
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)


func _initialize():
	run.call_deferred()


func run():
	game = preload("res://city.tscn").instantiate()
	root.add_child(game)
	for i in 7:
		await physics_frame
	var fleet = game.fleet
	game.set_process(false)
	var traffic = game.traffic
	var city = game.tiles
	check(city.pages.size()>=9 and city.pages.size()<=25,"Only the starting neighborhood loads")
	check(traffic.vehicles.size()>0,"Traffic visible")
	check(game.crowd.walkers.any(func(w):return w.active),"Pedestrians use the local paths")
	check(game.fits(game.here,game.heading,0),"Player starts in a clear space")
	for i in 3:
		var car = fleet.vehicles[i]
		game.relocate(car.at+Vector2(-.32,1.28))
		game.interact()
		check(fleet.active==car,"Enter "+str(i))
		if fleet.active!=car:
			continue
		check(game.fits(car.at,car.yaw,i+1),"Clear parking space "+str(i))
		var start = car.at
		for j in 12:
			game.move(1./60.,1.,0.,false,false)
		check(car.at.distance_to(start)>.02,"Accelerate "+str(i))
		game.change_view()
		check(fleet.cockpit[i].visible and not car.body.visible,"Interior and hands "+str(i))
		game.change_view()
		check(car.body.visible and not fleet.cockpit[i].visible,"Chase view "+str(i))
		for j in 25:
			game.move(1./60.,0.,0.,true,false)
		check(car.speed==0.,"Brake "+str(i))
		game.interact()
		check(fleet.active==null and start.distance_to(car.at)<.6,"Exit at rest "+str(i))
	var bike = fleet.vehicles[1]
	game.relocate(bike.at+Vector2(-.3,1.31))
	game.interact()
	bike.speed = 9.
	var driver = traffic.vehicles[0]
	var parked = bike.at
	game.crash(driver)
	check(driver.stopped>4. and driver.speed==0.,"Driver stops after impact")
	check(bike.fallen and game.fall and not fleet.active,"Ejected rider")
	for i in 260:
		game.move(1./60.,0.,0.,false,false)
	check(not game.fall and parked==bike.at,"Bike stays where it fell")
	game.relocate(bike.at+Vector2(-.3,1.31))
	game.interact()
	check(fleet.active==bike and not bike.fallen,"Recover parked bike")
	game.interact()
	var ped = game.crowd.walkers.filter(func(w): return w.active)[0]
	var steps = game.footsteps
	steps.set_audible(false)
	steps.set_audible(true)
	check(game.crowd.talk(ped.at) and game.crowd.saying=="Hello!","Greeting caption")
	check(steps.get_children().all(func(s): return not s.playing),"Greeting stays silent")
	var next_step = steps.feet[steps.cursor]
	game.player.footstep.emit(2.)
	check(next_step.stream in steps.STEPS and next_step.playing,"Footstep effects remain enabled")
	game.crowd.hit(ped,Vector2(2,0))
	var slow = ped.fall.velocity.length()
	game.crowd.hit(ped,Vector2(14,0))
	check(slow<ped.fall.velocity.length(),"Faster collision gives more momentum")
	traffic.clock = 0.
	check(traffic.signal_state(0)==2 and traffic.signal_state(1)==0,"Opposing signal phases")
	traffic.clock = 12.
	check(traffic.signal_state(0)==1,"Amber")
	traffic.clock = 14.
	check(traffic.signal_state(0)==0 and traffic.signal_state(1)==0,"All red")
	traffic.clock = 16.
	check(traffic.signal_state(1)==2,"Alternate green")
	var lane = traffic.Lane.new([0.,0.,0.,-40.,8.,0,1,1])
	check(lane.a.x<0,"Left hand traffic")
	var test_car = traffic.Driver.new()
	test_car.lane = lane
	test_car.point = lane.a
	test_car.forward = lane.tangent
	test_car.progress = 32.
	traffic.clock = 0.
	traffic.decide(test_car,game.here)
	check(test_car.target<3.,"Slow for red")
	var lead = traffic.Lane.new([0.,10.,0.,0.,8.,0,1,0])
	traffic.links[lead.end] = [traffic.Lane.new([0.,0.,0.,-5.,8.,0,1,1])]
	test_car.lane = lead
	test_car.progress = 7.
	check(traffic.stop_distance(test_car)<1.,"Look through short segments before red")
	test_car.lane = lane
	test_car.progress = 32.
	traffic.clock = 16.
	traffic.decide(test_car,game.here)
	check(test_car.target>7.,"Resume on green")
	for i in 3:
		game.sky.period = i
		game.sky.apply()
	game.rain = 1.
	game.sky.apply()
	check(game.sky.drops.emitting,"Rain")
	game.menu(2)
	game.hud.filter_places("baneshwor")
	check("New Baneshwor" in game.hud.matches,"Search city")
	game.hud.select("Maitighar")
	check(game.goal.is_finite(),"Marked location")
	game.menu(0)
	game.relocate(Vector2(2770,1775))
	await physics_frame
	check(city.bridge_list.size()>0,"Mapped skybridge loaded")
	for deck in city.bridge_list:
		var road = deck.runs[0]
		var mid = road[0].lerp(road[1],.5)
		check(deck.height-city.ground(mid)>7.,"Bus clearance")
		check(city.stand(mid,city.ground(mid))==city.ground(mid),"Road below upper deck")
		for flight in deck.runs.slice(1):
			var h = flight[2]
			for n in 80:
				h = city.stand(flight[0].lerp(flight[1],n/79.),h)
			check(absf(h-deck.height)<.2,"Climb steps")
	game.relocate(Vector2(1352,1057))
	await physics_frame
	check(not bike.body and city.pages.size()<=25,"Old vehicle and page meshes unload")
	game.relocate(parked)
	check(bike.body and bike.at==parked,"Parked position survives tile eviction")
	if city.doc.citywide:
		for key in ["Thamel","Boudhanath","Swayambhunath","Kalanki","Koteshwor"]:
			game.relocate(game.hud.coord(key))
			await physics_frame
			check(city.pages.size()>=5 and city.pages.size()<=25,"Map at "+key)
	game.start()
	await physics_frame
	check_theft()
	game.menu(1)
	OS.delay_msec(220)
	print("Checks ",checks," failures ",failures)
	quit(int(failures>0))


func check_theft():
	var traffic = game.traffic
	var fleet = game.fleet
	traffic.vehicles.clear()
	var place = Vector2(2848.86,1762.62)
	var forward = Vector2(.968,.25).normalized()
	var side = Vector2(-forward.y,forward.x)
	var key = InputEventKey.new()
	key.keycode = KEY_F
	key.pressed = true
	for k in traffic.MODELS.size():
		var agent = traffic.Driver.new()
		agent.kind = k
		agent.point = place
		agent.forward = forward
		agent.phase = 2.4
		agent.color = Color("cb993a")
		traffic.vehicles.append(agent)
		traffic.draw_cars()
		var tag = traffic.NAMES[k]
		var before = fleet.vehicles.size()
		if k==traffic.BUS:
			game.relocate(place-forward*5.)
			check(game.theft_target()==null,"Cannot take the bus from the rear")
		game.relocate(agent.cab()+side*(traffic.HALF_WIDTH[k]+.73))
		agent.speed = 8.
		check(game.theft_target()==null,"Fast vehicles pass by "+tag)
		agent.speed = 1.5
		game.base_y += 8.
		check(game.theft_target()==null,"Cannot steal from an overpass "+tag)
		game.base_y -= 8.
		game.air = .5
		check(game.theft_target()==null,"Cannot steal mid jump "+tag)
		game.air = 0.
		check(game.theft_target()==agent,"Driver in reach "+tag)
		game.sound.advance(.05,game,false)
		game.automated = false
		game._unhandled_input(key)
		game.automated = true
		var car = fleet.active
		check(car and car.traffic_kind==k,"Take over "+tag)
		if not car:
			break
		check(traffic.vehicles.is_empty() and traffic.batches[k].visible_instance_count==0,"NPC removed "+tag)
		check(car.label()==tag and car.paint==agent.color and car.at==place and car.direction().is_equal_approx(forward),"Identity and pose "+tag)
		check(car.half_length()==traffic.HALF_LENGTH[k] and car.half_width()==traffic.HALF_WIDTH[k],"Collision size "+tag)
		check(car.moved and car.speed==0. and car.turns==-agent.phase,"Transfer at rest "+tag)
		if k==0:
			check(game.crowd.saying=="Hey! That's my ride!" and game.crowd.walkers.any(func(w): return w.active and w.pause>2.),"Driver protests on the footpath")
		game.steal()
		check(fleet.vehicles.size()==before+1 and fleet.active==car,"Single transfer "+tag)
		game.sound.advance(.05,game,false)
		check(game.sound.rider.stream==game.sound.SOUNDS[k] and not game.sound.voices.has(agent),"Engine transfer "+tag)
		if k in [traffic.SCOOTER,traffic.BIKE]:
			check(car.body.get_node("car").multimesh.mesh.get_aabb().end.y<1.4 and game.player.visible,"Only the player rides "+tag)
		game.change_view()
		check(fleet.cockpit[car.kind-1].visible and not car.body.visible,"First person "+tag)
		game.change_view()
		check(car.body.visible and not fleet.cockpit[car.kind-1].visible,"Chase view "+tag)
		for j in 15:
			game.move(1./60.,1.,.2,false,false)
		check(car.at.distance_to(place)>.04,"Drive away "+tag)
		for j in 30:
			game.move(1./60.,0.,0.,true,false)
		game.interact()
		check(not fleet.active and car.body.visible,"Exit "+tag)
		if fleet.active:
			break
		var parked = car.at
		check(traffic.spawn_blocked(parked),"No respawn on top of "+tag)
		check(not game.fits(parked-forward*(car.half_length()-.2),0.,0),"Parked body blocks walking "+tag)
		var following = traffic.Driver.new()
		following.lane = traffic.Lane.new([0.,0.,0.,-60.,7.,1,1,0])
		following.forward = forward
		following.point = parked-forward*(car.half_length()+2.5)
		traffic.decide(following,parked+side*8.)
		check(following.target==0.,"Traffic stops behind "+tag)
		game.relocate(game.START+Vector2(310,0))
		check(not car.body,"Stolen vehicle unloads "+tag)
		game.relocate(parked+side*(car.half_width()+.76))
		game.interact()
		check(fleet.active==car and car.at==parked,"Re-enter after streaming "+tag)
		if fleet.active:
			game.interact()
		# Return the road to its original state for the next model.
		fleet.vehicles.erase(car)
		fleet.parked.erase(car)
		car.body.queue_free()
