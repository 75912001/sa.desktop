@tool
class_name MakeTaskSaveTransaction
extends RefCounted

const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")
const WorkspaceDocumentScript := preload("res://addons/make_task/model/workspace_document.gd")
const EditorReferencesScript := preload("res://addons/make_task/model/editor_references.gd")

const SERVER_TASK_PATH := "res://../server/config/task.yaml"
const CLIENT_TASK_PATH := "res://config/task.yaml"
const SERVER_REWARD_PATH := "res://../server/config/reward.yaml"
const CLIENT_REWARD_PATH := "res://config/reward.yaml"

var last_error := ""
var _runtime_fingerprints: Dictionary = {}

func capture_runtime_targets() -> void:
    _runtime_fingerprints.clear()
    for path in runtime_paths():
        var absolute_path := ProjectSettings.globalize_path(path)
        _runtime_fingerprints[absolute_path] = _file_fingerprint(absolute_path)

# 配置结构由文档校验, 本层只校验跨表引用和保存边界. 敌群和角色引用读取
# server/config, 普通道具、宠物、头盔、首饰与弓引用读取config.raw, 不启动客户端完整资源管理器, 也不把编辑器注册为Autoload.
func validate(tasks: MakeTaskRuntimeDocument, rewards: MakeTaskRuntimeDocument, reference_dir: String) -> Error:
    if tasks == null or rewards == null or tasks.root_key != "tasks" or rewards.root_key != "rewards":
        return _fail("任务或奖励包文档尚未加载.", ERR_UNCONFIGURED)
    for document in [tasks, rewards]:
        var rendered: Dictionary = document.render()
        if rendered.has("error"):
            return _fail(str(rendered["error"]), ERR_INVALID_DATA)
    var visual_references := EditorReferencesScript.new() as MakeTaskEditorReferences
    var reference_error := visual_references.load_files(reference_dir)
    if reference_error != OK:
        return _fail(visual_references.last_error, reference_error)
    var enemy_root := _read_reference(reference_dir.path_join("enemy.group.yaml"))
    if enemy_root.has("error"):
        return _fail(str(enemy_root["error"]), ERR_CANT_OPEN)
    var item_ids: Dictionary = {}
    var task_item_ids: Dictionary = {}
    # visual_references已经通过各自编辑器的共享模型从RAW装配并校验普通道具、头盔与首饰.
    for raw_id in visual_references.items:
        item_ids[int(raw_id)] = true
    for raw_id in visual_references.task_items:
        task_item_ids[int(raw_id)] = true
    if enemy_root.get("enemyGroups") is not Array:
        return _fail("enemy.group.yaml缺少enemyGroups数组.", ERR_INVALID_DATA)
    var enemy_ids: Dictionary = {}
    var enemy_appearances: Dictionary = {}
    for enemy in enemy_root["enemyGroups"]:
        if enemy is Dictionary and (enemy as Dictionary).get("id") is int:
            enemy_ids[int(enemy["id"])] = true
            var members: Dictionary = {}
            for member in (enemy as Dictionary).get("enemies", []):
                if member is not Dictionary:
                    continue
                if member.get("petId") is int:
                    members["pet:%d" % int(member["petId"])] = true
                elif member.get("characterId") is int:
                    members["character:%d:%s" % [int(member["characterId"]), str(member.get("weapon", "unarmed"))]] = true
            enemy_appearances[int(enemy["id"])] = members
    var pet_ids: Dictionary = {}
    var pet_root := _read_reference(EditorReferencesScript.PET_CATALOG_PATH)
    if pet_root.has("error") or pet_root.get("pet") is not Dictionary:
        return _fail(str(pet_root.get("error", "pet.yaml缺少pet对象.")), ERR_INVALID_DATA)
    for group in (pet_root["pet"] as Dictionary).values():
        if group is Array:
            for pet in group:
                if pet is Dictionary and pet.get("id") is int:
                    pet_ids[int(pet["id"])] = true
    var character_ids: Dictionary = {}
    var character_root := _read_reference(reference_dir.path_join("character.yaml"))
    if character_root.has("error") or character_root.get("character") is not Array:
        return _fail(str(character_root.get("error", "character.yaml缺少character数组.")), ERR_INVALID_DATA)
    for character in character_root["character"]:
        if character is Dictionary and character.get("id") is int:
            character_ids[int(character["id"])] = true
    for reward in rewards.get_entries():
        var reward_contents: Array = [reward] if reward.get("mode") == "all" else reward.get("candidates", [])
        for content in reward_contents:
            for item in content.get("items", []):
                if not item_ids.has(item["itemId"]):
                    return _fail("奖励包%d引用了不存在的道具%d." % [int(reward["id"]), int(item["itemId"])], ERR_INVALID_DATA)
            for pet in content.get("pets", []):
                if not pet_ids.has(pet["petId"]):
                    return _fail("奖励包%d引用了不存在的宠物%d." % [int(reward["id"]), int(pet["petId"])], ERR_INVALID_DATA)
    for task in tasks.get_entries():
        var task_npc := task.get("npc", {}) as Dictionary
        if not task_npc.is_empty():
            var visual := task_npc["visual"] as Dictionary
            if visual["type"] == "pet" and not pet_ids.has(visual["petId"]):
                return _fail("任务%d引用了不存在的NPC宠物%d." % [int(task["id"]), int(visual["petId"])], ERR_INVALID_DATA)
            if visual["type"] == "character" and not character_ids.has(visual["characterId"]):
                return _fail("任务%d引用了不存在的NPC角色%d." % [int(task["id"]), int(visual["characterId"])], ERR_INVALID_DATA)
            if visual["type"] == "characterMount" and (not character_ids.has(visual["characterId"]) or not pet_ids.has(visual["petId"])):
                return _fail("任务%d引用了不存在的骑乘角色或宠物." % int(task["id"]), ERR_INVALID_DATA)
            var preview_error := _validate_visual_preview(visual_references, visual, "任务%d的NPC" % int(task["id"]))
            if preview_error != OK:
                return preview_error
        var condition_groups: Array = [task.get("acceptConditions", [])]
        for step in task["steps"]:
            condition_groups.append(step.get("startConditions", []))
            condition_groups.append(step["completionConditions"])
            var step_npc := step.get("npc", {}) as Dictionary
            if not step_npc.is_empty():
                var step_visual := step_npc["visual"] as Dictionary
                if step_visual["type"] == "pet" and not pet_ids.has(step_visual["petId"]):
                    return _fail("任务%d步骤%d引用了不存在的NPC宠物%d." % [int(task["id"]), int(step["id"]), int(step_visual["petId"])], ERR_INVALID_DATA)
                if step_visual["type"] == "character" and not character_ids.has(step_visual["characterId"]):
                    return _fail("任务%d步骤%d引用了不存在的NPC角色%d." % [int(task["id"]), int(step["id"]), int(step_visual["characterId"])], ERR_INVALID_DATA)
                if step_visual["type"] == "characterMount" and (not character_ids.has(step_visual["characterId"]) or not pet_ids.has(step_visual["petId"])):
                    return _fail("任务%d步骤%d引用了不存在的骑乘角色或宠物." % [int(task["id"]), int(step["id"])], ERR_INVALID_DATA)
                var step_preview_error := _validate_visual_preview(visual_references, step_visual, "任务%d步骤%d的NPC" % [int(task["id"]), int(step["id"])])
                if step_preview_error != OK:
                    return step_preview_error
            if step.has("challenge"):
                var challenge := step["challenge"] as Dictionary
                if not enemy_ids.has(challenge["enemyGroupId"]):
                    return _fail("任务%d步骤%d的挑战敌群不存在." % [int(task["id"]), int(step["id"])], ERR_INVALID_DATA)
                for npc in challenge["npcs"]:
                    var visual := npc["visual"] as Dictionary
                    var appearance_key := ""
                    var appearance_id := 0
                    if visual.get("type") == "pet":
                        appearance_id = int(visual.get("petId", 0))
                        appearance_key = "pet:%d" % appearance_id
                        if not pet_ids.has(appearance_id):
                            return _fail("任务%d步骤%d引用了不存在的挑战宠物%d." % [int(task["id"]), int(step["id"]), appearance_id], ERR_INVALID_DATA)
                    elif visual.get("type") == "character":
                        appearance_id = int(visual.get("characterId", 0))
                        appearance_key = "character:%d:%s" % [appearance_id, str(visual.get("weapon", "unarmed"))]
                        if not character_ids.has(appearance_id):
                            return _fail("任务%d步骤%d引用了不存在的挑战角色%d." % [int(task["id"]), int(step["id"]), appearance_id], ERR_INVALID_DATA)
                    else:
                        return _fail("任务%d步骤%d的挑战形象类型无效." % [int(task["id"]), int(step["id"])], ERR_INVALID_DATA)
                    if not (enemy_appearances[challenge["enemyGroupId"]] as Dictionary).has(appearance_key):
                        return _fail("任务%d步骤%d的挑战形象%s不属于当前敌群." % [int(task["id"]), int(step["id"]), appearance_key], ERR_INVALID_DATA)
                    var preview_error := _validate_visual_preview(visual_references, visual, "任务%d步骤%d的挑战NPC" % [int(task["id"]), int(step["id"])])
                    if preview_error != OK:
                        return preview_error
                if not OriginalAudioCatalog.has_bgm_index(int(challenge["battleBgmIndex"])):
                    return _fail("任务%d步骤%d的挑战BGM索引不存在." % [int(task["id"]), int(step["id"])], ERR_INVALID_DATA)
            var reward_id := int(step["rewardId"])
            if reward_id > 0 and rewards.get_entry(reward_id).is_empty():
                return _fail("任务%d步骤%d引用了不存在的奖励包%d." % [int(task["id"]), int(step["id"]), reward_id], ERR_INVALID_DATA)
            if step.has("rewardReissue"):
                var reissue_item_id := int(step["rewardReissue"]["whenItemAbsent"])
                if not task_item_ids.has(reissue_item_id):
                    return _fail("任务%d步骤%d补领引用了不存在的道具%d." % [int(task["id"]), int(step["id"]), reissue_item_id], ERR_INVALID_DATA)
                var reward := rewards.get_entry(reward_id)
                var reward_items := reward.get("items", []) as Array
                if reward.get("mode") != "all" or reward_items.size() != 1 or not (reward.get("pets", []) as Array).is_empty() or int(reward_items[0].get("itemId", 0)) != reissue_item_id:
                    return _fail("任务%d步骤%d的可补领奖励包必须只包含指定道具%d." % [int(task["id"]), int(step["id"]), reissue_item_id], ERR_INVALID_DATA)
            for item in step.get("consumeItems", []):
                if not item_ids.has(item["itemId"]):
                    return _fail("任务%d步骤%d引用了不存在的扣除道具%d." % [int(task["id"]), int(step["id"]), int(item["itemId"])], ERR_INVALID_DATA)
            for pet in step.get("consumePets", []):
                if not pet_ids.has(pet["petId"]):
                    return _fail("任务%d步骤%d引用了不存在的扣除宠物%d." % [int(task["id"]), int(step["id"]), int(pet["petId"])], ERR_INVALID_DATA)
            for interaction in step.get("interactions", []):
                for requirement in interaction.get("requirementsByRebirth", []):
                    for pet in requirement.get("pets", []):
                        if not pet_ids.has(pet["petId"]):
                            return _fail("任务%d步骤%d的转生需求引用了不存在的宠物%d." % [int(task["id"]), int(step["id"]), int(pet["petId"])], ERR_INVALID_DATA)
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

