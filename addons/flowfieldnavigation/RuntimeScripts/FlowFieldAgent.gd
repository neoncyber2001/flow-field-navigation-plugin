class_name FlowFieldAgent
extends Node2D

@export var FlowField:NavigationField2D

func GetMovementDirection()->Vector2:
	return FlowField.GetDirectionFrom(global_position)
