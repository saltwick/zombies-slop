class_name SimModule
extends RefCounted
## One feature of the game. Override what you need. Registered in sim/modules.gd. Never touch nodes or the scene tree here.

var sim: Sim

func dispose() -> void: pass                                 # break references between helpers before dropping the room
func setup() -> void: pass                                   # once, after sim exists
func reset(_phase: String) -> void: pass                     # new game or back to the lobby
func tick(_dt: float) -> void: pass                          # 20 Hz while playing
func idle(_dt: float) -> void: pass                          # nobody is online, the clock stands still
func on_start() -> void: pass                                # a game just began: everybody is reset, first round in a moment
func before_message(_p: SimPlayer, _m: Dictionary) -> bool: return false   # sees every game message first; true = swallow it (sitting in a chair)
func on_join(_p: SimPlayer, _back: bool) -> void: pass       # back = a known player reconnected
func on_leave(_p: SimPlayer) -> void: pass
func on_teleport(_p: SimPlayer, _to: Vector3) -> void: pass
func respawn_at(_p: SimPlayer, _i: int) -> Dictionary: return {}   # {pos, yaw} when this module owns where people come back to life
func on_message(_p: SimPlayer, _m: Dictionary) -> bool: return false   # true = handled
func on_use(_p: SimPlayer, _item: Dictionary) -> bool: return false    # pressed F on an interactable; price already checked by prompt()
func prompt(_p: SimPlayer, _item: Dictionary) -> Dictionary: return {} # {text key, vars, cost, ok} for kinds this module owns; the client calls the same rule through core/rules.gd
func on_hit(_h: Hit) -> void: pass                           # before hp changes; may change h.amount
func on_lethal(_h: Hit) -> bool: return false                # it is about to die; true = no it is not (the module set its hp)
func on_hurt(_h: Hit, _dealt: float) -> void: pass           # it survived
func on_kill(_z: Zom, _p: SimPlayer, _h: Hit) -> void: pass
func on_player_damage(_p: SimPlayer, amount: float, _from: Vector3, _tags: PackedStringArray) -> float: return amount
func can_target(_p: SimPlayer, _z: Zom) -> bool: return true # false = this zombie does not see this player
func on_spawn(_z: Zom) -> void: pass
func on_event(_k: String, _data: Dictionary) -> void: pass   # every sim.ev, for modules that react to things they do not know
func on_down(_p: SimPlayer) -> void: pass
func on_revive(_p: SimPlayer, _by: SimPlayer) -> void: pass
func on_player_death(_p: SimPlayer) -> void: pass
func on_round_start(_n: int) -> void: pass
func pending() -> int: return 0                               # zombies of this module still to come: the round does not end before
func on_round_end(_n: int) -> void: pass
func world_state(_g: Dictionary) -> void: pass               # add keys to the `g` message
func player_row(_p: SimPlayer, _row: Dictionary) -> void: pass
func join_events(_p: SimPlayer) -> Array: return []          # events a late joiner needs
func effect_sources(_p: SimPlayer) -> Array[String]: return []   # effect source ids this module gives the player
func dev(_p: SimPlayer, _m: Dictionary) -> bool: return false
