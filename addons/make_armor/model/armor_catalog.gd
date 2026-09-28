@tool
class_name MakeArmorCatalog
extends RefCounted

const FORMAT := MakeArmorSchema.CATALOG_FORMAT
const LEGACY_FORMAT := "sa-armor-catalog-v1"
const DEFAULT_PATH := MakeArmorSchema.META_PATH
const PREVIEW_PREFIX := "res://addons/make_armor/assets/previews/"
const MATERIAL_FIELDS := [
    "ingname0", "ingvalue0", "ingname1", "ingvalue1", "ingname2", "ingvalue2",
    "ingname3", "ingvalue3", "ingname4", "ingvalue4",
]
const TEXT_FIELDS := [
    "分类", "匹配状态", "name", "secretname", "effectstring", "argument", "acode",
    "initfunc", "usefunc", "attachfunc", "detachfunc", "dropfunc", "pickupfunc",
    "relifefunc", "arr", "seqce", "iapi",
]

var data: Dictionary = {}
var file_path := ""
var source_fingerprint := ""
var last_error := ""
var _source_paths: Dictionary = {}
var _source_fingerprints: Dictionary = {}

var _record_by_key: Dictionary = {}
var _saved_record_by_key: Dictionary = {}
var _saved_next_custom_key := 1
var _changed_keys: Dictionary = {}
var _columns_by_name: Dictionary = {}
var _keys_by_original_id: Dictionary = {}
var _key_by_modern_id: Dictionary = {}
var _published_count := 0
var _search_by_key: Dictionary = {}

# 原版 ID 存在重复和空值, 使用工作表/行号组成的稳定键定位记录.
# 单元格保持原始字符串、整数和缺省状态, 不在资料迁移时套用运行配置的默认值.
func load_default_files() -> Error:
    return load_files(MakeArmorSchema.catalog_paths())

func load_files(paths: Dictionary) -> Error:
    var meta_path := str(paths.get("meta", ""))
    if meta_path.is_empty():
        return _fail("缺少装备清单路径.", ERR_INVALID_PARAMETER)
    var meta_result := _parse_file(meta_path, "装备清单")
    if meta_result.has("error"):
        return _fail(str(meta_result["error"]), int(meta_result["code"]))
    var candidate = meta_result["data"]
    var meta_error := _validate_meta(candidate)
    if not meta_error.is_empty():
        return _fail(meta_error, ERR_INVALID_DATA)
    candidate = (candidate as Dictionary).duplicate(true)
    candidate["records"] = []
    candidate["fieldTargets"] = {}
    var source_paths := {"meta": str(meta_result["path"])}
    var source_fingerprints := {"meta": str(meta_result["text"]).sha256_text()}
    for armor_type in MakeArmorSchema.ARMOR_TYPE_ORDER:
        var type_path := str(paths.get(armor_type, ""))
        if type_path.is_empty():
            return _fail("缺少装备类型目录路径: %s" % armor_type, ERR_INVALID_PARAMETER)
        var type_result := _parse_file(type_path, "%s装备目录" % MakeArmorSchema.type_label(armor_type))
        if type_result.has("error"):
            return _fail(str(type_result["error"]), int(type_result["code"]))
        var type_root = type_result["data"]
        var type_error := _validate_type_file(type_root, armor_type)
        if not type_error.is_empty():
            return _fail(type_error, ERR_INVALID_DATA)
        candidate["fieldTargets"][armor_type] = _normalize_field_targets(type_root.get("field_targets"))
        for record in type_root["records"]:
            if not (record as Dictionary).has("idTier"):
                record["idTier"] = 0
            var category := value_text((record as Dictionary)["values"].get("分类"))
            if MakeArmorSchema.type_for_category(category) != armor_type:
                return _fail("装备记录 %s 的分类不属于 %s 文件." % [record["key"], armor_type], ERR_INVALID_DATA)
            candidate["records"].append((record as Dictionary).duplicate(true))
        source_paths[armor_type] = str(type_result["path"])
        source_fingerprints[armor_type] = str(type_result["text"]).sha256_text()
    var error := _validate_structure(candidate)
    if not error.is_empty():
        return _fail(error, ERR_INVALID_DATA)
    data = candidate
    file_path = str(source_paths["meta"])
    _source_paths = source_paths
    _source_fingerprints = source_fingerprints
    _initialize_loaded_state()
    last_error = ""
    return OK

