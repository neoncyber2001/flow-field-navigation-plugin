@tool
class_name NavigationField2D
extends Node2D
const WallAvoidanceValue:int = 2
const DebugFont:Font = preload("res://addons/flowfieldnavigation/Hack-Regular.ttf")
const Directions:Array[Vector2i] = [
	Vector2i(0,1),
	Vector2i(1,1),
	Vector2i(1,0),
	Vector2i(1,-1),
	Vector2i(0,-1),
	Vector2i(-1,-1),
	Vector2i(-1,0),
	Vector2i(-1,1)
	]

const Manhatan:Array[Vector2i] = [
	Vector2i(0,1),
	Vector2i(1,0),
	Vector2i(0,-1),
	Vector2i(-1,0)
]

var IsNavigationReady=false
@export var Target:Node2D
@export var TileSize:Vector2i = Vector2i(64,64)
@export var AutoSize:bool = true
@export var GridSize:Vector2i	= Vector2i(10,10)
@export var UseCustomCostData:bool = false
@export var CustomCostDataName:String = "Costs"
@export var UseWallAvoidanceCost:bool = true
@export var DrawDebug:bool = false
@export_tool_button("Generate Flow Field") var GenerateFlowfield = _generate_flow_field_btn
signal _flow_field_updated
var _data_mutex:Mutex
var _worker_thread:Thread
var _data:FlowFieldData = FlowFieldData.new()

var _tile_maps:Array[TileMapLayer] = []
var _has_changed:bool = false
var _FlowFieldWorking:Dictionary[Vector2i,Vector2] = {}
var _startPoint:Vector2i


func _generate_flow_field_btn():
	_update_tilemaps()
	_data = _initialize_grids()
	_startPoint = _pix_to_tiles(Target.global_position)
	_generate_flow_field()

	
func _generate_flow_field():
	var _shadow_data:FlowFieldData = ResetGrids(_data)
	var st=_startPoint
	if _shadow_data.WallDict[st]:
		_on_flow_field_update(_shadow_data)
		push_warning("Can not calculate flow field: Start Point is inside wall!")
		return
	var TileQueue:Array[Vector2i]=[]
	var FinishedTiles:Array[Vector2i] = []
	TileQueue.push_back(st)
	_shadow_data.DistanceFieldDict[st]=0
	var MDist=0
	var CDist=0
	while len(TileQueue) > 0:
		var pos = TileQueue.pop_front()
		FinishedTiles.push_back(pos)
		CDist = _shadow_data.DistanceFieldDict[pos]
		MDist = max(MDist, CDist)
		for dir in Manhatan:
			var next = pos+dir
			var wall:bool = _shadow_data.WallDict[next]
			if not wall:
				if !FinishedTiles.has(next):
					if _shadow_data.DistanceFieldDict[next]<CDist:
						_shadow_data.DistanceFieldDict[next]=CDist+1
						TileQueue.push_back(next)
	if UseCustomCostData or UseWallAvoidanceCost:
		for key in _shadow_data.DistanceFieldDict:
			_shadow_data.DistanceFieldDict[key]+=_shadow_data.CostFieldDict[key]
	for td in _shadow_data.FlowFieldDict.keys():
		var dv = _shadow_data.DistanceFieldDict[td]
		if dv > -1:
			var min_dist:int = dv
			var min_tile:Vector2i
			for dir in Directions:
				var next = td+dir
				var wall = _shadow_data.WallDict[next]
				if not wall:
					var nval = _shadow_data.DistanceFieldDict[next]
					if nval < min_dist:
						min_dist=nval
						min_tile=next
			if min_dist < dv:
				var flow = Vector2(td).direction_to(Vector2(min_tile))
				_shadow_data.FlowFieldDict[td]=flow
	_shadow_data.MaxDistance=MDist
	_flow_field_updated.emit(_shadow_data)
	
func _ready() -> void:
	_flow_field_updated.connect(_on_flow_field_update)
	_worker_thread = Thread.new()
	_update_tilemaps()
	_data = _initialize_grids()

func _on_flow_field_update(dta:FlowFieldData):
	_data = FlowFieldData.Duplicate(dta)
	_has_changed=true
	if not IsNavigationReady:
		IsNavigationReady = true

func Resize(newSize: Vector2i):
	GridSize=newSize
	_initialize_grids()