func _validate_visual_preview(references: MakeTaskEditorReferences, visual: Dictionary, context: String) -> Error:
    var preview := references.get_visual_preview(visual)
    return _fail("%s无有效动画或图集: %s" % [context, str(preview["error"])], ERR_INVALID_DATA) if preview.has("error") else OK

func save_raw(
    workspace: MakeTaskWorkspaceDocument,
    tasks: MakeTaskRuntimeDocument,
    rewards: MakeTaskRuntimeDocument,
    reference_dir: String
) -> Error:
    if workspace == null:
        return _fail("任务RAW文档尚未加载.", ERR_UNCONFIGURED)
    var validation_error := validate(tasks, rewards, reference_dir)
    if validation_error != OK:
        return validation_error
    if not workspace.is_dirty(tasks, rewards):
        last_error = ""
        return OK
    if workspace.has_external_change():
        return _fail("任务RAW已被外部修改, 请重新加载后再保存.", ERR_FILE_ALREADY_IN_USE)
    var rendered := workspace.render_raw(tasks, rewards)
    if rendered.has("error"):
        return _fail(str(rendered["error"]), ERR_INVALID_DATA)
    var text := str(rendered["text"])
    var checked_workspace := WorkspaceDocumentScript.new() as MakeTaskWorkspaceDocument
    var checked_tasks := MakeTaskRuntimeDocument.new()
    var checked_rewards := MakeTaskRuntimeDocument.new()
    if checked_workspace.load_text(text, workspace.file_path, checked_tasks, checked_rewards) != OK:
        return _fail("待保存任务RAW重新解析失败: %s" % checked_workspace.last_error, ERR_INVALID_DATA)
    if checked_tasks.data != tasks.data or checked_rewards.data != rewards.data or checked_workspace.status != workspace.status:
        return _fail("待保存任务RAW重新解析后与内存数据不一致.", ERR_INVALID_DATA)
    var target := ProjectSettings.globalize_path(workspace.file_path)
    var entries: Array[Dictionary] = [_transaction_entry(target, text)]
    var commit_error := _commit_entries(entries, workspace.has_external_change)
    if commit_error != OK:
        return commit_error
    var accept_error := workspace.accept_saved(text, tasks, rewards)
    if accept_error != OK:
        return _fail("任务RAW已保存, 但编辑器重新加载失败: %s" % workspace.last_error, accept_error)
    last_error = ""
    return OK