# 只读取一个装备类型及公共元数据, 供任务等只读引用方按需建立运行候选,
# 避免为了首饰名称和图标加载其余八类大型RAW文件.
func load_type_files(armor_type: String, paths := MakeArmorSchema.catalog_paths()) -> Error:
    if armor_type not in MakeArmorSchema.ARMOR_TYPE_ORDER:
        return _fail("装备目录类型无效: %s" % armor_type, ERR_INVALID_PARAMETER)
    var meta_path := str(paths.get("meta", ""))
    var type_path := str(paths.get(armor_type, ""))
    if meta_path.is_empty() or type_path.is_empty():
        return _fail("缺少%s装备目录路径." % MakeArmorSchema.type_label(armor_type), ERR_INVALID_PARAMETER)
    var meta_result := _parse_file(meta_path, "装备清单")
    if meta_result.has("error"):
        return _fail(str(meta_result["error"]), int(meta_result["code"]))
    var candidate = meta_result["data"]
    var meta_error := _validate_meta(candidate)
    if not meta_error.is_empty():
        return _fail(meta_error, ERR_INVALID_DATA)
    var type_result := _parse_file(type_path, "%s装备目录" % MakeArmorSchema.type_label(armor_type))
    if type_result.has("error"):
        return _fail(str(type_result["error"]), int(type_result["code"]))
    var type_root = type_result["data"]
    var type_error := _validate_type_file(type_root, armor_type)
    if not type_error.is_empty():
        return _fail(type_error, ERR_INVALID_DATA)
    candidate = (candidate as Dictionary).duplicate(true)
    candidate["records"] = []
    candidate["fieldTargets"] = {}
    for current_type in MakeArmorSchema.ARMOR_TYPE_ORDER:
        candidate["fieldTargets"][current_type] = MakeArmorSchema.default_field_targets()
    candidate["fieldTargets"][armor_type] = _normalize_field_targets(type_root.get("field_targets"))
    for record in type_root["records"]:
        if not (record as Dictionary).has("idTier"):
            record["idTier"] = 0
        var category := value_text((record as Dictionary)["values"].get("分类"))
        if MakeArmorSchema.type_for_category(category) != armor_type:
            return _fail("装备记录 %s 的分类不属于 %s 文件." % [record["key"], armor_type], ERR_INVALID_DATA)
        candidate["records"].append((record as Dictionary).duplicate(true))
    var error := _validate_structure(candidate)
    if not error.is_empty():
        return _fail(error, ERR_INVALID_DATA)
    data = candidate
    file_path = str(meta_result["path"])
    _source_paths = {"meta": str(meta_result["path"]), armor_type: str(type_result["path"])}
    _source_fingerprints = {
        "meta": str(meta_result["text"]).sha256_text(),
        armor_type: str(type_result["text"]).sha256_text(),
    }
    _initialize_loaded_state()
    last_error = ""
    return OK

# 旧单文件入口仅供一次性迁移和测试夹具使用; 正式编辑器始终调用 load_default_files().
func load_file(path := DEFAULT_PATH) -> Error:
    var absolute_path := ProjectSettings.globalize_path(path)
    if not FileAccess.file_exists(absolute_path):
        return _fail("装备目录不存在: %s" % absolute_path, ERR_FILE_NOT_FOUND)
    return load_text(FileAccess.get_file_as_string(absolute_path), absolute_path)

func load_text(text: String, path := "") -> Error:
    var result = YAML.parse(text)
    if result.has_error():
        return _fail("装备目录 YAML 解析失败: %s" % result.get_error(), ERR_PARSE_ERROR)
    var candidate = result.get_data()
    if candidate is Dictionary and candidate.get("format") == LEGACY_FORMAT:
        candidate = (candidate as Dictionary).duplicate(true)
        candidate["format"] = FORMAT
        for record in candidate.get("records", []):
            if not (record as Dictionary).has("status"):
                record["status"] = "draft"
    if candidate is Dictionary and not candidate.has("fieldTargets"):
        candidate["fieldTargets"] = {}
        for armor_type in MakeArmorSchema.ARMOR_TYPE_ORDER:
            candidate["fieldTargets"][armor_type] = MakeArmorSchema.default_field_targets()
    if candidate is Dictionary:
        for record in candidate.get("records", []):
            if not (record as Dictionary).has("idTier"):
                record["idTier"] = 0
    var error := _validate_structure(candidate)
    if not error.is_empty():
        return _fail(error, ERR_INVALID_DATA)
    data = candidate
    file_path = path
    _source_paths = {"legacy": path}
    _source_fingerprints = {"legacy": text.sha256_text()}
    _initialize_loaded_state()
    last_error = ""
    return OK

func _initialize_loaded_state() -> void:
    _columns_by_name.clear()
    for column in data["columns"]:
        _columns_by_name[str(column["name"])] = column
    _rebuild_indexes()
    _accept_current_as_saved()

func get_records() -> Array:
    return data.get("records", []) as Array

func get_record(key: String) -> Dictionary:
    return _record_by_key.get(key, {}) as Dictionary

func get_modern_id_owner(modern_id: int) -> String:
    return str(_key_by_modern_id.get(modern_id, ""))

func get_published_count() -> int:
    return _published_count

func get_sheets() -> Array:
    return data.get("sheets", []) as Array

func get_columns() -> Array:
    return data.get("columns", []) as Array

func get_armor_types() -> Array:
    return MakeArmorSchema.ARMOR_TYPE_ORDER

func get_record_type(record: Dictionary) -> String:
    return MakeArmorSchema.type_for_category(value_text(record.get("values", {}).get("分类")))

func get_field_target(armor_type: String, field: String) -> String:
    if not MakeArmorSchema.is_field_target_configurable(field):
        return MakeArmorSchema.field_target(field)
    return str(data.get("fieldTargets", {}).get(armor_type, {}).get(
        field, MakeArmorSchema.default_field_targets().get(field, MakeArmorSchema.TARGET_BOTH)
    ))

