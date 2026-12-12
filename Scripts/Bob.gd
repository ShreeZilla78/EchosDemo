extends Node

class_name Bob
# Called when the node enters the scene tree for the first time.
const SPEED: float = 200.0
const MAX_HEALTH: int = 100



var health: int = MAX_HEALTH
var is_dead: bool = false
var strength: int = 15
var last_direction: Vector2 = Vector2.RIGHT
var is_attacking: bool = false
var KNOCKBACK_FORCE: float = 85.0
var enemy = null

@onready var health_bar: Node2D = $Healthbar
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D2
@onready var timer: Timer = $Timer

@export var state: BobState = BobState.IDLE

func _ready() -> void:
	if not is_dead:
		animated_sprite_2d.play("idle")
	pass # Replace with function body.

enum BobState {
	IDLE,
	WALK,
	ATTACK,
	DEAD,
	FALLEN,
	CHARGE_START,
	CHARGE_END,
}



# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass



func _on_attack_body_entered(body: Node2D) -> void:
	if body.name == "Player" and not is_dead:
		enemy = body
		state = BobState.ATTACK
