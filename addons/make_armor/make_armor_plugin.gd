@tool
extends EditorPlugin

const EDITOR_SCRIPT := preload("res://addons/make_armor/make_armor_editor.gd")

var main_screen: MakeArmorEditor

# 主屏只存在于编辑器生命周期, 关闭插件时释放面板和图片缓存.
func _enter_tree() -> void:
    main_screen = EDITOR_SCRIPT.new() as MakeArmorEditor
    EditorInterface.get_editor_main_screen().add_child(main_screen)
    _make_visible(false)

func _exit_tree() -> void:
    if is_instance_valid(main_screen):
        main_screen.free()
    main_screen = null

func _has_main_screen() -> bool:
    return true

func _make_visible(visible: bool) -> void:
    if main_screen == null:
        return
    main_screen.visible = visible
    if visible:
        main_screen.activate_editor()

func _get_plugin_name() -> String:
    return "装备"

func _get_plugin_icon() -> Texture2D:
    return EditorInterface.get_editor_theme().get_icon("Script", "EditorIcons")

func _get_unsaved_status(_for_scene: String) -> String:
    if main_screen != null and main_screen.has_unsaved_changes():
        return "装备编辑器中的 item.armor.catalog.yaml 有未保存修改."
    return ""
