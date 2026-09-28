@tool
class_name MakeSkillCatalogDocument
extends RefCounted

const DEFAULT_PATH := "res://config.raw/技能.yaml"
const SUPPORTED_FORMAT := "sa-skill-catalog-v1"
const CONFIDENCE_VALUES := ["confirmed", "inferred", "unknown"]
const IMPLEMENTATION_VALUES := ["draft", "pending_test", "tested", "published"]
const LEGACY_IMPLEMENTATION_VALUES := ["unimplemented", "configured", "implemented"]
const CURATED_FIELDS := [
    "mechanicFamily",
    "firstVersion",
    "versionConfidence",
    "versionEvidence",
    "modernId",
    "implementationStatus",
    "usableBy",
]

var file_path := ""
var source_text := ""
var source_fingerprint := ""
var original_data: Dictionary = {}
var data: Dictionary = {}
var last_error := ""

var _entry_by_key: Dictionary = {}

func load_default_file() -> Error:
    return load_file(ProjectSettings.globalize_path(DEFAULT_PATH))

func load_file(path: String) -> Error:
    if not FileAccess.file_exists(path):
        return _fail("技能目录不存在: %s" % path, ERR_FILE_NOT_FOUND)
    return load_text(FileAccess.get_file_as_string(path), path)

func load_text(text: String, path := "") -> Error:
    var parsed := _parse_yaml(text, path if not path.is_empty() else "内存技能目录")
    if parsed.has("error"):
        return _fail(str(parsed["error"]), ERR_PARSE_ERROR)
    var root := parsed["data"] as Dictionary
    var validation_error := _validate(root)
    if not validation_error.is_empty():
        return _fail(validation_error, ERR_INVALID_DATA)
    file_path = path
    source_text = text
    source_fingerprint = text.sha256_text()
    original_data = root.duplicate(true)
    data = root.duplicate(true)
    _rebuild_index()
    last_error = ""
    return OK

func is_dirty() -> bool:
    return data != original_data

func has_external_change() -> bool:
    if file_path.is_empty() or not FileAccess.file_exists(file_path):
        return true
    return FileAccess.get_file_as_string(file_path).sha256_text() != source_fingerprint

func get_skills() -> Array:
    return data.get("skills", []) as Array

func get_document_status() -> String:
    return str(data.get("status", "draft"))

func set_document_status(status: String) -> Error:
    if status not in ["published", "draft"]:
        return _fail("技能目录顶层status必须是published或draft.", ERR_INVALID_PARAMETER)
    data["status"] = status
    last_error = ""
    return OK

func get_note() -> String:
    return str(data.get("note", ""))

func set_note(note: String) -> void:
    data["note"] = note

func get_entry(key: String) -> Dictionary:
    return _entry_by_key.get(key, {}) as Dictionary

func get_skill_entities() -> Array:
    var entries_by_entity: Dictionary = {}
    var entity_order: Array[String] = []
    for raw_entry in get_skills():
        var entry := raw_entry as Dictionary
        var entity_key := _entity_key_for_entry(entry)
        if not entries_by_entity.has(entity_key):
            entries_by_entity[entity_key] = []
            entity_order.append(entity_key)
        (entries_by_entity[entity_key] as Array).append(entry)
    var entities: Array = []
    for entity_key in entity_order:
        entities.append(_build_skill_entity(entity_key, entries_by_entity[entity_key] as Array))
    return entities

func get_skill_entity(identifier: String) -> Dictionary:
    for raw_entity in get_skill_entities():
        var entity := raw_entity as Dictionary
        if str(entity["key"]) == identifier:
            return entity
        for raw_entry in entity["entries"]:
            if str((raw_entry as Dictionary)["key"]) == identifier:
                return entity
    return {}

func has_modern_id(skill_id: int) -> bool:
    for raw_entity in get_skill_entities():
        var modern_id = (raw_entity as Dictionary).get("modernId")
        if modern_id is int and int(modern_id) == skill_id:
            return true
    return false