func set_field_target(armor_type: String, field: String, target: String) -> Error:
    if armor_type not in MakeArmorSchema.ARMOR_TYPE_ORDER or not MakeArmorSchema.is_field_target_configurable(field):
        return _fail("装备字段导出归属无效: %s.%s" % [armor_type, field], ERR_INVALID_PARAMETER)
    if target not in [MakeArmorSchema.TARGET_CLIENT, MakeArmorSchema.TARGET_SERVER, MakeArmorSchema.TARGET_BOTH]:
        return _fail("装备字段导出归属必须是client/server/both.", ERR_INVALID_PARAMETER)
    if get_field_target(armor_type, field) == target:
        last_error = ""
        return OK
    data["fieldTargets"][armor_type][field] = target
    _changed_keys["field_targets:%s" % armor_type] = true
    last_error = ""
    return OK

func is_dirty() -> bool:
    return not _changed_keys.is_empty() or int(data.get("nextCustomKey", 1)) != _saved_next_custom_key

func has_external_change() -> bool:
    if _source_paths.is_empty():
        return true
    for source_key in _source_paths:
        var path := str(_source_paths[source_key])
        if path.is_empty() or not FileAccess.file_exists(path):
            return true
        if FileAccess.get_file_as_string(path).sha256_text() != str(_source_fingerprints.get(source_key, "")):
            return true
    return false

func accept_saved(text: String) -> void:
    _source_fingerprints = {"legacy": text.sha256_text()}
    source_fingerprint = text.sha256_text()
    _accept_current_as_saved()

func accept_saved_files(text_by_source: Dictionary, paths_by_source: Dictionary) -> void:
    _source_paths = paths_by_source.duplicate()
    _source_fingerprints.clear()
    for source_key in text_by_source:
        _source_fingerprints[source_key] = str(text_by_source[source_key]).sha256_text()
    file_path = str(_source_paths.get("meta", ""))
    source_fingerprint = str(_source_fingerprints.get("meta", ""))
    _accept_current_as_saved()

func get_source_paths() -> Dictionary:
    return _source_paths.duplicate()

func _accept_current_as_saved() -> void:
    source_fingerprint = str(_source_fingerprints.get("meta", _source_fingerprints.get("legacy", "")))
    _saved_record_by_key.clear()
    for record in get_records():
        _saved_record_by_key[str(record["key"])] = record.duplicate(true)
    _saved_next_custom_key = int(data["nextCustomKey"])
    _changed_keys.clear()

func get_categories() -> Array[String]:
    var categories: Dictionary = {}
    for record in get_records():
        var category := value_text(record["values"].get("分类"))
        if not category.is_empty():
            categories[category] = true
    var result: Array[String] = []
    for category in categories:
        result.append(str(category))
    result.sort()
    return result

# 搜索缓存随已应用的编辑更新, 左侧列表一次显示当前筛选的全部记录.
func find_records(query := "", armor_type := "", category := "", id_filter := 0, status := "") -> Array:
    var result: Array = []
    var needle := query.strip_edges().to_lower()
    for record in get_records():
        var values: Dictionary = record["values"]
        if not armor_type.is_empty() and get_record_type(record) != armor_type:
            continue
        if not category.is_empty() and value_text(values.get("分类")) != category:
            continue
        var has_id := not value_text(values.get("id")).is_empty()
        if (id_filter == 1 and not has_id) or (id_filter == 2 and has_id):
            continue
        if not status.is_empty() and str(record.get("status", "draft")) != status:
            continue
        if not needle.is_empty() and not str(_search_by_key[record["key"]]).contains(needle):
            continue
        result.append(record)
    return result

# 表单一次提交完整候选, 先校验改动字段, 再改变目录内存.
# 未触碰的原版异常范围仍作为调研资料保留, 不阻止编辑其他字段.
func apply_values(key: String, values: Dictionary) -> Error:
    return apply_record(key, values, get_record(key).get("modernId"))

# ID 与原表字段作为一次编辑提交, 避免 ID 校验失败后留下半次表单修改.
func apply_record(key: String, values: Dictionary, modern_id, accessory_type = null, id_tier = null) -> Error:
    var record := get_record(key)
    if record.is_empty():
        return _fail("装备记录不存在: %s" % key, ERR_DOES_NOT_EXIST)
    var candidate := record.duplicate(true)
    candidate["values"] = values.duplicate(true)
    if value_text(candidate["values"].get("分类")) != value_text(record["values"].get("分类")):
        return _fail("装备分类由当前页签固定, 不能在表单中修改.", ERR_UNAUTHORIZED)
    if accessory_type != null:
        candidate["accessoryType"] = accessory_type
    if is_accessory_record(candidate) and not candidate.has("accessoryType"):
        candidate["accessoryType"] = 0
    if id_tier != null:
        candidate["idTier"] = id_tier
    var tier_error := _id_tier_error(candidate.get("idTier"))
    if not tier_error.is_empty():
        return _fail(tier_error, ERR_INVALID_DATA)
    var type_error := accessory_type_error(candidate)
    if not type_error.is_empty():
        return _fail(type_error, ERR_INVALID_DATA)
    var id_error := MakeArmorRuntime.modern_id_error(modern_id, candidate)
    if not id_error.is_empty():
        return _fail(id_error, ERR_INVALID_DATA)
    if modern_id is int:
        var owner := get_modern_id_owner(int(modern_id))
        if not owner.is_empty() and owner != key:
            return _fail("装备 ID %d 已被 %s 使用." % [int(modern_id), owner], ERR_ALREADY_EXISTS)
    for field in values:
        if not _columns_by_name.has(field) or str(field) == "帧图片":
            return _fail("未知或不可编辑的装备字段: %s" % field, ERR_INVALID_PARAMETER)
        var value = values[field]
        if value is not String and value is not int:
            return _fail("装备字段必须是字符串或整数: %s" % field, ERR_INVALID_DATA)
        var previous_value = record["values"].get(field)
        if typeof(value) == typeof(previous_value) and value == previous_value:
            continue
        if str(field) not in TEXT_FIELDS and not value_text(value).is_valid_int():
            return _fail("字段 %s 必须填写整数或留空." % field, ERR_INVALID_DATA)
        if str(field) in ["id", "帧ID"] and int(value) <= 0:
            return _fail("字段 %s 必须大于 0 或留空." % field, ERR_INVALID_DATA)
    if modern_id != null or candidate.has("modernId"):
        candidate["modernId"] = modern_id
    if candidate == record:
        last_error = ""
        return OK
    if str(candidate.get("status", "draft")) == "published":
        var blockers := MakeArmorRuntime.new().get_publish_blockers(self, candidate)
        if not blockers.is_empty():
            return _fail("已发布装备未通过校验, 可先撤回发布再编辑:\n" + "\n".join(blockers), ERR_INVALID_DATA)
    _apply_change(record, candidate, get_records().find(record), int(data["nextCustomKey"]))
    last_error = ""
    return OK

