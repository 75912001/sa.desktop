class_name CombatBowProjectile
extends CombatBallisticProjectile

const BODY_SPRITE_ID := 8762
const SHADOW_SPRITE_ID := 8778
const DIRECTION_FRAME_COUNT := 16

func launch(
    source_anchor: Vector2,
    target_anchor: Vector2,
    target_anchor_provider: Callable = Callable()
) -> bool:
    var body_entry = GCfgMgr.common_sprite_config.get_by_id(BODY_SPRITE_ID)
    var shadow_entry = GCfgMgr.common_sprite_config.get_by_id(SHADOW_SPRITE_ID)
    assert(body_entry != null, "弓箭体通用精灵配置不存在: sprite=%d." % BODY_SPRITE_ID)
    assert(shadow_entry != null, "弓箭影通用精灵配置不存在: sprite=%d." % SHADOW_SPRITE_ID)
    if body_entry == null or shadow_entry == null:
        return false
    assert(body_entry.frame_ids.size() == DIRECTION_FRAME_COUNT, "弓箭体必须包含16方向帧: count=%d." % body_entry.frame_ids.size())
    assert(shadow_entry.frame_ids.size() == DIRECTION_FRAME_COUNT, "弓箭影必须包含16方向帧: count=%d." % shadow_entry.frame_ids.size())
    if body_entry.frame_ids.size() != DIRECTION_FRAME_COUNT \
        or shadow_entry.frame_ids.size() != DIRECTION_FRAME_COUNT:
        return false

    direction_index = GCombatFormation.movement_direction_index(source_anchor, target_anchor)
    var direction_frame_index := direction_index >> 1
    return _launch_ballistic(
        source_anchor,
        target_anchor,
        body_entry,
        int(body_entry.frame_ids[direction_frame_index]),
        shadow_entry,
        int(shadow_entry.frame_ids[direction_frame_index]),
        target_anchor_provider
    )
