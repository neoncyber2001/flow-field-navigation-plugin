extends Node2D

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var navigation_field_2d: NavigationField2D = $NavigationField2D
@onready var target_sprite: Sprite2D = $TargetSprite
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

var MouseFollow = false

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mbe := event as InputEventMouseButton
		if mbe.button_index==MouseButton.MOUSE_BUTTON_LEFT and mbe.pressed==false:
			print("MouseClicked")
			_toggle_mouse_follow()

func _toggle_mouse_follow():
	if MouseFollow:
		MouseFollow = false
		animation_player.play("SpriteMover")
	else:
		MouseFollow=true
		animation_player.stop()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if MouseFollow:
		var mousepos = get_local_mouse_position()
		var bounds:Rect2 = Rect2(navigation_field_2d.position,Vector2(navigation_field_2d.GridSize*navigation_field_2d.TileSize))
		if bounds.has_point(mousepos):
			target_sprite.position=mousepos
	pass