# 发布和草稿状态只改变目录内存, 与保存RAW、导出C/S分别执行.
func set_status(key: String, status: String) -> Error:
    if status not in ["published", "draft"]:
        return _fail("装备状态必须是 published 或 draft.", ERR_INVALID_PARAMETER)
    return set_published(key, status == "published")

# 批量状态修改先校验全部记录, 再统一改状态和重建索引, 避免逐条操作反复扫描整份目录.
func set_status_batch(keys: PackedStringArray, status: String) -> Error:
    if status not in ["published", "draft"]:
        return _fail("装备状态必须是 published 或 draft.", ERR_INVALID_PARAMETER)
    var unique_keys: Dictionary = {}
    var runtime := MakeArmorRuntime.new()
    for key in keys:
        if unique_keys.has(key):
            continue
        var record := get_record(key)
        if record.is_empty():
            return _fail("装备记录不存在: %s" % key, ERR_DOES_NOT_EXIST)
        if status == "published":
            var blockers := runtime.get_publish_blockers(self, record)
            if not blockers.is_empty():
                return _fail("装备尚不能发布: %s\n%s" % [key, "\n".join(blockers)], ERR_INVALID_DATA)
        unique_keys[key] = true
    for key in unique_keys:
        var record := get_record(str(key))
        record["status"] = status
    _rebuild_indexes()
    for key in unique_keys:
        if get_record(str(key)) == (_saved_record_by_key.get(str(key), {}) as Dictionary):
            _changed_keys.erase(str(key))
        else:
            _changed_keys[str(key)] = true
    last_error = ""
    return OK

func set_published(key: String, published: bool) -> Error:
    var record := get_record(key)
    if record.is_empty():
        return _fail("装备记录不存在: %s" % key, ERR_DOES_NOT_EXIST)
    var status := "published" if published else "draft"
    if str(record.get("status", "draft")) == status:
        last_error = ""
        return OK
    if published:
        var blockers := MakeArmorRuntime.new().get_publish_blockers(self, record)
        if not blockers.is_empty():
            return _fail("装备尚不能发布:\n" + "\n".join(blockers), ERR_INVALID_DATA)
    var candidate := record.duplicate(true)
    candidate["status"] = status
    _apply_change(record, candidate, get_records().find(record), int(data["nextCustomKey"]))
    last_error = ""
    return OK

func add_record(armor_type: String) -> Dictionary:
    if armor_type not in MakeArmorSchema.ARMOR_TYPE_ORDER:
        _fail("新增装备的类型无效: %s" % armor_type, ERR_INVALID_PARAMETER)
        return {}
    var sequence := int(data["nextCustomKey"])
    var record := {
        "key": "custom:%d" % sequence,
        "status": "draft",
        "idTier": 0,
        "sheet": MakeArmorSchema.default_sheet(armor_type),
        "sourceRow": 0,
        "values": {"分类": MakeArmorSchema.default_category(armor_type)},
    }
    if armor_type == "accessory":
        record["accessoryType"] = 0
    _apply_change({}, record, get_records().size(), sequence + 1)
    last_error = ""
    return record

func remove_record(key: String) -> Error:
    var record := get_record(key)
    if record.is_empty():
        return _fail("待删除的装备记录不存在: %s" % key, ERR_DOES_NOT_EXIST)
    _apply_change(record, {}, get_records().find(record), int(data["nextCustomKey"]))
    last_error = ""
    return OK