func sync_runtime(
    workspace: MakeTaskWorkspaceDocument,
    tasks: MakeTaskRuntimeDocument,
    rewards: MakeTaskRuntimeDocument,
    reference_dir: String,
    server_task_path := "",
    client_task_path := "",
    server_reward_path := "",
    client_reward_path := ""
) -> Error:
    if workspace == null:
        return _fail("任务RAW文档尚未加载.", ERR_UNCONFIGURED)
    if workspace.is_dirty(tasks, rewards):
        return _fail("任务RAW存在未保存修改. 请先保存RAW再同步C/S.", ERR_BUSY)
    if workspace.has_external_change():
        return _fail("任务RAW已被外部修改, 请重新加载后再同步.", ERR_FILE_ALREADY_IN_USE)
    var validation_error := validate(tasks, rewards, reference_dir)
    if validation_error != OK:
        return validation_error
    var outputs := render_runtime_outputs(workspace, tasks, rewards, [
        server_task_path, client_task_path, server_reward_path, client_reward_path,
    ])
    if outputs.has("error"):
        return _fail(str(outputs["error"]), ERR_INVALID_DATA)
    var using_defaults := server_task_path.is_empty() and client_task_path.is_empty() and server_reward_path.is_empty() and client_reward_path.is_empty()
    if using_defaults:
        for path in _runtime_fingerprints:
            if str(_runtime_fingerprints[path]) != _file_fingerprint(str(path)):
                return _fail("任务运行配置已被外部修改, 请重新加载后再同步: %s" % path, ERR_FILE_ALREADY_IN_USE)
    var entries: Array[Dictionary] = []
    for output in outputs["outputs"] as Array:
        entries.append(_transaction_entry(ProjectSettings.globalize_path(str(output["path"])), str(output["text"])))
    var commit_error := _commit_entries(entries)
    if commit_error != OK:
        return commit_error
    if using_defaults:
        capture_runtime_targets()
    last_error = ""
    return OK

