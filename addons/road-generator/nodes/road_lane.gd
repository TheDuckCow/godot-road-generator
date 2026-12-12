@tool
@icon("res://addons/road-generator/resources/road_lane.png")
class_name RoadLane
extends Path3D
## Defines a directional lane of traffic for AI with references to adjacent lanes.
##
## These are generated as children of [RoadPoint]'s automatically if its given
## [member RoadContainer.generate_ai_lanes] is set to true.
##
## @tutorial(Using RoadLanes with custom meshes): https://github.com/TheDuckCow/godot-road-generator/wiki/User-guide:-Custom-road-meshes
## @tutorial(Procedural demo with agents): https://github.com/TheDuckCow/godot-road-generator/tree/main/demo/procedural_generator

# ------------------------------------------------------------------------------
#region Signals/Enums/Const
# ------------------------------------------------------------------------------


signal on_transform

const COLOR_PRIMARY := Color(0.6, 0.3, 0.0)
const COLOR_START := Color(0.1, 0.9, 0.0)
const COLOR_END := Color(0.8, 0.1, 0.1) #Color(0.4, 0.7, 0,7)

enum MoveDir
{
	FORWARD,
	BACKWARD,
}
static func reverse_move_dir(dir: MoveDir) -> MoveDir:
	return 1 - dir

enum SideDir
{
	LEFT,
	RIGHT,
}
static func other_side(side: SideDir) -> SideDir:
	return 1 - side

const DEBUG_OUT := false

# ------------------------------------------------------------------------------
#endregion
#region Export vars
# ------------------------------------------------------------------------------


# -------------------------------------
@export_group("Connections")
# -------------------------------------
## path accesses lane_left/lane_right/lane_next/lane_prior should be used
## for serialization and editing, expect them to be slow

var _side_lanes : Array[RoadLane] = [null, null]
## Reference to the next left-side [RoadLane] if any, for allowed lane transitions.
var lane_left_ptr: RoadLane:
	get: return self.get_side_lane(SideDir.LEFT)
	set(lane): connect_side(lane, SideDir.LEFT)
@export var lane_left: NodePath:
	get: return get_path_to(_side_lanes[SideDir.LEFT]) if is_instance_valid(_side_lanes[SideDir.LEFT]) else ""
	set(lane_path): connect_side_path(lane_path, SideDir.LEFT)
## Reference to the next right-side [RoadLane] if any, for allowed lane transitions.
var lane_right_ptr: RoadLane:
	get: return self.get_side_lane(SideDir.RIGHT)
	set(lane): connect_side(lane, SideDir.RIGHT)
@export var lane_right: NodePath:
	get: return get_path_to(_side_lanes[SideDir.RIGHT]) if is_instance_valid(_side_lanes[SideDir.RIGHT]) else ""
	set(lane_path): connect_side_path(lane_path, SideDir.RIGHT)

var _sequential_lanes: Array[RoadLane] = [null, null]
## The next forward [RoadLane] for agents to follow along.
var lane_next_ptr: RoadLane:
	get: return self.get_sequential_lane(MoveDir.FORWARD)
	set(lane): connect_sequential(lane, MoveDir.FORWARD)
@export var lane_next: NodePath:
	get: return get_path_to(_sequential_lanes[MoveDir.FORWARD]) if is_instance_valid(_sequential_lanes[MoveDir.FORWARD]) else ""
	set(lane_path): connect_sequential_path(lane_path, MoveDir.FORWARD)
## The prior [RoadLane] for agents to follow (if going backwards).
var lane_prior_ptr: RoadLane:
	get: return self.get_sequential_lane(MoveDir.BACKWARD)
	set(lane): connect_sequential(lane, MoveDir.BACKWARD)
@export var lane_prior: NodePath:
	get: return get_path_to(_sequential_lanes[MoveDir.BACKWARD]) if is_instance_valid(_sequential_lanes[MoveDir.BACKWARD]) else ""
	set(lane_path): connect_sequential_path(lane_path, MoveDir.BACKWARD)

## Tags are used help populate the lane_next and lane_prior NodePaths above.[br][br]
##
## Given two segments (seg_A followed by seg_B), a lane_A of seg_A will be auto
## matched to lane_B of seg_B if lane_A's lane_next_tag is the same as lane_B's
## lane_prior_tag (since lane_B follows lane_A in this situation).[br][br]
##
## Any matching name will do, and it will match the first match. Auto-generated
## lanes have a convention of a prefix F or R (for forward or reverse lane,
## relative to the road segment) followed by a 0-indexed integer, based on how
## far from the middle of the road (middle = where the lane direction flips).[br][br]
##
## This way, the inner most lanes are always matched together. A lane F2 being
## removed on the right (forward) will be recognized as needing to have it's
## lane_next_tag set to F1, representing cars merging from this removed lane into
## the next interior lane.[br][br]
##
## e.g. R0, R1,...R#, F0, F1, ... F#.
@export var lane_next_tag:String
## See description above for [member RoadLane.lane_next_tag] which is the equivalent.
@export var lane_prior_tag:String


