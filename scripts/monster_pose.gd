class_name MonsterPose
extends RefCounted
## Společné pro bestie se skutečnou kostrou: přehrávání pohybů.

var player: AnimationPlayer
var _now := ""


func _play(clip: String, speed := 1.0, blend := 0.35) -> void:
	if _now != clip:
		player.play(clip, blend)
	_now = clip
	player.speed_scale = speed


func animate(_delta: float) -> void:
	pass


## Smrt už nikdo netiká, pohyb proto doběhne sám. Vrací, jak dlouho trvá.
func die() -> float:
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	_play("smrt", 1.1, 0.12)
	return player.get_animation("smrt").length / 1.1
