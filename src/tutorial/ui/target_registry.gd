class_name TutorialTargetRegistry
extends RefCounted
## Resolves stable tutorial target ids (design/ui/tutorial-ux-spec.md section 13 A and B) to HUD controls.
##
## The HUD is not edited for the tutorial: the owner registers controls by id (register) and/or sets one
## resolver Callable (id: StringName) -> Control, which is where a future `Hud.get_ui_target` plugs in.
## Every query is null-safe: an unknown, freed or not-yet-built target is simply "not visible".

var _nodes: Dictionary = {}  ## StringName -> Control
var _resolver: Callable = Callable()
var _reveal: Dictionary = {}  ## StringName -> Array[StringName], ids to open first


## Registers `node` under `id` (replaces an earlier one).
func register(id: StringName, node: Control) -> void:
	_nodes[id] = node


## Removes a registration.
func unregister(id: StringName) -> void:
	_nodes.erase(id)


## Sets the fallback resolver, a Callable taking a StringName id and returning a Control or null.
func set_resolver(resolver: Callable) -> void:
	_resolver = resolver


## Declares the ids to open before `id` becomes visible (dock handle, tab), outermost opener first.
func set_reveal_path(id: StringName, path: Array[StringName]) -> void:
	_reveal[id] = path


## The control for `id`, or null when unknown, freed or unresolved.
func get_target(id: StringName) -> Control:
	if _nodes.has(id):
		var n: Variant = _nodes[id]
		if is_instance_valid(n):
			return n as Control
		_nodes.erase(id)
	if _resolver.is_valid():
		var r: Variant = _resolver.call(id)
		if is_instance_valid(r) and r is Control:
			return r as Control
	return null


## Global rect of the target; an empty Rect2 when there is none.
func get_target_rect(id: StringName) -> Rect2:
	var c: Control = get_target(id)
	return c.get_global_rect() if c != null else Rect2()


## True when the target exists, is shown in the tree and has a non-empty rect.
func is_target_visible(id: StringName) -> bool:
	var c: Control = get_target(id)
	return c != null and c.is_visible_in_tree() and c.size.x > 0.0 and c.size.y > 0.0


## Ids to open first for `id` ([] when none declared).
func get_reveal_path(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for p: Variant in _reveal.get(id, []):
		out.append(StringName(p))
	return out


## The id to highlight now: `id` when visible, else the first visible opener on its reveal path,
## else the empty StringName.
func resolve_visible(id: StringName) -> StringName:
	if id == &"":
		return &""
	if is_target_visible(id):
		return id
	for opener: StringName in get_reveal_path(id):
		if is_target_visible(opener):
			return opener
	return &""