# -------------------------------------
@export_group("Behavior")
# -------------------------------------

## Visualize this [RoadLane] and its direction during the game runtime.
@export var draw_in_game = false: get = _get_draw_in_game, set = _set_draw_in_game
## Visualize this [RoadLane] and its direction in the editor directly.
@export var draw_in_editor = false: get = _get_draw_in_editor, set = _set_draw_in_editor

## Mesh instanced along the lane to visualize its direction. All lanes share
## the same resource by default; assign another mesh to customize the shape.
@export var lane_pointer_mesh: Mesh = preload("res://addons/road-generator/resources/road_lane_pointer_mesh.res"): set = _set_lane_pointer_mesh

## Auto queue-free any vehicles registered to this lane with the road lane exits.
@export var auto_free_vehicles: bool = true


# -------------------------------------
@export_group("Editor tools")
# -------------------------------------


# TODO: remove when moved to Godot 4.4 and changed to simple button
# the variable is not used - only to provide GUI element
## UI tool to easily flip the order of points of the curve.[br][br]
##
## Property will remain unchecked but will perform the action described. Will be
## replaced with a tool button once this addon targets Godot 4.4 as the minimum.
@export var reverse_direction = false: set = _set_reverse_direction


var road_segment = null ## Will be populatd at runtime if an auto generated lane
var refresh_geom = true
var geom:MultiMesh # For tool usage, drawing lane directions and end points
var geom_node: MultiMeshInstance3D
# Internal field used by agents for intra-segment lane changes
var transition: bool = false

var _vehicles_in_lane = [] # Registration
var _draw_in_game: bool = false
var _draw_in_editor: bool = false
var _draw_override: bool = false
var _display_fins: bool = false


# ------------------------------------------------------------------------------
#endregion
#region Setup and builtin overrides
# ------------------------------------------------------------------------------


func _init():
	if not is_instance_valid(curve):
		curve = Curve3D.new()


func _pop_lane_path_from_meta(path_meta :String, lane_now :RoadLane) -> RoadLane:
	var other_path :NodePath = get_meta(path_meta, NodePath(""))
	var other :RoadLane = self.get_node_or_null(other_path)
	if other_path:
		remove_meta(path_meta)
		if other == null:
			push_warning("road lane is not found for ", path_meta, "=", other_path, ". connection will not be changed")
		elif lane_now && lane_now != other:
			push_warning("road lane is already set to ", lane_now, " while waiting for connection to ",
						other_path, " from ", path_meta, "=", other_path, ". connection will be set")
	return other

func _ready():
	set_notify_transform(true)
	set_notify_local_transform(true)
	connect("curve_changed", Callable(self, "curve_changed"))
	rebuild_geom()

	# deserializing lane connections
	var other :RoadLane
	other = _pop_lane_path_from_meta("lane_left_path", lane_left_ptr)
	if other:
		lane_left_ptr = other
	other = _pop_lane_path_from_meta("lane_right_path", lane_right_ptr)
	if other:
		lane_right_ptr = other
	other = _pop_lane_path_from_meta("lane_next_path", lane_next_ptr)
	if other:
		lane_next_ptr = other
	other = _pop_lane_path_from_meta("lane_prior_path", lane_prior_ptr)
	if other:
		lane_prior_ptr = other


func _exit_tree() -> void:
	if not is_queued_for_deletion():
		return # in case if road lane is being moved somewhere
	for dir in MoveDir.values():
		self.disconnect_sequential(dir)
	for dir in SideDir.values():
		self.disconnect_side(dir)
	if auto_free_vehicles:
		for _vehicle in _vehicles_in_lane:
			if is_instance_valid(_vehicle):
				_vehicle.call_deferred("queue_free")

# ------------------------------------------------------------------------------
#endregion
#region Functions
# ------------------------------------------------------------------------------


#TODO: remove when moved to Godot 4.4 and changed to simple button
func _set_reverse_direction(value: bool) -> void:
	on_reverse_lane()


