@tool
class_name NavigationField2D
extends Node2D
## Creates a a Goal Oriented Flow Field used for navigating agents to the location of a target node.
##
## Creates and calculates a Flow Field used  for navigation. The target is any Node2D assigned to
## target property. Dimensions, resolution, Wall locations and (optionally) Movement costs are
## calculated based on TileMapLayerNodes. Any TileMapLayerNodes assigned to be the children of the 
## NavigationField2D will be included. Any tiles which have a collision ploygon on physics layer 0
## will be considdered "Walls" and flow will be directed around them.


const WallAvoidanceValue:int = 3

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

##Flow will be directed to the position of this node.
@export var Target:Node2D

## Size of the tiles on the tile map and therefore the size of each cell on the
## flow field. NOTE: This is not affected by scale.
@export var TileSize:Vector2i = Vector2i(64,64)

## Size of the NavigationField2D in Cells. NOTE: This is not affected by scale.
@export var GridSize:Vector2i	= Vector2i(10,10)
@export var GridRect:Rect2i = Rect2i(Vector2i.ZERO,Vector2i.ONE)

## If true, TileSize and GridSize properties will be automatically derrived from any TileMapLayer children.
@export var AutoSize:bool = true

## When true, a Cost field is generated using a CustomData field in the child TileMapLayers
@export var UseCustomCostData:bool = false

## The name of the CustomData field to use when generating the Cost field.
@export var CustomCostDataName:String = "Costs"

## When true, cells that are directly adjascent to walls will have there traversal costs increased by
## 2. This helps to keep agents from getting stuck on corners.
@export var UseWallAvoidanceCost:bool = true

## Makes extra debug information visable in the editor. (Note, does not work during runtime.)
@export var DrawDebug:bool = false

## When clicked in the inspector, the flow field initialized and generated.
@export_tool_button("Generate Flow Field") var GenerateFlowfield = _generate_flow_field_btn

signal _flow_field_updated

var _data_mutex:Mutex
var _sp_mutex:Mutex
var _worker_thread:Thread
var _data:FlowFieldData = FlowFieldData.new()

var _tile_maps:Array[TileMapLayer] = []
var _has_changed:bool = false
var _FlowFieldWorking:Dictionary[Vector2i,Vector2] = {}
var _startPoint:Vector2i


func _generate_flow_field_btn():
	if not _data_mutex:
		_data_mutex=Mutex.new()
	if not _sp_mutex:
		_sp_mutex = Mutex.new()
	_update_tilemaps()
	_data_mutex.lock()
	_data = _initialize_grids()
	_data_mutex.unlock()
	_sp_mutex.lock()
	_startPoint = _pix_to_tiles(Target.global_position)
	_sp_mutex.unlock()
	if _worker_thread!=null and _worker_thread.is_started():
		_worker_thread.wait_to_finish()
		_worker_thread=null
	_worker_thread=Thread.new()
	_worker_thread.start(_generate_flow_field,Thread.PRIORITY_NORMAL)

	
## Generates the FlowField (don't call directly)
func _generate_flow_field():
	# FlowField and Distance Grids are reset and copied to the ShadowData variable. This will reduce
	# mutex blocking when threading is implimented
	# TODO: Implement generation in background thread.
	_data_mutex.lock()
	var _shadow_data:FlowFieldData = ResetGrids(_data)
	_data_mutex.unlock()
	_sp_mutex.lock()
	var st=_startPoint
	_sp_mutex.unlock()
	# Check to see if the target node is inside a wall.
	if _shadow_data.WallDict[st]:
		call_thread_safe("_on_flow_field_update", _shadow_data)
		push_warning("Can not calculate flow field: Start Point is inside wall!")
		return
	var TileQueue:Array[Vector2i]=[]
	var FinishedTiles:Array[Vector2i] = []
	#Queue first tile (FIFO)
	TileQueue.push_back(st)
	#Set distance of first tile to 0
	_shadow_data.DistanceFieldDict[st]=0
	var MDist=0
	var CDist=0
	while len(TileQueue) > 0:
		#get most recent tile from queue
		var pos = TileQueue.pop_front()
		#place in on the finished tiles queue
		FinishedTiles.push_back(pos)
		CDist = _shadow_data.DistanceFieldDict[pos]
		MDist = max(MDist, CDist)
		#Do distance calculations for neighboring tiles (Manhattan)
		#TODO: Refactor to fix spelling of Manhattan
		for dir in Manhatan:
			var next = pos+dir
			#check to see if the next tile is a wall or not. ignore if it is.
			var wall:bool = _shadow_data.WallDict[next]
			if not wall:
				#make sure the tile has not yet ben visited.
				if !FinishedTiles.has(next):
					#make sure thaat data has not already been set.
					if _shadow_data.DistanceFieldDict[next]<CDist:
						#set the data for the distance field as the Current Distance + 1 and add it to the queue.
						_shadow_data.DistanceFieldDict[next]=CDist+1
						TileQueue.push_back(next)
	if UseCustomCostData or UseWallAvoidanceCost:
		#add calculated cost data to the distance data
		for key in _shadow_data.DistanceFieldDict:
			_shadow_data.DistanceFieldDict[key]+=_shadow_data.CostFieldDict[key]
	#Calculate flow using Gradient Descent
	for td in _shadow_data.FlowFieldDict.keys():
		var dv = _shadow_data.DistanceFieldDict[td]
		if dv > -1:
			var min_dist:int = dv
			var min_tile:Vector2i
			#check all directions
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
	#store the max distance value calculated
	_shadow_data.MaxDistance=MDist
	#pass compleeted data via the _flow_field_updated signal
	call_thread_safe("_on_flow_field_update", _shadow_data)
	
