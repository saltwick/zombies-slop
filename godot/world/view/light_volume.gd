class_name LightVolume
extends RefCounted
## Bakes all lamps of the map into two small 3D textures (1 m voxels): one that always burns, one for the power grid.
## Light walks through open air, so it goes round corners and stops at walls. Takes a fraction of a second on worker threads.

const V := 1.0
var g: MapGrid
var size: Vector3i
var origin: Vector3
var _open: PackedByteArray
var _sums: Array[PackedVector3Array] = []
var _lock := Mutex.new()
var _lamps: Array[Dictionary] = []

## lamps: {pos, color (linear), energy, range, power: bool}
func bake(shell: WorldShell, lamps: Array[Dictionary]) -> Dictionary:
	g = shell.g
	var lo: float = INF
	var hi: float = -INF
	for s: int in g.node_count():
		lo = minf(lo, shell.base[s])
		hi = maxf(hi, minf(shell.top_of(s), shell.base[s] + 14.0))
	origin = Vector3(-1, floorf(lo) - 1.0, -1)
	size = Vector3i(g.width * 2 + 2, ceili(hi - origin.y) + 2, g.depth * 2 + 2)
	_open.resize(size.x * size.y * size.z)
	_open.fill(0)
	for s: int in g.node_count():
		var i: int = g.span_cell[s]
		var y0: int = floori(shell.base[s] - origin.y + 0.2)
		var y1: int = ceili(minf(shell.top_of(s), shell.base[s] + 14.0) - origin.y - 0.2)
		if shell.is_sky(s):
			y1 = size.y
		for y: int in range(maxi(y0, 0), mini(y1, size.y)):
			for k: int in 4:
				_open[_ix((i % g.width) * 2 + 1 + k % 2, y, (i / g.width) * 2 + 1 + k / 2)] = 1
	_lamps = lamps
	for k: int in 2:
		var a: PackedVector3Array = []
		a.resize(_open.size())
		_sums.append(a)
	# thin walls: which of the voxel steps across a cell border are closed
	_shut.resize(_open.size())
	_shut.fill(0)
	for key: Vector3i in shell.edge_prims:
		for p: Array in shell.edge_prims[key]:
			if p[2] == MapGrid.K_WALL:
				for y: int in range(maxi(floori(p[0] - origin.y + 0.3), 0), mini(ceili(p[1] - origin.y - 0.3), size.y)):
					for k: int in 2:
						if key.x == 0:
							_shut[_ix(key.y * 2 + 1, y, key.z * 2 + 1 + k)] |= 1     # closed towards -x
						else:
							_shut[_ix(key.y * 2 + 1 + k, y, key.z * 2 + 1)] |= 2     # closed towards -z
	var task: int = WorkerThreadPool.add_group_task(_lamp, lamps.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	return {
		"light_base": _texture(_sums[0]), "light_power": _texture(_sums[1]),
		"light_origin": origin, "light_scale": Vector3.ONE / (Vector3(size) * V),
	}

var _shut: PackedByteArray

func _ix(x: int, y: int, z: int) -> int:
	return (z * size.y + y) * size.x + x

func _lamp(n: int) -> void:
	var l: Dictionary = _lamps[n]
	var p: Vector3 = l["pos"] - origin
	var c := Vector3i(clampi(floori(p.x), 0, size.x - 1), clampi(floori(p.y), 0, size.y - 1), clampi(floori(p.z), 0, size.z - 1))
	var reach: float = l["range"]
	var w: int = int(reach) * 2 + 3
	var half: int = w / 2
	var seen: PackedByteArray = []            # steps so far + 1 in a box round the lamp
	seen.resize(w * w * w)
	var queue: PackedInt32Array = [((half * w) + half) * w + half]
	seen[queue[0]] = 1
	var at: PackedInt32Array = []
	var val: PackedFloat32Array = []
	var head: int = 0
	var dx: PackedInt32Array = [1, -1, 0, 0, 0, 0]
	var dy: PackedInt32Array = [0, 0, 1, -1, 0, 0]
	var dz: PackedInt32Array = [0, 0, 0, 0, 1, -1]
	while head < queue.size():
		var q: int = queue[head]
		head += 1
		var lx: int = q % w - half
		var ly: int = (q / w) % w - half
		var lz: int = q / (w * w) - half
		var steps: int = seen[q] - 1
		var x: int = c.x + lx
		var y: int = c.y + ly
		var z: int = c.z + lz
		var i: int = _ix(x, y, z)
		var v := Vector3(x + 0.5, y + 0.5, z + 0.5) - p
		# taxicab detour over the straight way tells how far light had to bend
		var dist: float = v.length() + maxf(0.0, steps - absi(lx) - absi(ly) - absi(lz)) * 0.9
		if dist < reach:
			var f: float = 1.0 - dist / reach
			# shades throw the light down: the ceiling stays dim and every lamp makes a pool on the floor
			var down: float = 1.0 - 0.72 * clampf(v.y / maxf(dist, 0.5) + 0.12, 0.0, 1.0)
			at.append(i)
			val.append(f * f * down / (0.8 + dist * dist * 0.24))
		else:
			continue
		if steps > 250:
			continue
		for d: int in 6:
			var ax: int = lx + dx[d]
			var ay: int = ly + dy[d]
			var az: int = lz + dz[d]
			if absi(ax) > half or absi(ay) > half or absi(az) > half:
				continue
			var nx: int = c.x + ax
			var ny: int = c.y + ay
			var nz: int = c.z + az
			if nx < 0 or ny < 0 or nz < 0 or nx >= size.x or ny >= size.y or nz >= size.z:
				continue
			var j: int = _ix(nx, ny, nz)
			if _open[j] == 0:
				continue
			if d < 2 and _shut[i if d == 1 else j] & 1 or d > 3 and _shut[i if d == 5 else j] & 2:
				continue
			var k: int = ((az + half) * w + ay + half) * w + ax + half
			if seen[k] == 0:
				seen[k] = steps + 2
				queue.append(k)
	var col: Color = l["color"]
	var e := Vector3(col.r, col.g, col.b) * float(l["energy"])
	_lock.lock()
	var sum: PackedVector3Array = _sums[1 if l["power"] else 0]
	for k: int in at.size():
		sum[at[k]] += e * val[k]
	_sums[1 if l["power"] else 0] = sum
	_lock.unlock()

## Closed voxels borrow the light of their open neighbours, so filtering at walls does not pull darkness in.
func _texture(sum: PackedVector3Array) -> ImageTexture3D:
	var step: PackedInt32Array = [1, -1, size.x, -size.x, size.x * size.y, -size.x * size.y]
	var n: int = sum.size()
	var bytes := PackedFloat32Array()
	bytes.resize(n * 3)
	for i: int in n:
		var v: Vector3 = sum[i]
		if _open[i] == 0:
			var k: int = 0
			v = Vector3.ZERO
			for s: int in step:
				var j: int = i + s
				if j >= 0 and j < n and _open[j]:
					v += sum[j]
					k += 1
			if k > 1:
				v /= k
		bytes[i * 3] = v.x
		bytes[i * 3 + 1] = v.y
		bytes[i * 3 + 2] = v.z
	var raw: PackedByteArray = bytes.to_byte_array()
	var layers: Array[Image] = []
	var chunk: int = size.x * size.y * 12
	for z: int in size.z:
		var img := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBF, raw.slice(z * chunk, (z + 1) * chunk))
		img.convert(Image.FORMAT_RGBE9995)
		layers.append(img)
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGBE9995, size.x, size.y, size.z, false, layers)
	return tex
