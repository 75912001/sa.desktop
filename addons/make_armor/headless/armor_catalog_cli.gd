extends SceneTree

const SYNTHESIS_ORIGINAL_INDEX := "res://config.raw/item.synthesis.original.yaml"

var synthesis_selection: Dictionary = {}

# 校验入口与编辑器共用目录模型和图片加载规则, 不维护第二套转换逻辑.
func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var catalog_dir := MakeArmorSchema.CATALOG_DIR
    var legacy_catalog_path := ""
    var snapshot_path := ""
    var server_output_directory := MakeArmorSchema.SERVER_RUNTIME_DIRECTORY
    var client_output_directory := MakeArmorSchema.CLIENT_RUNTIME_DIRECTORY
    var export_requested := false
    var check_requested := false
    var check_synthesis_ready_requested := false
    var publish_synthesis_ready_requested := false
    for argument in OS.get_cmdline_user_args():
        if argument == "--check":
            check_requested = true
            continue
        if argument == "--export":
            export_requested = true
            continue
        if argument == "--check-synthesis-ready":
            check_synthesis_ready_requested = true
            continue
        if argument == "--publish-synthesis-ready":
            publish_synthesis_ready_requested = true
            continue
        if argument.begins_with("--catalog-dir="):
            catalog_dir = argument.trim_prefix("--catalog-dir=")
        elif argument.begins_with("--migrate-legacy="):
            legacy_catalog_path = argument.trim_prefix("--migrate-legacy=")
        elif argument.begins_with("--snapshot-output="):
            snapshot_path = argument.trim_prefix("--snapshot-output=")
        elif argument.begins_with("--server-output-dir="):
            server_output_directory = argument.trim_prefix("--server-output-dir=")
        elif argument.begins_with("--client-output-dir="):
            client_output_directory = argument.trim_prefix("--client-output-dir=")
        else:
            _finish_error("未知参数: %s" % argument)
            return
    if int(export_requested) + int(check_requested) + int(check_synthesis_ready_requested) + int(publish_synthesis_ready_requested) > 1:
        _finish_error("校验、导出和合成防具发布模式只能选择一个.")
        return
    var catalog := MakeArmorCatalog.new()
    var load_error := catalog.load_file(legacy_catalog_path) if not legacy_catalog_path.is_empty() else catalog.load_files(MakeArmorSchema.catalog_paths(catalog_dir))
    if load_error != OK:
        _finish_error(catalog.last_error)
        return
    if check_synthesis_ready_requested or publish_synthesis_ready_requested:
        var selection_error: Error = _select_synthesis_ready_records(catalog)
        if selection_error != OK:
            return
    var rendered := catalog.render()
    if rendered.has("error"):
        _finish_error(str(rendered["error"]))
        return
    var images := MakeArmorPreviews.new().validate_all(catalog)
    if images.has("error"):
        _finish_error(str(images["error"]))
        return
    var runtime := MakeArmorRuntime.new()
    var published_by_type: Dictionary = {}
    var server_runtime_text := ""
    for armor_type in MakeArmorSchema.RUNTIME_TYPE_ORDER:
        var runtime_result: Dictionary = runtime.render(catalog, armor_type, MakeArmorSchema.TARGET_SERVER)
        if runtime_result.has("error"):
            _finish_error(str(runtime_result["error"]))
            return
        published_by_type[armor_type] = int(runtime_result["published"])
        server_runtime_text += str(runtime_result["text"])
    var sheet_counts: Dictionary = {}
    var records_without_id := 0
    var records_with_issues := 0
    var records_without_modern_id := 0
    for record in catalog.get_records():
        var sheet := str(record["sheet"])
        sheet_counts[sheet] = int(sheet_counts.get(sheet, 0)) + 1
        if MakeArmorCatalog.value_text(record["values"].get("id")).is_empty():
            records_without_id += 1
        if not catalog.get_record_issues(str(record["key"])).is_empty():
            records_with_issues += 1
        if record.get("modernId") == null:
            records_without_modern_id += 1
    var storage := MakeArmorStorage.new()
    if not legacy_catalog_path.is_empty():
        if check_synthesis_ready_requested or publish_synthesis_ready_requested:
            _finish_error("合成防具发布模式不能与旧目录迁移同时使用.")
            return
        if not export_requested or check_requested:
            _finish_error("--migrate-legacy 必须与 --export 单独使用.")
            return
        if storage.save(catalog, MakeArmorSchema.catalog_paths(catalog_dir)) != OK:
            _finish_error(storage.last_error)
            return
    if publish_synthesis_ready_requested and storage.save(catalog) != OK:
        _finish_error(storage.last_error)
        return
    var runtime_export_requested := export_requested or publish_synthesis_ready_requested
    if runtime_export_requested and storage.export_runtime(catalog, server_output_directory, client_output_directory) != OK:
        _finish_error(storage.last_error)
        return
    if not snapshot_path.is_empty():
        var output := FileAccess.open(ProjectSettings.globalize_path(snapshot_path), FileAccess.WRITE)
        if output == null:
            _finish_error("无法写入显式指定的校验快照: %s" % snapshot_path)
            return
        output.store_string(JSON.stringify(catalog.data))
        output.close()
    var result := {
        "ok": true,
        "records": catalog.get_records().size(),
        "columns": catalog.get_columns().size(),
        "sheetCounts": sheet_counts,
        "frames": images["frames"],
        "previewFiles": images["images"],
        "atlasFrames": images["atlasFrames"],
        "atlases": images["atlases"],
        "recordsWithoutId": records_without_id,
        "recordsWithReviewNotes": records_with_issues,
        "recordsWithoutModernId": records_without_modern_id,
        "published": catalog.get_published_count(),
        "unpublished": catalog.get_records().size() - catalog.get_published_count(),
        "exported": runtime_export_requested,
        "serverOutputDirectory": ProjectSettings.globalize_path(server_output_directory),
        "clientOutputDirectory": ProjectSettings.globalize_path(client_output_directory),
        "outputSha256": server_runtime_text.sha256_text(),
        "publishedByType": published_by_type,
        "warning": storage.last_warning,
        "sourceWorkbookSha256": catalog.data["sourceSha256"],
        "catalogSha256": catalog.source_fingerprint,
    }
    if not synthesis_selection.is_empty():
        result["synthesisSelection"] = synthesis_selection
    print(JSON.stringify(result))
    quit(0)