func set_entity_implementation_status(entity_key: String, status: String) -> Error:
    if status not in IMPLEMENTATION_VALUES:
        return _fail("技能状态必须是draft、pending_test、tested或published.", ERR_INVALID_PARAMETER)
    var entity := get_skill_entity(entity_key)
    if entity.is_empty():
        return _fail("技能实体不存在: %s" % entity_key, ERR_DOES_NOT_EXIST)
    if status == "published" and (entity.get("usableBy", []) as Array).is_empty():
        return _fail("已发布技能必须至少勾选角色或宠物: %s" % entity_key, ERR_INVALID_DATA)
    for raw_entry in entity["entries"]:
        var error := set_curated_value(
            str((raw_entry as Dictionary)["key"]),
            "implementationStatus",
            status
        )
        if error != OK:
            return error
    last_error = ""
    return OK

func set_entity_usable_by(entity_key: String, usable_by: Array[String]) -> Error:
    for value in usable_by:
        if value not in ["character", "pet"]:
            return _fail("技能可用主体只能是character或pet: %s" % value, ERR_INVALID_PARAMETER)
    var entity := get_skill_entity(entity_key)
    if entity.is_empty():
        return _fail("技能实体不存在: %s" % entity_key, ERR_DOES_NOT_EXIST)
    if usable_by.is_empty() and str(entity.get("implementationStatus", "")) == "published":
        return _fail("已发布技能必须至少勾选角色或宠物: %s" % entity_key, ERR_INVALID_DATA)
    for raw_entry in entity["entries"]:
        var error := set_curated_value(str((raw_entry as Dictionary)["key"]), "usableBy", usable_by)
        if error != OK:
            return error
    last_error = ""
    return OK

func assign_entity_modern_id(entity_key: String, skill_id: int) -> Error:
    if skill_id < 8_000_000 or skill_id > 9_999_999:
        return _fail("现代技能ID必须位于[8000000,9999999].", ERR_INVALID_PARAMETER)
    var entity := get_skill_entity(entity_key)
    if entity.is_empty():
        return _fail("技能实体不存在: %s" % entity_key, ERR_DOES_NOT_EXIST)
    if str((entity["primaryEntry"] as Dictionary).get("sourceSystem", "")) == "custom":
        var current_id = entity.get("modernId")
        if current_id is int and int(current_id) != skill_id:
            return _fail("编辑器新增技能的ID不可修改.", ERR_UNAUTHORIZED)
    for raw_other in get_skill_entities():
        var other := raw_other as Dictionary
        var other_id = other.get("modernId")
        if (
            other_id is int
            and int(other_id) == skill_id
            and str(other["key"]) != str(entity["key"])
        ):
            return _fail("现代技能ID已被其他技能使用: %d" % skill_id, ERR_ALREADY_EXISTS)
    for raw_entry in entity["entries"]:
        var error := set_curated_value(str((raw_entry as Dictionary)["key"]), "modernId", skill_id)
        if error != OK:
            return error
    last_error = ""
    return OK

func add_custom_skill(skill_id: int, name: String, description: String) -> Error:
    if skill_id < 8_000_000 or skill_id > 9_999_999:
        return _fail("现代技能ID必须位于[8000000,9999999].", ERR_INVALID_PARAMETER)
    if has_modern_id(skill_id):
        return _fail("现代技能ID已存在: %d" % skill_id, ERR_ALREADY_EXISTS)
    var cleaned_name := name.strip_edges()
    var cleaned_description := description.strip_edges()
    if cleaned_name.is_empty() or cleaned_description.is_empty():
        return _fail("技能名称和说明不能为空.", ERR_INVALID_PARAMETER)
    var key := "custom:%d" % skill_id
    if _entry_by_key.has(key):
        return _fail("技能目录稳定键已存在: %s" % key, ERR_ALREADY_EXISTS)
    var family_labels := data.get("familyLabels", {}) as Dictionary
    var family := "other" if family_labels.has("other") else str(family_labels.keys()[0])
    var version_order := data.get("versionOrder", []) as Array
    var first_version := "unknown" if "unknown" in version_order else str(version_order[0])
    var entry := {
        "key": key,
        "sourceSystem": "custom",
        "sourceOrder": get_skills().size() + 1,
        "legacyId": null,
        "modernId": skill_id,
        "name": cleaned_name,
        "rawName": cleaned_name,
        "description": cleaned_description,
        "handler": "",
        "mechanicFamily": family,
        "usableBy": [],
        "effective": true,
        "registrationStatus": "editor_created",
        "availability": [],
        "implementationStatus": "draft",
        "sourceRef": "Godot技能编辑器",
        "handlerEvidence": [],
        "firstVersion": first_version,
        "versionConfidence": "unknown",
        "versionEvidence": ["由技能编辑器新增, 尚待补充实现与版本证据."],
        "duplicate": {
            "duplicateId": false,
            "duplicateOrder": 1,
            "duplicateCount": 1,
        },
        "sourceData": {},
    }
    get_skills().append(entry)
    var source_labels := data.get("sourceLabels", {}) as Dictionary
    source_labels["custom"] = "自定义技能"
    data["sourceLabels"] = source_labels
    _rebuild_index()
    last_error = ""
    return OK

