@tool
extends EditorPlugin

const EDITOR_SCRIPT := preload("res://addons/make_character/make_character_editor.gd")

var main_screen: MakeCharacterEditor

func _enter_tree() -> void:
    main_screen = EDITOR_SCRIPT.new() as MakeCharacterEditor
    EditorInterface.get_editor_main_screen().add_child(main_screen)
    _make_visible(false)

func _exit_tree() -> void:
    if main_screen != null and is_instance_valid(main_screen):
        main_screen.shutdown_editor()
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
    return "角色"

func _get_plugin_icon() -> Texture2D:
    return EditorInterface.get_editor_theme().get_icon("CharacterBody2D", "EditorIcons")

func _get_unsaved_status(_for_scene: String) -> String:
    if main_screen != null and main_screen.has_unsaved_changes():
        return "角色编辑器中的character.yaml或character.sprite.yaml有未保存修改."
    return ""

func _save_external_data() -> void:
    if main_screen != null and main_screen.has_unsaved_changes():
        main_screen.save_external_data()
