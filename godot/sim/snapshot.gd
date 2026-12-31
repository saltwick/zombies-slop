class_name Snapshot
extends RefCounted
## The 20 Hz message `s`: {t:'s', ts, z: PackedByteArray, p: rows}. The client decodes with the same file.
## Zombie row, little endian: u16 id, u8 type, i16 x cm, i16 y cm, i16 z cm, u8 yaw, u8 state, u8 hp %, u16 status bits, u8 act, u8 look seed, u8 scale, u8 cold.
## Player row: [id, pos: Vector3, yaw, pitch, flags, weapon index, look bits (1 = been in the machine), tier index].

const ROW := 18
const VIOLET := 1 << 15         # burning from the flamethrower
const TAU_BYTE := 256.0 / TAU
const SCALE_ONE := 100.0        # scale byte: 100 = normal size, 255 = 2.55 times

static func build(sim: Sim) -> Dictionary:
	return {"t": "s", "ts": sim.now, "z": encode(sim.bodies()), "p": player_rows(sim)}

static func encode(list: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(list.size() * ROW)
	var o: int = 0
	for z: Zom in list:
		b.encode_u16(o, z.id)
		b[o + 2] = z.type_ix
		b.encode_s16(o + 3, clampi(roundi(z.pos.x * 100.0), -32768, 32767))
		b.encode_s16(o + 5, clampi(roundi(z.pos.y * 100.0), -32768, 32767))
		b.encode_s16(o + 7, clampi(roundi(z.pos.z * 100.0), -32768, 32767))
		b[o + 9] = roundi(z.yaw * TAU_BYTE) & 255
		b[o + 10] = z.state
		b[o + 11] = clampi(roundi(z.hp / z.max_hp * 100.0), 1, 100)
		b.encode_u16(o + 12, z.status_bits & 65535)
		b[o + 14] = z.act & 255
		b[o + 15] = z.seed & 255
		b[o + 16] = clampi(roundi(z.scale * SCALE_ONE), 1, 255)
		b[o + 17] = roundi(z.cold * 255.0)
		o += ROW
	return b

## Every zombie as a row [id, type index, pos, yaw, state, hp 0..100, status bits, act, seed, scale]. Comfortable, not for the hot path:
## the crowd reads the bytes directly with the offsets above.
static func decode(b: PackedByteArray) -> Array:
	var out: Array = []
	for i: int in count(b):
		out.append(decode_row(b, i))
	return out

static func count(b: PackedByteArray) -> int:
	return b.size() / ROW

static func decode_row(b: PackedByteArray, i: int) -> Array:
	var o: int = i * ROW
	return [b.decode_u16(o), b[o + 2], pos_of(b, i), b[o + 9] / TAU_BYTE, b[o + 10], b[o + 11], b.decode_u16(o + 12), b[o + 14], b[o + 15], b[o + 16] / SCALE_ONE]

static func pos_of(b: PackedByteArray, i: int) -> Vector3:
	var o: int = i * ROW
	return Vector3(b.decode_s16(o + 3), b.decode_s16(o + 5), b.decode_s16(o + 7)) * 0.01

static func player_rows(sim: Sim) -> Array:
	var out: Array = []
	for p: SimPlayer in sim.active():
		var w: Dictionary = p.weapon()
		out.append([p.id, p.pos, snappedf(p.yaw, 0.001), snappedf(p.pitch, 0.001), flags_of(p), E.weapon_index(w.get("id", "pistol")), 1 if w.get("pap", false) else 0, int(w.get("tier", 0))])
	return out

static func flags_of(p: SimPlayer) -> int:
	return p.flags | (int(E.F["DOWN"]) if p.down else 0) | (int(E.F["DEAD"]) if p.dead else 0)