func remove_custom_skill(key: String) -> Error:
    var entry := get_entry(key)
    if entry.is_empty():
        return _fail("技能目录条目不存在: %s" % key, ERR_DOES_NOT_EXIST)
    if str(entry.get("sourceSystem", "")) != "custom":
        return _fail("只能移除本次编辑器新增的技能.", ERR_UNAUTHORIZED)
    return remove_skill_entity(key)

func remove_skill_entity(identifier: String) -> Error:
    var entity := get_skill_entity(identifier)
    if entity.is_empty():
        return _fail("技能实体不存在: %s" % identifier, ERR_DOES_NOT_EXIST)
    var removed_keys: Dictionary = {}
    for raw_entry in entity["entries"]:
        removed_keys[str((raw_entry as Dictionary)["key"])] = true
    var skills := get_skills()
    for index in range(skills.size() - 1, -1, -1):
        if removed_keys.has(str((skills[index] as Dictionary)["key"])):
            skills.remove_at(index)
    var has_custom_entry := false
    for raw_entry in skills:
        if str((raw_entry as Dictionary).get("sourceSystem", "")) == "custom":
            has_custom_entry = true
            break
    var original_labels := original_data.get("sourceLabels", {}) as Dictionary
    if not has_custom_entry and not original_labels.has("custom"):
        var source_labels := data.get("sourceLabels", {}) as Dictionary
        source_labels.erase("custom")
    _rebuild_index()
    last_error = ""
    return OK

func get_effective_value(entry: Dictionary, field: String, default_value = null):
    var curation = entry.get("curation")
    if curation is Dictionary and (curation as Dictionary).has(field):
        return (curation as Dictionary)[field]
    return entry.get(field, default_value)

static func visible_implementation_status(value) -> String:
    var status := str(value)
    match status:
        "implemented":
            return "published"
        "configured":
            return "pending_test"
        "unimplemented":
            return "draft"
        _:
            return status if status in IMPLEMENTATION_VALUES else "draft"

func set_curated_value(key: String, field: String, value) -> Error:
    if field not in CURATED_FIELDS:
        return _fail("不允许人工覆盖目录字段: %s" % field, ERR_UNAUTHORIZED)
    var entry := get_entry(key)
    if entry.is_empty():
        return _fail("技能目录条目不存在: %s" % key, ERR_DOES_NOT_EXIST)
    var value_error := _validate_curated_value(field, value, data)
    if not value_error.is_empty():
        return _fail(value_error, ERR_INVALID_PARAMETER)
    var curation := entry.get("curation", {}) as Dictionary
    if value == entry.get(field):
        curation.erase(field)
    else:
        curation[field] = value
    if curation.is_empty():
        entry.erase("curation")
    else:
        entry["curation"] = curation
    last_error = ""
    return OK

