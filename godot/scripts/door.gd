class_name Door
extends StaticBody3D
## The steel door of a locked room. It stays shut for the whole raid unless you bring the key.

var place := {}
var open := false
var _leaf: Node3D
var _shape := CollisionShape3D.new()

func _init(of: Dictionary) -> void:
	place = of
	position = of.at
	rotation.y = of.turn
	collision_layer = 1
	collision_mask = 0
	set_meta("kind", "metal")
	_leaf = Models._part("steel_door", func(b: Blocks) -> void:
		b.box(Vector3(0.64, 1.07, 0), Vector3(1.28, 2.14, 0.09), Color(0.3, 0.34, 0.31))
		for y: float in [0.35, 1.1, 1.8]:
			b.box(Vector3(0.64, y, 0.055), Vector3(1.2, 0.08, 0.03), Color(0.22, 0.25, 0.23))
		b.box(Vector3(1.12, 1.05, 0.08), Vector3(0.12, 0.22, 0.05), Color(0.55, 0.45, 0.2)), 0.8)
	_leaf.position.x = -0.64
	add_child(_leaf)
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, 2.15, 0.16)
	_shape.shape = box
	_shape.position.y = 1.07
	add_child(_shape)

func key() -> String:
	return "key_" + place.id

func swing() -> void:
	open = true
	_shape.set_deferred("disabled", true)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_leaf, "rotation:y", -1.9, 1.1)
