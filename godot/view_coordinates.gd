extends RefCounted


static func lat_lon(east: float, south: float) -> Vector2:
	# Local quadratic inverse of scripts/osm.py PROJECT, sampled at ±500 m about X0,Y0.
	# Recompute if the map origin or CRS changes. Keep doubles until the final Vector2.
	var x = east
	var z = south
	var lat = 27.7039 + x * 1.24025959e-7 - z * 9.02372620e-6
	lat -= x * x * 3.709172e-13 + x * z * 4.724063e-14 + z * z * 6.20555e-15
	var lon = 85.3066 + x * 1.01385713e-5 + z * 1.39348870e-7
	lon += (x * x - z * z) * 3.236113e-14 - x * z * 8.333251e-13
	return Vector2(lat, lon)


static func heading(east: float, south: float, forward: Vector3) -> float:
	# Correct grid north for meridian convergence in UTM 45N, centred on 87° E.
	var point = lat_lon(east, south)
	var convergence = atan(tan(deg_to_rad(point.y - 87.)) * sin(deg_to_rad(point.x)))
	return fposmod(rad_to_deg(atan2(forward.x, -forward.z) + convergence), 360.)
