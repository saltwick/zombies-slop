extends Node
## Autoload. Launch options after `--`: `--flag` or `--key=value`. See docs/ARCHITECTURE.md, Commands.

var all: Dictionary = {}

func _init() -> void:
	for raw: String in OS.get_cmdline_user_args():
		var s: String = raw.trim_prefix("--")
		var eq: int = s.find("=")
		if eq < 0:
			all[s] = true
		else:
			all[s.substr(0, eq)] = s.substr(eq + 1)

func has(key: String) -> bool:
	return all.has(key)

func text(key: String, fallback: String = "") -> String:
	return str(all[key]) if all.has(key) and all[key] is String else fallback

func num(key: String, fallback: int = 0) -> int:
	return int(all[key]) if all.has(key) and all[key] is String else fallback

func dev() -> bool:
	return all.has("dev")