func get_record_issues(key: String) -> PackedStringArray:
    var record := get_record(key)
    var issues := PackedStringArray()
    if record.is_empty():
        return issues
    var values: Dictionary = record["values"]
    if is_accessory_record(record) and not AccessoryRules.is_valid(int(record.get("accessoryType", 0))):
        issues.append("首饰类型尚未确认, 请选择类型后再配置 ID 和发布.")
    var original_id := value_text(values.get("id"))
    if original_id.is_empty():
        issues.append("没有原版道具 ID, 当前保留为资源资料.")
    elif (_keys_by_original_id.get(original_id, []) as Array).size() > 1:
        issues.append("原版 ID %s 有多条来源记录, 请按来源行核对." % original_id)
    var frame_id := value_text(values.get("帧ID"))
    if not data["frames"].has(frame_id):
        issues.append("帧 ID 没有对应的已迁移图片.")
    if value_text(values.get("分类")).contains("未确定"):
        issues.append("原表分类尚未确定.")
    for field in values:
        var name := str(field)
        if name.ends_with("_min"):
            var maximum_name := name.trim_suffix("_min") + "_max"
            if (
                values.has(maximum_name)
                and value_text(values[field]).is_valid_int()
                and value_text(values[maximum_name]).is_valid_int()
                and int(values[field]) > int(values[maximum_name])
            ):
                issues.append("原始范围 %s=%s, %s=%s 需要核对." % [
                    name, values[field], maximum_name, values[maximum_name],
                ])
    return issues

func render() -> Dictionary:
    var error := _validate_structure(data)
    if not error.is_empty():
        return {"error": error}
    var lines := PackedStringArray()
    for field in ["format", "sourceWorkbook", "sourceSha256", "nextCustomKey"]:
        lines.append("%s: %s" % [field, JSON.stringify(data[field])])
    lines.append("fieldTargets: %s" % JSON.stringify(data["fieldTargets"]))
    lines.append("sheets:")
    for sheet in get_sheets():
        lines.append("  - %s" % JSON.stringify(sheet))
    lines.append("columns:")
    for column in get_columns():
        lines.append("  - name: %s" % JSON.stringify(column["name"]))
        lines.append("    description: %s" % JSON.stringify(column["description"]))
    lines.append("frames:")
    for frame_id in data["frames"]:
        lines.append("  %s:" % JSON.stringify(frame_id))
        var resource: Dictionary = data["frames"][frame_id]
        if resource.has("atlas"):
            lines.append("    atlas: %s" % JSON.stringify(resource["atlas"]))
        else:
            lines.append("    path: %s" % JSON.stringify(resource["path"]))
            lines.append("    sha256: %s" % JSON.stringify(resource["sha256"]))
    lines.append("records:%s" % (" []" if get_records().is_empty() else ""))
    for record in get_records():
        lines.append("  - key: %s" % JSON.stringify(record["key"]))
        if record.has("modernId"):
            lines.append("    modernId: %s" % JSON.stringify(record["modernId"]))
        if record.has("status"):
            lines.append("    status: %s" % JSON.stringify(record["status"]))
        lines.append("    idTier: %d" % int(record.get("idTier", 0)))
        if record.has("accessoryType"):
            lines.append("    accessoryType: %d" % int(record["accessoryType"]))
        lines.append("    sheet: %s" % JSON.stringify(record["sheet"]))
        lines.append("    sourceRow: %d" % int(record["sourceRow"]))
        var values: Dictionary = record["values"]
        lines.append("    values:%s" % (" {}" if values.is_empty() else ""))
        for column in get_columns():
            var field := str(column["name"])
            if values.has(field):
                lines.append("      %s: %s" % [JSON.stringify(field), JSON.stringify(values[field])])
    var text := "\n".join(lines) + "\n"
    var parsed = YAML.parse(text)
    if parsed.has_error() or parsed.get_data() != data:
        return {"error": "装备目录序列化后数据不一致, 已取消保存."}
    return {"text": text}

func render_files(paths := MakeArmorSchema.catalog_paths()) -> Dictionary:
    var error := _validate_structure(data)
    if not error.is_empty():
        return {"error": error}
    var meta: Dictionary = {}
    for field in ["format", "sourceWorkbook", "sourceSha256", "nextCustomKey", "sheets", "columns", "frames"]:
        meta[field] = data[field]
    var outputs: Dictionary = {}
    var meta_text := _render_meta(meta)
    var meta_check = YAML.parse(meta_text)
    if meta_check.has_error() or meta_check.get_data() != meta:
        return {"error": "装备清单序列化后数据不一致, 已取消保存."}
    outputs["meta"] = {
        "target": ProjectSettings.globalize_path(str(paths["meta"])).simplify_path(),
        "text": meta_text,
        "data": meta,
    }
    for armor_type in MakeArmorSchema.ARMOR_TYPE_ORDER:
        var records: Array = []
        for record in get_records():
            if get_record_type(record) == armor_type:
                records.append(record)
        var type_root := {
            "format": MakeArmorSchema.TYPE_FORMAT,
            "armorType": armor_type,
            "field_targets": data["fieldTargets"][armor_type],
            "records": records,
        }
        var type_text := _render_type_file(type_root)
        var type_check = YAML.parse(type_text)
        if type_check.has_error() or type_check.get_data() != type_root:
            return {"error": "%s装备目录序列化后数据不一致, 已取消保存." % MakeArmorSchema.type_label(armor_type)}
        outputs[armor_type] = {
            "target": ProjectSettings.globalize_path(str(paths[armor_type])).simplify_path(),
            "text": type_text,
            "data": type_root,
        }
    return {"outputs": outputs}

