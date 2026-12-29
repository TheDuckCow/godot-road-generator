extends "res://addons/gut/test.gd"

const RoadSegment = preload("res://addons/road-generator/nodes/road_segment.gd")
const RoadUtils = preload("res://test/unit/road_utils.gd")

var road_util: RoadUtils

const FWD := RoadLane.MoveDir.FORWARD
const BWD := RoadLane.MoveDir.BACKWARD
const LFT := RoadLane.SideDir.LEFT
const RHT := RoadLane.SideDir.RIGHT


func before_each():
	road_util = RoadUtils.new(self)
	
func _create_lanes(n: int, parent :Node = null) -> Array[RoadLane]:
	var lanes: Array[RoadLane] = []
	if !parent:
		parent = self
	for i in n:
		var lane :RoadLane = RoadLane.new()
		parent.add_child(lane)
		autoqfree(lane)
		lane.owner = parent #for serialization
		lane.name = "LANE%d" % i
		lanes.append(lane)
	return lanes

func _clear_connections(lane: RoadLane) -> void:
	lane._side_lanes = [null, null]
	lane._sequential_lanes = [null, null]
	
func _check_connections(lane: RoadLane, l: RoadLane, r: RoadLane, f: RoadLane, b: RoadLane) -> void:
	assert_eq(lane._side_lanes[LFT], l)
	assert_eq(lane._side_lanes[RHT], r)
	assert_eq(lane._sequential_lanes[FWD], f)
	assert_eq(lane._sequential_lanes[BWD], b)

# --------------------------------------------------------------------------------------

func test_direction_helpers():
	assert_eq(RoadLane.other_side(LFT), RHT)
	assert_eq(RoadLane.other_side(RHT), LFT)
	assert_eq(RoadLane.reverse_move_dir(FWD), BWD)
	assert_eq(RoadLane.reverse_move_dir(BWD), FWD)

func test_lane_connect_getters():
	var lanes := _create_lanes(5)
	var l := lanes[0]
	assert_null(l.get_side_lane(LFT))
	assert_null(l.get_side_lane(RHT))
	assert_null(l.get_sequential_lane(FWD))
	assert_null(l.get_sequential_lane(BWD))
	assert_null(l.lane_left_ptr)
	assert_null(l.lane_right_ptr)
	assert_eq(l.lanes_next_ptr.is_empty(), true)
	assert_eq(l.lanes_prior_ptr.is_empty(), true)
	assert_eq(l.lane_left_path,  NodePath(""))
	assert_eq(l.lane_right_path, NodePath(""))
	assert_eq(l.lane_next,  NodePath(""))
	assert_eq(l.lane_prior, NodePath(""))
	l._side_lanes = [lanes[1], lanes[2]]
	l._sequential_lanes = [lanes[3], lanes[4]]
	assert_eq(l.get_side_lane(LFT), lanes[1])
	assert_eq(l.get_side_lane(RHT), lanes[2])
	assert_eq(l.get_sequential_lane(FWD), lanes[3])
	assert_eq(l.get_sequential_lane(BWD), lanes[4])
	assert_eq(l.lane_left_ptr,  lanes[1])
	assert_eq(l.lane_right_ptr, lanes[2])
	assert_eq(l.lanes_next_ptr._lanes,  [lanes[3]])
	assert_eq(l.lanes_prior_ptr._lanes, [lanes[4]])
	assert_eq(l.lane_left_ptr,  NodePath("../LANE1"))
	assert_eq(l.lane_right_ptr, NodePath("../LANE2"))
	assert_eq(l.lane_next_ptr,  NodePath("../LANE3"))
	assert_eq(l.lane_prior_ptr, NodePath("../LANE4"))
	for i in range(1, 5):
		lanes[i].free()
	assert_null(l.get_side_lane(LFT))
	assert_null(l.get_side_lane(RHT))
	assert_null(l.get_sequential_lane(FWD))
	assert_null(l.get_sequential_lane(BWD))
	assert_null(l.lane_left_ptr)
	assert_null(l.lane_right_ptr)
	assert_null(l.lane_next_ptr)
	assert_null(l.lane_prior_ptr)
	assert_eq(l.lane_left_ptr,  NodePath(""))
	assert_eq(l.lane_right_ptr, NodePath(""))
	assert_eq(l.lane_next_ptr,  NodePath(""))
	assert_eq(l.lane_prior_ptr, NodePath(""))


func test_lane_connect_disconnect():
	var lanes := _create_lanes(2)
	var a := lanes[0]
	var b := lanes[1]
	a.connect_side_lane(b, LFT)
	_check_connections(a,    b, null, null, null)
	_check_connections(b, null,    a, null, null)
	a.connect_side_lane(b, LFT)
	_check_connections(a,    b, null, null, null)
	_check_connections(b, null,    a, null, null)
	a.disconnect_side_lane(LFT)
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.disconnect_side_lane(LFT)
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.connect_side_lane(b, RHT)
	_check_connections(a, null,    b, null, null)
	_check_connections(b,    a, null, null, null)
	a.connect_side_lane(b, RHT)
	_check_connections(a, null,    b, null, null)
	_check_connections(b,    a, null, null, null)
	a.disconnect_side_lane(RHT)
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.disconnect_side_lane(RHT)
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.connect_sequential_lane(b, FWD)
	_check_connections(a, null, null,    b, null)
	_check_connections(b, null, null, null,    a)
	a.connect_sequential_lane(b, FWD)
	_check_connections(a, null, null,    b, null)
	_check_connections(b, null, null, null,    a)
	a.disconnect_sequential(FWD)
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.disconnect_sequential(FWD)
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.connect_sequential_lane(b, BWD)
	_check_connections(a, null, null, null,    b)
	_check_connections(b, null, null,    a, null)
	a.connect_sequential_lane(b, BWD)
	_check_connections(a, null, null, null,    b)
	_check_connections(b, null, null,    a, null)
	a.disconnect_sequential(BWD)
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.disconnect_sequential(BWD)
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)