func render_runtime_outputs(
    workspace: MakeTaskWorkspaceDocument,
    tasks: MakeTaskRuntimeDocument,
    rewards: MakeTaskRuntimeDocument,
    override_paths: Array = []
) -> Dictionary:
    var task_rendered := workspace.render_runtime(tasks)
    var reward_rendered := workspace.render_runtime(rewards)
    if task_rendered.has("error") or reward_rendered.has("error"):
        return {"error": str(task_rendered.get("error", reward_rendered.get("error", "")))}
    var paths := runtime_paths()
    if not override_paths.is_empty():
        if override_paths.size() != 4:
            return {"error": "任务运行配置覆盖路径必须包含4个目标."}
        for index in range(4):
            if not str(override_paths[index]).is_empty():
                paths[index] = str(override_paths[index])
    return {"outputs": [
        {"path": paths[0], "text": task_rendered["text"]},
        {"path": paths[1], "text": task_rendered["text"]},
        {"path": paths[2], "text": reward_rendered["text"]},
        {"path": paths[3], "text": reward_rendered["text"]},
    ]}

func runtime_paths() -> Array[String]:
    return [SERVER_TASK_PATH, CLIENT_TASK_PATH, SERVER_REWARD_PATH, CLIENT_REWARD_PATH]

func _transaction_entry(target: String, text: String) -> Dictionary:
    return {
        "target": target,
        "pending": target + ".make_task_pending",
        "backup": target + ".make_task_backup",
        "text": text,
    }

# 所有候选通过校验后才写暂存文件. 每个目标都在原目录内重命名提交,
# 第2至第4个目标失败时会逆序恢复已提交文件, 保证C/S不会出现半同步状态.
func _commit_entries(entries: Array[Dictionary], external_change_check := Callable()) -> Error:
    for entry in entries:
        if not FileAccess.file_exists(str(entry["target"])):
            return _fail("任务配置目标不存在: %s" % entry["target"], ERR_FILE_NOT_FOUND)
        if FileAccess.file_exists(str(entry["pending"])) or FileAccess.file_exists(str(entry["backup"])):
            return _fail("存在上次未处理的任务配置事务文件: %s / %s" % [entry["pending"], entry["backup"]], ERR_FILE_ALREADY_IN_USE)
    for entry in entries:
        var write_error := _write_text(str(entry["pending"]), str(entry["text"]))
        if write_error != OK or FileAccess.get_file_as_string(str(entry["pending"])) != str(entry["text"]):
            _cleanup_pending(entries)
            return write_error if write_error != OK else _fail("暂存文件写入后内容不一致: %s" % entry["pending"], ERR_FILE_CORRUPT)
    if external_change_check.is_valid() and bool(external_change_check.call()):
        _cleanup_pending(entries)
        return _fail("暂存期间任务RAW被外部修改, 已取消保存.", ERR_FILE_ALREADY_IN_USE)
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
            return _fail("配置已提交, 但旧文件备份清理失败: %s" % entry["backup"], remove_error)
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

func _file_fingerprint(path: String) -> String:
    return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "<missing>"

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
