@tool
class_name MakeWeaponValidator
extends RefCounted

var last_error := ""

# 草稿不执行业务完整性校验; 切换为published时一次性显示全部发布阻止项.
# published条目必须没有任何阻止项, 才能保存目录或导出运行配置.
func get_publish_blockers(
    record: Dictionary,
    assets: MakeWeaponAssetCatalog
) -> Array[String]:
    var blockers: Array[String] = []
    var id = record.get("id")
    if id is not int:
        blockers.append("缺少武器ID.")
    elif not MakeWeaponSchema.is_id_in_type(int(id), str(record.get("weaponType", ""))):
        blockers.append("武器ID不属于当前类型区间.")
    var id_tier = record.get("idTier")
    if id_tier is not int or int(id_tier) < 0 or int(id_tier) > 99:
        blockers.append("武器等级必须是[0,99]整数.")
    var original_id = record.get("originalId")
    if original_id != null and (original_id is not int or int(original_id) < 0):
        blockers.append("originalId必须是非负整数或null.")
    var frame_id = record.get("frameId")
    if frame_id is not int:
        blockers.append("缺少帧ID.")
    elif int(frame_id) <= 0:
        blockers.append("frameId必须是正整数.")
    if str(record.get("name", "")).strip_edges().is_empty():
        blockers.append("名称不能为空.")
    if int(record.get("legacyHitRight", 0)) != 0:
        blockers.append("legacyHitRight尚未接入运行配置, 当前原始值为%d." % int(record["legacyHitRight"]))
    if int(record.get("legacyNeglectGuard", 0)) != 0:
        blockers.append("legacyNeglectGuard尚未接入运行配置, 当前原始值为%d." % int(record["legacyNeglectGuard"]))
    for field in MakeWeaponSchema.NON_NEGATIVE_FIELDS:
        if int(record.get(field, 0)) < 0:
            blockers.append("%s不能为负数." % field)
    for field in MakeWeaponSchema.RANGE_FIELDS:
        var range_value = record.get(field)
        if range_value is not Array or (range_value as Array).size() != 2:
            blockers.append("%s必须是包含最小值和最大值的二元素数组." % field)
            continue
        if range_value[0] is not int or range_value[1] is not int:
            blockers.append("%s的最小值和最大值必须是整数." % field)
            continue
        if field in MakeWeaponSchema.NON_NEGATIVE_RANGE_FIELDS and (
            int(range_value[0]) < 0 or int(range_value[1]) < 0
        ):
            blockers.append("%s不能为负数." % field)
        if int(range_value[0]) > int(range_value[1]):
            blockers.append("%s范围无效: min=%d, max=%d." % [
                str(MakeWeaponSchema.FIELD_LABELS[field]),
                int(range_value[0]),
                int(range_value[1]),
            ])
    if int(record.get("profession", 0)) > 3:
        blockers.append("profession必须位于[0,3].")
    if int(record.get("elementType", 0)) > 4:
        blockers.append("elementType必须位于[0,4].")
    if not MakeWeaponSchema.is_element_value_valid(
        int(record.get("elementType", 0)), int(record.get("elementValue", 0))
    ):
        blockers.append("无元素时elementValue必须为0; 非无元素时必须是[10,100]内10的整数倍.")
    if int(record.get("magicId", 0)) == 0 and int(record.get("magicMp", 0)) != 0:
        blockers.append("无附带魔法时magicMp必须为0.")
    if frame_id is int:
        if assets == null:
            blockers.append("武器资源索引尚未加载.")
        elif not assets.has_frame(str(record.get("weaponType", "")), int(frame_id)):
            blockers.append("对应武器图集中不存在帧%d." % int(frame_id))
    return blockers

func validate_catalog_for_save(
    catalog,
    assets: MakeWeaponAssetCatalog
) -> Array[String]:
    var errors: Array[String] = []
    if catalog == null:
        return ["武器目录文档为空."]
    for raw_record in catalog.get_records():
        var record := raw_record as Dictionary
        if str(record.get("status", "")) != "published":
            continue
        for blocker in get_publish_blockers(record, assets):
            errors.append("%s: %s" % [catalog.get_record_identity(record), blocker])
    return errors

func validate_catalog_for_export(
    catalog,
    assets: MakeWeaponAssetCatalog
) -> Array[String]:
    var errors := validate_catalog_for_save(catalog, assets)
    if catalog == null:
        return errors
    var published_count_by_type: Dictionary = {}
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        published_count_by_type[weapon_type] = 0
    for raw_record in catalog.get_records():
        var record := raw_record as Dictionary
        if str(record.get("status", "")) == "published":
            var weapon_type := str(record.get("weaponType", ""))
            published_count_by_type[weapon_type] = int(published_count_by_type.get(weapon_type, 0)) + 1
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        if int(published_count_by_type[weapon_type]) == 0:
            errors.append("%s没有任何已发布武器." % MakeWeaponSchema.type_label(weapon_type))
    return errors

func can_publish(
    record: Dictionary,
    assets: MakeWeaponAssetCatalog
) -> bool:
    var blockers := get_publish_blockers(record, assets)
    if blockers.is_empty():
        last_error = ""
        return true
    last_error = "\n".join(blockers)
    return false
