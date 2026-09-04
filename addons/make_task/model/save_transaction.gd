@tool
class_name MakeTaskSaveTransaction
extends RefCounted

const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")

var last_error := ""

# 配置结构由文档校验, 本层只校验跨表引用和保存边界. 引用表直接读取
# server/config, 不启动客户端完整资源管理器, 也不把编辑器注册为Autoload.
func validate(tasks: MakeTaskRuntimeDocument, rewards: MakeTaskRuntimeDocument, reference_dir: String) -> Error:
    if tasks == null or rewards == null or tasks.root_key != "tasks" or rewards.root_key != "rewards":
        return _fail("任务或奖励包文档尚未加载.", ERR_UNCONFIGURED)
    for document in [tasks, rewards]:
        var rendered: Dictionary = document.render()
        if rendered.has("error"):
            return _fail(str(rendered["error"]), ERR_INVALID_DATA)
    var item_root := _read_reference(reference_dir.path_join("item.yaml"))
    if item_root.has("error"):
        return _fail(str(item_root["error"]), ERR_CANT_OPEN)
    var accessory_root := _read_reference(reference_dir.path_join("item.accessory.yaml"))
    if accessory_root.has("error"):
        return _fail(str(accessory_root["error"]), ERR_CANT_OPEN)
    var enemy_root := _read_reference(reference_dir.path_join("enemy.group.yaml"))
    if enemy_root.has("error"):
        return _fail(str(enemy_root["error"]), ERR_CANT_OPEN)
    var item_groups = item_root.get("items")
    if item_groups is not Dictionary or (item_groups as Dictionary).get("item") is not Dictionary:
        return _fail("item.yaml缺少items.item对象.", ERR_INVALID_DATA)
    var item_ids: Dictionary = {}
    for raw_id in ((item_groups as Dictionary)["item"] as Dictionary).keys():
        if not str(raw_id).is_valid_int():
            return _fail("item.yaml包含非整数道具ID: %s" % str(raw_id), ERR_INVALID_DATA)
        item_ids[int(raw_id)] = true
    var accessory_groups = accessory_root.get("items")
    if accessory_groups is not Dictionary or (accessory_groups as Dictionary).get("accessory") is not Dictionary:
        return _fail("item.accessory.yaml缺少items.accessory对象.", ERR_INVALID_DATA)
    for raw_id in ((accessory_groups as Dictionary)["accessory"] as Dictionary).keys():
        if not str(raw_id).is_valid_int() or item_ids.has(int(raw_id)):
            return _fail("item.accessory.yaml包含非整数或重复首饰ID: %s" % str(raw_id), ERR_INVALID_DATA)
        item_ids[int(raw_id)] = true
    if enemy_root.get("enemyGroups") is not Array:
        return _fail("enemy.group.yaml缺少enemyGroups数组.", ERR_INVALID_DATA)
    var enemy_ids: Dictionary = {}
    for enemy in enemy_root["enemyGroups"]:
        if enemy is Dictionary and (enemy as Dictionary).get("id") is int:
            enemy_ids[int(enemy["id"])] = true
    var pet_ids: Dictionary = {}
    var pet_root := _read_reference(reference_dir.path_join("pet.yaml"))
    if pet_root.has("error") or pet_root.get("pet") is not Dictionary:
        return _fail(str(pet_root.get("error", "pet.yaml缺少pet对象.")), ERR_INVALID_DATA)
    for group in (pet_root["pet"] as Dictionary).values():
        if group is Array:
            for pet in group:
                if pet is Dictionary and pet.get("id") is int:
                    pet_ids[int(pet["id"])] = true
    for reward in rewards.get_entries():
        for item in reward["items"]:
            if not item_ids.has(item["itemId"]):
                return _fail("奖励包%d引用了不存在的道具%d." % [int(reward["id"]), int(item["itemId"])], ERR_INVALID_DATA)
        for pet in reward["pets"]:
            if not pet_ids.has(pet["petId"]):
                return _fail("奖励包%d引用了不存在的宠物%d." % [int(reward["id"]), int(pet["petId"])], ERR_INVALID_DATA)
    for task in tasks.get_entries():
        var condition_groups: Array = [task.get("acceptConditions", [])]
        for step in task["steps"]:
            condition_groups.append(step.get("startConditions", []))
            condition_groups.append(step["completionConditions"])
            if step.has("challenge"):
                var challenge := step["challenge"] as Dictionary
                if not enemy_ids.has(challenge["enemyGroupId"]):
                    return _fail("任务%d步骤%d的挑战敌群不存在." % [int(task["id"]), int(step["id"])], ERR_INVALID_DATA)
                for pet_id in challenge["npcPetIds"]:
                    if not pet_ids.has(pet_id):
                        return _fail("任务%d步骤%d引用了不存在的挑战形象%d." % [int(task["id"]), int(step["id"]), int(pet_id)], ERR_INVALID_DATA)
                if not OriginalAudioCatalog.has_bgm_index(int(challenge["battleBgmIndex"])):
                    return _fail("任务%d步骤%d的挑战BGM索引不存在." % [int(task["id"]), int(step["id"])], ERR_INVALID_DATA)
            var reward_id := int(step["rewardId"])
            if reward_id > 0 and rewards.get_entry(reward_id).is_empty():
                return _fail("任务%d步骤%d引用了不存在的奖励包%d." % [int(task["id"]), int(step["id"]), reward_id], ERR_INVALID_DATA)
            for item in step.get("consumeItems", []):
                if not item_ids.has(item["itemId"]):
                    return _fail("任务%d步骤%d引用了不存在的扣除道具%d." % [int(task["id"]), int(step["id"]), int(item["itemId"])], ERR_INVALID_DATA)
            for pet in step.get("consumePets", []):
                if not pet_ids.has(pet["petId"]):
                    return _fail("任务%d步骤%d引用了不存在的扣除宠物%d." % [int(task["id"]), int(step["id"]), int(pet["petId"])], ERR_INVALID_DATA)
        for conditions in condition_groups:
            for condition in conditions:
                if condition["kind"] == "itemPossession" and not item_ids.has(condition["itemId"]):
                    return _fail("任务%d引用了不存在的持有道具%d." % [int(task["id"]), int(condition["itemId"])], ERR_INVALID_DATA)
                if condition["kind"] == "battleVictory" and not enemy_ids.has(condition["enemyGroupId"]):
                    return _fail("任务%d引用了不存在的敌群%d." % [int(task["id"]), int(condition["enemyGroupId"])], ERR_INVALID_DATA)
                if condition["kind"] == "petPossession" and not pet_ids.has(condition["petId"]):
                    return _fail("任务%d引用了不存在的宠物%d." % [int(task["id"]), int(condition["petId"])], ERR_INVALID_DATA)
    last_error = ""
    return OK

