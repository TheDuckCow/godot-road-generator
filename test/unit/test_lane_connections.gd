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
	lane._side_lanes = ["", ""]
	lane._sequential_lanes = ["", ""]
	
func _check_connections(lane: RoadLane, l, r, f, b) -> void:
	assert_eq(lane._side_lanes[LFT], NodePath(l))
	assert_eq(lane._side_lanes[RHT], NodePath(r))
	assert_eq(lane._sequential_lanes[FWD], NodePath(f))
	assert_eq(lane._sequential_lanes[BWD], NodePath(b))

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
	assert_null(l._lane_left_ptr)
	assert_null(l._lane_right_ptr)
	assert_null(l._lane_next_ptr)
	assert_null(l._lane_prior_ptr)
	assert_eq(l.lane_left, NodePath(""))
	assert_eq(l.lane_right, NodePath(""))
	assert_eq(l.lane_next, NodePath(""))
	assert_eq(l.lane_prior, NodePath(""))
	l._side_lanes = [l.get_path_to(lanes[1]), l.get_path_to(lanes[2])]
	l._sequential_lanes = [l.get_path_to(lanes[3]), l.get_path_to(lanes[4])]
	assert_eq(l.get_side_lane(LFT), lanes[1])
	assert_eq(l.get_side_lane(RHT), lanes[2])
	assert_eq(l.get_sequential_lane(FWD), lanes[3])
	assert_eq(l.get_sequential_lane(BWD), lanes[4])
	assert_eq(l._lane_left_ptr, lanes[1])
	assert_eq(l._lane_right_ptr, lanes[2])
	assert_eq(l._lane_next_ptr, lanes[3])
	assert_eq(l._lane_prior_ptr, lanes[4])
	assert_eq(l.lane_left, NodePath("../LANE1"))
	assert_eq(l.lane_right, NodePath("../LANE2"))
	assert_eq(l.lane_next, NodePath("../LANE3"))
	assert_eq(l.lane_prior, NodePath("../LANE4"))
	for i in range(1, 5):
		lanes[i].free()
	assert_null(l.get_side_lane(LFT))
	assert_null(l.get_side_lane(RHT))
	assert_null(l.get_sequential_lane(FWD))
	assert_null(l.get_sequential_lane(BWD))
	assert_null(l._lane_left_ptr)
	assert_null(l._lane_right_ptr)
	assert_null(l._lane_next_ptr)
	assert_null(l._lane_prior_ptr)
	assert_eq(l.lane_left, NodePath("../LANE1"))
	assert_eq(l.lane_right, NodePath("../LANE2"))
	assert_eq(l.lane_next, NodePath("../LANE3"))
	assert_eq(l.lane_prior, NodePath("../LANE4"))


func test_lane_connect_disconnect():
	var lanes := _create_lanes(2)
	var a := lanes[0]
	var b := lanes[1]
	var ab_path := a.get_path_to(b)
	var ba_path := b.get_path_to(a)
	a.connect_side(ab_path, LFT)
	_check_connections(a, ab_path, "", "", "")
	_check_connections(b, "", ba_path, "", "")
	a.connect_side(ab_path, LFT)
	_check_connections(a, ab_path, "", "", "")
	_check_connections(b, "", ba_path, "", "")
	a.disconnect_side(LFT)
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")
	a.disconnect_side(LFT)
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")
	a.connect_side(ab_path, RHT)
	_check_connections(a, "", ab_path, "", "")
	_check_connections(b, ba_path, "", "", "")
	a.connect_side(ab_path, RHT)
	_check_connections(a, "", ab_path, "", "")
	_check_connections(b, ba_path, "", "", "")
	a.disconnect_side(RHT)
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")
	a.disconnect_side(RHT)
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")
	a.connect_sequential(ab_path, FWD)
	_check_connections(a, "", "", ab_path, "")
	_check_connections(b, "", "", "", ba_path)
	a.connect_sequential(ab_path, FWD)
	_check_connections(a, "", "", ab_path, "")
	_check_connections(b, "", "", "", ba_path)
	a.disconnect_sequential(FWD)
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")
	a.disconnect_sequential(FWD)
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")
	a.connect_sequential(ab_path, BWD)
	_check_connections(a, "", "", "", ab_path)
	_check_connections(b, "", "", ba_path, "")
	a.connect_sequential(ab_path, BWD)
	_check_connections(a, "", "", "", ab_path)
	_check_connections(b, "", "", ba_path, "")
	a.disconnect_sequential(BWD)
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")
	a.disconnect_sequential(BWD)
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")


