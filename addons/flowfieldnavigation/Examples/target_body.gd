extends CharacterBody2D


const SPEED = 250.0
const BOOST = 100.0
func _physics_process(delta: float) -> void:
	var dir:Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_W):
		dir.y = -1
	if Input.is_key_pressed(KEY_S):
		dir.y = 1
	if Input.is_key_pressed(KEY_A):
		dir.x = -1
	if Input.is_key_pressed(KEY_D):
		dir.x = 1
	
	var spd = SPEED
	if Input.is_key_pressed(KEY_SHIFT):
		spd+=BOOST
	velocity = velocity.move_toward(spd*dir.normalized(), spd/4)
	move_and_slide()
