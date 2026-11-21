@tool
class_name AqueductTierSpec
extends Resource

## Per-tier configuration resource for multi-tier aqueduct rotatable troughs.
## Designed for live inspection and editing inside the Godot Editor Inspector.

enum Shape {
	STRAIGHT = 0, ## Straight channel (N <-> S at rot_steps=0, E <-> W at rot_steps=1)
	ELBOW_L = 1,  ## 90-degree elbow (N <-> E at rot_steps=0; +rot rotates CW top-down)
	TEE_T = 2,    ## T-junction splitter (W <-> E + stem S at rot_steps=0; +rot rotates CW)
}

const DIR_N := Vector3(0.0, 0.0, -1.0)
const DIR_E := Vector3(1.0, 0.0, 0.0)
const DIR_S := Vector3(0.0, 0.0, 1.0)
const DIR_W := Vector3(-1.0, 0.0, 0.0)

@export var height: float = 5.72:
	set(v):
		height = maxf(0.4, v)
		emit_changed()

@export var shape: Shape = Shape.STRAIGHT:
	set(v):
		shape = v
		emit_changed()

@export_range(0, 3, 1) var base_rot_steps: int = 0:
	set(v):
		base_rot_steps = posmod(v, 4)
		emit_changed()

@export var trough_width: float = 1.50:
	set(v):
		trough_width = maxf(0.30, v)
		emit_changed()

@export var arm_length: float = 2.10:
	set(v):
		arm_length = maxf(0.60, v)
		emit_changed()


static func rotate_cardinal(dir: Vector3, steps: int) -> Vector3:
	var s := posmod(steps, 4)
	if s == 0:
		return dir
	return dir.rotated(Vector3.UP, -float(s) * PI * 0.5).snapped(Vector3.ONE)


## Returns normalized cardinal local directions for this tier given total CW rot steps.
func get_arm_dirs(extra_rot_steps: int = 0) -> Array[Vector3]:
	var total := posmod(base_rot_steps + extra_rot_steps, 4)
	var base_dirs: Array[Vector3] = []
	match shape:
		Shape.STRAIGHT:
			base_dirs = [DIR_N, DIR_S]
		Shape.ELBOW_L:
			base_dirs = [DIR_N, DIR_E]
		Shape.TEE_T:
			base_dirs = [DIR_W, DIR_E, DIR_S]
		_:
			base_dirs = [DIR_N, DIR_S]
	var out: Array[Vector3] = []
	for d in base_dirs:
		out.append(rotate_cardinal(d, total))
	return out