func refresh_statistics(runtime_ids: Array[int]) -> void:
    var statistics := {
        "totalRecords": get_skills().size(),
        "effectiveRecords": 0,
        "runtimeConfiguredRecords": 0,
        "petRuntimeReferenceSkills": 0,
        "petRuntimeMappedRecords": 0,
        "petRuntimeMappingCount": 0,
        "petRuntimeRemovedIds": [],
        "bySourceSystem": {},
        "byMechanicFamily": {},
        "byFirstVersion": {},
        "byVersionConfidence": {},
        "byRegistrationStatus": {},
        "byImplementationStatus": {},
    }
    var reference_configured_ids: Dictionary = {}
    var reference_removed_ids: Dictionary = {}
    for raw_entry in get_skills():
        var entry := raw_entry as Dictionary
        if bool(entry.get("effective", false)):
            statistics["effectiveRecords"] += 1
        var modern_id = get_effective_value(entry, "modernId")
        if modern_id is int and int(modern_id) in runtime_ids:
            statistics["runtimeConfiguredRecords"] += 1
        _increment_count(statistics["bySourceSystem"], str(entry.get("sourceSystem", "unknown")))
        _increment_count(statistics["byMechanicFamily"], str(get_effective_value(entry, "mechanicFamily", "unknown")))
        _increment_count(statistics["byFirstVersion"], str(get_effective_value(entry, "firstVersion", "unknown")))
        _increment_count(statistics["byVersionConfidence"], str(get_effective_value(entry, "versionConfidence", "unknown")))
        _increment_count(statistics["byRegistrationStatus"], str(entry.get("registrationStatus", "unknown")))
        _increment_count(
            statistics["byImplementationStatus"],
            visible_implementation_status(
                get_effective_value(entry, "implementationStatus", "unimplemented")
            )
        )
        var mappings = entry.get("modernMappings", [])
        if mappings is Array and not (mappings as Array).is_empty():
            statistics["petRuntimeMappedRecords"] += 1
            for raw_mapping in mappings:
                if raw_mapping is not Dictionary:
                    continue
                var mapping := raw_mapping as Dictionary
                var reference_id = mapping.get("modernId")
                if reference_id is not int:
                    continue
                statistics["petRuntimeMappingCount"] += 1
                if bool(mapping.get("referenceConfigured", false)):
                    reference_configured_ids[int(reference_id)] = true
                else:
                    reference_removed_ids[int(reference_id)] = true
    statistics["petRuntimeReferenceSkills"] = reference_configured_ids.size()
    var removed_ids: Array[int] = []
    for raw_id in reference_removed_ids.keys():
        removed_ids.append(int(raw_id))
    removed_ids.sort()
    statistics["petRuntimeRemovedIds"] = removed_ids
    data["statistics"] = statistics

func render() -> Dictionary:
    var validation_error := _validate(data)
    if not validation_error.is_empty():
        return {"error": validation_error}
    if not is_dirty():
        return {"text": source_text}
    var result = YAML.stringify(data)
    if result.has_error():
        return {"error": "技能目录序列化失败: %s" % result.get_error()}
    var text := str(result.get_data())
    if not text.ends_with("\n"):
        text += "\n"
    var parsed := _parse_yaml(text, file_path if not file_path.is_empty() else "内存技能目录")
    if parsed.has("error"):
        return parsed
    if parsed["data"] != data:
        return {"error": "技能目录序列化后与内存数据不一致, 已阻止保存."}
    return {"text": text}

func render_catalog_section() -> Dictionary:
    var validation_error := _validate(data)
    if not validation_error.is_empty():
        return {"error": validation_error}
    var catalog_data := data.duplicate(true)
    catalog_data.erase("runtimeSkills")
    var result = YAML.stringify(catalog_data)
    if result.has_error():
        return {"error": "技能RAW目录序列化失败: %s" % result.get_error()}
    var text := str(result.get_data())
    if not text.ends_with("\n"):
        text += "\n"
    return {"text": text}

func accept_saved(rendered_text: String) -> Error:
    return load_text(rendered_text, file_path)

