extends RefCounted

# Requests are cheap immutable file ranges. Workers never own scene nodes or
# share a FileAccess cursor. On a jump only the landing area must be synchronous.
const Store = preload("res://tile_store.gd")
const MAX_JOBS = 6
var active := {}
var wanted := {}
var pending := []
var running := {}
var install: Callable


class Read:
	var path: String
	var record: Vector3i
	var data: PackedByteArray
	var task: int

	func fetch():
		data = Store.unpack(FileAccess.open(path, FileAccess.READ), record)


func request(key, store, distance: float, urgent: bool):
	wanted[key] = true
	if active.has(key):
		return
	if urgent:
		if running.has(key):
			finish(key)
		else:
			active[key] = install.call(key, store.read(key))
	elif not running.has(key):
		pending.append([distance, key, store])


# Keep the inner ring ready for a teleport. During an ordinary ride it is
# already resident, so only the newly exposed outer strip needs any work.
func street_tiles(center: Vector2i, store):
	begin()
	for y in range(-2, 3):
		for x in range(-2, 3):
			var key = center + Vector2i(x, y)
			if store.index.has(key):
				request(key, store, x*x + y*y, absi(x) <= 1 and absi(y) <= 1)
	commit()


func begin():
	wanted.clear()
	pending.clear()


func commit():
	for key in active.keys():
		if not wanted.has(key):
			if active[key] is Node:
				active[key].queue_free()
			active.erase(key)
	pending.sort_custom(func(a, b): return a[0] > b[0])


func finish(key):
	var job = running[key]
	WorkerThreadPool.wait_for_task_completion(job.task)
	running.erase(key)
	if wanted.has(key):
		active[key] = install.call(key, job.data)


func pump(deadline: int):
	for key in running.keys():
		if WorkerThreadPool.is_task_completed(running[key].task):
			finish(key)
			if Time.get_ticks_usec() > deadline:
				break
	while running.size() < MAX_JOBS and pending:
		var item = pending.pop_back()
		var job = Read.new()
		job.path = item[2].path
		job.record = item[2].index[item[1]]
		running[item[1]] = job
		job.task = WorkerThreadPool.add_task(job.fetch)


func close():
	wanted.clear()
	for key in running.keys():
		finish(key)
