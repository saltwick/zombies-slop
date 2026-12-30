class_name MapBodies
extends MapCells
## Where a standing body fits, what it stands on, how it slides along walls. Use it through MapGrid.

## Would a standing cylinder touch something it cannot step on?
func blocked(pos: Vector3, radius: float, height: float = 1.8, step: float = 0.6) -> bool:
	var x: float = pos.x
	var z: float = pos.z
	var top: float = pos.y + step
	var head: float = pos.y + height - 0.05
	var rr: float = radius * radius
	var cx1: int = floori((x + radius) * 0.5)
	for cz: int in range(floori((z - radius) * 0.5), floori((z + radius) * 0.5) + 1):
		for cx: int in range(floori((x - radius) * 0.5), cx1 + 1):
			var inside: bool = cx >= 0 and cz >= 0 and cx < width and cz < depth
			var i: int = cz * width + cx
			var m: int = cell_mode[i] if inside else SOLID
			if m == FLAT and cell_h[i] <= top and cell_lid[i] >= head:
				continue
			var x0: float = cx * CELL
			var z0: float = cz * CELL
			var nx: float = clampf(x, x0, x0 + CELL)
			var nz: float = clampf(z, z0, z0 + CELL)
			if (nx - x) * (nx - x) + (nz - z) * (nz - z) >= rr:
				continue
			if m == RAMP:
				if cell_h[i] + cell_rise[i] * _along(cell_dir[i], nx * 0.5 - cx, nz * 0.5 - cz) > top or cell_lid[i] < head:
					return true
			elif m != MULTI:
				return true
			else:
				var s: int = _span_under(i, nx, nz, top)
				if span_shut[s] or node_floor(s, nx, nz) > top or (span_ceil[s] < head and cell_lid[i] < INF):
					return true
				for k: int in range(cell_prim[i], cell_prim[i + 1]):
					var p: int = prim_ix[k]
					if prim_on[p] and prim_flags[p] & PF_BODY and prim_f[p * 8 + 7] > top and prim_f[p * 8 + 6] < head and _prim_gap2(p, x, z) < rr:
						return true
	return false

## Squared flat distance from a point to a prim, 0 inside.
func _prim_gap2(p: int, x: float, z: float) -> float:
	var o: int = p * 8
	var t: int = prim_type[p]
	if t == P_BOX:
		var dx: float = maxf(maxf(prim_f[o] - x, x - prim_f[o + 2]), 0.0)
		var dz: float = maxf(maxf(prim_f[o + 1] - z, z - prim_f[o + 3]), 0.0)
		return dx * dx + dz * dz
	var px: float = x - prim_f[o]
	var pz: float = z - prim_f[o + 1]
	if t == P_CYL:
		var d: float = maxf(sqrt(px * px + pz * pz) - prim_f[o + 2], 0.0)
		return d * d
	var c: float = prim_f[o + 4]
	var s: float = prim_f[o + 5]
	var ax: float = maxf(absf(px * c - pz * s) - prim_f[o + 2], 0.0)
	var az: float = maxf(absf(px * s + pz * c) - prim_f[o + 3], 0.0)
	return ax * ax + az * az

## Highest floor under a circle that the feet may stand on, -INF when none.
func ground_at(pos: Vector3, radius: float, step: float = 0.6) -> float:
	var top: float = pos.y + step
	var r: float = radius * 0.7
	var g: float = -INF
	var multi: bool = false
	for k: int in 5:
		var x: float = pos.x + (r if k == 1 else (-r if k == 2 else 0.0))
		var z: float = pos.z + (r if k == 3 else (-r if k == 4 else 0.0))
		var cx: int = floori(x * 0.5)
		var cz: int = floori(z * 0.5)
		if cx < 0 or cz < 0 or cx >= width or cz >= depth:
			if k == 0 and top >= 0.0:
				g = 0.0
			continue
		var i: int = cz * width + cx
		var m: int = cell_mode[i]
		var h: float
		if m == FLAT:
			h = cell_h[i]
		elif m == MULTI:
			multi = true
			var s: int = _span_under(i, x, z, top)
			if span_shut[s] and k > 0:
				continue
			h = node_floor(s, x, z)
		elif m == SOLID and k > 0:
			continue
		else:
			h = cell_h[i] + (cell_rise[i] * _along(cell_dir[i], x * 0.5 - cx, z * 0.5 - cz) if cell_dir[i] else 0.0)
		if h <= top and h > g:
			g = h
	if multi:
		g = maxf(g, _prims_under(pos.x, pos.z, r, top))
	return g

func _prims_under(x: float, z: float, r: float, top: float) -> float:
	var g: float = -INF
	for cz: int in range(maxi(floori((z - r) * 0.5), 0), mini(floori((z + r) * 0.5), depth - 1) + 1):
		for cx: int in range(maxi(floori((x - r) * 0.5), 0), mini(floori((x + r) * 0.5), width - 1) + 1):
			var i: int = cz * width + cx
			for k: int in range(cell_prim[i], cell_prim[i + 1]):
				var p: int = prim_ix[k]
				var h: float = prim_f[p * 8 + 7]
				if h <= top and h > g and prim_on[p] and prim_flags[p] & PF_BODY and _prim_gap2(p, x, z) <= r * r:
					g = h
	return g