func _validate(root: Dictionary) -> String:
    if root.get("format") != SUPPORTED_FORMAT:
        return "技能目录格式不受支持: %s" % str(root.get("format", ""))
    var status = root.get("status")
    if status is not String or str(status) not in ["published", "draft"]:
        return "技能目录顶层status必须是published或draft."
    if root.get("note") is not String:
        return "技能目录顶层note必须是字符串."
    var raw_skills = root.get("skills")
    if raw_skills is not Array or (raw_skills as Array).is_empty():
        return "技能目录缺少非空skills数组."
    var family_labels = root.get("familyLabels")
    var version_order = root.get("versionOrder")
    if (
        family_labels is not Dictionary
        or (family_labels as Dictionary).is_empty()
        or version_order is not Array
        or (version_order as Array).is_empty()
    ):
        return "技能目录缺少familyLabels或versionOrder."
    var keys: Dictionary = {}
    var non_custom_modern_ids: Dictionary = {}
    var custom_modern_ids: Dictionary = {}
    for raw_entry in raw_skills:
        if raw_entry is not Dictionary:
            return "技能目录条目不是对象."
        var entry := raw_entry as Dictionary
        var key := str(entry.get("key", "")).strip_edges()
        if key.is_empty():
            return "技能目录条目缺少稳定键."
        if keys.has(key):
            return "技能目录稳定键重复: %s" % key
        keys[key] = true
        for required_field in ["sourceSystem", "name", "mechanicFamily", "firstVersion"]:
            if not entry.has(required_field):
                return "技能目录条目缺少%s: %s" % [required_field, key]
        var curation = entry.get("curation", {})
        if curation is not Dictionary:
            return "技能目录curation必须是对象: %s" % key
        for raw_field in (curation as Dictionary).keys():
            var field := str(raw_field)
            if field not in CURATED_FIELDS:
                return "技能目录包含未知人工覆盖字段: %s.%s" % [key, field]
            var value_error := _validate_curated_value(field, (curation as Dictionary)[raw_field], root)
            if not value_error.is_empty():
                return "%s: %s" % [key, value_error]
        var effective_family := str(_value_from(entry, "mechanicFamily", ""))
        if not (family_labels as Dictionary).has(effective_family):
            return "技能目录功能分类不存在: %s.%s" % [key, effective_family]
        var confidence := str(_value_from(entry, "versionConfidence", ""))
        if confidence not in CONFIDENCE_VALUES:
            return "技能目录版本可信度非法: %s.%s" % [key, confidence]
        var implementation := str(_value_from(entry, "implementationStatus", ""))
        if implementation not in IMPLEMENTATION_VALUES and implementation not in LEGACY_IMPLEMENTATION_VALUES:
            return "技能目录实现状态非法: %s.%s" % [key, implementation]
        var modern_id = _value_from(entry, "modernId")
        if modern_id != null and (
            modern_id is not int
            or int(modern_id) < 8_000_000
            or int(modern_id) > 9_999_999
        ):
            return "技能目录现代技能ID非法: %s.%s" % [key, str(modern_id)]
        var original_price = entry.get("originalPrice")
        if original_price != null and (original_price is not int or int(original_price) < 0):
            return "技能目录原版价格必须是非负整数: %s.%s" % [key, str(original_price)]
        if str(entry.get("sourceSystem", "")) == "custom":
            if modern_id is not int:
                return "自定义技能缺少现代技能ID: %s" % key
            if key != "custom:%d" % int(modern_id):
                return "自定义技能稳定键与现代技能ID不一致: %s" % key
            if str(entry.get("name", "")).strip_edges().is_empty():
                return "自定义技能名称不能为空: %s" % key
            if str(entry.get("description", "")).strip_edges().is_empty():
                return "自定义技能说明不能为空: %s" % key
            if custom_modern_ids.has(int(modern_id)):
                return "自定义技能现代ID重复: %d" % int(modern_id)
            custom_modern_ids[int(modern_id)] = key
        elif modern_id is int:
            non_custom_modern_ids[int(modern_id)] = true
    for raw_id in custom_modern_ids:
        if non_custom_modern_ids.has(int(raw_id)):
            return "自定义技能现代ID与来源技能冲突: %d" % int(raw_id)
    return ""

func _validate_curated_value(field: String, value, root: Dictionary) -> String:
    match field:
        "mechanicFamily":
            var labels = root.get("familyLabels", {})
            if labels is not Dictionary or not (labels as Dictionary).has(str(value)):
                return "未知功能分类: %s" % str(value)
        "firstVersion":
            var versions = root.get("versionOrder", [])
            if versions is not Array or str(value) not in versions:
                return "未知版本: %s" % str(value)
        "versionConfidence":
            if str(value) not in CONFIDENCE_VALUES:
                return "版本可信度必须是confirmed、inferred或unknown."
        "versionEvidence":
            if value is not Array:
                return "版本证据必须是字符串数组."
            for evidence in value:
                if str(evidence).strip_edges().is_empty():
                    return "版本证据不能包含空字符串."
        "modernId":
            if value != null and (value is not int or int(value) < 8_000_000 or int(value) > 9_999_999):
                return "现代技能ID必须为空或位于[8000000,9999999]."
        "implementationStatus":
            if str(value) not in IMPLEMENTATION_VALUES and str(value) not in LEGACY_IMPLEMENTATION_VALUES:
                return "技能状态必须是draft、pending_test、tested或published."
        "usableBy":
            if value is not Array:
                return "可用主体必须是数组."
            var seen: Dictionary = {}
            for raw_subject in value:
                var subject := str(raw_subject)
                if subject not in ["character", "pet"]:
                    return "可用主体只能是character或pet."
                if seen.has(subject):
                    return "可用主体不能重复: %s" % subject
                seen[subject] = true
    return ""