func _render_meta(meta: Dictionary) -> String:
    var lines := PackedStringArray([
        "# 装备资料清单, 由 Godot make_armor 编辑器维护.",
        "# 七类装备保存在道具.装备.<类型>.yaml, 其他资料保存在 item.armor.<类型>.yaml.",
    ])
    for field in ["format", "sourceWorkbook", "sourceSha256", "nextCustomKey"]:
        lines.append("%s: %s" % [field, JSON.stringify(meta[field])])
    lines.append("sheets:")
    for sheet in meta["sheets"]:
        lines.append("  - %s" % JSON.stringify(sheet))
    lines.append("columns:")
    for column in meta["columns"]:
        lines.append("  - name: %s" % JSON.stringify(column["name"]))
        lines.append("    description: %s" % JSON.stringify(column["description"]))
    lines.append("frames:")
    for frame_id in meta["frames"]:
        lines.append("  %s:" % JSON.stringify(frame_id))
        var resource: Dictionary = meta["frames"][frame_id]
        if resource.has("atlas"):
            lines.append("    atlas: %s" % JSON.stringify(resource["atlas"]))
        else:
            lines.append("    path: %s" % JSON.stringify(resource["path"]))
            lines.append("    sha256: %s" % JSON.stringify(resource["sha256"]))
    return "\n".join(lines) + "\n"

func _render_type_file(root: Dictionary) -> String:
    var armor_type := str(root["armorType"])
    var lines := PackedStringArray([
        "# %s装备资料, 由 Godot make_armor 编辑器维护." % MakeArmorSchema.type_label(armor_type),
        "# status 只允许 published 或 draft; 删除通过编辑器从本文件移除.",
        "format: %s" % JSON.stringify(root["format"]),
        "armorType: %s" % JSON.stringify(armor_type),
        "field_targets:",
    ])
    for field in root["field_targets"]:
        lines.append("  %s: %s" % [field, root["field_targets"][field]])
    lines.append("records:%s" % (" []" if root["records"].is_empty() else ""))
    _append_record_lines(lines, root["records"])
    return "\n".join(lines) + "\n"

func _append_record_lines(lines: PackedStringArray, records: Array) -> void:
    for record in records:
        lines.append("  - key: %s" % JSON.stringify(record["key"]))
        if record.has("modernId"):
            lines.append("    modernId: %s" % JSON.stringify(record["modernId"]))
        lines.append("    status: %s" % JSON.stringify(record["status"]))
        lines.append("    idTier: %d" % int(record.get("idTier", 0)))
        if record.has("accessoryType"):
            lines.append("    accessoryType: %d" % int(record["accessoryType"]))
        lines.append("    sheet: %s" % JSON.stringify(record["sheet"]))
        lines.append("    sourceRow: %d" % int(record["sourceRow"]))
        var values: Dictionary = record["values"]
        lines.append("    values:%s" % (" {}" if values.is_empty() else ""))
        for column in get_columns():
            var field := str(column["name"])
            if values.has(field):
                lines.append("      %s: %s" % [JSON.stringify(field), JSON.stringify(values[field])])

static func value_text(value) -> String:
    return "" if value == null else str(value)

static func record_title(record: Dictionary) -> String:
    var values: Dictionary = record.get("values", {})
    var title := value_text(values.get("name"))
    return title if not title.is_empty() else "帧 %s" % value_text(values.get("帧ID"))

# 来源工作表和原表分类用于识别首饰资料; 穿戴类型只读取单独保存的 accessoryType.
static func is_accessory_record(record: Dictionary) -> bool:
    return str(record.get("sheet", "")) == "首饰" or value_text(record.get("values", {}).get("分类")).begins_with("首饰.")

static func accessory_type_error(record: Dictionary) -> String:
    if not is_accessory_record(record):
        return "非首饰记录不能配置首饰类型." if record.has("accessoryType") else ""
    var accessory_type = record.get("accessoryType")
    if accessory_type is not int or (int(accessory_type) != 0 and not AccessoryRules.is_valid(int(accessory_type))):
        return "首饰记录必须配置 accessoryType, 只允许六种协议类型或未确认值 0."
    return ""

static func is_valid_atlas(atlas_name: String) -> bool:
    if not atlas_name.begins_with("item/") or atlas_name != atlas_name.strip_edges():
        return false
    var base_name := atlas_name.trim_prefix("item/")
    return (
        not base_name.is_empty() and base_name not in [".", ".."]
        and not base_name.contains("/") and not base_name.contains("\\") and not base_name.contains(":")
        and not base_name.to_lower().ends_with(".png") and not base_name.to_lower().ends_with(".tpsheet")
    )

func _apply_change(before: Dictionary, after: Dictionary, position: int, next_key: int) -> void:
    var key := str(after["key"] if not after.is_empty() else before["key"])
    var current := get_record(key)
    var records := get_records()
    if not current.is_empty():
        records.erase(current)
    if not after.is_empty():
        records.insert(mini(position, records.size()), after.duplicate(true))
    data["nextCustomKey"] = next_key
    _rebuild_indexes()
    if get_record(key) == (_saved_record_by_key.get(key, {}) as Dictionary):
        _changed_keys.erase(key)
    else:
        _changed_keys[key] = true