func _initialize_grids()->FlowFieldData:
	var ffd = FlowFieldData.new()
	for y in range(0, GridSize.y):
		for x in range(0,GridSize.x):
			var coords = Vector2i(x,y)
			ffd.FlowFieldDict[coords] = Vector2.ZERO
			ffd.DistanceFieldDict[coords] = -1
			var isWall:bool =false
			for layer in _tile_maps:
				if layer.get_used_cells().has(coords):
					if layer.get_cell_tile_data(coords).get_collision_polygons_count(0)>0:
						isWall=true
						break
			ffd.WallDict[coords] = isWall
			if UseCustomCostData:
				#todo
				pass
			else:
				if isWall:
					ffd.CostFieldDict[coords] = 0
				else:
					ffd.CostFieldDict[coords] = 0
	if UseWallAvoidanceCost:
		for key in ffd.FlowFieldDict:
			var isNearWall=false
			var isWall = ffd.WallDict[key]
			if isWall:
				continue
			else:
				for dir in Directions:
					var neighbor = key+dir
					if ffd.WallDict[neighbor]:
						isNearWall=true
				if isNearWall:
					ffd.CostFieldDict[key] += WallAvoidanceValue
	return ffd

func ResetGrids(ffd:FlowFieldData)->FlowFieldData:
	for key in ffd.FlowFieldDict:
		ffd.FlowFieldDict[key]=Vector2.ZERO
		ffd.DistanceFieldDict[key]=-1
	return ffd
	
func _update_tilemaps():
	_tile_maps.clear()
	var autoRect:Rect2i = Rect2i(0,0,1,1)
	for child in get_children():
		if child is TileMapLayer:
			_tile_maps.append(child)
			if Engine.is_editor_hint():
				child.show_behind_parent=true
			if AutoSize:
				var cRect = child.get_used_rect()
				autoRect = autoRect.merge(cRect)
	if AutoSize:
		GridSize = autoRect.size

func _get_configuration_warnings() -> PackedStringArray:
	var warnings = []	
	if len(_tile_maps) == 0:
		_update_tilemaps()
	if get_child_count() == 0 || len(_tile_maps) == 0:
		warnings.append("Child Tilemap Layer required for flow field generation.")
		
	return warnings

func _process(_delta: float) -> void:
		if Engine.is_editor_hint() and DrawDebug:
			if _has_changed:
				queue_redraw()
				_has_changed=false

func _draw() -> void:
	if Engine.is_editor_hint() and DrawDebug:
		for y in range(0, GridSize.y):
			for x in range(0, GridSize.x):
				var cellrect := Rect2(x*TileSize.x,y*TileSize.y,TileSize.x,TileSize.y)
				if len(_data.WallDict.keys())>0 and _data.WallDict[Vector2i(x,y)]:
					draw_rect(cellrect, Color(1,0,0,0.25),true,0,false)
				if len(_data.DistanceFieldDict.keys())>0:
					var dist = _data.DistanceFieldDict[Vector2i(x,y)]
					var distColor = lerp(Color.GREEN, Color.RED,remap(float(dist),0,_data.MaxDistance,0,1))
					distColor.a=0.25
					draw_rect(cellrect,distColor,true)
					draw_string(DebugFont,cellrect.get_center(),str(_data.DistanceFieldDict[Vector2i(x,y)]))
				draw_rect(cellrect, Color.BLUE,false,2,false)
				if len(_data.FlowFieldDict.keys())>0:
					var flowVec:Vector2 = _data.FlowFieldDict[Vector2i(x,y)]
					draw_line(cellrect.get_center(), cellrect.get_center()+(flowVec*(TileSize.length()/2)), Color.GREEN,3,false)
		var outline_rect := Rect2(Vector2.ZERO, Vector2(GridSize*TileSize))
		draw_rect(outline_rect, Color.RED,false,4,false)

func on_update_requested():
	_startPoint = _pix_to_tiles(Target.global_position)
	_generate_flow_field()

func _pix_to_tiles(location:Vector2)->Vector2i:
	var adapted = (location - global_position)/Vector2(TileSize)
	return Vector2i(adapted)

func GetDirectionFrom(position:Vector2)->Vector2:
	if IsNavigationReady:
		var pos:Vector2i = _pix_to_tiles(position)
		var out = _data.FlowFieldDict[pos]
		return out
	else:
		return Vector2.ZERO
