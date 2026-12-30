class_name CameraRig
extends RefCounted
## Everything that makes the camera feel alive: bob, landing dip, roll, shake, recoil, step smoothing, field of view.
## Only looks. It never changes where the body is or where shots go (that is Player.yaw / pitch plus kick).

var cam: Camera3D
var trauma: float = 0.0               # 0..1, shake grows with its square
var kick_pitch: float = 0.0
var kick_yaw: float = 0.0
var roll: float = 0.0
var eye: float = 1.65
var dip: float = 0.0
var bob: float = 0.0
var bob_amp: float = 0.0
var bank: float = 0.0                 # extra roll wished by a ride
var shift := Vector3.ZERO             # the eye is not straight above the feet: on the wall of a water slide
var fov_add: float = 0.0              # extra degrees wished by a ride or spell
var fov: float = 80.0
var slip := Vector3.ZERO              # the picture is still this far from the eye: a Blip glides over a few frames instead of cutting
var time: float = 0.0

var _dip_v: float = 0.0
var _c: Dictionary

func _init(camera: Camera3D) -> void:
	cam = camera
	_c = Data.t("movement")["camera"]
	fov = base_fov()

## Vertical degrees. The setting counts horizontally on a 16:9 screen, as players know it from other shooters.
static func base_fov() -> float:
	var wide: float = float(Settings.value("fov"))
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(wide) * 0.5) * 9.0 / 16.0))

func shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount * float(Settings.value("shake")))

func kick(amount: float, sideways: float = INF) -> void:
	kick_pitch = minf(0.22, kick_pitch + amount * 0.022)
	kick_yaw += (sideways if sideways != INF else randf() - 0.5) * amount * 0.009

func land(speed: float) -> void:
	_dip_v -= minf(speed * 0.16, 1.8)

func jolt() -> void:
	roll += (-1.0 if randf() < 0.5 else 1.0) * 0.05

## o: speed, walk, ads, strafe, down, sliding, on_ground
func relax(dt: float, speed: float, amount: float, ads: float) -> void:
	time += dt
	bob_amp += (amount * (0.25 if ads > 0.5 else 1.0) - bob_amp) * minf(1.0, dt * 10.0)
	bob = fmod(bob + speed * dt * float(_c["bob_rate"]), TAU * 8.0)
	var n: int = maxi(1, ceili(dt / 0.008)) # the spring is stiff: small steps keep it the same at any frame rate
	for i: int in n:
		_dip_v += (-dip * 170.0 - _dip_v * 17.0) * dt / n
		dip += _dip_v * dt / n
	trauma = maxf(0.0, trauma - dt * 1.7)
	slip = slip * exp(-dt * 34.0) if slip.length_squared() > 0.0001 else Vector3.ZERO
	kick_pitch *= exp(-dt * 11.0)
	kick_yaw *= exp(-dt * 11.0)

func ease_eye(dt: float, to: float, rate: float) -> void:
	eye += (to - eye) * (1.0 - exp(-dt * rate))

func ease_roll(dt: float, to: float) -> void:
	roll += (to + bank - roll) * (1.0 - exp(-dt * 8.0))

func _noise(k: float) -> float:
	return sin(time * (37.0 + k * 11.0) + k * 5.0) * sin(time * (23.0 + k * 7.0) + k)

func place_first(pos: Vector3, yaw: float, pitch: float, step_off: float) -> void:
	var q: float = trauma * trauma
	var side: float = cos(bob) * float(_c["bob_side"]) * bob_amp
	cam.position = Vector3(
		pos.x + cos(yaw) * side + _noise(1.0) * q * 0.1,
		pos.y + eye + step_off + dip * 0.5 + sin(bob * 2.0) * float(_c["bob_up"]) * bob_amp + _noise(2.0) * q * 0.1,
		pos.z - sin(yaw) * side) + slip + shift
	cam.rotation = Vector3(clampf(pitch + kick_pitch + _noise(3.0) * q * 0.06, -1.56, 1.56), yaw + kick_yaw + _noise(4.0) * q * 0.06, roll + _noise(5.0) * q * 0.08)

func place_seated(pos: Vector3, yaw: float, pitch: float) -> void:
	kick_pitch = 0.0
	kick_yaw = 0.0
	var q: float = trauma * trauma * 0.05
	cam.position = pos + Vector3(0.0, eye + sin(time * 1.4) * 0.006, 0.0)
	cam.rotation = Vector3(pitch + sin(time * 41.0) * q, yaw + sin(time * 37.0) * q, roll)

## Round a point, pulled in by walls. For dancing, spectating and the menu.
func place_orbit(grid: MapGrid, at: Vector3, yaw: float, pitch: float, dist: float) -> void:
	cam.rotation = Vector3(pitch, yaw, 0.0)
	var back := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch))
	var d: float = maxf(0.4, grid.ray(at, back, dist) - 0.25) if grid else dist
	cam.position = at + back * d

func ease_fov(dt: float, target: float) -> void:
	fov += (target - fov) * (1.0 - exp(-dt * 12.0))
	cam.fov = clampf(fov, 5.0, 150.0)
