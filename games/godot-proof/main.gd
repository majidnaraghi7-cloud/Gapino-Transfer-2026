extends Node3D

@onready var vehicle: Node3D = $Vehicle

func _process(delta: float) -> void:
    vehicle.rotate_y(delta * 0.65)
