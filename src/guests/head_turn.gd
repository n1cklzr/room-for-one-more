class_name HeadTurn
extends SkeletonModifier3D
## Turns neck and head towards something, on top of whatever movement plays.

## Null lets the movement decide.
var target: Node3D
const LIMIT: float = deg_to_rad(55.0)
const PITCH_LIMIT: float = deg_to_rad(18.0)
## Seconds the head takes to follow.
const LAG: float = 0.45

var _turn: Vector2 = Vector2.ZERO


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var head: int = skeleton.find_bone("Bip01 Head")
	var neck: int = skeleton.find_bone("Bip01 Neck")
	if head < 0 or neck < 0:
		return
	var body: Node3D = owner_person()
	var wish := Vector2.ZERO
	if target != null and body != null:
		var from: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(head).origin + Vector3.UP * 0.08
		var way: Vector3 = body.global_basis.orthonormalized().inverse() * (target.global_position - from)
		wish.x = atan2(way.x, way.z)
		wish.y = clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -PITCH_LIMIT, PITCH_LIMIT)
		# nobody turns their head backwards: past the limit they stop trying
		wish = Vector2.ZERO if absf(wish.x) > LIMIT * 1.7 else Vector2(clampf(wish.x, -LIMIT, LIMIT), wish.y)
	_turn = _turn.lerp(wish, 1.0 - exp(-delta / LAG))
	if body == null or _turn.length() < 0.002:
		return
	# the eyes do the last part of the way, so the head only goes 70 percent
	var up: Vector3 = (skeleton.global_basis.orthonormalized().inverse() * body.global_basis.orthonormalized() * Vector3.UP).normalized()
	var side: Vector3 = (skeleton.global_basis.orthonormalized().inverse() * body.global_basis.orthonormalized() * Vector3.RIGHT).normalized()
	for part: Array in [[neck, 0.28], [head, 0.42]]:
		var bone: int = part[0]
		var share: float = part[1]
		var pose: Transform3D = skeleton.get_bone_global_pose(bone)
		pose.basis = Basis(up, _turn.x * share) * Basis(side, _turn.y * share) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)


func owner_person() -> Node3D:
	var node: Node = get_parent()
	while node != null and not node is Person:
		node = node.get_parent()
	return node as Node3D