func save(tasks: MakeTaskRuntimeDocument, rewards: MakeTaskRuntimeDocument, reference_dir: String) -> Error:
    var validation_error := validate(tasks, rewards, reference_dir)
    if validation_error != OK:
        return validation_error
    if tasks.file_path.is_empty() or rewards.file_path.is_empty() or ProjectSettings.globalize_path(tasks.file_path) == ProjectSettings.globalize_path(rewards.file_path):
        return _fail("任务和奖励包必须使用两个独立的已有文件.", ERR_INVALID_PARAMETER)
    if tasks.has_external_change() or rewards.has_external_change():
        return _fail("任务或奖励包文件已被外部修改, 请重新加载后再保存.", ERR_FILE_ALREADY_IN_USE)
    var entries: Array[Dictionary] = []
    for document in [tasks, rewards]:
        if not document.is_dirty():
            continue
        var rendered: Dictionary = document.render()
        var target := ProjectSettings.globalize_path(document.file_path)
        var pending := target + ".make_task_pending"
        var backup := target + ".make_task_backup"
        if FileAccess.file_exists(pending) or FileAccess.file_exists(backup):
            return _fail("存在上次未处理的保存文件, 请先检查: %s / %s" % [pending, backup], ERR_FILE_ALREADY_IN_USE)
        var checked := MakeTaskRuntimeDocument.new()
        if checked.load_text(str(rendered["text"]), document.root_key) != OK or checked.data != document.data:
            return _fail("待保存配置重新解析失败: %s" % checked.last_error, ERR_INVALID_DATA)
        entries.append({"document": document, "target": target, "pending": pending, "backup": backup, "text": str(rendered["text"]), "original": document.source_text})
    if entries.is_empty():
        return OK

    # 所有纯校验完成后才创建待提交文件. 同目录重命名避免跨磁盘替换,
    # 两个文件中的任一个失败都会恢复此前已提交文件; 回滚失败保留备份并报路径.
    for entry in entries:
        var write_error := _write_text(str(entry["pending"]), str(entry["text"]))
        if write_error != OK:
            _cleanup_pending(entries)
            return write_error
        if FileAccess.get_file_as_string(str(entry["pending"])) != str(entry["text"]):
            _cleanup_pending(entries)
            return _fail("暂存文件写入后内容不一致: %s" % entry["pending"], ERR_FILE_CORRUPT)
    if tasks.has_external_change() or rewards.has_external_change():
        _cleanup_pending(entries)
        return _fail("暂存期间配置被外部修改, 已取消保存.", ERR_FILE_ALREADY_IN_USE)
    var committed: Array[Dictionary] = []
    for index in range(entries.size()):
        var entry := entries[index]
        var commit_error := _before_commit_file(index, str(entry["target"]))
        if commit_error == OK:
            commit_error = DirAccess.rename_absolute(str(entry["target"]), str(entry["backup"]))
        if commit_error == OK:
            committed.append(entry)
            commit_error = DirAccess.rename_absolute(str(entry["pending"]), str(entry["target"]))
        if commit_error != OK:
            var rollback_error := _rollback(committed)
            _cleanup_pending(entries)
            return _fail("任务配置提交失败: %s. %s" % [entry["target"], "已回滚原文件." if rollback_error.is_empty() else rollback_error], commit_error)
    for entry in entries:
        var remove_error := DirAccess.remove_absolute(str(entry["backup"]))
        if remove_error != OK:
            return _fail("配置已保存, 但旧文件备份清理失败: %s" % entry["backup"], remove_error)
        var document: MakeTaskRuntimeDocument = entry["document"]
        var accept_error := document.accept_saved(str(entry["text"]))
        if accept_error != OK:
            return _fail("配置已保存, 但编辑器重新加载失败: %s" % document.last_error, accept_error)
    last_error = ""
    return OK

