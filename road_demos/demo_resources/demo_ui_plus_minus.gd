extends Control

@export var step :float = 1.0
@export var min_value :float = 1.0
@export var max_value :float = INF
@export var label_text :String
@export var node_path :NodePath
@export var value_name :String
@export var negative_is_inf :bool = false

@onready var plus: Button = %Plus
@onready var minus: Button = %Minus
@onready var label: Label = %Label
@onready var value: Label = %Value

func _ready() -> void:
	label.text = label_text

func _process(_delta: float) -> void:
	var val := _get_value()
	if negative_is_inf && val < 0:
		value.text = "inf"
	else:
		value.text = str(val).trim_suffix(".0")

func _get_value() -> float:
	return clamp(get_node(node_path)[value_name], min_value, max_value)
	
func _set_value(val :float) -> void:
	get_node(node_path)[value_name] = val

func _on_plus_pressed() -> void:
	if negative_is_inf and _get_value() < 0:
		_set_value(0)
		return
	_set_value( min(max_value, _get_value() + step) )

func _on_minus_pressed() -> void:
	_set_value( max(min_value, _get_value() - step) )