func _rebuild_index() -> void:
    _entry_by_key.clear()
    for raw_entry in get_skills():
        var entry := raw_entry as Dictionary
        _entry_by_key[str(entry["key"])] = entry

func _entity_key_for_entry(entry: Dictionary) -> String:
    var modern_id = get_effective_value(entry, "modernId")
    if modern_id is int:
        return "id:%d" % int(modern_id)
    return "source:%s" % str(entry["key"])

func _build_skill_entity(entity_key: String, entries: Array) -> Dictionary:
    var primary := _select_primary_entry(entries)
    var modern_id = get_effective_value(primary, "modernId")
    var implementation_status := "draft"
    var implementation_rank := {
        "draft": 0,
        "pending_test": 1,
        "tested": 2,
        "published": 3,
    }
    var effective := false
    var usable_by: Array[String] = []
    var original_prices: Array[int] = []
    for raw_entry in entries:
        var entry := raw_entry as Dictionary
        effective = effective or bool(entry.get("effective", false))
        var original_price = entry.get("originalPrice")
        if original_price is int and int(original_price) not in original_prices:
            original_prices.append(int(original_price))
        for raw_subject in get_effective_value(entry, "usableBy", []):
            var subject := str(raw_subject)
            if subject in ["character", "pet"] and subject not in usable_by:
                usable_by.append(subject)
        var entry_status := visible_implementation_status(
            get_effective_value(entry, "implementationStatus", "draft")
        )
        if int(implementation_rank[entry_status]) > int(implementation_rank[implementation_status]):
            implementation_status = entry_status
    original_prices.sort()
    return {
        "key": entity_key,
        "entityKey": entity_key,
        "primaryKey": str(primary["key"]),
        "primaryEntry": primary,
        "modernId": modern_id,
        "name": str(primary.get("name", "")),
        "description": str(primary.get("description", "")),
        "originalPrices": original_prices,
        "mechanicFamily": str(get_effective_value(primary, "mechanicFamily", "other")),
        "firstVersion": str(get_effective_value(primary, "firstVersion", "unknown")),
        "versionConfidence": str(get_effective_value(primary, "versionConfidence", "unknown")),
        "versionEvidence": get_effective_value(primary, "versionEvidence", []),
        "implementationStatus": implementation_status,
        "sourceSystem": str(primary.get("sourceSystem", "unknown")),
        "usableBy": usable_by,
        "effective": effective,
        "entries": entries.duplicate(),
    }

func _select_primary_entry(entries: Array) -> Dictionary:
    for raw_entry in entries:
        var entry := raw_entry as Dictionary
        if str(entry.get("sourceSystem", "")) == "custom":
            return entry
    for raw_entry in entries:
        var entry := raw_entry as Dictionary
        if str(entry.get("sourceSystem", "")) == "base":
            return entry
    for raw_entry in entries:
        var entry := raw_entry as Dictionary
        if bool(entry.get("effective", false)):
            return entry
    return entries[0] as Dictionary

func _increment_count(counts: Dictionary, key: String) -> void:
    counts[key] = int(counts.get(key, 0)) + 1

func _value_from(entry: Dictionary, field: String, default_value = null):
    var curation = entry.get("curation")
    if curation is Dictionary and (curation as Dictionary).has(field):
        return (curation as Dictionary)[field]
    return entry.get(field, default_value)

func _parse_yaml(text: String, label: String) -> Dictionary:
    var result = YAML.parse(text)
    if result.has_error():
        return {"error": "YAML解析失败: %s, %s" % [label, result.get_error()]}
    var parsed_data = result.get_data()
    if parsed_data is not Dictionary:
        return {"error": "YAML根节点必须是对象: %s" % label}
    return {"data": parsed_data}

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
