extends RefCounted
## Pure story state: no renderer, input or audio dependencies.
var graph: Dictionary
var id = "start"
var flags: Dictionary = {}
var trust = 0
var seen: Array = []
var history: Array = []
var x = 80.0

func _init():
	graph = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))["nodes"]

func node() -> Dictionary:
	return graph[id]

func apply_effects(data: Dictionary):
	for key in data.get("set", {}):
		flags[key] = data["set"][key]
	trust += int(data.get("trust", 0))

func enter(target: String):
	id = target
	x = 80.0
	var n = node()
	apply_effects(n)
	if n.get("kind") == "condition":
		var yes = trust >= int(n["trust_min"]) if n.has("trust_min") else bool(flags.get(n["flag"], false))
		enter(n["yes"] if yes else n["no"])
		return
	if n.has("text") and not n["text"].is_empty():
		history.append({"speaker":n.get("speaker",""),"text":n["text"]})
		if history.size() > 300: history.pop_front()

func choices() -> Array:
	return node().get("choices", []).filter(func(c): return not c.has("requires") or flags.get(c["requires"], false))

func mark_read():
	if not id in seen: seen.append(id)

func advance():
	if node().has("next"):
		mark_read()
		enter(node()["next"])

func choose(index: int):
	var available = choices()
	if index < 0 or index >= available.size(): return
	var c = available[index]
	history.append({"speaker":"ТОНИ", "text":c["text"]})
	mark_read()
	apply_effects(c)
	enter(c["to"])

func snapshot() -> Dictionary:
	return {"version":1,"id":id,"flags":flags.duplicate(true),"trust":trust,"seen":seen.duplicate(),"history":history.duplicate(true),"x":x}

func restore(data) -> bool:
	if not data is Dictionary or data.get("version") != 1: return false
	if not data.get("id") is String or not data.get("chapter","") is String or not data.get("notices_seen",[]) is Array:return false
	if graph.get(data.id,{}).get("kind")=="condition":return false
	if not data.get("id", "") in graph and data.get("id")!="intro2": return false
	if not data.get("flags") is Dictionary or not data.get("seen") is Array or not data.get("history") is Array: return false
	if not (data.get("trust") is float or data.get("trust") is int): return false
	if not (data.get("x") is float or data.get("x") is int): return false
	for item in data["history"]:
		if not item is Dictionary or not item.get("text") is String or not item.get("speaker") is String: return false
	id = "start" if data["id"]=="intro2" else data["id"]
	flags = data["flags"].duplicate(true)
	trust = int(data["trust"])
	seen = data["seen"].duplicate()
	history = data["history"].duplicate(true)
	x = clampf(float(data["x"]), 0, float(node().get("length",10710)))
	return true