## Reverse geometry of lane curve
func on_reverse_lane() -> void:
	var reversed_curve = Curve3D.new()
	for i in range(self.curve.point_count - 1, -1, -1):
		var pos = self.curve.get_point_position(i)
		var in_tangent = self.curve.get_point_in(i)
		var out_tangent = self.curve.get_point_out(i)
		reversed_curve.add_point(pos, out_tangent, in_tangent)
	self.curve = reversed_curve
	refresh_geom = true
	rebuild_geom()


func get_lane_start() -> Vector3:
	return to_global(curve.get_point_position(0))


func get_lane_end() -> Vector3:
	return to_global(curve.get_point_position(curve.get_point_count()-1))


func get_sequential_lane(dir : MoveDir) -> RoadLane:
	return self._sequential_lanes[dir]


## function for connecting side lanes by path
## used for serialization
func connect_sequential_path(other_lane_path :NodePath, dir :MoveDir) -> void:
	if other_lane_path and not is_inside_tree():
		# actual linking will happen in _ready
		self.set_meta("lane_next_path" if dir == MoveDir.FORWARD else "lane_prior_path", other_lane_path)
		return
	var other :RoadLane = self.get_node_or_null(other_lane_path)
	connect_sequential(other, dir)


## function for cleanly connecting sequential lanes.
## if other_lane_path doesn't point to the valid RoadLane node, disconnect
func connect_sequential(other :RoadLane, dir :MoveDir) -> void:
	if other == self:
		push_warning("connecting a lane to itself")
	var dir_back := reverse_move_dir(dir)
	if other and self.get_sequential_lane(dir) == other:
		if other.get_sequential_lane(dir_back) != self:
			push_warning(self, " was ", MoveDir.find_key(dir), " connected to ", other, " but it wasn't connected back. reconnecting the two")
		else:
			return #connection is correct already
	self.disconnect_sequential(dir)
	if other == null:
		return
	if DEBUG_OUT:
		print_debug(self, " connecting to ", other, " in direction ", MoveDir.find_key(dir))
	other.disconnect_sequential(dir_back)
	self._sequential_lanes[dir] = other
	other._sequential_lanes[dir_back] = self


## function for cleanly disconnecting lanes
func disconnect_sequential(dir : MoveDir) -> void:
	var other := self.get_sequential_lane(dir)
	self._sequential_lanes[dir] = null # in case if invalid
	if ! other:
		return
	if DEBUG_OUT:
		print_debug(self, " disconnecting from ", MoveDir.find_key(dir), " linked ", other)
	var dir_back := RoadLane.reverse_move_dir(dir)
	if other.get_sequential_lane(dir_back) != self:
		push_warning(self, " is ", MoveDir.find_key(dir), " connected to ", other, " but it isn't connected back" )
	else:
		other._sequential_lanes[dir_back] = null


func get_side_lane(dir : SideDir) -> RoadLane:
	return self._side_lanes[dir]


## function for connecting side lanes by path
## used for serialization
func connect_side_path(other_lane_path :NodePath, dir :SideDir) -> void:
	if other_lane_path and not is_inside_tree():
		# actual linking will happen in _ready
		self.set_meta("lane_left_path" if dir == SideDir.LEFT else "lane_right_path", other_lane_path)
		return
	var other :RoadLane = self.get_node_or_null(other_lane_path)
	connect_side(other, dir)


## function for cleanly connecting side lanes
## if other_lane_path doesn't point to the valid RoadLane node, disconnect
func connect_side(other :RoadLane, dir :SideDir) -> void:
	if other == self:
		push_warning("connecting a lane to itself")
	var dir_back := other_side(dir)
	if other && self.get_side_lane(dir) == other:
		if other.get_side_lane(dir_back) != self:
			push_warning(self, " was ", SideDir.find_key(dir), " connected to ", other, " but it wasn't connected back. reconnecting the two")
		else:
			return #connection is correct already
	self.disconnect_side(dir)
	if other == null:
		return
	if DEBUG_OUT:
		print_debug(self, " connecting to ", other, " in direction ", SideDir.find_key(dir))
	other.disconnect_side(dir_back)
	self._side_lanes[dir] = other
	other._side_lanes[dir_back] = self


## function for cleanly disconnecting side lanes
func disconnect_side(dir :SideDir) -> void:
	var other := self.get_side_lane(dir)
	self._side_lanes[dir] = null # in case if invalid
	if ! other:
		return
	var dir_back := RoadLane.other_side(dir)
	if DEBUG_OUT:
		print_debug(self, " disconnecting from ", SideDir.find_key(dir), " linked ", other)
	if other.get_side_lane(dir_back) != self:
		push_warning(self, " is ", SideDir.find_key(dir), " connected to ", other, " but it isn't connected back" )
	else:
		other._side_lanes[dir_back] = null


