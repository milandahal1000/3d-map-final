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
	var ped = game.crowd.walkers[0]
	game.crowd.say(ped,"Hello!")
	check(game.speech.voice.stream in game.speech.LINES["Hello!"],"English greeting")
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
	game.menu(1)
	OS.delay_msec(220)
	print("Checks ",checks," failures ",failures)
	quit(int(failures>0))
