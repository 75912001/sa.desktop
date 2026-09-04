@tool
class_name MakeWeaponValidator
extends RefCounted

var last_error := ""

# 草稿始终显示完整发布阻止项, 但这些项不阻止草稿保存.
# published 条目必须没有任何阻止项, 才能保存目录或导出运行配置.
func get_publish_blockers(
    record: Dictionary,
    assets: MakeWeaponAssetCatalog
) -> Array[String]:
    var blockers: Array[String] = []
    var modern_id = record.get("modernId")
    if modern_id is not int:
        blockers.append("缺少现代武器ID.")
    var frame_id = record.get("frameId")
    if frame_id is not int:
        blockers.append("缺少帧ID.")
    if str(record.get("name", "")).strip_edges().is_empty():
        blockers.append("名称不能为空.")
    if int(record.get("legacyHitRight", 0)) != 0:
        blockers.append("legacyHitRight尚未接入运行配置, 当前原始值为%d." % int(record["legacyHitRight"]))
    if int(record.get("legacyNeglectGuard", 0)) != 0:
        blockers.append("legacyNeglectGuard尚未接入运行配置, 当前原始值为%d." % int(record["legacyNeglectGuard"]))
    if frame_id is int:
        if assets == null:
            blockers.append("武器资源索引尚未加载.")
        elif not assets.has_frame(str(record.get("weaponType", "")), int(frame_id)):
            blockers.append("对应武器图集中不存在帧%d." % int(frame_id))
    return blockers

func validate_catalog_for_save(
    catalog: MakeWeaponCatalogDocument,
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
            errors.append("%s: %s" % [str(record.get("key", "")), blocker])
    return errors

func validate_catalog_for_export(
    catalog: MakeWeaponCatalogDocument,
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