func _rebuild_indexes() -> void:
    _record_by_key.clear()
    _keys_by_original_id.clear()
    _key_by_modern_id.clear()
    _published_count = 0
    _search_by_key.clear()
    for record in get_records():
        var key := str(record["key"])
        _record_by_key[key] = record
        if record.get("modernId") is int:
            _key_by_modern_id[int(record["modernId"])] = key
        if str(record.get("status", "draft")) == "published":
            _published_count += 1
        var values: Dictionary = record["values"]
        var original_id := value_text(values.get("id"))
        if not original_id.is_empty():
            if not _keys_by_original_id.has(original_id):
                _keys_by_original_id[original_id] = []
            _keys_by_original_id[original_id].append(key)
        var terms := PackedStringArray([key, str(record["sheet"]), value_text(record.get("modernId"))])
        if is_accessory_record(record):
            terms.append(AccessoryRules.type_name(int(record.get("accessoryType", 0))))
        for value in values.values():
            terms.append(value_text(value))
        _search_by_key[key] = " ".join(terms).to_lower()

func _validate_structure(root) -> String:
    if root is not Dictionary or root.get("format") is not String or root["format"] != FORMAT:
        return "装备目录格式必须是 %s." % FORMAT
    var root_fields := [
        "format", "sourceWorkbook", "sourceSha256", "nextCustomKey", "sheets", "columns", "frames", "records", "fieldTargets",
    ]
    if root.size() != root_fields.size():
        return "装备目录的根字段不完整或包含未知字段."
    for field in root_fields:
        if not root.has(field):
            return "装备目录缺少字段: %s" % field
    if root["sourceWorkbook"] is not String or root["sourceSha256"] is not String:
        return "装备目录来源信息必须是字符串."
    if root["nextCustomKey"] is not int or int(root["nextCustomKey"]) < 1:
        return "装备目录 nextCustomKey 必须是正整数."
    if root["sheets"] is not Array or root["sheets"].is_empty():
        return "装备目录必须包含工作表分组."
    var sheets: Dictionary = {}
    for sheet in root["sheets"]:
        if sheet is not String or str(sheet).is_empty() or sheets.has(sheet):
            return "装备目录工作表分组无效或重复."
        sheets[sheet] = true
    if root["columns"] is not Array or root["columns"].size() != 85:
        return "装备目录必须包含当前支持的 85 个字段定义."
    var fields: Dictionary = {}
    for column in root["columns"]:
        if (
            column is not Dictionary or column.size() != 2
            or column.get("name") is not String or column.get("description") is not String
            or str(column["name"]).is_empty() or fields.has(column["name"])
        ):
            return "装备目录字段定义无效或重复."
        if str(column["name"]) in MATERIAL_FIELDS:
            return "装备目录不支持合成材料字段: %s" % column["name"]
        fields[column["name"]] = true
    for required_field in ["帧ID", "帧图片", "分类", "匹配状态", "id", "name"]:
        if not fields.has(required_field):
            return "装备目录缺少原始字段: %s" % required_field
    if root["fieldTargets"] is not Dictionary:
        return "装备字段导出归属必须是对象."
    var configurable_targets := MakeArmorSchema.default_field_targets()
    for armor_type in MakeArmorSchema.ARMOR_TYPE_ORDER:
        var targets = root["fieldTargets"].get(armor_type)
        if targets is not Dictionary or targets.size() != configurable_targets.size():
            return "%s装备字段导出归属不完整." % MakeArmorSchema.type_label(armor_type)
        for field in configurable_targets:
            if targets.get(field) not in [MakeArmorSchema.TARGET_CLIENT, MakeArmorSchema.TARGET_SERVER, MakeArmorSchema.TARGET_BOTH]:
                return "%s装备字段%s导出归属无效." % [MakeArmorSchema.type_label(armor_type), field]
    if root["frames"] is not Dictionary:
        return "装备图片索引必须是对象."
    for frame_id in root["frames"]:
        var resource = root["frames"][frame_id]
        if frame_id is not String or not str(frame_id).is_valid_int() or int(frame_id) <= 0:
            return "装备图片索引的帧 ID 必须是正整数字符串."
        if resource is not Dictionary:
            return "装备图片索引必须是对象."
        if resource.has("atlas"):
            var atlas_name = resource["atlas"]
            if resource.size() != 1 or atlas_name is not String or not is_valid_atlas(str(atlas_name)):
                return "装备图集引用必须使用 item/<图集名>."
            continue
        if resource.size() != 2:
            return "装备单张 PNG 索引必须包含 path 和 sha256."
        if resource.get("path") is not String or resource["path"] != PREVIEW_PREFIX + str(frame_id) + ".png":
            return "装备图片必须使用 previews/<帧 ID>.png 路径."
        if resource.get("sha256") is not String or str(resource["sha256"]).length() != 64:
            return "装备图片必须保留完整 SHA256."
        for character in str(resource["sha256"]):
            if character not in "0123456789abcdef":
                return "装备图片 SHA256 包含非法字符."
    if root["records"] is not Array:
        return "装备目录 records 必须是数组."
    var keys: Dictionary = {}
    var modern_ids: Dictionary = {}
    for record in root["records"]:
        if record is not Dictionary or record.size() < 5 or record.size() > 8:
            return "装备记录必须包含 key, status, sheet, sourceRow 和 values."
        for field in record:
            if str(field) not in ["key", "sheet", "sourceRow", "values", "modernId", "status", "idTier", "accessoryType"]:
                return "装备记录包含未知字段: %s" % str(field)
        var key = record.get("key")
        if key is not String or str(key).is_empty() or keys.has(key):
            return "装备记录稳定键无效或重复."
        keys[key] = true
        var status = record.get("status")
        if status is not String or str(status) not in ["draft", "published"]:
            return "装备记录 %s 的状态必须是 draft 或 published." % key
        var tier_error := _id_tier_error(record.get("idTier"))
        if not tier_error.is_empty():
            return "%s: %s" % [key, tier_error]
        if record.get("values") is not Dictionary:
            return "装备记录 %s 的字段值必须是对象." % key
        var type_error := accessory_type_error(record)
        if not type_error.is_empty():
            return "%s: %s" % [key, type_error]
        var modern_id = record.get("modernId")
        var id_error := MakeArmorRuntime.modern_id_error(modern_id, record)
        if not id_error.is_empty():
            return "%s: %s" % [key, id_error]
        if modern_id is int:
            if modern_ids.has(modern_id):
                return "装备 ID %d 重复: %s, %s." % [int(modern_id), modern_ids[modern_id], key]
            modern_ids[modern_id] = key
        if record.get("sheet") is not String or not sheets.has(record["sheet"]):
            return "装备记录 %s 的工作表分组无效." % key
        if record.get("sourceRow") is not int or int(record["sourceRow"]) < 0:
            return "装备记录 %s 的来源行必须是非负整数." % key
        if str(key).begins_with("custom:"):
            var sequence := str(key).trim_prefix("custom:")
            if not sequence.is_valid_int() or int(sequence) <= 0 or int(sequence) >= int(root["nextCustomKey"]):
                return "装备记录 %s 超出自定义键序列." % key
        elif not str(key).begins_with("source:"):
            return "装备记录 %s 使用未知稳定键格式." % key
        for field in record["values"]:
            var value = record["values"][field]
            if not fields.has(field) or (value is not String and value is not int):
                return "装备记录 %s 包含未知字段或非文本/整数值." % key
    return ""

