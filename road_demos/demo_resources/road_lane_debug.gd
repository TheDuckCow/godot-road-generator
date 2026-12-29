extends Panel

@export var actor: Node3D

@onready var lbl_next:Label = %next
@onready var lbl_left:Label = %left
@onready var lbl_right:Label = %right
@onready var lbl_prior:Label = %prior
@onready var lbl_no_agent:Label = %no_agent

var agent: RoadLaneAgent

func _ready() -> void:
	if not is_instance_valid(actor):
		return

	for _ch in actor.get_children():
		if not _ch is RoadLaneAgent:
			continue
		agent = _ch
		break

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(agent):
		return
	var clane:RoadLane = agent.current_lane
	if not is_instance_valid(clane):
		return

	if clane:
		lbl_left.text = "Left" if clane.lane_left_ptr else "-"
		lbl_right.text = "Right" if clane.lane_right_ptr else "-"
		lbl_next.text = "Next" + str(clane.lanes_next_ptr.size()) if not clane.lanes_next_ptr.is_empty() else "-"
		lbl_prior.text = "Prior" + str(clane.lanes_prior_ptr.size()) if not clane.lanes_prior_ptr.is_empty() else "-"
