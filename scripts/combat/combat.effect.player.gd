class_name CombatEffectPlayer
extends FramePlayer

# 通用战斗特效播放器只解释 YAML 帧序列和播放生命周期.
# 何时触发、跟随哪个单位以及业务状态何时移除, 由 CombatScene 的事件编排负责.

signal effect_finished(effect_id: int)

enum PlaybackMode {
    ONE_SHOT,
    LOOP,
    HOLD_LAST,
}

var effect_id := 0
var playback_mode := PlaybackMode.ONE_SHOT

func _init() -> void:
    playback_finished.connect(_on_playback_finished)

func play_effect(target_effect_id: int, target_anchor: Vector2, mode: PlaybackMode = PlaybackMode.ONE_SHOT) -> bool:
    assert(target_effect_id > 0, "战斗特效 ID 必须大于0: %d" % target_effect_id)
    var config := ConfigManager.get_shared().common_sprite
    var entry := config.get_by_id(target_effect_id)
    assert(entry != null, "战斗特效配置不存在: effect=%d" % target_effect_id)
    if entry == null:
        return false

    effect_id = target_effect_id
    playback_mode = mode
    play(
        entry.get_atlas(),
        entry.frame_table.frame_by_id,
        entry.frame_ids,
        Constants.ANIMATION_DEFAULT_SPEED,
        mode == PlaybackMode.LOOP
    )
    position = target_anchor
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    disable_guides()
    return true

func _on_playback_finished() -> void:
    effect_finished.emit(effect_id)
    if playback_mode == PlaybackMode.ONE_SHOT:
        queue_free()