## Register a car to be connected to (on, following) this lane.
func register_vehicle(vehicle: Node) -> void:
	_vehicles_in_lane.append(vehicle)


## Optional but good cleanup of references.
func unregister_vehicle(vehicle: Node) -> void:
	_vehicles_in_lane.erase(vehicle)


## Return all vehicles registered to this lane, performing cleanup as needed.
func get_vehicles() -> Array:
	_vehicles_in_lane = _vehicles_in_lane.filter(func(vehicle): return is_instance_valid(vehicle) and not vehicle.is_queued_for_deletion())
	return _vehicles_in_lane


func _instantiate_geom() -> void:
	if Engine.is_editor_hint():
		_display_fins = _draw_in_editor or _draw_override
	else:
		_display_fins = _draw_in_game or _draw_override

	if not _display_fins:
		if geom:
			geom.instance_count = 0
		return
	if refresh_geom == false:
		return
	refresh_geom = false

	# Setup geo node if not already.
	if geom == null:
		geom = MultiMesh.new()
		geom.set_name("geom")
		geom.transform_format = MultiMesh.TRANSFORM_3D
		geom.use_colors = true
		geom.mesh = lane_pointer_mesh
		if not is_instance_valid(geom_node):
			geom_node = MultiMeshInstance3D.new()
			geom_node.multimesh = geom
			add_child(geom_node)
		else:
			geom_node.multimesh = geom

		var mat = StandardMaterial3D.new()
		mat.flags_unshaded = true
		mat.flags_disable_ambient_light = true
		mat.params_depth_draw_mode = StandardMaterial3D.DEPTH_DRAW_DISABLED
		mat.flags_do_not_receive_shadows = true
		mat.flags_no_depth_test = true
		mat.flags_do_not_receive_shadows = true
		mat.params_cull_mode = mat.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		geom_node.material_override = mat

	_draw_shark_fins()


## Place pointer mesh instances along the path, indicating lane direction.
func _draw_shark_fins() -> void:
	var curve_length := curve.get_baked_length()
	var draw_dist := 1 # place a new pointer at this interval in m
	var tri_count: int = floor(curve_length / draw_dist)

	if tri_count == 0 or lane_pointer_mesh == null:
		geom.instance_count = 0
		return
	geom.mesh = lane_pointer_mesh
	# Forward extent of the pointer, to pin the last one against the lane end.
	var pointer_length: float = lane_pointer_mesh.get_aabb().size.z
	geom.instance_count = tri_count
	for i in range (0, tri_count):
		var f: float = i * curve_length / tri_count
		if i == tri_count - 1:
			# Land the end pointer's tip on the lane end, nudging the next
			# lane's start pointer.
			f = maxf(curve_length - pointer_length, 0.0)
		var origin: Vector3 = curve.sample_baked(f)
		# use sample_baked_with_rotation?
		var lookat: Vector3 = (
			curve.sample_baked(f + 0.1) - origin
		).normalized()
		var upvec := curve.sample_baked_up_vector(f, true).normalized()

		var basis := Basis()
		if lookat.length_squared() > 0.5 and absf(lookat.dot(upvec)) < 0.999:
			basis = Basis.looking_at(lookat, upvec)
		geom.set_instance_transform(i, Transform3D(basis, origin))

		if i == 0:
			geom.set_instance_color(i, COLOR_START)
		elif i == tri_count - 1:
			geom.set_instance_color(i, COLOR_END)
		else:
			geom.set_instance_color(i, COLOR_PRIMARY)


func rebuild_geom() -> void:
	if refresh_geom:
		call_deferred("_instantiate_geom")


func curve_changed() -> void:
	refresh_geom = true
	rebuild_geom()


func _set_lane_pointer_mesh(value: Mesh) -> void:
	lane_pointer_mesh = value
	refresh_geom = true
	rebuild_geom()


func _set_draw_in_game(value: bool) -> void:
	refresh_geom = true
	_draw_in_game = value
	rebuild_geom()

func _get_draw_in_game() -> bool:
	return _draw_in_game

func _set_draw_in_editor(value: bool) -> void:
	refresh_geom = true
	_draw_in_editor = value
	rebuild_geom()

func _get_draw_in_editor() -> bool:
	return _draw_in_editor


func show_fins(value: bool) -> void:
	_draw_override = value
	rebuild_geom()


#endregion
# ------------------------------------------------------------------------------
