extends CharacterBody2D

@export var NavAgent:FlowFieldAgent
const SPEED = 150.0
var LastDir:Vector2
func _process(_delta):
	queue_redraw()

func _physics_process(delta: float) -> void:
	var dir = NavAgent.GetMovementDirection()
	velocity = velocity.move_toward(dir*SPEED, delta*SPEED)

	move_and_slide()


func _draw():
	draw_line(Vector2(0,0), LastDir*100,Color.ORANGE,3)
