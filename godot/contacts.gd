extends MultiMeshInstance3D

# A single draw keeps tyres and shoes grounded even without shadow cascades.
var n := 0


func _ready():
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = ShaderMaterial.new()
	material_override.shader = preload("res://contact.gdshader")
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = PlaneMesh.new()
	multimesh.instance_count = 64
	multimesh.visible_instance_count = 0


func put(p,heading,width,length):
	if n>=64:
		return
	var axis = heading.scaled_local(Vector3(width,1,length))
	multimesh.set_instance_transform(n,Transform3D(axis,p+Vector3.UP*.045))
	n += 1


func sync(game):
	n = 0
	for person in game.crowd.walkers:
		if person.active:
			put(person.actor.position,Basis.IDENTITY,.48,.41)
	if not game.fleet.active:
		put(game.player.position-Vector3.UP*game.air,Basis.IDENTITY,.5,.49)
	for car in game.fleet.parked:
		if car.at.distance_to(game.here)<56.:
			put(game.tiles.point(car.at),Basis(Vector3.UP,car.yaw),game.fleet.WIDTH[car.kind]*1.46,game.fleet.LENGTH[car.kind]*1.27)
	for agent in game.traffic.vehicles:
		if agent.point.distance_to(game.here)<56.:
			var heading = Basis(Vector3.UP,atan2(-agent.forward.x,-agent.forward.y))
			put(game.tiles.point(agent.point),heading,game.traffic.HALF_WIDTH[agent.kind]*1.43,game.traffic.HALF_LENGTH[agent.kind]*1.21)
	multimesh.visible_instance_count = n