func _ready() -> void:
	#internally connect _flow_field_updated signal
	_sp_mutex=Mutex.new()
	_flow_field_updated.connect(_on_flow_field_update)
	_worker_thread = Thread.new()
	_data_mutex = Mutex.new()
	#calculate information from TileMapLayers
	_update_tilemaps()
	#initialize data object
	_data_mutex.lock()
	_data = _initialize_grids()
	_data_mutex.unlock()

func _on_flow_field_update(dta:FlowFieldData):
	if _worker_thread!=null and _worker_thread.is_started():
		_worker_thread.wait_to_finish()
		_worker_thread=null
	_data_mutex.lock()
	_data = FlowFieldData.Duplicate(dta)
	_data_mutex.unlock()
	_has_changed=true
	if not IsNavigationReady:
		IsNavigationReady = true

## Initializes FlowFieldData objects to default values and proper dimensions.
func _initialize_grids()->FlowFieldData:
	var ffd = FlowFieldData.new()
	for y in range(0, GridRect.size.y):
		for x in range(0,GridRect.size.x):
			var coords = GridRect.position+Vector2i(x,y)
			ffd.FlowFieldDict[coords] = Vector2.ZERO
			ffd.DistanceFieldDict[coords] = -1
			var isWall:bool =false
			for layer in _tile_maps:
				if layer.get_used_cells().has(coords):
					if layer.get_cell_tile_data(coords).get_collision_polygons_count(0)>0:
						isWall=true
						break
				else:
					push_warning(str(coords) + "not found in TileMapLayer")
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

## Resets all values in FlowFieldData.FlowFieldDict and FlowFieldData.DistanceFieldDict to default
## but leaves other data alone.
func ResetGrids(ffd:FlowFieldData)->FlowFieldData:
	for key in ffd.FlowFieldDict:
		ffd.FlowFieldDict[key]=Vector2.ZERO
		ffd.DistanceFieldDict[key]=-1
	return ffd

## Populates the _tile_maps array and calculates GridSize and TileSize if AutoSize is enabled.
func _update_tilemaps():
	_tile_maps.clear()
	var autoRect:Rect2i = Rect2i(Vector2i.ZERO, Vector2i.ONE)
	for child in get_children():
		if child is TileMapLayer:
			_tile_maps.append(child)
			if Engine.is_editor_hint():
				child.show_behind_parent=true
			if AutoSize:
				var cRect = child.get_used_rect()
				autoRect = autoRect.merge(cRect)
	if AutoSize:
		GridRect = autoRect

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
	#draw debugging data 
	if Engine.is_editor_hint() and DrawDebug:
		for y in range(0, GridRect.size.y):
			for x in range(0, GridRect.size.x):
				var cellrect := Rect2(Vector2i((GridRect.position)+Vector2i(x,y))*TileSize,TileSize)
				var coords:Vector2i=GridRect.position+Vector2i(x,y)
				if len(_data.WallDict.keys())>0 and _data.WallDict[coords]:
					draw_rect(cellrect, Color(1,0,0,0.25),true,0,false)
				if len(_data.DistanceFieldDict.keys())>0:
					var dist = _data.DistanceFieldDict[coords]
					var distColor = lerp(Color.GREEN, Color.RED,remap(float(dist),0,_data.MaxDistance,0,1))
					distColor.a=0.25
					draw_rect(cellrect,distColor,true)
					draw_string(DebugFont,cellrect.get_center(),str(_data.DistanceFieldDict[coords]))
				draw_rect(cellrect, Color.BLUE,false,2,false)
				if len(_data.FlowFieldDict.keys())>0:
					var flowVec:Vector2 = _data.FlowFieldDict[coords]
					draw_line(cellrect.get_center(), cellrect.get_center()+(flowVec*(TileSize.length()/2)), Color.GREEN,3,false)
		var outline_rect := Rect2(GridRect.position*TileSize, Vector2(GridRect.size*TileSize))
		draw_rect(outline_rect, Color.RED,false,4,false)

## Call this member when you want to recalculate the flow field during runtime.
func on_update_requested():
	_sp_mutex.lock()
	_startPoint = _pix_to_tiles(Target.global_position)
	_sp_mutex.unlock()
	if _worker_thread!=null and _worker_thread.is_started():
		_worker_thread.wait_to_finish()
		_worker_thread=null
	_worker_thread = Thread.new()
	_worker_thread.start(_generate_flow_field,Thread.PRIORITY_NORMAL)
	

## helper function converts in viewport pixels to Tiles/Cells
func _pix_to_tiles(location:Vector2)->Vector2i:
	var adapted = (location - global_position)/Vector2(TileSize)
	return Vector2i(adapted)

## Gets the Navigation vector from any position within the flow field, Used by navigation agents. 
func GetDirectionFrom(position:Vector2)->Vector2:
	if IsNavigationReady:
		var pos:Vector2i = _pix_to_tiles(position)
		_data_mutex.lock()
		var inWall = _data.WallDict[pos]
		_data_mutex.unlock()
		if inWall:
			push_warning("Can not get flow vector from within a wall tile.")
			return Vector2.ZERO
		_data_mutex.lock()
		var out = _data.FlowFieldDict[pos]
		_data_mutex.unlock()
		return out
	else:
		return Vector2.ZERO