## Slides a circle out of walls, thin edges and ledges that are too high. Vector3.INF when the centre is inside
## a solid cell: go back to your last good position then. `ledges` false ignores ledges (a climbing zombie).
func push_out(pos: Vector3, radius: float, height: float = 1.8, step: float = 0.6, ledges: bool = true) -> Vector3:
	var x: float = pos.x
	var z: float = pos.z
	var top: float = pos.y + step
	var head: float = pos.y + height - 0.05
	var cx1: int = floori((x + radius) * 0.5)
	for cz: int in range(floori((pos.z - radius) * 0.5), floori((pos.z + radius) * 0.5) + 1):
		for cx: int in range(floori((pos.x - radius) * 0.5), cx1 + 1):
			var inside: bool = cx >= 0 and cz >= 0 and cx < width and cz < depth
			var i: int = cz * width + cx
			var m: int = cell_mode[i] if inside else SOLID
			if m == FLAT and cell_h[i] <= top and cell_lid[i] >= head:
				continue
			var x0: float = cx * CELL
			var z0: float = cz * CELL
			var nx: float = clampf(x, x0, x0 + CELL)
			var nz: float = clampf(z, z0, z0 + CELL)
			var solid: bool = m == SOLID
			var stop: bool = solid
			if not solid:
				var s: int = _span_under(i, nx, nz, top) if m == MULTI else cell_first[i]
				solid = span_shut[s] != 0
				stop = solid or (ledges and (node_floor(s, nx, nz) > top or (span_ceil[s] < head and cell_lid[i] < INF)))
			if stop:
				var dx: float = x - nx
				var dz: float = z - nz
				var d: float = sqrt(dx * dx + dz * dz)
				if d < 0.00001:
					if solid:
						return Vector3.INF
				elif d < radius:
					x = nx + dx / d * (radius + 0.001)
					z = nz + dz / d * (radius + 0.001)
			if m == MULTI:
				for k: int in range(cell_prim[i], cell_prim[i + 1]):
					var p: int = prim_ix[k]
					if prim_on[p] and prim_flags[p] & PF_BODY and prim_f[p * 8 + 7] > top and prim_f[p * 8 + 6] < head and _prim_gap2(p, x, z) < radius * radius:
						var v: Vector2 = _prim_push(p, x, z, radius + 0.001)
						x = v.x
						z = v.y
	return Vector3(x, pos.y, z)

func _prim_push(p: int, x: float, z: float, r: float) -> Vector2:
	var o: int = p * 8
	var t: int = prim_type[p]
	if t == P_CYL:
		var v := Vector2(x - prim_f[o], z - prim_f[o + 1])
		var l: float = v.length()
		v = v / l if l > 0.00001 else Vector2.RIGHT
		return Vector2(prim_f[o], prim_f[o + 1]) + v * (prim_f[o + 2] + r)
	var c: float = 1.0
	var s: float = 0.0
	var mx: float = prim_f[o]
	var mz: float = prim_f[o + 1]
	var hx: float = prim_f[o + 2]
	var hz: float = prim_f[o + 3]
	if t == P_OBB:
		c = prim_f[o + 4]
		s = prim_f[o + 5]
	else:
		hx = (hx - mx) * 0.5
		hz = (hz - mz) * 0.5
		mx += hx
		mz += hz
	var lx: float = (x - mx) * c - (z - mz) * s
	var lz: float = (x - mx) * s + (z - mz) * c
	var qx: float = clampf(lx, -hx, hx)
	var qz: float = clampf(lz, -hz, hz)
	var gx: float = lx - qx
	var gz: float = lz - qz
	var d: float = sqrt(gx * gx + gz * gz)
	if d > 0.00001:
		lx = qx + gx / d * r
		lz = qz + gz / d * r
	elif hx - absf(lx) < hz - absf(lz):     # centre inside: leave through the nearest side
		lx = (hx + r) * (1.0 if lx >= 0.0 else -1.0)
	else:
		lz = (hz + r) * (1.0 if lz >= 0.0 else -1.0)
	return Vector2(mx + lx * c + lz * s, mz - lx * s + lz * c)

## Moves a body and slides it along whatever is in the way, rounding corners. y is not changed.
func slide(pos: Vector3, motion: Vector3, radius: float, height: float = 1.8, step: float = 0.6) -> Vector3:
	var n: int = maxi(1, ceili(Vector2(motion.x, motion.z).length() / minf(0.15, radius * 0.5)))
	var part := Vector3(motion.x / n, 0.0, motion.z / n)
	for i: int in n:
		var want: Vector3 = pos + part
		if blocked(want, radius, height, step):
			want = push_out(want, radius, height, step)
			if want.is_finite() and blocked(want, radius - 0.002, height, step):
				want = push_out(want, radius, height, step)
			if not want.is_finite() or blocked(want, radius - 0.002, height, step):
				return pos
		pos = want
	return pos

## Nearest place a body fits (also a little higher), the same position when nothing within 4 m works.
func free_spot(pos: Vector3, radius: float) -> Vector3:
	for ring: int in 27:
		var r: float = 0.0 if ring == 0 else 0.1 + (ring - 1) * 0.15
		for k: int in (1 if ring == 0 else 20):
			var a: float = k * TAU / 20.0
			for up: float in [0.0, 0.5, 1.0]:
				var p := Vector3(pos.x + cos(a) * r, pos.y + up, pos.z + sin(a) * r)
				if not blocked(p, radius):
					var g: float = ground_at(p, radius)
					p.y = maxf(g, p.y if up > 0.0 and g == -INF else pos.y)
					return p
	return pos