func test_lane_connect_disconnect_setters_path():
	var lanes := _create_lanes(2)
	var a := lanes[0]
	var b := lanes[1]
	var ab_path := a.get_path_to(b)
	var ba_path := b.get_path_to(a)
	a.lane_left_path = ab_path
	_check_connections(a,    b, null, null, null)
	_check_connections(b, null,    a, null, null)
	a.lane_left_path = ""
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.lane_left_path = ab_path
	_check_connections(a, null,    b, null, null)
	_check_connections(b,    a, null, null, null)
	a.lane_left_path = ""
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.lane_left_path = ab_path
	_check_connections(a, null, null,    b, null)
	_check_connections(b, null, null, null,    a)
	a.lane_left_path = ""
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.lane_left_path = ab_path
	_check_connections(a, null, null, null,    b)
	_check_connections(b, null, null,    a, null)
	a.lane_left_path = ""
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)


func test_lane_connect_disconnect_setters_ptr():
	var lanes := _create_lanes(2)
	var a := lanes[0]
	var b := lanes[1]
	a.lane_left_ptr = b
	_check_connections(a,    b, null, null, null)
	_check_connections(b, null,    a, null, null)
	a.lane_left_ptr = null
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.lane_right_ptr = b
	_check_connections(a, null,    b, null, null)
	_check_connections(b,    a, null, null, null)
	a.lane_right_ptr = null
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.lane_next_ptr = b
	_check_connections(a, null, null,    b, null)
	_check_connections(b, null, null, null,    a)
	a.lane_next_ptr = null
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)
	a.lane_prior_ptr = b
	_check_connections(a, null, null, null,    b)
	_check_connections(b, null, null,    a, null)
	a.lane_prior_ptr = null
	_check_connections(a, null, null, null, null)
	_check_connections(b, null, null, null, null)


func test_lane_reconnect():
	var lanes := _create_lanes(4)
	var a := lanes[0]
	var b := lanes[1]
	var c := lanes[2]
	var d := lanes[3]
	a.lane_left_ptr  = b
	a.lane_right_ptr = b
	a.lane_next_ptr  = b
	a.lane_prior_ptr = b
	c.lane_left_ptr  = d
	c.lane_right_ptr = d
	c.lane_next_ptr  = d
	c.lane_prior_ptr = d
	_check_connections(a, b, b, b, b)
	_check_connections(b, a, a, a, a)
	_check_connections(c, d, d, d, d)
	_check_connections(d, c, c, c, c)
	a.lane_left_ptr = c
	_check_connections(a,    c,    b,    b,    b)
	_check_connections(b,    a, null,    a,    a)
	_check_connections(c,    d,    a,    d,    d)
	_check_connections(d, null,    c,    c,    c)
	a.lane_right_ptr = c
	_check_connections(a,    c,    c,    b,    b)
	_check_connections(b, null, null,    a,    a)
	_check_connections(c,    a,    a,    d,    d)
	_check_connections(d, null, null,    c,    c)
	a.lane_next_ptr = c
	_check_connections(a,    c,    c,    c,    b)
	_check_connections(b, null, null,    a, null)
	_check_connections(c,    a,    a,    d,    a)
	_check_connections(d, null, null, null,    c)
	a.lane_prior_ptr = c
	_check_connections(a,    c,    c,    c,    c)
	_check_connections(b, null, null, null, null)
	_check_connections(c,    a,    a,    a,    a)
	_check_connections(d, null, null, null, null)


func test_lane_exit():
	var lanes := _create_lanes(2)
	var a := lanes[0]
	var b := lanes[1]
	a.lane_left_ptr  = b
	a.lane_right_ptr = b
	a.lane_next_ptr  = b
	a.lane_prior_ptr = b
	_check_connections(a,    b,    b,    b,    b)
	_check_connections(b,    a,    a,    a,    a)
	remove_child(b)
	_check_connections(a,    b,    b,    b,    b)
	_check_connections(b,    a,    a,    a,    a)
	add_child(b)
	_check_connections(a,    b,    b,    b,    b)
	_check_connections(b,    a,    a,    a,    a)
	b.queue_free()
	remove_child(b)
	_check_connections(a, null, null, null, null)


func test_lane_connection_serialization():
	var to_save := Node.new()
	add_child(to_save)
	var lanes := _create_lanes(5, to_save)
	var a := lanes[0]
	var b := lanes[1]
	var c := lanes[2]
	var d := lanes[3]
	var e := lanes[4]
	a.lane_left_ptr  = b
	a.lane_right_ptr = c
	a.lane_next_ptr  = d
	a.lane_prior_ptr = e
	_check_connections(a,    b,    c,    d,    e)
	_check_connections(b, null,    a, null, null)
	_check_connections(c,    a, null, null, null)
	_check_connections(d, null, null, null,    a)
	_check_connections(e, null, null,    a, null)
	var packed := PackedScene.new()
	assert_eq(packed.pack(to_save), OK)
	to_save.free()
	var to_load :Node = packed.instantiate()
	add_child(to_load)
	a = to_load.get_node("LANE0")
	b = to_load.get_node("LANE1")
	c = to_load.get_node("LANE2")
	d = to_load.get_node("LANE3")
	e = to_load.get_node("LANE4")
	_check_connections(a,    b,    c,    d,    e)
	_check_connections(b, null,    a, null, null)
	_check_connections(c,    a, null, null, null)
	_check_connections(d, null, null, null,    a)
	_check_connections(e, null, null,    a, null)
	to_load.free()
