extends SceneTree

# 校验入口与编辑器共用目录模型和图片加载规则, 不维护第二套转换逻辑.
func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var catalog_path := MakeArmorCatalog.DEFAULT_PATH
    var snapshot_path := ""
    var output_path := MakeArmorRuntime.DEFAULT_OUTPUT_PATH
    var accessory_output_path := MakeArmorRuntime.DEFAULT_ACCESSORY_OUTPUT_PATH
    var export_requested := false
    var check_requested := false
    for argument in OS.get_cmdline_user_args():
        if argument == "--check":
            check_requested = true
            continue
        if argument == "--export":
            export_requested = true
            continue
        if argument.begins_with("--catalog="):
            catalog_path = argument.trim_prefix("--catalog=")
        elif argument.begins_with("--snapshot-output="):
            snapshot_path = argument.trim_prefix("--snapshot-output=")
        elif argument.begins_with("--output="):
            output_path = argument.trim_prefix("--output=")
        elif argument.begins_with("--accessory-output="):
            accessory_output_path = argument.trim_prefix("--accessory-output=")
        else:
            _finish_error("未知参数: %s" % argument)
            return
    if export_requested and check_requested:
        _finish_error("--check 与 --export 不能同时指定.")
        return
    var catalog := MakeArmorCatalog.new()
    if catalog.load_file(catalog_path) != OK:
        _finish_error(catalog.last_error)
        return
    var rendered := catalog.render()
    if rendered.has("error"):
        _finish_error(str(rendered["error"]))
        return
    var images := MakeArmorPreviews.new().validate_all(catalog)
    if images.has("error"):
        _finish_error(str(images["error"]))
        return
    var runtime := MakeArmorRuntime.new().render(catalog)
    if runtime.has("error"):
        _finish_error(str(runtime["error"]))
        return
    var accessory_runtime := MakeArmorRuntime.new().render(catalog, true)
    if accessory_runtime.has("error"):
        _finish_error(str(accessory_runtime["error"]))
        return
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
    if export_requested and storage.export_runtime(catalog, output_path, accessory_output_path) != OK:
        _finish_error(storage.last_error)
        return
    if not snapshot_path.is_empty():
        var output := FileAccess.open(ProjectSettings.globalize_path(snapshot_path), FileAccess.WRITE)
        if output == null:
            _finish_error("无法写入显式指定的校验快照: %s" % snapshot_path)
            return
        output.store_string(JSON.stringify(catalog.data))
        output.close()
    print(JSON.stringify({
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
        "exported": export_requested,
        "outputPath": ProjectSettings.globalize_path(output_path),
        "outputSha256": str(runtime["text"]).sha256_text(),
        "accessoryOutputPath": ProjectSettings.globalize_path(accessory_output_path),
        "accessoryOutputSha256": str(accessory_runtime["text"]).sha256_text(),
        "publishedAccessories": accessory_runtime["published"],
        "warning": storage.last_warning,
        "sourceWorkbookSha256": catalog.data["sourceSha256"],
        "catalogSha256": catalog.source_fingerprint,
    }))
    quit(0)

func _finish_error(message: String) -> void:
    printerr(JSON.stringify({"ok": false, "error": message}))
    quit(1)