static func _id_tier_error(value) -> String:
    if value is not int or int(value) < 0 or int(value) > 99:
        return "装备等级必须是0-99的整数."
    return ""

func _validate_meta(root) -> String:
    if root is not Dictionary or root.size() != 7:
        return "装备清单根字段不完整或包含未知字段."
    var candidate := (root as Dictionary).duplicate(true)
    candidate["records"] = []
    candidate["fieldTargets"] = {}
    for armor_type in MakeArmorSchema.ARMOR_TYPE_ORDER:
        candidate["fieldTargets"][armor_type] = MakeArmorSchema.default_field_targets()
    return _validate_structure(candidate)

func _validate_type_file(root, armor_type: String) -> String:
    if root is not Dictionary or root.size() not in [3, 4]:
        return "%s装备目录根字段不完整或包含未知字段." % MakeArmorSchema.type_label(armor_type)
    if root.get("format") != MakeArmorSchema.TYPE_FORMAT:
        return "%s装备目录格式必须是 %s." % [MakeArmorSchema.type_label(armor_type), MakeArmorSchema.TYPE_FORMAT]
    if root.get("armorType") != armor_type:
        return "装备目录类型与文件不一致: 需要 %s." % armor_type
    for field in root:
        if str(field) not in ["format", "armorType", "field_targets", "records"]:
            return "%s装备目录包含未知字段: %s." % [MakeArmorSchema.type_label(armor_type), field]
    if root.has("field_targets"):
        var targets = root["field_targets"]
        if targets is not Dictionary:
            return "%s装备字段导出归属必须是对象." % MakeArmorSchema.type_label(armor_type)
        for field in targets:
            if (
                not MakeArmorSchema.is_field_target_configurable(str(field))
                and not MakeArmorSchema.FIXED_FIELD_TARGETS.has(str(field))
            ) or targets[field] not in [
                MakeArmorSchema.TARGET_CLIENT, MakeArmorSchema.TARGET_SERVER, MakeArmorSchema.TARGET_BOTH,
            ]:
                return "%s装备字段导出归属无效: %s." % [MakeArmorSchema.type_label(armor_type), field]
    if root.get("records") is not Array:
        return "%s装备目录 records 必须是数组." % MakeArmorSchema.type_label(armor_type)
    return ""

func _normalize_field_targets(raw_targets) -> Dictionary:
    var targets := MakeArmorSchema.default_field_targets()
    if raw_targets is Dictionary:
        for field in raw_targets:
            if MakeArmorSchema.is_field_target_configurable(str(field)):
                targets[str(field)] = str(raw_targets[field])
    return targets

func _parse_file(path: String, label: String) -> Dictionary:
    var absolute_path := ProjectSettings.globalize_path(path).simplify_path()
    if not FileAccess.file_exists(absolute_path):
        return {"error": "%s不存在: %s" % [label, absolute_path], "code": ERR_FILE_NOT_FOUND}
    var text := FileAccess.get_file_as_string(absolute_path)
    var parsed = YAML.parse(text)
    if parsed.has_error():
        return {"error": "%s YAML 解析失败: %s" % [label, parsed.get_error()], "code": ERR_PARSE_ERROR}
    return {"path": absolute_path, "text": text, "data": parsed.get_data()}

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