func test_lane_connect_disconnect_setters():
	var lanes := _create_lanes(2)
	var a := lanes[0]
	var b := lanes[1]
	var ab_path := a.get_path_to(b)
	var ba_path := b.get_path_to(a)
	a.lane_left = ab_path
	_check_connections(a, ab_path, "", "", "")
	_check_connections(b, "", ba_path, "", "")
	a.lane_left = ""
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")
	a.lane_right = ab_path
	_check_connections(a, "", ab_path, "", "")
	_check_connections(b, ba_path, "", "", "")
	a.lane_right = ""
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")
	a.lane_next = ab_path
	_check_connections(a, "", "", ab_path, "")
	_check_connections(b, "", "", "", ba_path)
	a.lane_next = ""
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")
	a.lane_prior = ab_path
	_check_connections(a, "", "", "", ab_path)
	_check_connections(b, "", "", ba_path, "")
	a.lane_prior = ""
	_check_connections(a, "", "", "", "")
	_check_connections(b, "", "", "", "")


func test_lane_reconnect():
	var lanes := _create_lanes(4)
	var a := lanes[0]
	var b := lanes[1]
	var c := lanes[2]
	var d := lanes[3]
	var ab_path := a.get_path_to(b)
	var ba_path := b.get_path_to(a)
	var cd_path := c.get_path_to(d)
	var dc_path := d.get_path_to(c)
	var AC_path := a.get_path_to(c)
	var CA_path := c.get_path_to(a)
	a.lane_left = ab_path
	a.lane_right = ab_path
	a.lane_next = ab_path
	a.lane_prior = ab_path
	c.lane_left = cd_path
	c.lane_right = cd_path
	c.lane_next = cd_path
	c.lane_prior = cd_path
	_check_connections(a, ab_path, ab_path, ab_path, ab_path)
	_check_connections(b, ba_path, ba_path, ba_path, ba_path)
	_check_connections(c, cd_path, cd_path, cd_path, cd_path)
	_check_connections(d, dc_path, dc_path, dc_path, dc_path)
	a.lane_left = AC_path
	_check_connections(a, AC_path, ab_path, ab_path, ab_path)
	_check_connections(b, ba_path,      "", ba_path, ba_path)
	_check_connections(c, cd_path, CA_path, cd_path, cd_path)
	_check_connections(d,      "", dc_path, dc_path, dc_path)
	a.lane_right = AC_path
	_check_connections(a, AC_path, AC_path, ab_path, ab_path)
	_check_connections(b,      "",      "", ba_path, ba_path)
	_check_connections(c, CA_path, CA_path, cd_path, cd_path)
	_check_connections(d,      "",      "", dc_path, dc_path)
	a.lane_next = AC_path
	_check_connections(a, AC_path, AC_path, AC_path, ab_path)
	_check_connections(b,      "",      "", ba_path,      "")
	_check_connections(c, CA_path, CA_path, cd_path, CA_path)
	_check_connections(d,      "",      "",      "", dc_path)
	a.lane_prior = AC_path
	_check_connections(a, AC_path, AC_path, AC_path, AC_path)
	_check_connections(b,      "",      "",      "",      "")
	_check_connections(c, CA_path, CA_path, CA_path, CA_path)
	_check_connections(d,      "",      "",      "",      "")


func test_lane_exit():
	var lanes := _create_lanes(2)
	var a := lanes[0]
	var b := lanes[1]
	var ab_path := a.get_path_to(b)
	var ba_path := b.get_path_to(a)
	a.lane_left = ab_path
	a.lane_right = ab_path
	a.lane_next = ab_path
	a.lane_prior = ab_path
	_check_connections(a, ab_path, ab_path, ab_path, ab_path)
	_check_connections(b, ba_path, ba_path, ba_path, ba_path)
	remove_child(b)
	_check_connections(a,      "",      "",      "",      "")
	_check_connections(b,      "",      "",      "",      "")
	add_child(b)
	_check_connections(a,      "",      "",      "",      "")
	_check_connections(b,      "",      "",      "",      "")


func test_lane_connection_serialization():
	var to_save := Node.new()
	add_child(to_save)
	var lanes := _create_lanes(5, to_save)
	var a := lanes[0]
	var b := lanes[1]
	var c := lanes[2]
	var d := lanes[3]
	var e := lanes[4]
	var ab_path := a.get_path_to(b)
	var ba_path := b.get_path_to(a)
	var ac_path := a.get_path_to(c)
	var ca_path := c.get_path_to(a)
	var ad_path := a.get_path_to(d)
	var da_path := d.get_path_to(a)
	var ae_path := a.get_path_to(e)
	var ea_path := e.get_path_to(a)
	a.lane_left = ab_path
	a.lane_right = ac_path
	a.lane_next = ad_path
	a.lane_prior = ae_path
	_check_connections(a, ab_path, ac_path, ad_path, ae_path)
	_check_connections(b,      "", ba_path,      "",      "")
	_check_connections(c, ca_path,      "",      "",      "")
	_check_connections(d,      "",      "",      "", da_path)
	_check_connections(e,      "",      "", ea_path,      "")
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
	_check_connections(a, ab_path, ac_path, ad_path, ae_path)
	_check_connections(b,      "", ba_path,      "",      "")
	_check_connections(c, ca_path,      "",      "",      "")
	_check_connections(d,      "",      "",      "", da_path)
	_check_connections(e,      "",      "", ea_path,      "")
	to_load.free()