func _select_synthesis_ready_records(catalog: MakeArmorCatalog) -> Error:
    var output_original_ids_result := _load_synthesis_output_original_ids()
    if output_original_ids_result.has("error"):
        _finish_error(str(output_original_ids_result["error"]))
        return ERR_INVALID_DATA
    var output_original_ids := output_original_ids_result["ids"] as Dictionary
    var matched := 0
    var ready := 0
    var changed := 0
    var deferred_legacy_magic := 0
    var deferred_missing_magic_id := 0
    var ready_keys := PackedStringArray()
    var ready_by_type: Dictionary = {}
    for armor_type in MakeArmorSchema.RUNTIME_TYPE_ORDER:
        ready_by_type[armor_type] = 0
    for record in catalog.get_records():
        var armor_type := catalog.get_record_type(record)
        if armor_type not in MakeArmorSchema.RUNTIME_TYPE_ORDER:
            continue
        var original_id_text := MakeArmorCatalog.value_text(record["values"].get("id"))
        if not original_id_text.is_valid_int() or not output_original_ids.has(int(original_id_text)):
            continue
        matched += 1
        var magic_id_text := MakeArmorCatalog.value_text(record["values"].get("magicid", 0))
        var magic_mp_text := MakeArmorCatalog.value_text(record["values"].get("magicusemp", 0))
        var magic_id := 0 if magic_id_text.is_empty() else int(magic_id_text)
        var magic_mp := 0 if magic_mp_text.is_empty() else int(magic_mp_text)
        if magic_id != 0:
            deferred_legacy_magic += 1
            continue
        if magic_mp != 0:
            deferred_missing_magic_id += 1
            continue
        ready += 1
        ready_by_type[armor_type] = int(ready_by_type[armor_type]) + 1
        if str(record.get("status", "draft")) == "published":
            continue
        ready_keys.append(str(record["key"]))
        changed += 1
    if matched == 0 or ready == 0:
        _finish_error("原版合成索引没有匹配到当前可完整支持的防具产物.")
        return ERR_DOES_NOT_EXIST
    var status_error: Error = catalog.set_status_batch(ready_keys, "published")
    if status_error != OK:
        _finish_error("原版合成防具产物不能整批发布:\n%s" % catalog.last_error)
        return status_error
    synthesis_selection = {
        "source": SYNTHESIS_ORIGINAL_INDEX,
        "matched": matched,
        "ready": ready,
        "changed": changed,
        "deferredLegacyMagic": deferred_legacy_magic,
        "deferredMissingMagicId": deferred_missing_magic_id,
        "readyByType": ready_by_type,
    }
    return OK

func _load_synthesis_output_original_ids() -> Dictionary:
    var input := FileAccess.open(SYNTHESIS_ORIGINAL_INDEX, FileAccess.READ)
    if input == null:
        return {"error": "无法读取原版合成索引: %s" % SYNTHESIS_ORIGINAL_INDEX}
    var ids: Dictionary = {}
    var in_items := false
    var line_number := 0
    while not input.eof_reached():
        var line := input.get_line()
        line_number += 1
        if line == "items:":
            in_items = true
            continue
        if not in_items or not line.begins_with("  - "):
            continue
        var entry = JSON.parse_string(line.substr(4))
        if entry is not Dictionary:
            return {"error": "原版合成索引记录解析失败: %s:%d" % [SYNTHESIS_ORIGINAL_INDEX, line_number]}
        if bool((entry as Dictionary).get("canMergeTo", false)):
            ids[int((entry as Dictionary)["originalId"])] = true
    if ids.is_empty():
        return {"error": "原版合成索引没有可作为产物的记录: %s" % SYNTHESIS_ORIGINAL_INDEX}
    return {"ids": ids}

func _finish_error(message: String) -> void:
    printerr(JSON.stringify({"ok": false, "error": message}))
    quit(1)