# 测试可以在第二个文件提交前注入失败, 验证第一个文件确实恢复到原内容.
func _before_commit_file(_index: int, _target: String) -> Error:
    return OK

func _rollback(entries: Array[Dictionary]) -> String:
    var failures: Array[String] = []
    for index in range(entries.size() - 1, -1, -1):
        var entry := entries[index]
        var target := str(entry["target"])
        if FileAccess.file_exists(target):
            if FileAccess.get_file_as_string(target) != str(entry["text"]) or DirAccess.remove_absolute(target) != OK:
                failures.append("无法替换已变化的目标文件, 原文件保留在%s" % entry["backup"])
                continue
        if DirAccess.rename_absolute(str(entry["backup"]), target) != OK:
            failures.append("恢复失败, 原文件保留在%s" % entry["backup"])
    return " ".join(failures)

func _cleanup_pending(entries: Array[Dictionary]) -> void:
    for entry in entries:
        var pending := str(entry["pending"])
        if FileAccess.file_exists(pending) and DirAccess.remove_absolute(pending) != OK:
            last_error += " 无法清理暂存文件: %s." % pending

func _write_text(path: String, text: String) -> Error:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        return _fail("无法创建配置暂存文件: %s" % path, FileAccess.get_open_error())
    file.store_string(text)
    file.flush()
    var error := file.get_error()
    file.close()
    return _fail("配置暂存文件写入失败: %s" % path, error) if error != OK else OK

func _read_reference(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {"error": "引用配置不存在: %s" % path}
    var parsed = YAML.parse(FileAccess.get_file_as_string(path))
    if parsed.has_error() or parsed.get_data() is not Dictionary:
        return {"error": "引用配置无法解析: %s" % path}
    return parsed.get_data() as Dictionary

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
