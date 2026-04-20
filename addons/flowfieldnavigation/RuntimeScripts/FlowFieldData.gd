class_name FlowFieldData
extends Resource

@export var FlowFieldDict:Dictionary[Vector2i,Vector2] = {}
@export var WallDict:Dictionary[Vector2i,bool] = {}
@export var CostFieldDict:Dictionary[Vector2i, int] = {}
@export var DistanceFieldDict:Dictionary[Vector2i, int] = {}
@export var MaxDistance:int = 0
static func Duplicate(ffIn:FlowFieldData)->FlowFieldData:
	var ffd:FlowFieldData = FlowFieldData.new()
	ffd.FlowFieldDict = ffIn.FlowFieldDict.duplicate()
	ffd.WallDict = ffIn.WallDict.duplicate()
	ffd.CostFieldDict = ffIn.CostFieldDict.duplicate()
	ffd.DistanceFieldDict = ffIn.DistanceFieldDict.duplicate()
	ffd.MaxDistance=ffIn.MaxDistance
	return ffd
