class_name FlowFieldAgent
extends Node2D
const AgentGroupName = "FlowFieldAgents"
@export var FlowField:NavigationField2D
@export var AgentMovementSpeed:float = 150
@export var AvoidOtherAgents:bool = true
@export var AvoidanceRadius:float = 128
@export var AvoidanceAngle:float = 45
@export var ShowNavigationDebug:bool = false
var direction:Vector2
var AgentDirs:Array[Vector2] = []
func _ready() -> void:
	add_to_group(AgentGroupName)

func GetMovementDirection()->Vector2:
	direction = FlowField.GetDirectionFrom(global_position)
	if AvoidOtherAgents:
		return _agent_avoidance(direction)
	return direction

func GetMovementVector()->Vector2:
	direction = FlowField.GetDirectionFrom(global_position)
	if AvoidOtherAgents:
		return _agent_avoidance(direction)*AgentMovementSpeed 
	return global_position*AgentMovementSpeed

func _agent_avoidance(curdir:Vector2)->Vector2:
	var agents = get_tree().get_nodes_in_group(AgentGroupName)
	AgentDirs.clear()
	for agent in agents:
		var ffa:FlowFieldAgent = agent as FlowFieldAgent
		if global_position.distance_to(ffa.global_position) < AvoidanceRadius:
			if ffa != self:
				AgentDirs.append(global_position.direction_to(ffa.global_position))
	for agentDir in AgentDirs:
		if curdir.angle_to(agentDir) < deg_to_rad(AvoidanceAngle) and curdir.angle_to(agentDir) > deg_to_rad(-AvoidanceAngle):
			if sign(curdir.angle_to(agentDir))>0:
				return curdir.rotated(deg_to_rad(-22))
			else:
				return curdir.rotated(deg_to_rad(22))
	return curdir
	

func _process(_delta: float) -> void:
	if ShowNavigationDebug:
		queue_redraw()
	pass

func _draw() -> void:
	if ShowNavigationDebug:
		var ac:Color
		if len(AgentDirs)!=0:
			ac=Color.ORANGE
		else:
			ac=Color.WHITE
		draw_circle(Vector2.ZERO, AvoidanceRadius, ac, false, 4,true)
		draw_line(Vector2.ZERO, direction*128, Color.GREEN, 5,true)
		for ad in AgentDirs:
			draw_line(Vector2.ZERO, ad*64, Color.DARK_RED, 4,true)
		
		draw_arc(Vector2.ZERO, AvoidanceRadius+16,direction.angle()-deg_to_rad(AvoidanceAngle),direction.angle()+deg_to_rad(AvoidanceAngle), 
		16,Color.CYAN,5,true)
