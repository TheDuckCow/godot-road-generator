extends Node3D

enum DriveState {
	PARK,
	AUTO,
	PLAYER
}

@export var drive_state: DriveState = DriveState.AUTO

# Target speed in meters per second
@export var acceleration := 1 # in meters per sec squared
@export var target_speed := 30  # in meters per sec
@export var visualize_lane := false
@export var seek_ahead := 5.0 # How many meters in front of agent to seek position
@export var auto_register: bool = true

@onready var agent:RoadLaneAgent = get_node("%road_lane_agent")

# how big car difference triggers lane change
var lane_change_tolerance = 3
var rotate_to_distance := 0.05

var velocity_on_lane := 0.0

const transition_time_close := 0.05 # how close to end of a transition lane actor has to switch lane

const DEBUG_OUT: bool = false

func _ready() -> void:
	agent.visualize_lane = visualize_lane
	agent.auto_register = auto_register
	if DEBUG_OUT:
		print("Agent state: %s par, %s lane, %s manager" % [
			agent.actor, agent.current_lane, agent.road_manager
		])

	if not visible:
		set_process(false)
		set_physics_process(false)

## actions to do when actor is being stored for reuse later
## set the actor state (e.g. speed) that is going to be used initially when it starts again
func cleanup_for_reuse() -> void:
	agent.unassign_lane()
	velocity_on_lane = 0


## Generic function to calc speed
func get_signed_speed() -> float:
	return -velocity_on_lane

func _get_move_dir() -> RoadLane.MoveDir:
	assert(get_signed_speed())
	return RoadLane.MoveDir.BACKWARD if get_signed_speed() < 0 else RoadLane.MoveDir.FORWARD


func get_input() -> Vector3:
	match drive_state:
		DriveState.AUTO:
			return _get_auto_input()
		DriveState.PLAYER:
			return _get_player_input()
		_:
			return Vector3.ZERO


func _get_auto_input() -> Vector3:
	if ! is_instance_valid(agent.current_lane):
		return Vector3.ZERO

	var lane_move:int = 0
	var speed = get_signed_speed()
	if speed && agent.current_lane.transition && agent.close_to_lane_end(abs(speed * transition_time_close), _get_move_dir()):
		# transition line ended, try to automatically switch to the lane that has lane ahead linked
		lane_move = agent.find_continued_lane(RoadLane.SideDir.LEFT, _get_move_dir())
	elif is_instance_valid(agent.current_lane):
		var cur_cars:int = len(agent.current_lane.get_vehicles())
		if (cur_cars > 1):
			for dir in RoadLane.SideDir.values():
				var other := agent.current_lane.get_side_lane(dir)
				if ! other:
					continue
				var other_cars = len(other.get_vehicles())
				if (cur_cars - other_cars > lane_change_tolerance):
					lane_move += 1 if dir == RoadLane.SideDir.RIGHT else -1
					break
	return Vector3(lane_move, 0, -1) # neg z is "forward"


func _get_player_input() -> Vector3:
	if ! is_instance_valid(agent.current_lane):
		return Vector3.ZERO

	var dir:float = 0
	var lane_move:int = 0
	if Input.is_action_pressed("ui_up"):
		dir += 1
	if Input.is_action_pressed("ui_down"):
		dir -= 1

	var speed = get_signed_speed()
	if speed && agent.current_lane.transition && agent.close_to_lane_end(abs(speed* transition_time_close), _get_move_dir()):
		# transition line ends soon, try to automatically switch to the lane that has lane ahead linked
		lane_move = agent.find_continued_lane(RoadLane.SideDir.LEFT, _get_move_dir())
	else:
		if Input.is_action_just_pressed("ui_left"):
			lane_move -= 1
		if Input.is_action_just_pressed("ui_right"):
			lane_move += 1
	return Vector3(lane_move, 0, -dir) # neg z is "forward"


func _physics_process(delta: float) -> void:
	var target_dir:Vector3 = get_input()
	self.velocity_on_lane = lerp(self.velocity_on_lane , target_dir.z * target_speed, delta * acceleration)

	agent.change_lane(int(target_dir.x))

	if not is_instance_valid(agent.current_lane):
		var res = agent.assign_nearest_lane()
		if not res == OK:
			print("Failed to find new lane")
			queue_free()
			return

	# Find the next position to jump to; note that the car's forward is the
	# negative Z direction (conventional with Vector3.FORWARD), and thus
	# we flip the direction along the Z axis so that positive move direction
	# matches a positive move_along_lane call, while negative would be
	# going in reverse in the lane's intended direction.
	var move_dist:float = get_signed_speed() * delta

	var next_pos: Vector3 = agent.move_along_lane(move_dist)
	global_transform.origin = next_pos

	# Get another point a little further in front for orientation seeking,
	# without actually moving the vehicle (ie don't update the assign lane
	# if this margin puts us into the next lane in front)
	var orientation:Vector3 = agent.test_move_along_lane(self.rotate_to_distance)

	if ! global_transform.origin.is_equal_approx(orientation):
		look_at(orientation, Vector3.UP)
