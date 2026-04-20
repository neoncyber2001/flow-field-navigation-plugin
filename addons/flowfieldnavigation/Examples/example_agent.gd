extends CharacterBody2D

@export var NavAgent:FlowFieldAgent
const SPEED = 300

func _ready() -> void:
	await NavAgent.ready
	NavAgent.AgentMovementSpeed=SPEED
	pass

func _process(_delta):
	pass
func _physics_process(delta: float) -> void:
	velocity = velocity.move_toward(NavAgent.GetMovementVector(), delta*SPEED)

	move_and_slide()
