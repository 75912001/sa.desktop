class_name AssetPanel
extends Control

signal character_selected
signal pet_selected(pet_uuid: int)
signal warehouse_pet_selected(pet_uuid: int)
signal tab_selected(tab_index: int)
signal chat_message_send_requested(message: String)
signal carry_status_selected(pet_uuid: int, carry_status: int)
signal warehouse_deposit_requested(pet_uuid: int)
signal warehouse_withdraw_requested(pet_uuid: int)
signal pet_nick_set_requested(pet_uuid: int, nick: String)
signal pet_skill_set_requested(pet_uuid: int, slot_index: int, skill_id: int)
signal item_processing_requested(mode: int, pet_uuid: int, equipment_uuid: int, material_list: Array)
signal pet_exp_item_selected(pet_uuid: int, item_id: int)
signal character_exp_item_selected(item_id: int)
signal character_reward_item_selected(item_id: int)
signal pet_loyalty_item_selected(pet_uuid: int, item_id: int)
signal character_attribute_add_requested(attribute_type: int)
signal character_attribute_reset_requested(character_attribute: Dictionary, available_point: int)
signal character_equipment_replace_requested(equipment_type: int, equipment_uuid: int)
signal mail_selected(mail_uuid: int)
signal mail_read_requested(mail_uuid: int)
signal mail_delete_requested(mail_uuid: int)
signal mail_page_changed(page_index: int)
signal map_enter_requested(map_id: int)
signal task_map_enter_requested(map_id: int, task_id: int, step_id: int)
signal team_enabled_toggled(enabled: bool)
signal team_join_requested(target_aid: int, target_character_uuid: int)
signal team_leave_requested
signal team_disband_requested
signal team_kick_requested(target_aid: int, target_character_uuid: int)
signal task_accept_requested(task_id: int)
signal task_submit_requested(task_id: int, step_id: int)
signal task_reward_claim_requested(task_id: int, step_id: int)
signal task_challenge_requested(task_id: int, step_id: int)

const PetFramePlayerScript := preload("res://scripts/animation/pet.player.gd")
const CharacterFramePlayerScript := preload("res://scripts/animation/character.player.gd")
const PetStatusListItemScene := preload("res://scenes/pet.status.list.item.tscn")
const MailListItemScene := preload("res://scenes/mail.list.item.tscn")
const CharacterMapCatalog := preload("res://scripts/map/training.map.catalog.gd")
const CharacterTaskPanelScript := preload("res://scripts/tray/setting/task.panel.gd")
const PetSynthesisSequenceScript := preload("res://scripts/animation/pet.synthesis.sequence.player.gd")

const ASSET_TYPE_CHARACTER := 0
const ASSET_TYPE_PET := 1
const CHARACTER_SELECTION_KEY := -1
const ASSET_PET_TAB_INDEX := 0
const ASSET_PET_WAREHOUSE_TAB_INDEX := 1
const ASSET_ITEM_TAB_INDEX := 2
const ASSET_TASK_TAB_INDEX := 3
const ASSET_MAP_TAB_INDEX := 4
const ASSET_TEAM_TAB_INDEX := 5
const ASSET_COMBAT_LOG_TAB_INDEX := 6
const ASSET_CHAT_TAB_INDEX := 7
const ASSET_CATALOG_TAB_INDEX := 8
const ASSET_MAIL_TAB_INDEX := 9
const WAREHOUSE_LIST_ITEM_HEIGHT := 54.0
const WAREHOUSE_LIST_ITEM_SEPARATION := 0.0
const MAIL_LIST_ITEM_HEIGHT := 52.0
const MAIL_LIST_ITEM_SEPARATION := 4.0
const DEFAULT_PREDICTION_LEVEL := 140
const PET_WAREHOUSE_DEPOSIT_MENU_ID := 100
const PET_SKILL_MENU_DESCRIPTION_ID := 1
const PET_SKILL_MENU_FORGET_ID := 2
const PET_SKILL_MENU_PROCESSING_ID := 3
const PET_PROCESSING_SKILL_ID := 8100200
const PROCESSING_MODE_SYNTHESIS := 0
const PROCESSING_MODE_SKILL_ATTACH := 1
const PROCESSING_MODE_ELEMENT_ATTACH := 2
const PROCESSING_MODE_LABELS := ["合成", "附技能", "附元素"]
const PET_NICK_MAX_LENGTH := int(GPB.Constants.Constants_Character_Name_Max_Length)
const PET_MAX_LOYALTY := 100
const PET_SKILL_SLOT_COUNT := 7
const CHARACTER_ATTRIBUTE_ADD_NORMAL_SPRITE_ID := 9195
const CHARACTER_ATTRIBUTE_ADD_PRESSED_SPRITE_ID := 9196
const CHARACTER_ITEM_SLOT_BACKGROUND_SPRITE_ID := 242302
const CHARACTER_ITEM_BAG_COLUMNS := 6
const CHARACTER_ITEM_SLOT_SIZE := Vector2(51.0, 38.0)
const CHARACTER_ITEM_DETAIL_WINDOW_WIDTH := 280
const CHARACTER_ITEM_DETAIL_CONTENT_WIDTH := 258.0
const CHARACTER_ITEM_DETAIL_MIN_HEIGHT := 138
const CHARACTER_ITEM_DETAIL_OFFSET := Vector2i(8, 0)
const CHARACTER_ITEM_HIGHLIGHT_COLOR := Color("#48FF72")
const CHARACTER_ITEM_HIGHLIGHT_FLASH_DURATION := 0.45
const CHARACTER_ITEM_COUNT_COLOR := Color.WHITE
const CHARACTER_EQUIPMENT_SLOTS := {
    100: [GPB.EquipmentType.EquipmentType_Weapon, "CharacterEquipmentSlotR2C1", "武器"],
    101: [GPB.EquipmentType.EquipmentType_Accessory1, "CharacterEquipmentSlotR1C1", "首饰位1"],
    102: [GPB.EquipmentType.EquipmentType_Accessory2, "CharacterEquipmentSlotR1C3", "首饰位2"],
    103: [GPB.EquipmentType.EquipmentType_Chest, "CharacterEquipmentSlotR2C2", "铠甲"],
    104: [GPB.EquipmentType.EquipmentType_Helmet, "CharacterEquipmentSlotR1C2", "头盔"],
    105: [GPB.EquipmentType.EquipmentType_Shield, "CharacterEquipmentSlotR2C3", "盾牌"],
    106: [GPB.EquipmentType.EquipmentType_Belt, "CharacterEquipmentSlotR3C2", "腰带"],
    107: [GPB.EquipmentType.EquipmentType_Boots, "CharacterEquipmentSlotR3C3", "靴子"],
}
const CHARACTER_EQUIPMENT_DRAG_SOURCE_BAG := 1
const CHARACTER_EQUIPMENT_DRAG_SOURCE_EQUIPPED := 2
const CHARACTER_EQUIPMENT_DRAG_OPACITY := 0.65
const CHARACTER_EQUIPMENT_DRAG_DATA_TYPE := "character_equipment"
const CHARACTER_EQUIPMENT_ATTRIBUTE_LABEL_BY_KEY := {
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Attack: "攻击",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Defence: "防御",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Quick: "敏捷",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_MaxHP: "生命",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_MaxMP: "魔法",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Luck: "运气",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Charm: "魅力",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Avoid: "闪避",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_PoisonResistance: "抗毒",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_ParalysisResistance: "抗麻痹",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_SleepResistance: "抗睡眠",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_StoneResistance: "抗石化",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_DrunkResistance: "抗酒醉",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_ConfusionResistance: "抗混乱",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Critical: "暴击",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Counter: "反击",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_DamageBonusPercent: "伤害加成",
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_CritDamageBonusPercent: "暴击伤害加成",
}
const CHARACTER_ATTRIBUTE_RESET_MIN_ALLOCATED_POINT := 20
const CHARACTER_ATTRIBUTE_RESET_MAX_TOTAL_POINT := 1000
const PREVIEW_BOTTOM_PADDING := 48.0
const UNAVAILABLE_VALUE_TEXT := "--"
const EMPTY_CHAT_TEXT := "系统: 可使用下方 GM 命令模板."
const EMPTY_COMBAT_LOG_TEXT := "暂无战况."
const GM_COMMAND_TEMPLATES := [
    "gm item add 3000001 1",
    "gm pet add 4000277 5 140",
    "gm mail add 系统测试|这是一封系统测试邮件",
]
const CATALOG_PET_ACTION_LABEL_BY_ENUM := {
    GPB.PetAction.PetAction_Attack: "攻击",
    GPB.PetAction.PetAction_Faint: "倒地",
    GPB.PetAction.PetAction_Hurt: "受伤",
    GPB.PetAction.PetAction_Defense: "防御",
    GPB.PetAction.PetAction_Stand: "站立",
    GPB.PetAction.PetAction_Walk: "行走",
}
const ASSET_TAB_FONT_SIZE := 16
const ASSET_TAB_HORIZONTAL_MARGIN := 6.0
const ASSET_TAB_VERTICAL_MARGIN := 3.0
const PAGER_BUTTON_SIZE := Vector2(22.0, 22.0)

const BACKGROUND_COLOR := Color("#282D32")
const PANEL_COLOR := Color("#343A40")
const ALTERNATE_PANEL_COLOR := Color("#3D444B")
const BORDER_COLOR := Color("#666F78")
const TEXT_COLOR := Color("#F4F1EA")
const SECONDARY_TEXT_COLOR := Color("#BEC5CB")
const GOLD_COLOR := Color("#E4A23A")
const AVAILABLE_POINT_COLOR := Color("#FFFF00")
const HOVER_COLOR := Color("#4A535C")
const SELECTED_COLOR := Color("#614424")
const DISABLED_COLOR := Color("#30353A")
const DISABLED_TEXT_COLOR := Color("#737B83")
const ERROR_COLOR := Color("#EF5A5A")
const HP_COLOR := Color("#36BCE8")
const EXP_COLOR := Color("#E5A43B")
const EARTH_COLOR := Color("#63B84A")
const WATER_COLOR := Color("#36A9E1")
const FIRE_COLOR := Color("#EF4747")
const WIND_COLOR := Color("#D7D934")

var _asset_data_by_key: Dictionary = {}
var _item_by_asset_key: Dictionary = {}
var _character_record = null
var _character_effective_attribute = null
var _pet_warehouse_record_map: Dictionary = {}
var _selected_asset_key_by_tab: Dictionary = {
    ASSET_PET_TAB_INDEX: CHARACTER_SELECTION_KEY,
    ASSET_PET_WAREHOUSE_TAB_INDEX: 0,
}
var _selected_asset_key := 0
var _current_collection_tab_index := ASSET_PET_TAB_INDEX
var _ignore_tab_change := false
var _status_menu_pet_uuid := 0
var _status_menu: PopupMenu
var _pet_rename_pet_uuid := 0
var _pet_rename_dialog: ConfirmationDialog
var _pet_rename_edit: LineEdit
var _pet_exp_item_ids: Array[int] = []
var _pet_exp_item_count_by_id: Dictionary = {}
var _character_exp_item_ids: Array[int] = []
var _character_exp_item_count_by_id: Dictionary = {}
var _exp_item_menu_asset_key := 0
var _exp_item_menu: PopupMenu
var _pet_loyalty_item_ids: Array[int] = []
var _pet_loyalty_item_count_by_id: Dictionary = {}
var _loyalty_item_menu_pet_uuid := 0
var _loyalty_item_menu: PopupMenu
var _skill_description_dialog: AcceptDialog
var _skill_menu: PopupMenu
var _skill_menu_pet_uuid := 0
var _skill_menu_slot_index := -1
var _skill_menu_current_skill_id := 0
var _skill_confirm_dialog: ConfirmationDialog
var _skill_confirm_pet_uuid := 0
var _skill_confirm_slot_index := -1
var _skill_confirm_skill_id := 0
var _synthesis_online := false
var _synthesis_in_combat := false
var _synthesis_gateway_pending := false
var _synthesis_active := false
var _synthesis_running := false
var _synthesis_mode := PROCESSING_MODE_SYNTHESIS
var _synthesis_pet_uuid := 0
var _synthesis_pet_id := 0
var _synthesis_equipment_uuid := 0
var _synthesis_material_ids: Array[int] = []
var _synthesis_material_count_by_id: Dictionary = {}
var _synthesis_response = null
var _synthesis_error_message := ""
var _synthesis_controls: VBoxContainer
var _synthesis_mode_buttons: Array[Button] = []
var _synthesis_bag_column: VBoxContainer
var _synthesis_action_row: HBoxContainer
var _synthesis_material_scroll: ScrollContainer
var _synthesis_material_list: VBoxContainer
var _synthesis_summary_label: Label
var _synthesis_status_label: Label
var _synthesis_start_button: Button
var _synthesis_cancel_button: Button
var _synthesis_slot_highlights: Array[Panel] = []
var _synthesis_sequence: PetSynthesisSequencePlayer
var _synthesis_result_dialog: AcceptDialog
var _synthesis_result_icon: TextureRect
var _synthesis_result_text: RichTextLabel
var _preview_player: FramePlayer
var _preview_asset_id := 0
var _preview_direction := GPB.AssetDirection.AssetDirection_Unspecified
var _chat_message_list: Array[String] = []
var _combat_log_text := ""
var _catalog_family_names: Array[String] = []
var _catalog_pet_ids_by_family: Dictionary = {}
var _catalog_family_button_by_name: Dictionary = {}
var _catalog_family_children_by_name: Dictionary = {}
var _catalog_pet_button_by_id: Dictionary = {}
var _catalog_expanded_family_names: Dictionary[String, bool] = {}
var _selected_catalog_pet_id := 0
var _catalog_preview_player: PetFramePlayer
# 图鉴预览方向独立于战斗和人·宠详情, 每次选择宠物时恢复为左下方向.
var _catalog_preview_direction := GPB.AssetDirection.AssetDirection_DownLeft
var _character_attribute_add_enabled := false
var _character_attribute_add_pending := false
var _character_attribute_reset_enabled := false
var _character_attribute_reset_pending := false
var _character_attribute_reset_total_point := 0
var _character_attribute_reset_values := {
    "vitality": 0,
    "strength": 0,
    "toughness": 0,
    "dexterity": 0,
}
var _character_attribute_reset_dialog: ConfirmationDialog
var _character_attribute_reset_available_point_label: Label
var _character_attribute_reset_value_label_by_key: Dictionary = {}
var _character_attribute_reset_combat_value_label_by_key: Dictionary = {}
var _character_item_bag_icons: Array[TextureRect] = []
var _character_item_bag_count_labels: Array[Label] = []
var _character_item_bag_item_ids: Array[int] = []
var _character_item_bag_item_counts: Array[int] = []
var _character_item_bag_equipment_uuids: Array[int] = []
var _character_item_bag_equipment_records: Array = []
var _character_item_bag_has_capacity_for_equipment := false
var _character_item_hovered_slot_index := -1
var _character_item_highlight: Panel
var _character_item_highlight_tween: Tween
var _character_item_detail_window: Window
var _character_item_detail_panel: PanelContainer
var _character_item_detail_texture: TextureRect
var _character_item_detail_name: Label
var _character_item_detail_description: RichTextLabel
var _character_equipment_controls: Dictionary[int, TextureRect] = {}
var _character_equipment_icons: Dictionary[int, TextureRect] = {}
var _character_equipment_records: Dictionary = {}
var _character_equipment_drop_highlights: Array[Panel] = []
var _character_equipment_drop_highlight_tween: Tween
var _preview_character_weapon_type := GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
var _warehouse_page_index := 0
var _warehouse_page_size := 1
var _mailbox_online := false
var _mailbox_loaded := false
var _mailbox_loading := false
var _mailbox_error_message := ""
var _mail_record_by_uuid: Dictionary = {}
var _mail_page_index := 0
var _mail_page_size := 1
var _selected_mail_uuid := 0
var _mail_item_by_uuid: Dictionary = {}
var _mail_delete_dialog: ConfirmationDialog
var _mail_unread_dot_icon: ImageTexture
var _page_size_refresh_queued := false
var _team_online := false
var _team_in_combat := false
var _team_pending := false
var _team_error_message := ""
var _team_character_aid := 0
var _team_character_uuid := 0
var _team_character_list: Array = []
var _test_map_entries: Array[Dictionary] = []
var _training_map_entries: Array[Dictionary] = []
var _task_map_entries: Array[Dictionary] = []
var _map_item_panel_by_id: Dictionary = {}
var _map_enter_button_by_id: Dictionary = {}
var _test_map_family_expanded := false
var _training_map_family_expanded := false
var _task_map_family_expanded := false
var _map_online := false
var _map_in_combat := false
var _map_own_team_member := false
var _map_pending_id := 0
var _current_map_id := 0
var _current_map_team_list: Array = []
var _expanded_current_map_team_by_identity: Dictionary = {}
var _task_operation_state: Dictionary = {}
var _task_error_message := ""
var task_page: CharacterTaskPanelScript
var team_page: Control
var team_enabled_check: CheckBox
var team_leave_button: Button
var team_disband_button: Button
var team_status_label: Label
var team_member_list: VBoxContainer


var collection_pager: HBoxContainer
var collection_page_previous_button: Button
var collection_page_label: Label
var collection_page_next_button: Button
var mail_page: Control
var mail_list_panel: PanelContainer
var mail_list: VBoxContainer
var mail_page_previous_button: Button
var mail_page_label: Label
var mail_page_next_button: Button
var mail_detail_panel: PanelContainer
var mail_detail_empty: CenterContainer
var mail_detail_empty_label: Label
var mail_detail_content: VBoxContainer
var mail_detail_title: Label
var mail_detail_create_time: Label
var mail_detail_expire_time: Label
var mail_detail_body: RichTextLabel
var mail_delete_button: Button
var gm_help_panel: PanelContainer
var gm_template_edits: Array[LineEdit] = []
var gm_template_fill_buttons: Array[Button] = []

@onready var asset_tabs: TabContainer = %AssetTabs
@onready var pet_page: Control = %PetPage
@onready var pet_warehouse_page: Control = %PetWarehousePage
@onready var combat_log_panel: PanelContainer = %CombatLogPanel
@onready var combat_log_text: RichTextLabel = %CombatLogText
@onready var chat_history_panel: PanelContainer = %ChatHistoryPanel
@onready var chat_history: RichTextLabel = %ChatHistory
@onready var chat_input: LineEdit = %ChatInput
@onready var chat_send_button: Button = %ChatSendButton
@onready var item_gm_panel: PanelContainer = %ItemGMPanel
@onready var item_selector: OptionButton = %ItemSelector
@onready var item_quantity_input: SpinBox = %ItemQuantityInput
@onready var item_add_button: Button = %ItemAddButton
@onready var training_map_panel: PanelContainer = %TrainingMapPanel
@onready var test_map_family_button: Button = %TestMapFamilyButton
@onready var test_map_children: MarginContainer = %TestMapChildren
@onready var test_map_list: VBoxContainer = %TestMapList
@onready var training_map_family_button: Button = %TrainingMapFamilyButton
@onready var training_map_children: MarginContainer = %TrainingMapChildren
@onready var training_map_list: VBoxContainer = %TrainingMapList
@onready var task_map_family_button: Button = %TaskMapFamilyButton
@onready var task_map_children: MarginContainer = %TaskMapChildren
@onready var task_map_list: VBoxContainer = %TaskMapList
@onready var current_map_panel: PanelContainer = %CurrentMapPanel
@onready var current_map_title: Label = %CurrentMapTitle
@onready var current_map_empty: CenterContainer = %CurrentMapEmpty
@onready var current_map_empty_label: Label = %CurrentMapEmptyLabel
@onready var current_map_roster_scroll: ScrollContainer = %CurrentMapRosterScroll
@onready var current_map_roster: VBoxContainer = %CurrentMapRoster
@onready var catalog_family_panel: PanelContainer = %CatalogFamilyPanel
@onready var catalog_family_list: VBoxContainer = %CatalogFamilyList
@onready var catalog_pets_panel: PanelContainer = %CatalogPetsPanel
@onready var catalog_detail_empty: CenterContainer = %CatalogDetailEmpty
@onready var catalog_detail_empty_label: Label = %CatalogDetailEmptyLabel
@onready var catalog_pet_top_row: HBoxContainer = %CatalogPetTopRow
@onready var catalog_detail_scroll: ScrollContainer = %CatalogDetailScroll
@onready var catalog_bestiary_image: TextureRect = %CatalogBestiaryImage
@onready var catalog_pet_preview_panel: PanelContainer = %CatalogPetPreviewPanel
@onready var catalog_pet_preview_area: Control = %CatalogPetPreviewArea
@onready var catalog_pet_preview_identity_panel: PanelContainer = %CatalogPetPreviewIdentityPanel
@onready var catalog_pet_preview_family_label: Label = %CatalogPetPreviewFamilyLabel
@onready var catalog_pet_preview_config_name_label: Label = %CatalogPetPreviewConfigNameLabel
@onready var catalog_pet_name_label: Label = %CatalogPetNameLabel
@onready var catalog_element_icon_row: ElementIconRow = %CatalogElementIconRow
@onready var catalog_pet_action_selector: OptionButton = %CatalogPetActionSelector
@onready var catalog_grade_selector: OptionButton = %CatalogGradeSelector
@onready var catalog_level_input: SpinBox = %CatalogLevelInput
@onready var catalog_pet_add_button: Button = %CatalogPetAddButton
@onready var catalog_panel_reference_panel: PanelContainer = %CatalogPanelReferencePanel
@onready var catalog_level1_hp_average: Label = %CatalogLevel1HPAverage
@onready var catalog_level1_attack_average: Label = %CatalogLevel1AttackAverage
@onready var catalog_level1_defense_average: Label = %CatalogLevel1DefenseAverage
@onready var catalog_level1_agility_average: Label = %CatalogLevel1AgilityAverage
@onready var catalog_level140_hp_average: Label = %CatalogLevel140HPAverage
@onready var catalog_level140_attack_average: Label = %CatalogLevel140AttackAverage
@onready var catalog_level140_defense_average: Label = %CatalogLevel140DefenseAverage
@onready var catalog_level140_agility_average: Label = %CatalogLevel140AgilityAverage
@onready var catalog_growth_rate_label: Label = %CatalogGrowthRateLabel
@onready var catalog_pet_skill_label: Label = %CatalogPetSkillLabel
@onready var content_row: HBoxContainer = %ContentRow
@onready var left_panel: PanelContainer = %LeftPanel
@onready var detail_panel: PanelContainer = %DetailPanel
@onready var preview_panel: PanelContainer = %PreviewPanel
@onready var pet_list: VBoxContainer = %PetList
@onready var pet_scroll: ScrollContainer = pet_list.get_parent() as ScrollContainer
@onready var detail_empty: CenterContainer = %DetailEmpty
@onready var empty_label: Label = %EmptyLabel
@onready var detail_content: VBoxContainer = %DetailContent
@onready var preview_area: Control = %PreviewArea
@onready var rebirth_badge: Label = %RebirthBadge
@onready var character_available_point_label: Label = %CharacterAvailablePointLabel
@onready var character_dp_label: Label = %CharacterDpLabel
@onready var pet_preview_identity_panel: PanelContainer = %PetPreviewIdentityPanel
@onready var pet_preview_family_label: Label = %PetPreviewFamilyLabel
@onready var pet_preview_config_name_label: Label = %PetPreviewConfigNameLabel
@onready var summary_vbox := %PetNameLabel.get_parent() as VBoxContainer
@onready var pet_name_label: Label = %PetNameLabel
@onready var pet_identity_label: Label = %PetIdentityLabel
@onready var grade_badge: Label = %GradeBadge
@onready var mini_grid: GridContainer = %MiniGrid
@onready var combat_power_label: Label = %CombatPowerLabel
@onready var combat_power_value: Label = %CombatPowerValue
@onready var loyalty_label: Label = %LoyaltyLabel
@onready var loyalty_value: Label = %LoyaltyValue
@onready var loyalty_add_button: Button = %LoyaltyAddButton
@onready var element_icon_row: ElementIconRow = %ElementIconRow
@onready var exp_progress: ProgressBar = %ExpProgress
@onready var exp_value: Label = %ExpValue
@onready var exp_add_button: Button = %ExpAddButton
@onready var exp_margin: MarginContainer = %ExpMargin
@onready var exp_row: HBoxContainer = %ExpRow
@onready var exp_label: Label = %ExpLabel
@onready var skill_area_panel: PanelContainer = %SkillAreaPanel
@onready var growth_grid: GridContainer = %GrowthGrid
@onready var growth_matrix_panel: PanelContainer = %GrowthMatrixPanel
@onready var character_equipment_grid: GridContainer = %CharacterEquipmentGrid
@onready var character_lower_row: HBoxContainer = %CharacterLowerRow
@onready var character_stats_column: VBoxContainer = %CharacterStatsColumn
@onready var character_stats_grid: GridContainer = %CharacterStatsGrid
@onready var character_item_bag_grid: GridContainer = %CharacterItemBagGrid
@onready var character_durability_value: Label = %CharacterDurabilityValue
@onready var character_attack_value: Label = %CharacterAttackValue
@onready var character_defense_value: Label = %CharacterDefenseValue
@onready var character_agility_value: Label = %CharacterAgilityValue
@onready var character_vitality_value: Label = %CharacterVitalityValue
@onready var character_strength_value: Label = %CharacterStrengthValue
@onready var character_toughness_value: Label = %CharacterToughnessValue
@onready var character_dexterity_value: Label = %CharacterDexterityValue
@onready var character_charm_value: Label = %CharacterCharmValue
@onready var character_charm_add_button: Button = %CharacterCharmAddButton
@onready var character_attribute_reset_button: Button = %CharacterAttributeResetButton
@onready var character_vitality_add_button: TextureButton = %CharacterVitalityAddButton
@onready var character_strength_add_button: TextureButton = %CharacterStrengthAddButton
@onready var character_toughness_add_button: TextureButton = %CharacterToughnessAddButton
@onready var character_dexterity_add_button: TextureButton = %CharacterDexterityAddButton
@onready var initial_level_value: Label = %InitialLevelValue
@onready var initial_durability_value: Label = %InitialDurabilityValue
@onready var initial_attack_value: Label = %InitialAttackValue
@onready var initial_defense_value: Label = %InitialDefenseValue
@onready var initial_agility_value: Label = %InitialAgilityValue
@onready var current_level_value: Label = %CurrentLevelValue
@onready var current_durability_value: Label = %CurrentDurabilityValue
@onready var current_attack_value: Label = %CurrentAttackValue
@onready var current_defense_value: Label = %CurrentDefenseValue
@onready var current_agility_value: Label = %CurrentAgilityValue
@onready var total_growth_value: Label = %TotalGrowthValue
@onready var durability_growth_value: Label = %DurabilityGrowthValue
@onready var attack_growth_value: Label = %AttackGrowthValue
@onready var defense_growth_value: Label = %DefenseGrowthValue
@onready var agility_growth_value: Label = %AgilityGrowthValue
@onready var prediction_level_input: SpinBox = %PredictionLevelInput
@onready var predicted_durability_value: Label = %PredictedDurabilityValue
@onready var predicted_attack_value: Label = %PredictedAttackValue
@onready var predicted_defense_value: Label = %PredictedDefenseValue
@onready var predicted_agility_value: Label = %PredictedAgilityValue
@onready var skill_list: VBoxContainer = %SkillList

func _ready() -> void:
    _move_content_to_page(ASSET_PET_TAB_INDEX)
    _mail_unread_dot_icon = _create_mail_unread_dot_icon()
    _build_collection_pager()
    _build_mail_page()
    _build_task_page()
    _build_team_page()
    _build_gm_help()
    _configure_tabs()
    _configure_gm_controls()
    _configure_map_controls()
    _configure_catalog_preview_controls()
    _configure_character_attribute_add_buttons()
    _configure_character_equipment_grid()
    _configure_character_item_bag_grid()
    _build_synthesis_controls()
    _build_synthesis_result_dialog()
    _build_character_item_detail_window()
    get_window().focus_exited.connect(_hide_character_item_detail)
    _build_character_attribute_reset_dialog()
    _build_catalog_family_list()
    _apply_theme()
    _stabilize_detail_layout()
    _build_status_menu()
    _build_pet_rename_dialog()
    _build_exp_item_menu()
    _build_loyalty_item_menu()
    _build_skill_description_dialog()
    _build_skill_management_controls()
    _build_mail_delete_dialog()
    asset_tabs.tab_changed.connect(_on_tab_changed)
    preview_area.resized.connect(_layout_preview)
    preview_area.gui_input.connect(_on_preview_area_gui_input)
    preview_area.resized.connect(_sync_catalog_preview_geometry)
    catalog_pet_preview_area.resized.connect(_layout_catalog_preview)
    call_deferred("_sync_catalog_preview_geometry")
    exp_add_button.pressed.connect(_on_exp_add_button_pressed)
    character_attribute_reset_button.pressed.connect(_show_character_attribute_reset_dialog)
    loyalty_add_button.pressed.connect(_on_loyalty_add_button_pressed)
    chat_send_button.pressed.connect(_submit_chat_message)
    chat_input.text_submitted.connect(_on_chat_input_text_submitted)
    chat_input.text_changed.connect(_on_chat_input_text_changed)
    chat_input.max_length = int(GatewayClient.MAX_GM_COMMAND_TEXT_LENGTH)
    item_add_button.pressed.connect(_on_item_add_button_pressed)
    catalog_pet_add_button.pressed.connect(_on_catalog_pet_add_button_pressed)
    catalog_pet_action_selector.item_selected.connect(_on_catalog_pet_action_selected)
    catalog_pet_preview_area.gui_input.connect(_on_catalog_pet_preview_area_gui_input)
    prediction_level_input.set_value_no_signal(float(DEFAULT_PREDICTION_LEVEL))
    prediction_level_input.value_changed.connect(_on_prediction_level_changed)
    _on_chat_input_text_changed(chat_input.text)
    _refresh_chat_history()
    _refresh_combat_log()
    _show_empty("请选择角色或宠物.")
    _queue_page_size_refresh()

func _notification(what: int) -> void:
    if what == NOTIFICATION_DRAG_END:
        _hide_character_equipment_drop_highlights()

func _configure_character_attribute_add_buttons() -> void:
    var normal_texture := GCfgMgr.common_sprite_config.get_static_texture_by_id(CHARACTER_ATTRIBUTE_ADD_NORMAL_SPRITE_ID)
    var pressed_texture := GCfgMgr.common_sprite_config.get_static_texture_by_id(CHARACTER_ATTRIBUTE_ADD_PRESSED_SPRITE_ID)
    assert(normal_texture != null, "角色属性加点按钮普通纹理不存在: sprite=%d" % CHARACTER_ATTRIBUTE_ADD_NORMAL_SPRITE_ID)
    assert(pressed_texture != null, "角色属性加点按钮按下纹理不存在: sprite=%d" % CHARACTER_ATTRIBUTE_ADD_PRESSED_SPRITE_ID)
    var button_by_attribute_type := {
        GPB.CharacterAttributeType.CharacterAttributeType_Vitality: character_vitality_add_button,
        GPB.CharacterAttributeType.CharacterAttributeType_Strength: character_strength_add_button,
        GPB.CharacterAttributeType.CharacterAttributeType_Toughness: character_toughness_add_button,
        GPB.CharacterAttributeType.CharacterAttributeType_Dexterity: character_dexterity_add_button,
    }
    for attribute_type in button_by_attribute_type:
        var button := button_by_attribute_type[attribute_type] as TextureButton
        button.texture_normal = normal_texture
        button.texture_pressed = pressed_texture
        button.texture_disabled = normal_texture
        button.tooltip_text = "增加 1 点属性."
        button.pressed.connect(_on_character_attribute_add_pressed.bind(int(attribute_type)))

func _configure_character_equipment_grid() -> void:
    for slot_index in CHARACTER_EQUIPMENT_SLOTS:
        var definition: Array = CHARACTER_EQUIPMENT_SLOTS[slot_index]
        var slot := character_equipment_grid.get_node(str(definition[1])) as TextureRect
        assert(slot != null, "角色装备位置不存在: %s." % definition[1])
        _character_equipment_controls[slot_index] = slot
        slot.tooltip_text = str(definition[2])
        if AccessoryRules.is_slot(int(definition[0])):
            slot.tooltip_text += ": 可穿戴首饰, 两个首饰位不能使用相同类型."
        slot.mouse_filter = Control.MOUSE_FILTER_PASS
        slot.mouse_entered.connect(_on_character_item_slot_mouse_entered.bind(slot_index))
        slot.mouse_exited.connect(_on_character_item_slot_mouse_exited.bind(slot_index))
        slot.gui_input.connect(_on_character_equipment_gui_input.bind(slot_index))
        slot.set_drag_forwarding(
            _get_character_equipment_drag_data.bind(slot, CHARACTER_EQUIPMENT_DRAG_SOURCE_EQUIPPED, slot_index),
            _can_drop_character_equipment_data.bind(slot_index),
            _drop_character_equipment_data.bind(slot_index)
        )
        var icon := TextureRect.new()
        icon.name = str(Constants.CHARACTER_EQUIPMENT_SLOT_FIELDS[definition[0]]).capitalize() + "Icon"
        icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
        icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        slot.add_child(icon)
        icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _character_equipment_icons[slot_index] = icon

# 随身物品没有稳定槽位编号. 可堆叠道具按 ID、装备按 UUID 升序填入固定位置,
# 保证同一份权威背包快照始终得到稳定布局, 空余位置保留原版背景板.
func _configure_character_item_bag_grid() -> void:
    var slot_count := int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount)
    assert(slot_count > 0 and slot_count % CHARACTER_ITEM_BAG_COLUMNS == 0, "角色随身物品容量无法按固定列数完整排列.")
    assert(character_item_bag_grid.get_child_count() == 0, "角色随身物品位置被重复初始化.")
    var slot_texture := GCfgMgr.common_sprite_config.get_static_texture_by_id(CHARACTER_ITEM_SLOT_BACKGROUND_SPRITE_ID)
    assert(slot_texture != null, "角色随身物品背景板不存在: sprite=%d" % CHARACTER_ITEM_SLOT_BACKGROUND_SPRITE_ID)
    assert(slot_texture.get_size().is_equal_approx(CHARACTER_ITEM_SLOT_SIZE), "角色随身物品背景板必须保持原始 51x38 尺寸.")
    character_item_bag_grid.columns = CHARACTER_ITEM_BAG_COLUMNS
    _character_item_bag_icons.clear()
    _character_item_bag_count_labels.clear()
    _character_item_bag_item_ids.clear()
    _character_item_bag_item_ids.resize(slot_count)
    _character_item_bag_item_ids.fill(0)
    _character_item_bag_item_counts.clear()
    _character_item_bag_item_counts.resize(slot_count)
    _character_item_bag_item_counts.fill(0)
    _character_item_bag_equipment_uuids.clear()
    _character_item_bag_equipment_uuids.resize(slot_count)
    _character_item_bag_equipment_uuids.fill(0)
    _character_item_bag_equipment_records.clear()
    _character_item_bag_equipment_records.resize(slot_count)
    _character_item_bag_equipment_records.fill(null)
    for slot_index in range(slot_count):
        var slot := TextureRect.new()
        slot.name = "CharacterItemBagSlot%02d" % (slot_index + 1)
        slot.custom_minimum_size = CHARACTER_ITEM_SLOT_SIZE
        slot.mouse_filter = Control.MOUSE_FILTER_PASS
        slot.mouse_entered.connect(_on_character_item_slot_mouse_entered.bind(slot_index))
        slot.mouse_exited.connect(_on_character_item_slot_mouse_exited.bind(slot_index))
        slot.gui_input.connect(_on_character_equipment_gui_input.bind(slot_index))
        slot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        slot.texture = slot_texture
        slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        slot.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
        slot.clip_contents = true
        slot.set_drag_forwarding(
            _get_character_equipment_drag_data.bind(
                slot,
                CHARACTER_EQUIPMENT_DRAG_SOURCE_BAG,
                slot_index
            ),
            _can_drop_character_equipment_data.bind(slot_index),
            _drop_character_equipment_data.bind(slot_index)
        )
        character_item_bag_grid.add_child(slot)

        var icon := TextureRect.new()
        icon.name = "ItemIcon"
        icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
        icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        slot.add_child(icon)
        icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _character_item_bag_icons.append(icon)

        # 数量覆盖在图标右下角, 黑色描边确保浅色素材图标上仍然清晰可读.
        var count_label := Label.new()
        count_label.name = "ItemCount"
        count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
        count_label.add_theme_font_size_override("font_size", 12)
        count_label.add_theme_color_override("font_color", CHARACTER_ITEM_COUNT_COLOR)
        count_label.add_theme_color_override("font_outline_color", Color.BLACK)
        count_label.add_theme_constant_override("outline_size", 3)
        slot.add_child(count_label)
        count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _character_item_bag_count_labels.append(count_label)

        var synthesis_highlight := Panel.new()
        synthesis_highlight.name = "SynthesisSelection"
        synthesis_highlight.visible = false
        synthesis_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
        synthesis_highlight.add_theme_stylebox_override("panel", _synthesis_material_highlight_style())
        slot.add_child(synthesis_highlight)
        synthesis_highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _synthesis_slot_highlights.append(synthesis_highlight)

    _character_item_highlight = Panel.new()
    _character_item_highlight.name = "CharacterItemHighlight"
    _character_item_highlight.visible = false
    _character_item_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var highlight_style := StyleBoxFlat.new()
    highlight_style.bg_color = Color.TRANSPARENT
    highlight_style.border_color = CHARACTER_ITEM_HIGHLIGHT_COLOR
    highlight_style.set_border_width_all(2)
    highlight_style.set_corner_radius_all(2)
    _character_item_highlight.add_theme_stylebox_override("panel", highlight_style)
    add_child(_character_item_highlight)

# 加工控制区与角色属性列占用同一位置. 左栏只放模式、摘要和待加工列表并延伸到底部;
# 右栏依次放背包、状态和操作按钮, 两栏互不争抢纵向空间.
func _build_synthesis_controls() -> void:
    _synthesis_controls = VBoxContainer.new()
    _synthesis_controls.name = "PetSynthesisControls"
    _synthesis_controls.custom_minimum_size = Vector2(190.0, 190.0)
    _synthesis_controls.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _synthesis_controls.visible = false
    _synthesis_controls.add_theme_constant_override("separation", 4)
    character_lower_row.add_child(_synthesis_controls)
    character_lower_row.move_child(_synthesis_controls, character_stats_column.get_index() + 1)

    var mode_row := HBoxContainer.new()
    mode_row.name = "ProcessingModeRow"
    mode_row.add_theme_constant_override("separation", 2)
    _synthesis_controls.add_child(mode_row)
    for mode in range(PROCESSING_MODE_LABELS.size()):
        var mode_button := Button.new()
        mode_button.name = "ProcessingModeButton%d" % mode
        mode_button.text = PROCESSING_MODE_LABELS[mode]
        mode_button.toggle_mode = true
        mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        mode_button.pressed.connect(_on_synthesis_mode_pressed.bind(mode))
        mode_row.add_child(mode_button)
        _synthesis_mode_buttons.append(mode_button)

    _synthesis_summary_label = Label.new()
    _synthesis_summary_label.add_theme_font_size_override("font_size", 11)
    _synthesis_controls.add_child(_synthesis_summary_label)

    _synthesis_material_scroll = ScrollContainer.new()
    _synthesis_material_scroll.name = "ProcessingMaterialScroll"
    _synthesis_material_scroll.custom_minimum_size = Vector2(0.0, 120.0)
    _synthesis_material_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _synthesis_controls.add_child(_synthesis_material_scroll)
    _synthesis_material_list = VBoxContainer.new()
    _synthesis_material_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _synthesis_material_scroll.add_child(_synthesis_material_list)

    _synthesis_bag_column = VBoxContainer.new()
    _synthesis_bag_column.name = "ProcessingBagColumn"
    _synthesis_bag_column.add_theme_constant_override("separation", 4)
    _synthesis_bag_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
    character_lower_row.add_child(_synthesis_bag_column)
    character_item_bag_grid.reparent(_synthesis_bag_column)

    _synthesis_status_label = Label.new()
    _synthesis_status_label.name = "ProcessingStatusLabel"
    _synthesis_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _synthesis_status_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _synthesis_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _synthesis_status_label.clip_text = true
    _synthesis_status_label.add_theme_font_size_override("font_size", 11)
    _synthesis_bag_column.add_child(_synthesis_status_label)

    _synthesis_action_row = HBoxContainer.new()
    _synthesis_action_row.name = "ProcessingActionRow"
    _synthesis_action_row.visible = false
    _synthesis_action_row.alignment = BoxContainer.ALIGNMENT_END
    _synthesis_action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _synthesis_bag_column.add_child(_synthesis_action_row)

    _synthesis_cancel_button = Button.new()
    _synthesis_cancel_button.text = "取消"
    _synthesis_cancel_button.pressed.connect(_exit_synthesis_mode)
    _synthesis_action_row.add_child(_synthesis_cancel_button)
    _synthesis_start_button = Button.new()
    _synthesis_start_button.text = "开始加工"
    _synthesis_start_button.custom_minimum_size.x = 112.0
    _synthesis_start_button.pressed.connect(_on_synthesis_start_pressed)
    _synthesis_action_row.add_child(_synthesis_start_button)

    _synthesis_sequence = PetSynthesisSequenceScript.new()
    _synthesis_sequence.name = "PetSynthesisSequence"
    _synthesis_sequence.visible = false
    detail_panel.add_child(_synthesis_sequence)
    _synthesis_sequence.request_ready.connect(_on_synthesis_request_ready)
    _synthesis_sequence.return_finished.connect(_on_synthesis_return_finished)

func _build_synthesis_result_dialog() -> void:
    _synthesis_result_dialog = AcceptDialog.new()
    _synthesis_result_dialog.name = "PetSynthesisResultDialog"
    _synthesis_result_dialog.title = "加工结果"
    _synthesis_result_dialog.ok_button_text = "确定"
    _synthesis_result_dialog.min_size = Vector2i(380, 210)
    _synthesis_result_dialog.get_label().hide()
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    _synthesis_result_dialog.add_child(row)
    _synthesis_result_icon = TextureRect.new()
    _synthesis_result_icon.custom_minimum_size = Vector2(72.0, 72.0)
    _synthesis_result_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _synthesis_result_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _synthesis_result_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    row.add_child(_synthesis_result_icon)
    _synthesis_result_text = RichTextLabel.new()
    _synthesis_result_text.bbcode_enabled = false
    _synthesis_result_text.fit_content = true
    _synthesis_result_text.custom_minimum_size = Vector2(270.0, 140.0)
    _synthesis_result_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(_synthesis_result_text)
    add_child(_synthesis_result_dialog)

func set_item_synthesis_state(online: bool, in_combat: bool, pending: bool) -> void:
    _synthesis_online = online
    _synthesis_in_combat = in_combat
    _synthesis_gateway_pending = pending
    _refresh_synthesis_controls()

func is_item_synthesis_active() -> bool:
    return _synthesis_active

# 完整背包通知可能先于加工响应到达. 活动模式只替换档案引用和格位内容,
# 不重建整个人宠页, 因而不会提前停止等待中的Stand或清除结果关联.
func refresh_item_synthesis_character_record(character_record) -> void:
    if not _synthesis_active:
        return
    _character_record = character_record
    _show_character_item_bag()
    _refresh_synthesis_slot_highlights()
    _refresh_synthesis_controls()

func complete_item_synthesis(response) -> void:
    complete_item_processing(PROCESSING_MODE_SYNTHESIS, response)

func complete_item_processing(mode: int, response) -> void:
    if not _synthesis_active or not _synthesis_running:
        return
    if mode != _synthesis_mode:
        fail_item_processing(_synthesis_mode, "加工响应模式与当前操作不一致.")
        return
    _synthesis_response = response
    _synthesis_error_message = ""
    _synthesis_sequence.finish_with_response()

func fail_item_synthesis(message: String) -> void:
    fail_item_processing(PROCESSING_MODE_SYNTHESIS, message)

func fail_item_processing(mode: int, message: String) -> void:
    if not _synthesis_active or not _synthesis_running:
        return
    if mode != _synthesis_mode:
        message = "加工响应模式与当前操作不一致."
    _synthesis_response = null
    _synthesis_error_message = message
    _synthesis_sequence.finish_with_response()

func _enter_synthesis_mode() -> void:
    if _synthesis_active or not _is_current_skill_menu_target_valid():
        return
    var data := _asset_data_by_key[_skill_menu_pet_uuid] as Dictionary
    if int(data.get("asset_type", -1)) != ASSET_TYPE_PET:
        return
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(_skill_menu_current_skill_id)
    if entry == null or not entry.processing or _skill_menu_current_skill_id != PET_PROCESSING_SKILL_ID:
        return
    _synthesis_active = true
    _synthesis_running = false
    _synthesis_mode = PROCESSING_MODE_SYNTHESIS
    _synthesis_pet_uuid = int(data["uuid"])
    _synthesis_pet_id = int(data["pet_id"])
    _synthesis_equipment_uuid = 0
    _synthesis_material_ids.clear()
    _synthesis_material_count_by_id.clear()
    _synthesis_response = null
    _synthesis_error_message = ""
    growth_matrix_panel.visible = false
    growth_grid.visible = false
    exp_row.visible = false
    character_equipment_grid.visible = false
    character_lower_row.visible = true
    character_lower_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    character_stats_column.visible = false
    character_item_bag_grid.visible = true
    _synthesis_controls.visible = true
    _synthesis_action_row.visible = true
    _show_character_item_bag()
    _set_synthesis_navigation_locked(true)
    _refresh_synthesis_slot_highlights()
    _refresh_synthesis_material_rows()
    _refresh_synthesis_controls()

func _exit_synthesis_mode() -> void:
    if not _synthesis_active or _synthesis_running:
        return
    _synthesis_active = false
    _synthesis_pet_uuid = 0
    _synthesis_pet_id = 0
    _synthesis_equipment_uuid = 0
    _synthesis_material_ids.clear()
    _synthesis_material_count_by_id.clear()
    _synthesis_controls.visible = false
    _synthesis_action_row.visible = false
    character_lower_row.size_flags_vertical = Control.SIZE_FILL
    character_stats_column.visible = true
    _set_synthesis_navigation_locked(false)
    _synthesis_sequence.visible = false
    if _preview_player != null:
        _preview_player.visible = true
    _refresh_synthesis_slot_highlights()
    var data = _asset_data_by_key.get(_selected_asset_key)
    if data is Dictionary:
        # 当前选择可能因档案刷新回到角色条目, 必须复用统一类型分发恢复详情.
        _show_detail(data as Dictionary)

func _on_synthesis_item_slot_input(event: InputEvent, slot_index: int) -> void:
    if _synthesis_running or event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
        return
    if slot_index < 0 or slot_index >= _character_item_bag_item_ids.size():
        return
    var equipment_uuid := int(_character_item_bag_equipment_uuids[slot_index])
    if _synthesis_mode != PROCESSING_MODE_SYNTHESIS and equipment_uuid > 0:
        _synthesis_equipment_uuid = 0 if _synthesis_equipment_uuid == equipment_uuid else equipment_uuid
        _refresh_synthesis_slot_highlights()
        _refresh_synthesis_controls()
        get_viewport().set_input_as_handled()
        return
    if _synthesis_mode != PROCESSING_MODE_SYNTHESIS and _synthesis_equipment_uuid <= 0:
        _refresh_synthesis_controls()
        return
    var item_id := int(_character_item_bag_item_ids[slot_index])
    if item_id < GPB.AssetID.AssetIDRange_Item_Material_Start or item_id > GPB.AssetID.AssetIDRange_Item_Material_End:
        return
    if _synthesis_material_count_by_id.has(item_id):
        _remove_synthesis_material(item_id)
    elif _synthesis_material_ids.size() < 8:
        _synthesis_material_ids.append(item_id)
        _synthesis_material_count_by_id[item_id] = 1
    _refresh_synthesis_slot_highlights()
    _refresh_synthesis_material_rows()
    _refresh_synthesis_controls()
    get_viewport().set_input_as_handled()

func _on_synthesis_mode_pressed(mode: int) -> void:
    if _synthesis_running or mode < PROCESSING_MODE_SYNTHESIS or mode > PROCESSING_MODE_ELEMENT_ATTACH:
        return
    if _synthesis_mode != mode:
        _synthesis_mode = mode
        _synthesis_equipment_uuid = 0
        _synthesis_material_ids.clear()
        _synthesis_material_count_by_id.clear()
        _refresh_synthesis_material_rows()
        _refresh_synthesis_slot_highlights()
    _refresh_synthesis_controls()

func _remove_synthesis_material(item_id: int) -> void:
    _synthesis_material_count_by_id.erase(item_id)
    _synthesis_material_ids.erase(item_id)

func _refresh_synthesis_material_rows() -> void:
    for child in _synthesis_material_list.get_children():
        child.queue_free()
    for item_id in _synthesis_material_ids:
        var slot_index := _character_item_bag_item_ids.find(item_id)
        var held_count := 0 if slot_index < 0 else int(_character_item_bag_item_counts[slot_index])
        var entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
        var row := HBoxContainer.new()
        _synthesis_material_list.add_child(row)
        var label := Label.new()
        label.text = str(item_id) if entry == null else entry.name
        label.tooltip_text = label.text
        label.clip_text = true
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(label)
        var count_input := SpinBox.new()
        count_input.min_value = 1
        count_input.max_value = mini(held_count, 999)
        count_input.step = 1
        count_input.custom_minimum_size.x = 62.0
        count_input.set_value_no_signal(float(clampi(int(_synthesis_material_count_by_id[item_id]), 1, maxi(1, int(count_input.max_value)))))
        count_input.value_changed.connect(_on_synthesis_material_count_changed.bind(item_id))
        row.add_child(count_input)
        var remove_button := Button.new()
        remove_button.text = "×"
        remove_button.pressed.connect(_on_synthesis_material_remove_pressed.bind(item_id))
        row.add_child(remove_button)
    _set_synthesis_material_controls_locked(_synthesis_running)

func _set_synthesis_material_controls_locked(locked: bool) -> void:
    for row in _synthesis_material_list.get_children():
        for control in row.get_children():
            if control is SpinBox:
                (control as SpinBox).editable = not locked
            elif control is Button:
                (control as Button).disabled = locked

func _set_synthesis_navigation_locked(locked: bool) -> void:
    asset_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
    for raw_asset_key in _item_by_asset_key.keys():
        var item := _item_by_asset_key[raw_asset_key] as PetStatusListItem
        var data := _asset_data_by_key.get(raw_asset_key, {}) as Dictionary
        item.disabled = locked or not bool(data.get("valid", false))
        if item.is_node_ready():
            item.rename_button.disabled = locked or item.disabled
            item.status_button.disabled = locked or item.disabled

func _on_synthesis_material_count_changed(value: float, item_id: int) -> void:
    if not _synthesis_material_count_by_id.has(item_id):
        return
    _synthesis_material_count_by_id[item_id] = int(value)
    _refresh_synthesis_controls()

func _on_synthesis_material_remove_pressed(item_id: int) -> void:
    if _synthesis_running:
        return
    _remove_synthesis_material(item_id)
    _refresh_synthesis_slot_highlights()
    _refresh_synthesis_material_rows()
    _refresh_synthesis_controls()

func _refresh_synthesis_slot_highlights() -> void:
    for slot_index in range(_synthesis_slot_highlights.size()):
        var highlight := _synthesis_slot_highlights[slot_index]
        var is_target := _synthesis_equipment_uuid > 0 and int(_character_item_bag_equipment_uuids[slot_index]) == _synthesis_equipment_uuid
        var is_material := _synthesis_material_count_by_id.has(int(_character_item_bag_item_ids[slot_index]))
        highlight.visible = _synthesis_active and (is_target or is_material)
        highlight.add_theme_stylebox_override("panel", _synthesis_target_highlight_style() if is_target else _synthesis_material_highlight_style())

func _synthesis_material_highlight_style() -> StyleBoxFlat:
    return _style_box(Color("#26A8FF33"), Color("#61D6FF"), 2, 2)

func _synthesis_target_highlight_style() -> StyleBoxFlat:
    return _style_box(Color("#E4A23A33"), GOLD_COLOR, 2, 2)

func _refresh_synthesis_controls() -> void:
    if _synthesis_controls == null or not _synthesis_active:
        return
    var total_count := 0
    var quantities_valid := true
    for item_id in _synthesis_material_ids:
        var slot_index := _character_item_bag_item_ids.find(item_id)
        var held_count := 0 if slot_index < 0 else int(_character_item_bag_item_counts[slot_index])
        var selected_count := int(_synthesis_material_count_by_id.get(item_id, 0))
        total_count += selected_count
        quantities_valid = quantities_valid and selected_count >= 1 and selected_count <= mini(held_count, 999)
    var target_name := ""
    var target_valid := _synthesis_mode == PROCESSING_MODE_SYNTHESIS
    if _synthesis_equipment_uuid > 0:
        var target_index := _character_item_bag_equipment_uuids.find(_synthesis_equipment_uuid)
        var target_record = null if target_index < 0 else _character_item_bag_equipment_records[target_index]
        var target_entry: ConfigItem.Entry = null if target_record == null else GCfgMgr.item_config.get_by_id(int(target_record.get_asset_id()))
        target_valid = target_record != null and target_entry != null and target_entry.is_equipment()
        target_name = (
            str(_synthesis_equipment_uuid)
            if target_entry == null
            else target_entry.get_instance_display_name(target_record)
        )
    _synthesis_summary_label.text = (
        "已选 %d/8 种, 共 %d 个" % [_synthesis_material_ids.size(), total_count]
        if _synthesis_mode == PROCESSING_MODE_SYNTHESIS
        else "目标: %s | 素材 %d/8 种" % ["未选择" if target_name.is_empty() else target_name, _synthesis_material_ids.size()]
    )
    var ready_status := "点击右侧素材选择投入." if _synthesis_mode == PROCESSING_MODE_SYNTHESIS else "先选目标装备, 再选择素材."
    var status := ready_status
    if not _synthesis_online:
        status = "角色尚未上线."
    elif _synthesis_in_combat:
        status = "战斗状态不可加工."
    elif not _character_item_bag_has_capacity_for_equipment:
        status = "背包至少需要一个空位."
    elif _synthesis_gateway_pending or _synthesis_running:
        status = "加工处理中..."
    elif _synthesis_mode != PROCESSING_MODE_SYNTHESIS and _synthesis_equipment_uuid <= 0:
        status = "请先选择背包中的目标装备."
    elif not target_valid:
        status = "目标装备已不在背包中."
    elif _synthesis_material_ids.is_empty():
        status = "请选择 1-8 种素材."
    elif not quantities_valid:
        status = "素材数量超出当前持有量或999."
    _synthesis_status_label.text = status
    _synthesis_status_label.tooltip_text = status
    _synthesis_status_label.add_theme_color_override("font_color", ERROR_COLOR if status != ready_status else SECONDARY_TEXT_COLOR)
    for mode in range(_synthesis_mode_buttons.size()):
        _synthesis_mode_buttons[mode].set_pressed_no_signal(mode == _synthesis_mode)
        _synthesis_mode_buttons[mode].disabled = _synthesis_running or _synthesis_gateway_pending
    _synthesis_start_button.disabled = (
        not _synthesis_online
        or _synthesis_in_combat
        or not _character_item_bag_has_capacity_for_equipment
        or _synthesis_gateway_pending
        or _synthesis_running
        or not target_valid
        or _synthesis_material_ids.is_empty()
        or _synthesis_material_ids.size() > 8
        or not quantities_valid
    )
    _synthesis_cancel_button.disabled = _synthesis_running

func _on_synthesis_start_pressed() -> void:
    _refresh_synthesis_controls()
    if _synthesis_start_button.disabled:
        return
    var material_anchors: Array[Vector2] = []
    if _synthesis_mode != PROCESSING_MODE_SYNTHESIS:
        var target_index := _character_item_bag_equipment_uuids.find(_synthesis_equipment_uuid)
        if target_index < 0:
            return
        var target_slot := character_item_bag_grid.get_child(target_index) as Control
        material_anchors.append(_synthesis_sequence.to_local(target_slot.global_position + target_slot.size * 0.5))
    for item_id in _synthesis_material_ids:
        var slot_index := _character_item_bag_item_ids.find(item_id)
        if slot_index < 0:
            return
        var slot := character_item_bag_grid.get_child(slot_index) as Control
        material_anchors.append(_synthesis_sequence.to_local(slot.global_position + slot.size * 0.5))
    var home_anchor := _synthesis_sequence.to_local(preview_area.global_position + _preview_anchor(preview_area.size))
    _synthesis_running = true
    _synthesis_response = null
    _synthesis_error_message = ""
    if _preview_player != null:
        _preview_player.visible = false
    _synthesis_sequence.visible = true
    _set_synthesis_material_controls_locked(true)
    _refresh_synthesis_controls()
    if not _synthesis_sequence.play_sequence(_synthesis_pet_id, home_anchor, material_anchors):
        _synthesis_running = false
        _synthesis_error_message = "无法启动宠物加工动画."
        _set_synthesis_material_controls_locked(false)
        _refresh_synthesis_controls()

func _on_synthesis_request_ready(pet_id: int) -> void:
    if not _synthesis_active or not _synthesis_running or pet_id != _synthesis_pet_id:
        return
    var material_list: Array[Dictionary] = []
    for item_id in _synthesis_material_ids:
        material_list.append({"id": item_id, "count": int(_synthesis_material_count_by_id[item_id])})
    item_processing_requested.emit(_synthesis_mode, _synthesis_pet_uuid, _synthesis_equipment_uuid, material_list)

func _on_synthesis_return_finished(pet_id: int) -> void:
    if not _synthesis_active or pet_id != _synthesis_pet_id:
        return
    _synthesis_running = false
    var response = _synthesis_response
    var error_message := _synthesis_error_message
    _exit_synthesis_mode()
    _show_synthesis_result(response, error_message)

func _show_synthesis_result(response, error_message: String) -> void:
    _synthesis_result_icon.texture = null
    if not error_message.is_empty():
        _synthesis_result_text.text = error_message
        _synthesis_result_dialog.popup_centered()
        return
    if response == null:
        return
    if bool(response.get_matched()):
        var equipment = response.get_result_equipment()
        var entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(equipment.get_asset_id()))
        if entry != null:
            _synthesis_result_icon.texture = entry.get_texture()
            _synthesis_result_text.text = "%s\nUUID: %d\n%s" % [
                entry.get_instance_display_name(equipment),
                int(equipment.get_uuid()),
                _build_character_equipment_detail_description(entry, equipment),
            ]
    elif response is GPB.ItemSynthesisRes:
        var returned_material = response.get_returned_material()
        var entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(returned_material.get_asset_id()))
        if entry != null:
            _synthesis_result_icon.texture = entry.get_texture()
            _synthesis_result_text.text = "配方未匹配, 返还 %s x%d." % [entry.name, int(returned_material.get_count())]
    else:
        var equipment = response.get_result_equipment()
        var entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(equipment.get_asset_id()))
        if entry != null:
            _synthesis_result_icon.texture = entry.get_texture()
            _synthesis_result_text.text = "配方未匹配, 装备未改变.\n%s\nUUID: %d\n%s" % [
                entry.get_instance_display_name(equipment),
                int(equipment.get_uuid()),
                _build_character_equipment_detail_description(entry, equipment),
            ]
    _synthesis_result_dialog.popup_centered()

func _get_character_equipment_drag_data(
    _at_position: Vector2,
    source_control: Control,
    drag_source: int,
    source_slot_index: int
) -> Variant:
    if _synthesis_active:
        return null
    var equipment_uuid := 0
    var texture: Texture2D
    if drag_source == CHARACTER_EQUIPMENT_DRAG_SOURCE_BAG:
        if source_slot_index < 0 or source_slot_index >= _character_item_bag_equipment_uuids.size():
            return null
        equipment_uuid = _character_item_bag_equipment_uuids[source_slot_index]
        texture = _character_item_bag_icons[source_slot_index].texture
    elif drag_source == CHARACTER_EQUIPMENT_DRAG_SOURCE_EQUIPPED:
        var equipped = _character_equipment_records.get(source_slot_index)
        if equipped == null:
            return null
        equipment_uuid = int(equipped.get_uuid())
        texture = _character_equipment_icons[source_slot_index].texture
    if equipment_uuid <= 0 or texture == null:
        return null

    _hide_character_item_detail()
    source_control.set_drag_preview(_new_character_equipment_drag_preview(texture))
    var data := {
        "type": CHARACTER_EQUIPMENT_DRAG_DATA_TYPE,
        "source": drag_source,
        "source_slot_index": source_slot_index,
        "equipment_uuid": equipment_uuid,
    }
    _show_character_equipment_drop_highlights(data)
    return data

func _new_character_equipment_drag_preview(texture: Texture2D) -> TextureRect:
    var preview := TextureRect.new()
    preview.custom_minimum_size = CHARACTER_ITEM_SLOT_SIZE
    preview.size = CHARACTER_ITEM_SLOT_SIZE
    preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
    preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    preview.texture = texture
    preview.modulate.a = CHARACTER_EQUIPMENT_DRAG_OPACITY
    return preview

func _can_drop_character_equipment_data(_at_position: Vector2, data: Variant, target_slot_index: int) -> bool:
    if not _is_character_equipment_drag_data(data):
        return false
    var drag_data: Dictionary = data
    var drag_source := int(drag_data.get("source", 0))
    var source_slot_index := int(drag_data.get("source_slot_index", -1))
    var equipment_uuid := int(drag_data.get("equipment_uuid", 0))
    if CHARACTER_EQUIPMENT_SLOTS.has(target_slot_index):
        if drag_source != CHARACTER_EQUIPMENT_DRAG_SOURCE_BAG or source_slot_index < 0 or source_slot_index >= _character_item_bag_equipment_records.size():
            return false
        var source_record = _character_item_bag_equipment_records[source_slot_index]
        if source_record == null or int(source_record.get_uuid()) != equipment_uuid:
            return false
        var entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(source_record.get_asset_id()))
        if entry == null:
            return false
        var target_type := int(CHARACTER_EQUIPMENT_SLOTS[target_slot_index][0])
        if not entry.matches_equipment_type(target_type):
            return false
        if not entry.is_accessory():
            return true
        for other_slot_index in CHARACTER_EQUIPMENT_SLOTS:
            if other_slot_index == target_slot_index or not AccessoryRules.is_slot(int(CHARACTER_EQUIPMENT_SLOTS[other_slot_index][0])):
                continue
            var other_record = _character_equipment_records.get(other_slot_index)
            if other_record != null:
                var other_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(other_record.get_asset_id()))
                if other_entry == null or other_entry.accessory_type == entry.accessory_type:
                    return false
        return true
    var equipped = _character_equipment_records.get(source_slot_index)
    return (
        drag_source == CHARACTER_EQUIPMENT_DRAG_SOURCE_EQUIPPED
        and equipped != null
        and int(equipped.get_uuid()) == equipment_uuid
        and _character_item_bag_has_capacity_for_equipment
        and target_slot_index >= 0
        and target_slot_index < _character_item_bag_equipment_uuids.size()
        and _character_item_bag_equipment_uuids[target_slot_index] == 0
    )

func _drop_character_equipment_data(at_position: Vector2, data: Variant, target_slot_index: int) -> void:
    if not _can_drop_character_equipment_data(at_position, data, target_slot_index):
        return
    var drag_data: Dictionary = data
    var equipping := CHARACTER_EQUIPMENT_SLOTS.has(target_slot_index)
    var slot_index := target_slot_index if equipping else int(drag_data["source_slot_index"])
    var equipment_type := int(CHARACTER_EQUIPMENT_SLOTS[slot_index][0])
    var equipment_uuid := int(drag_data["equipment_uuid"]) if equipping else 0
    character_equipment_replace_requested.emit(equipment_type, equipment_uuid)

# 原版自动穿戴顺序: 替换同类型首饰, 否则使用空首饰位, 两位占满则替换首饰位1.
func _automatic_character_equipment_slot(equipment_record) -> int:
    if equipment_record == null:
        return -1
    var entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(equipment_record.get_asset_id()))
    if entry == null:
        return -1
    var first_accessory_slot := -1
    var empty_accessory_slot := -1
    for slot_index in CHARACTER_EQUIPMENT_SLOTS:
        var equipment_type := int(CHARACTER_EQUIPMENT_SLOTS[slot_index][0])
        if not entry.is_accessory() and entry.matches_equipment_type(equipment_type):
            return slot_index
        if not entry.is_accessory() or not AccessoryRules.is_slot(equipment_type):
            continue
        if first_accessory_slot < 0:
            first_accessory_slot = slot_index
        var equipped = _character_equipment_records.get(slot_index)
        if equipped == null:
            if empty_accessory_slot < 0:
                empty_accessory_slot = slot_index
            continue
        var equipped_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(equipped.get_asset_id()))
        if equipped_entry != null and equipped_entry.accessory_type == entry.accessory_type:
            return slot_index
    return empty_accessory_slot if empty_accessory_slot >= 0 else first_accessory_slot

func _on_character_equipment_gui_input(event: InputEvent, source_slot_index: int) -> void:
    if _synthesis_active:
        _on_synthesis_item_slot_input(event, source_slot_index)
        return
    if event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT or not event.double_click:
        return
    var equipped_source := CHARACTER_EQUIPMENT_SLOTS.has(source_slot_index)
    if not equipped_source and source_slot_index >= 0 and source_slot_index < _character_item_bag_item_ids.size():
        var item_id := int(_character_item_bag_item_ids[source_slot_index])
        var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
        if item_entry != null and item_entry.is_reward_item():
            character_reward_item_selected.emit(item_id)
            get_viewport().set_input_as_handled()
            return
    var source_record = _character_equipment_records.get(source_slot_index) if equipped_source else _character_item_bag_equipment_records[source_slot_index]
    if source_record == null:
        return
    var target_slot_index := -1
    if equipped_source:
        target_slot_index = _character_item_bag_equipment_uuids.find(0)
    else:
        target_slot_index = _automatic_character_equipment_slot(source_record)
    if target_slot_index < 0:
        return
    var data := {
        "type": CHARACTER_EQUIPMENT_DRAG_DATA_TYPE,
        "source": CHARACTER_EQUIPMENT_DRAG_SOURCE_EQUIPPED if equipped_source else CHARACTER_EQUIPMENT_DRAG_SOURCE_BAG,
        "source_slot_index": source_slot_index,
        "equipment_uuid": int(source_record.get_uuid()),
    }
    _drop_character_equipment_data(Vector2.ZERO, data, target_slot_index)
    get_viewport().set_input_as_handled()

func _is_character_equipment_drag_data(data: Variant) -> bool:
    if typeof(data) != TYPE_DICTIONARY:
        return false
    var drag_data: Dictionary = data
    return (
        str(drag_data.get("type", "")) == CHARACTER_EQUIPMENT_DRAG_DATA_TYPE
        and int(drag_data.get("equipment_uuid", 0)) > 0
    )

func _cancel_character_equipment_drag() -> void:
    var viewport := get_viewport()
    if viewport.gui_is_dragging() and _is_character_equipment_drag_data(viewport.gui_get_drag_data()):
        viewport.gui_cancel_drag()
    _hide_character_equipment_drop_highlights()

# 拖拽开始后同时标出所有合法落点. 背包没有稳定槽位编号, 所以卸下装备时每个可见空格都是等价手势入口.
func _show_character_equipment_drop_highlights(data: Dictionary) -> void:
    _hide_character_equipment_drop_highlights()
    var drop_controls: Array[Control] = []
    for slot_index in CHARACTER_EQUIPMENT_SLOTS:
        if _can_drop_character_equipment_data(Vector2.ZERO, data, slot_index):
            drop_controls.append(_character_equipment_controls[slot_index])
    for slot_index in range(_character_item_bag_equipment_uuids.size()):
        if _can_drop_character_equipment_data(Vector2.ZERO, data, slot_index):
            drop_controls.append(character_item_bag_grid.get_child(slot_index) as Control)
    for highlight_index in range(drop_controls.size()):
        var highlight := _character_equipment_drop_highlight(highlight_index)
        highlight.reparent(drop_controls[highlight_index], false)
        highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        highlight.modulate.a = 1.0
        highlight.visible = true
    if drop_controls.is_empty():
        return
    # 一个 Tween 驱动全部高亮框的透明度, 让所有合法落点保持同步呼吸且不会为30格分别创建动画对象.
    _character_equipment_drop_highlight_tween = create_tween().set_loops()
    _character_equipment_drop_highlight_tween.tween_method(
        _set_character_equipment_drop_highlight_alpha,
        1.0,
        0.25,
        CHARACTER_ITEM_HIGHLIGHT_FLASH_DURATION
    ).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _character_equipment_drop_highlight_tween.tween_method(
        _set_character_equipment_drop_highlight_alpha,
        0.25,
        1.0,
        CHARACTER_ITEM_HIGHLIGHT_FLASH_DURATION
    ).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _character_equipment_drop_highlight(highlight_index: int) -> Panel:
    while _character_equipment_drop_highlights.size() <= highlight_index:
        var highlight := Panel.new()
        highlight.name = "CharacterEquipmentDropHighlight%02d" % (_character_equipment_drop_highlights.size() + 1)
        highlight.visible = false
        highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var highlight_style := StyleBoxFlat.new()
        highlight_style.bg_color = Color.TRANSPARENT
        highlight_style.border_color = CHARACTER_ITEM_HIGHLIGHT_COLOR
        highlight_style.set_border_width_all(2)
        highlight_style.set_corner_radius_all(2)
        highlight.add_theme_stylebox_override("panel", highlight_style)
        add_child(highlight)
        _character_equipment_drop_highlights.append(highlight)
    return _character_equipment_drop_highlights[highlight_index]

func _set_character_equipment_drop_highlight_alpha(alpha: float) -> void:
    for highlight in _character_equipment_drop_highlights:
        if highlight.visible:
            highlight.modulate.a = alpha

func _hide_character_equipment_drop_highlights() -> void:
    if _character_equipment_drop_highlight_tween != null:
        _character_equipment_drop_highlight_tween.kill()
        _character_equipment_drop_highlight_tween = null
    for highlight in _character_equipment_drop_highlights:
        highlight.visible = false
        highlight.modulate.a = 1.0
        if highlight.get_parent() != self:
            highlight.reparent(self, false)

func _character_item_bag_slot_at(mouse_screen_position: Vector2i) -> int:
    for slot_index in range(_character_item_bag_icons.size()):
        var slot := character_item_bag_grid.get_child(slot_index) as Control
        if _control_screen_rect(slot).has_point(mouse_screen_position):
            return slot_index
    return -1

func _control_screen_rect(control: Control) -> Rect2i:
    var control_rect := control.get_global_rect()
    return Rect2i(
        get_window().position + Vector2i(control_rect.position.round()),
        Vector2i(control_rect.size.round())
    )

# 武器详情使用独立 native 窗口, 允许内容绘制到设置窗口边界之外, 并避免悬浮窗口抢占鼠标焦点.
func _build_character_item_detail_window() -> void:
    assert(_character_item_detail_window == null, "角色背包武器详情窗口被重复创建.")
    _character_item_detail_window = Window.new()
    _character_item_detail_window.name = "CharacterItemDetailWindow"
    _character_item_detail_window.visible = false
    _character_item_detail_window.force_native = true
    _character_item_detail_window.popup_window = false
    _character_item_detail_window.transient = true
    _character_item_detail_window.borderless = true
    _character_item_detail_window.unresizable = true
    _character_item_detail_window.unfocusable = true
    _character_item_detail_window.mouse_passthrough = true
    _character_item_detail_window.transparent = true
    _character_item_detail_window.transparent_bg = true
    _character_item_detail_window.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
    _character_item_detail_window.size = Vector2i(CHARACTER_ITEM_DETAIL_WINDOW_WIDTH, CHARACTER_ITEM_DETAIL_MIN_HEIGHT)
    add_child(_character_item_detail_window)

    _character_item_detail_panel = PanelContainer.new()
    _character_item_detail_panel.name = "CharacterItemDetailPanel"
    _character_item_detail_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _character_item_detail_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    _character_item_detail_window.add_child(_character_item_detail_panel)
    _character_item_detail_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var margin := MarginContainer.new()
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
        margin.add_theme_constant_override(side, 10)
    _character_item_detail_panel.add_child(margin)

    var content := VBoxContainer.new()
    content.name = "CharacterItemDetailContent"
    content.mouse_filter = Control.MOUSE_FILTER_IGNORE
    content.add_theme_constant_override("separation", 6)
    margin.add_child(content)

    _character_item_detail_texture = TextureRect.new()
    _character_item_detail_texture.name = "CharacterItemDetailTexture"
    _character_item_detail_texture.custom_minimum_size = Vector2(CHARACTER_ITEM_DETAIL_CONTENT_WIDTH, 64.0)
    _character_item_detail_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _character_item_detail_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _character_item_detail_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _character_item_detail_texture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
    content.add_child(_character_item_detail_texture)

    _character_item_detail_name = Label.new()
    _character_item_detail_name.name = "CharacterItemDetailName"
    _character_item_detail_name.custom_minimum_size.x = CHARACTER_ITEM_DETAIL_CONTENT_WIDTH
    _character_item_detail_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _character_item_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _character_item_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _character_item_detail_name.add_theme_font_size_override("font_size", 16)
    _character_item_detail_name.add_theme_color_override("font_color", TEXT_COLOR)
    content.add_child(_character_item_detail_name)

    _character_item_detail_description = RichTextLabel.new()
    _character_item_detail_description.name = "CharacterItemDetailDescription"
    _character_item_detail_description.custom_minimum_size.x = CHARACTER_ITEM_DETAIL_CONTENT_WIDTH
    _character_item_detail_description.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _character_item_detail_description.fit_content = true
    _character_item_detail_description.scroll_active = false
    _character_item_detail_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _character_item_detail_description.add_theme_font_size_override("normal_font_size", 13)
    _character_item_detail_description.add_theme_color_override("default_color", SECONDARY_TEXT_COLOR)
    content.add_child(_character_item_detail_description)

# 道具悬停只响应 Godot 已完成窗口遮挡和控件命中的 GUI 事件, 不读取系统全局鼠标位置.
func _on_character_item_slot_mouse_entered(slot_index: int) -> void:
    if asset_tabs.current_tab != ASSET_PET_TAB_INDEX or not is_visible_in_tree() or not character_item_bag_grid.is_visible_in_tree():
        return
    var viewport := get_viewport()
    if viewport.gui_is_dragging() and _is_character_equipment_drag_data(viewport.gui_get_drag_data()):
        return

    var slot := _character_equipment_controls.get(slot_index) as TextureRect
    var equipment_record = _character_equipment_records.get(slot_index)
    var item_id := int(equipment_record.get_asset_id()) if equipment_record != null else 0
    var item_count := 0
    if slot_index >= 0 and slot_index < _character_item_bag_equipment_records.size():
        slot = character_item_bag_grid.get_child(slot_index) as TextureRect
        equipment_record = _character_item_bag_equipment_records[slot_index]
        item_id = _character_item_bag_item_ids[slot_index]
        item_count = _character_item_bag_item_counts[slot_index]
    elif slot == null:
        return
    if not slot.is_visible_in_tree() or item_id <= 0 or slot_index == _character_item_hovered_slot_index:
        return

    var item_entry := GCfgMgr.item_config.get_by_id(item_id)
    if item_entry == null:
        push_error("角色悬停道具配置不存在: slot:%d item:%d" % [slot_index, item_id])
        _hide_character_item_detail()
        return

    _hide_character_item_detail()
    _character_item_hovered_slot_index = slot_index
    _character_item_highlight.reparent(slot, false)
    _character_item_highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _character_item_highlight.visible = true
    _character_item_highlight.modulate.a = 1.0
    _character_item_highlight_tween = create_tween().set_loops()
    _character_item_highlight_tween.tween_property(_character_item_highlight, "modulate:a", 0.25, CHARACTER_ITEM_HIGHLIGHT_FLASH_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _character_item_highlight_tween.tween_property(_character_item_highlight, "modulate:a", 1.0, CHARACTER_ITEM_HIGHLIGHT_FLASH_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _show_character_item_detail(item_entry, equipment_record, slot, item_count)

func _on_character_item_slot_mouse_exited(slot_index: int) -> void:
    if slot_index == _character_item_hovered_slot_index:
        _hide_character_item_detail()

func _refresh_character_item_detail_for_current_hover() -> void:
    if not get_window().has_focus():
        return
    var hovered_control := get_viewport().gui_get_hovered_control()
    if hovered_control == null:
        return
    for slot_index in _character_equipment_controls:
        var slot := _character_equipment_controls[slot_index]
        if hovered_control == slot or slot.is_ancestor_of(hovered_control):
            _on_character_item_slot_mouse_entered(slot_index)
            return
    for slot_index in range(_character_item_bag_icons.size()):
        var slot := character_item_bag_grid.get_child(slot_index) as TextureRect
        if hovered_control == slot or slot.is_ancestor_of(hovered_control):
            _on_character_item_slot_mouse_entered(slot_index)
            return

func _show_character_item_detail(item_entry: ConfigItem.Entry, equipment_record, slot: TextureRect, item_count: int = 0) -> void:
    _character_item_detail_texture.texture = item_entry.get_texture()
    _character_item_detail_name.text = item_entry.get_instance_display_name(equipment_record)
    _character_item_detail_description.text = (
        _build_character_equipment_detail_description(item_entry, equipment_record)
        if equipment_record != null
        else _build_character_stackable_item_detail_description(item_entry, item_count)
    )
    _character_item_detail_description.custom_minimum_size.y = 0.0
    _character_item_detail_description.size = Vector2(CHARACTER_ITEM_DETAIL_CONTENT_WIDTH, 1.0)
    var description_height := maxf(20.0, ceilf(_character_item_detail_description.get_content_height()))
    _character_item_detail_description.custom_minimum_size.y = description_height
    var detail_height := maxi(
        CHARACTER_ITEM_DETAIL_MIN_HEIGHT,
        ceili(_character_item_detail_panel.get_combined_minimum_size().y)
    )
    var owner_window := get_window()
    var screen_rect := DisplayServer.screen_get_usable_rect(owner_window.current_screen)
    if screen_rect.size.x > 0 and screen_rect.size.y > 0:
        detail_height = mini(detail_height, screen_rect.size.y)
    _character_item_detail_window.size = Vector2i(CHARACTER_ITEM_DETAIL_WINDOW_WIDTH, detail_height)

    var slot_rect := slot.get_global_rect()
    var slot_screen_rect := Rect2i(
        owner_window.position + Vector2i(slot_rect.position.round()),
        Vector2i(slot_rect.size.round())
    )
    _character_item_detail_window.position = _calculate_character_item_detail_position(
        slot_screen_rect,
        _character_item_detail_window.size,
        screen_rect
    )
    _character_item_detail_window.show()

func _build_character_stackable_item_detail_description(item_entry: ConfigItem.Entry, item_count: int) -> String:
    var lines: Array[String] = []
    var effect_text := item_entry.effect_string.strip_edges()
    if not effect_text.is_empty():
        lines.append(effect_text)
    lines.append("数量: %d" % item_count)
    return "\n".join(lines)

func _build_character_equipment_detail_description(item_entry: ConfigItem.Entry, equipment_record) -> String:
    var lines: Array[String] = []
    if item_entry.is_accessory():
        lines.append("首饰类型: " + AccessoryRules.type_name(item_entry.accessory_type))
    if item_entry.is_weapon():
        lines.append("武器等级 %d" % item_entry.id_tier)
    if item_entry.level > 0:
        lines.append("需要等级 %d" % item_entry.level)
    if item_entry.profession > GPB.CharacterProfession.CharacterProfession_None:
        lines.append("职业限制 %s" % _character_profession_label(item_entry.profession))

    var record_base_map: Dictionary = equipment_record.get_record_base_map()
    var record_modifier_map: Dictionary = equipment_record.get_record_modifier_map()
    var skill_modifier_map := GRecord.equipment_skill_resistance_modifiers(equipment_record)
    for attribute_key in GRecord.EQUIPMENT_ATTRIBUTE_KEYS:
        var attribute_range := item_entry.get_modifier_range(attribute_key)
        var base_value := int(record_base_map.get(attribute_key, 0))
        var modifier_value := int(record_modifier_map.get(attribute_key, 0))
        var skill_modifier_value := int(skill_modifier_map.get(attribute_key, 0))
        if attribute_range == Vector2i.ZERO and base_value == 0 and modifier_value == 0 and skill_modifier_value == 0:
            continue
        if item_entry.is_weapon():
            var weapon_attribute_text := item_entry.format_weapon_instance_attribute(
                attribute_key,
                base_value + modifier_value + skill_modifier_value
            )
            if not weapon_attribute_text.is_empty():
                lines.append(weapon_attribute_text)
            else:
                lines.append("%s %s [%d,%d]" % [
                    str(CHARACTER_EQUIPMENT_ATTRIBUTE_LABEL_BY_KEY[attribute_key]),
                    _format_signed_modifier(base_value + modifier_value + skill_modifier_value),
                    attribute_range.x,
                    attribute_range.y,
                ])
        else:
            lines.append("%s %s [%d,%d]" % [
                str(CHARACTER_EQUIPMENT_ATTRIBUTE_LABEL_BY_KEY[attribute_key]),
                _format_signed_modifier(base_value + modifier_value + skill_modifier_value),
                attribute_range.x,
                attribute_range.y,
            ])
        if modifier_value != 0 or skill_modifier_value != 0:
            var source_parts: Array[String] = [
                "基础 %s" % (
                    item_entry.format_weapon_instance_value(attribute_key, base_value)
                    if item_entry.is_weapon()
                    else _format_signed_modifier(base_value)
                )
            ]
            if modifier_value != 0:
                source_parts.append("附加修正 %s" % (
                    item_entry.format_weapon_instance_value(attribute_key, modifier_value)
                    if item_entry.is_weapon()
                    else _format_signed_modifier(modifier_value)
                ))
            if skill_modifier_value != 0:
                source_parts.append("技能修正 %s" % (
                    item_entry.format_weapon_instance_value(attribute_key, skill_modifier_value)
                    if item_entry.is_weapon()
                    else _format_signed_modifier(skill_modifier_value)
                ))
            lines.append("  " + ", ".join(source_parts))

    if item_entry.attack_number_min > 0 or item_entry.attack_number_max > 0:
        if item_entry.is_weapon():
            var attack_count_text := item_entry.get_weapon_instance_attack_count_description()
            if not attack_count_text.is_empty():
                lines.append(attack_count_text)
        elif item_entry.attack_number_min == item_entry.attack_number_max:
            lines.append("攻击次数 x%d" % item_entry.attack_number_min)
        else:
            lines.append("攻击次数 x[%d,%d]" % [item_entry.attack_number_min, item_entry.attack_number_max])
    if equipment_record.has_element_attribute():
        var element_attribute = equipment_record.get_element_attribute()
        if item_entry.is_weapon():
            lines.append("[%s] %d" % [
                ConfigItem.element_label(int(element_attribute.get_element())),
                int(element_attribute.get_value()),
            ])
        else:
            lines.append("%s属性 +%d" % [
                _character_element_label(int(element_attribute.get_element())),
                int(element_attribute.get_value()),
            ])
    if item_entry.other_damage != 0:
        lines.append("额外伤害 %s" % _format_signed_modifier(item_entry.other_damage))
    if item_entry.other_defense != 0:
        lines.append("额外防御 %s" % _format_signed_modifier(item_entry.other_defense))
    if item_entry.set_id > 0:
        lines.append("套装编号 %d" % item_entry.set_id)

    # effectstring 只保存结构化配置无法生成的补充说明, 固定作为独立末行展示.
    var supplemental_description := item_entry.effect_string.strip_edges()
    var special_effect := ""
    if item_entry.granted_skill_id > 0:
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(item_entry.granted_skill_id)
        var skill_text := skill_entry.show() if skill_entry != null else str(item_entry.granted_skill_id)
        if special_effect.is_empty():
            special_effect = "授予技能 %s" % skill_text
        else:
            special_effect = "%s (授予技能 %s)" % [special_effect, skill_text]
        if skill_entry != null and skill_entry.mp_cost > 0:
            special_effect = "%s, 消耗MP %d" % [special_effect, skill_entry.mp_cost]
    if not special_effect.is_empty():
        lines.append(special_effect)
    var additional_skill_id := int(equipment_record.get_additional_skill_id())
    if additional_skill_id > 0:
        var additional_skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(int(additional_skill_id))
        var additional_skill_text := additional_skill_entry.show() if additional_skill_entry != null else str(additional_skill_id)
        lines.append("附加技能 %s" % additional_skill_text)
    if not supplemental_description.is_empty():
        lines.append(supplemental_description)
    return "\n".join(lines) if not lines.is_empty() else "无额外说明"

func _format_signed_modifier(value: int) -> String:
    return "+%d" % value if value > 0 else str(value)

func _character_profession_label(profession: int) -> String:
    match profession:
        GPB.CharacterProfession.CharacterProfession_Fighter:
            return "战士"
        GPB.CharacterProfession.CharacterProfession_Wizard:
            return "巫师"
        GPB.CharacterProfession.CharacterProfession_Hunter:
            return "猎人"
        _:
            return "未知"

func _character_element_label(attribute: int) -> String:
    match attribute:
        1:
            return "地"
        2:
            return "水"
        3:
            return "火"
        4:
            return "风"
        _:
            return "无"

func _calculate_character_item_detail_position(slot_screen_rect: Rect2i, detail_size: Vector2i, screen_rect: Rect2i) -> Vector2i:
    var detail_position := Vector2i(
        slot_screen_rect.end.x + CHARACTER_ITEM_DETAIL_OFFSET.x,
        slot_screen_rect.position.y + CHARACTER_ITEM_DETAIL_OFFSET.y
    )
    if screen_rect.size.x <= 0 or screen_rect.size.y <= 0:
        return detail_position
    if detail_position.x + detail_size.x > screen_rect.end.x:
        detail_position.x = slot_screen_rect.position.x - detail_size.x - CHARACTER_ITEM_DETAIL_OFFSET.x
    detail_position.x = clampi(
        detail_position.x,
        screen_rect.position.x,
        maxi(screen_rect.position.x, screen_rect.end.x - detail_size.x)
    )
    detail_position.y = clampi(
        detail_position.y,
        screen_rect.position.y,
        maxi(screen_rect.position.y, screen_rect.end.y - detail_size.y)
    )
    return detail_position

func _hide_character_item_detail() -> void:
    _character_item_hovered_slot_index = -1
    if _character_item_highlight_tween != null:
        _character_item_highlight_tween.kill()
        _character_item_highlight_tween = null
    if _character_item_highlight != null:
        _character_item_highlight.visible = false
        _character_item_highlight.modulate.a = 1.0
        if _character_item_highlight.get_parent() != self:
            _character_item_highlight.reparent(self, false)
    if _character_item_detail_window != null:
        _character_item_detail_window.hide()

func _show_character_item_bag() -> void:
    _hide_character_item_detail()
    _cancel_character_equipment_drag()
    assert(_character_item_bag_icons.size() == int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount), "角色随身物品图标层数量与协议容量不一致.")
    for slot_index in range(_character_item_bag_icons.size()):
        _character_item_bag_icons[slot_index].texture = null
        _character_item_bag_count_labels[slot_index].text = ""
        _character_item_bag_item_ids[slot_index] = 0
        _character_item_bag_item_counts[slot_index] = 0
        _character_item_bag_equipment_uuids[slot_index] = 0
        _character_item_bag_equipment_records[slot_index] = null
    _character_item_bag_has_capacity_for_equipment = false

    if _character_record == null or _character_record.get_item_bag() == null:
        return

    var item_bag = _character_record.get_item_bag()
    var item_count_map: Dictionary = item_bag.get_item_count_map()
    var equipment_record_map: Dictionary = item_bag.get_equipment_record_map()
    var occupied_slot_count := item_count_map.size() + equipment_record_map.size()
    _character_item_bag_has_capacity_for_equipment = occupied_slot_count < _character_item_bag_icons.size()
    if occupied_slot_count > _character_item_bag_icons.size():
        push_error("角色背包物品数量超过协议容量: actual:%d max:%d" % [occupied_slot_count, _character_item_bag_icons.size()])

    var item_id_list: Array[int] = []
    for raw_item_id in item_count_map.keys():
        item_id_list.append(int(raw_item_id))
    item_id_list.sort()

    var slot_index := 0
    for item_id in item_id_list:
        if slot_index >= _character_item_bag_icons.size():
            break
        var item_count := int(item_count_map.get(item_id, 0))
        var item_entry := GCfgMgr.item_config.get_by_id(item_id)
        if item_count <= 0 or item_entry == null or item_entry.is_equipment():
            push_error("角色背包可堆叠道具记录非法: item:%d count:%d" % [item_id, item_count])
            continue
        var item_texture := item_entry.get_texture()
        if item_texture == null and item_entry.sprite != 0:
            push_error("角色背包可堆叠道具没有可显示纹理: item:%d" % item_id)
            continue
        _character_item_bag_icons[slot_index].texture = item_texture
        _character_item_bag_count_labels[slot_index].text = str(item_count)
        _character_item_bag_item_ids[slot_index] = item_id
        _character_item_bag_item_counts[slot_index] = item_count
        slot_index += 1

    var equipment_uuid_list: Array[int] = []
    for raw_equipment_uuid in equipment_record_map.keys():
        equipment_uuid_list.append(int(raw_equipment_uuid))
    equipment_uuid_list.sort()

    for equipment_uuid in equipment_uuid_list:
        if slot_index >= _character_item_bag_icons.size():
            break
        var equipment_record = equipment_record_map.get(equipment_uuid)
        if equipment_record == null or equipment_uuid <= 0 or int(equipment_record.get_uuid()) != equipment_uuid:
            push_error("角色背包装备记录非法: uuid:%d" % equipment_uuid)
            continue
        var item_id := int(equipment_record.get_asset_id())
        var item_entry := GCfgMgr.item_config.get_by_id(item_id)
        if item_entry == null or not item_entry.is_equipment():
            push_error("角色背包装备引用无效的装备配置: uuid:%d item:%d" % [equipment_uuid, item_id])
            continue
        var item_texture := item_entry.get_texture()
        if item_texture == null:
            push_error("角色背包装备没有可显示纹理: uuid:%d item:%d" % [equipment_uuid, item_id])
            continue
        _character_item_bag_icons[slot_index].texture = item_texture
        _character_item_bag_item_ids[slot_index] = item_id
        _character_item_bag_equipment_uuids[slot_index] = equipment_uuid
        _character_item_bag_equipment_records[slot_index] = equipment_record
        slot_index += 1
    call_deferred("_refresh_character_item_detail_for_current_hover")

func _show_character_equipment() -> void:
    _character_equipment_records.clear()
    for icon in _character_equipment_icons.values():
        icon.texture = null
    if _character_record == null or _character_record.get_equipment() == null:
        return
    for slot_index in CHARACTER_EQUIPMENT_SLOTS:
        var equipment_type := int(CHARACTER_EQUIPMENT_SLOTS[slot_index][0])
        var field := str(Constants.CHARACTER_EQUIPMENT_SLOT_FIELDS[equipment_type])
        var equipped = _character_record.get_equipment().call("get_" + field)
        if equipped == null:
            continue
        var item_id := int(equipped.get_asset_id())
        var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
        if item_entry == null or int(equipped.get_uuid()) <= 0:
            push_error("角色已装备记录无效: item:%d uuid:%d" % [item_id, int(equipped.get_uuid())])
            continue
        if not item_entry.matches_equipment_type(equipment_type):
            push_error("角色装备与穿戴部位不匹配: item:%d slot:%d" % [item_id, equipment_type])
            continue
        var item_texture := item_entry.get_texture()
        if item_texture == null:
            push_error("角色已装备没有可显示纹理: item:%d uuid:%d" % [item_id, int(equipped.get_uuid())])
            continue
        _character_equipment_icons[slot_index].texture = item_texture
        _character_equipment_records[slot_index] = equipped

func _use_character_exp_layout() -> void:
    if exp_margin.get_parent() != character_stats_column:
        exp_margin.reparent(character_stats_column, false)
    character_stats_column.move_child(exp_margin, character_stats_grid.get_index() + 1)
    exp_margin.add_theme_constant_override("margin_left", 0)
    exp_margin.add_theme_constant_override("margin_right", 0)
    exp_row.anchor_right = 1.0
    exp_row.offset_right = 0.0
    exp_row.add_theme_constant_override("separation", 4)
    exp_label.custom_minimum_size.x = 28.0
    exp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func _use_pet_exp_layout() -> void:
    if exp_margin.get_parent() != detail_content:
        exp_margin.reparent(detail_content, false)
    detail_content.move_child(exp_margin, growth_matrix_panel.get_index() + 1)
    exp_margin.add_theme_constant_override("margin_left", 4)
    exp_margin.add_theme_constant_override("margin_right", 4)
    exp_row.anchor_right = 0.4
    exp_row.offset_right = 20.0
    exp_row.add_theme_constant_override("separation", 5)
    exp_label.custom_minimum_size.x = 42.0
    exp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# 角色和宠物详情切换时保留相同的属性区和经验行高度, 避免 VBoxContainer 重新分配预览区域产生跳动.
func _stabilize_detail_layout() -> void:
    var stats_minimum_height := maxf(
        character_stats_grid.get_combined_minimum_size().y,
        growth_matrix_panel.get_combined_minimum_size().y
    )
    character_stats_grid.custom_minimum_size.y = stats_minimum_height
    growth_matrix_panel.custom_minimum_size.y = stats_minimum_height
    exp_row.custom_minimum_size.y = exp_row.get_combined_minimum_size().y

func _build_collection_pager() -> void:
    var left_vbox := pet_scroll.get_parent() as VBoxContainer
    left_vbox.resized.connect(_queue_page_size_refresh)
    collection_pager = HBoxContainer.new()
    collection_pager.name = "CollectionPager"
    collection_pager.visible = false
    collection_pager.custom_minimum_size = Vector2(0.0, 28.0)
    collection_pager.add_theme_constant_override("separation", 4)
    left_vbox.add_child(collection_pager)

    var left_spacer := Control.new()
    left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    collection_pager.add_child(left_spacer)
    collection_page_previous_button = _new_pager_button("CollectionPagePreviousButton", "<")
    collection_page_previous_button.pressed.connect(_on_collection_page_previous_pressed)
    collection_pager.add_child(collection_page_previous_button)
    collection_page_label = Label.new()
    collection_page_label.name = "CollectionPageLabel"
    collection_page_label.custom_minimum_size = Vector2(64.0, 26.0)
    collection_page_label.text = "0/0"
    collection_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    collection_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    collection_pager.add_child(collection_page_label)
    collection_page_next_button = _new_pager_button("CollectionPageNextButton", ">")
    collection_page_next_button.pressed.connect(_on_collection_page_next_pressed)
    collection_pager.add_child(collection_page_next_button)
    var right_spacer := Control.new()
    right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    collection_pager.add_child(right_spacer)

func _build_team_page() -> void:
    team_page = VBoxContainer.new()
    team_page.name = "TeamPage"
    team_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    team_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    team_page.add_theme_constant_override("separation", 8)
    asset_tabs.add_child(team_page)
    asset_tabs.move_child(team_page, ASSET_TEAM_TAB_INDEX)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 10)
    team_page.add_child(header)

    team_enabled_check = CheckBox.new()
    team_enabled_check.name = "TeamEnabledCheck"
    team_enabled_check.text = "组队"
    team_enabled_check.focus_mode = Control.FOCUS_NONE
    team_enabled_check.toggled.connect(_on_team_enabled_toggled)
    header.add_child(team_enabled_check)

    var action_row := HBoxContainer.new()
    action_row.name = "TeamActionRow"
    action_row.add_theme_constant_override("separation", 6)
    team_page.add_child(action_row)

    team_leave_button = Button.new()
    team_leave_button.name = "TeamLeaveButton"
    team_leave_button.text = "离开"
    team_leave_button.focus_mode = Control.FOCUS_NONE
    team_leave_button.pressed.connect(_on_team_leave_pressed)
    action_row.add_child(team_leave_button)

    team_disband_button = Button.new()
    team_disband_button.name = "TeamDisbandButton"
    team_disband_button.text = "解散"
    team_disband_button.focus_mode = Control.FOCUS_NONE
    team_disband_button.pressed.connect(_on_team_disband_pressed)
    action_row.add_child(team_disband_button)

    team_status_label = Label.new()
    team_status_label.name = "TeamStatusLabel"
    team_status_label.text = "角色上线后可操作队伍."
    team_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    team_status_label.add_theme_color_override("font_color", SECONDARY_TEXT_COLOR)
    team_page.add_child(team_status_label)

    var member_title := Label.new()
    member_title.name = "TeamMemberTitle"
    member_title.text = "本人队伍"
    member_title.add_theme_font_size_override("font_size", 14)
    member_title.add_theme_color_override("font_color", TEXT_COLOR)
    team_page.add_child(member_title)

    var member_scroll := ScrollContainer.new()
    member_scroll.name = "TeamMemberScroll"
    member_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    member_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    member_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    team_page.add_child(member_scroll)

    team_member_list = VBoxContainer.new()
    team_member_list.name = "TeamMemberList"
    team_member_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    team_member_list.add_theme_constant_override("separation", 4)
    member_scroll.add_child(team_member_list)
    _refresh_team_page()

func _build_task_page() -> void:
    task_page = CharacterTaskPanelScript.new()
    task_page.name = "TaskPage"
    task_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    task_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    task_page.task_accept_requested.connect(task_accept_requested.emit)
    task_page.task_submit_requested.connect(task_submit_requested.emit)
    task_page.task_reward_claim_requested.connect(task_reward_claim_requested.emit)
    task_page.task_challenge_requested.connect(task_challenge_requested.emit)
    task_page.task_map_enter_requested.connect(task_map_enter_requested.emit)
    asset_tabs.add_child(task_page)
    asset_tabs.move_child(task_page, ASSET_TASK_TAB_INDEX)
    task_page.set_view_active(false)

func set_team_state(character_aid: int, character_uuid: int, state: Dictionary) -> void:
    _team_character_aid = int(character_aid)
    _team_character_uuid = int(character_uuid)
    _team_online = bool(state.get("online", false))
    _team_in_combat = bool(state.get("in_combat", false))
    _team_pending = bool(state.get("pending", false))
    _team_error_message = str(state.get("error_message", ""))
    _team_character_list = (state.get("own_team_character_list", []) as Array).duplicate()
    team_enabled_check.set_pressed_no_signal(bool(state.get("team_enabled", false)))
    _refresh_team_page()
    if current_map_roster != null:
        _refresh_current_map_roster()

func _refresh_team_page() -> void:
    if team_enabled_check == null:
        return
    var base_operation_disabled := not _team_online or _team_pending
    var combat_restricted_operation_disabled := base_operation_disabled or _team_in_combat
    var own_member_index := _find_team_member_index(_team_character_aid, _team_character_uuid)
    var has_team := _team_character_list.size() > 1 and own_member_index >= 0
    var is_leader := has_team and own_member_index == 0
    team_enabled_check.disabled = combat_restricted_operation_disabled
    team_leave_button.visible = has_team and not is_leader
    team_leave_button.disabled = base_operation_disabled
    team_disband_button.visible = is_leader
    team_disband_button.disabled = combat_restricted_operation_disabled
    _refresh_team_member_list(combat_restricted_operation_disabled, is_leader)
    if not _team_error_message.is_empty():
        team_status_label.text = _team_error_message
    elif not _team_online:
        team_status_label.text = "角色上线后可操作队伍."
    elif _team_in_combat:
        team_status_label.text = "战斗中可离开队伍, 本次战斗继续." if has_team and not is_leader else "战斗中不能操作队伍."
    elif _team_pending:
        team_status_label.text = "正在等待服务端响应..."
    elif _team_character_list.size() > 1 and own_member_index < 0:
        team_status_label.text = "本人队伍数据缺少当前角色."
    elif not has_team:
        team_status_label.text = "当前未加入队伍."
    elif is_leader:
        team_status_label.text = "当前队伍共 %d 人, 你是队长." % _team_character_list.size()
    else:
        team_status_label.text = "当前队伍共 %d 人." % _team_character_list.size()

func _refresh_team_member_list(operation_disabled: bool, viewer_is_leader: bool) -> void:
    if team_member_list == null:
        return
    _clear_map_container(team_member_list)
    if _team_character_list.size() <= 1:
        _add_team_member_empty("当前未加入队伍")
        return
    var rendered_member_count := 0
    for member_index in range(_team_character_list.size()):
        var info = _team_character_list[member_index]
        if info == null or info.get_character() == null:
            push_warning("本人队伍列表包含无效成员.")
            continue
        var key = info.get_character()
        var member_aid := int(key.get_aid())
        var member_character_uuid := int(key.get_character_uuid())
        if member_aid <= 0 or member_character_uuid <= 0:
            push_warning("本人队伍成员身份无效.")
            continue
        var is_self := member_aid == _team_character_aid and member_character_uuid == _team_character_uuid
        team_member_list.add_child(
            _create_team_member_panel(
                info,
                member_index,
                is_self,
                viewer_is_leader and not is_self,
                operation_disabled,
            )
        )
        rendered_member_count += 1
    if rendered_member_count == 0:
        _add_team_member_empty("本人队伍暂无有效成员")

func _create_team_member_panel(
    info,
    member_index: int,
    is_self: bool,
    can_kick: bool,
    operation_disabled: bool,
) -> PanelContainer:
    var panel := PanelContainer.new()
    panel.name = "TeamMember%d" % member_index
    panel.custom_minimum_size = Vector2(0.0, 34.0)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.add_theme_stylebox_override("panel", _style_box(BACKGROUND_COLOR, BORDER_COLOR, 1, 3))
    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 8)
    margin.add_theme_constant_override("margin_right", 4)
    margin.add_theme_constant_override("margin_top", 4)
    margin.add_theme_constant_override("margin_bottom", 4)
    panel.add_child(margin)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 4)
    margin.add_child(row)
    var role_text := "[队长]" if member_index == 0 else "[队员]"
    if is_self:
        role_text += " [本人]"
    var label := Label.new()
    label.name = "TeamMemberLabel%d" % member_index
    label.text = "%s %s" % [role_text, _current_map_character_text(info, false, true)]
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    label.add_theme_font_size_override("font_size", 13)
    label.add_theme_color_override("font_color", TEXT_COLOR if is_self else SECONDARY_TEXT_COLOR)
    row.add_child(label)
    if can_kick:
        var key = info.get_character()
        var kick_button := Button.new()
        kick_button.name = "TeamMemberKickButton%d" % member_index
        kick_button.custom_minimum_size = Vector2(60.0, 22.0)
        kick_button.focus_mode = Control.FOCUS_NONE
        kick_button.text = "踢出"
        kick_button.disabled = operation_disabled
        _apply_training_map_enter_button_theme(kick_button)
        kick_button.pressed.connect(
            _on_team_member_kick_pressed.bind(int(key.get_aid()), int(key.get_character_uuid()))
        )
        row.add_child(kick_button)
    return panel

func _add_team_member_empty(message: String) -> void:
    var label := Label.new()
    label.name = "TeamMemberEmpty"
    label.text = message
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_color_override("font_color", SECONDARY_TEXT_COLOR)
    team_member_list.add_child(label)

func _find_team_member_index(character_aid: int, character_uuid: int) -> int:
    if character_aid <= 0 or character_uuid <= 0:
        return -1
    for member_index in range(_team_character_list.size()):
        var info = _team_character_list[member_index]
        if info == null or info.get_character() == null:
            continue
        var key = info.get_character()
        if int(key.get_aid()) == character_aid and int(key.get_character_uuid()) == character_uuid:
            return member_index
    return -1

func _on_team_enabled_toggled(enabled: bool) -> void:
    team_enabled_toggled.emit(enabled)

func _on_team_leave_pressed() -> void:
    team_leave_requested.emit()

func _on_team_disband_pressed() -> void:
    team_disband_requested.emit()

func _on_team_member_kick_pressed(target_aid: int, target_character_uuid: int) -> void:
    if target_aid <= 0 or target_character_uuid <= 0:
        return
    team_kick_requested.emit(target_aid, target_character_uuid)

func _build_mail_page() -> void:
    mail_page = Control.new()
    mail_page.name = "MailPage"
    asset_tabs.add_child(mail_page)

    var outer_margin := MarginContainer.new()
    outer_margin.name = "MailMargin"
    outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
        outer_margin.add_theme_constant_override(side, 8)
    mail_page.add_child(outer_margin)

    var row := HBoxContainer.new()
    row.name = "MailRow"
    row.add_theme_constant_override("separation", 7)
    outer_margin.add_child(row)

    mail_list_panel = PanelContainer.new()
    mail_list_panel.name = "MailListPanel"
    mail_list_panel.custom_minimum_size = Vector2(188.0, 0.0)
    row.add_child(mail_list_panel)
    var list_margin := MarginContainer.new()
    list_margin.name = "MailListMargin"
    list_margin.add_theme_constant_override("margin_left", 6)
    list_margin.add_theme_constant_override("margin_top", 7)
    list_margin.add_theme_constant_override("margin_right", 6)
    list_margin.add_theme_constant_override("margin_bottom", 7)
    mail_list_panel.add_child(list_margin)
    var list_vbox := VBoxContainer.new()
    list_vbox.name = "MailListVBox"
    list_vbox.add_theme_constant_override("separation", 6)
    list_vbox.resized.connect(_queue_page_size_refresh)
    list_margin.add_child(list_vbox)
    mail_list = VBoxContainer.new()
    mail_list.name = "MailList"
    mail_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mail_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    mail_list.add_theme_constant_override("separation", 4)
    list_vbox.add_child(mail_list)
    var mail_pager := HBoxContainer.new()
    mail_pager.name = "MailPager"
    mail_pager.custom_minimum_size = Vector2(0.0, 28.0)
    mail_pager.add_theme_constant_override("separation", 4)
    list_vbox.add_child(mail_pager)
    var mail_left_spacer := Control.new()
    mail_left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mail_pager.add_child(mail_left_spacer)
    mail_page_previous_button = _new_pager_button("MailPagePreviousButton", "<")
    mail_page_previous_button.pressed.connect(_on_mail_page_previous_pressed)
    mail_pager.add_child(mail_page_previous_button)
    mail_page_label = Label.new()
    mail_page_label.name = "MailPageLabel"
    mail_page_label.custom_minimum_size = Vector2(64.0, 26.0)
    mail_page_label.text = "0/0"
    mail_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mail_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    mail_pager.add_child(mail_page_label)
    mail_page_next_button = _new_pager_button("MailPageNextButton", ">")
    mail_page_next_button.pressed.connect(_on_mail_page_next_pressed)
    mail_pager.add_child(mail_page_next_button)
    var mail_right_spacer := Control.new()
    mail_right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mail_pager.add_child(mail_right_spacer)

    mail_detail_panel = PanelContainer.new()
    mail_detail_panel.name = "MailDetailPanel"
    mail_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(mail_detail_panel)
    var detail_margin := MarginContainer.new()
    detail_margin.name = "MailDetailMargin"
    detail_margin.add_theme_constant_override("margin_left", 10)
    detail_margin.add_theme_constant_override("margin_top", 9)
    detail_margin.add_theme_constant_override("margin_right", 10)
    detail_margin.add_theme_constant_override("margin_bottom", 9)
    mail_detail_panel.add_child(detail_margin)
    var detail_stack := Control.new()
    detail_stack.name = "MailDetailStack"
    detail_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    detail_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
    detail_margin.add_child(detail_stack)
    mail_detail_empty = CenterContainer.new()
    mail_detail_empty.name = "MailDetailEmpty"
    mail_detail_empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    detail_stack.add_child(mail_detail_empty)
    mail_detail_empty_label = Label.new()
    mail_detail_empty_label.name = "MailDetailEmptyLabel"
    mail_detail_empty_label.text = "请选择邮件."
    mail_detail_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mail_detail_empty.add_child(mail_detail_empty_label)
    mail_detail_content = VBoxContainer.new()
    mail_detail_content.name = "MailDetailContent"
    mail_detail_content.visible = false
    mail_detail_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mail_detail_content.add_theme_constant_override("separation", 6)
    detail_stack.add_child(mail_detail_content)
    mail_detail_title = Label.new()
    mail_detail_title.name = "MailDetailTitle"
    mail_detail_title.add_theme_font_size_override("font_size", 16)
    mail_detail_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    mail_detail_content.add_child(mail_detail_title)
    mail_detail_create_time = Label.new()
    mail_detail_create_time.name = "MailDetailCreateTime"
    mail_detail_create_time.add_theme_font_size_override("font_size", 12)
    mail_detail_content.add_child(mail_detail_create_time)
    mail_detail_expire_time = Label.new()
    mail_detail_expire_time.name = "MailDetailExpireTime"
    mail_detail_expire_time.add_theme_font_size_override("font_size", 12)
    mail_detail_content.add_child(mail_detail_expire_time)
    mail_detail_content.add_child(HSeparator.new())
    mail_detail_body = RichTextLabel.new()
    mail_detail_body.name = "MailDetailBody"
    mail_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mail_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    mail_detail_body.add_theme_font_size_override("normal_font_size", 14)
    mail_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    mail_detail_body.selection_enabled = true
    mail_detail_body.context_menu_enabled = true
    mail_detail_content.add_child(mail_detail_body)
    var delete_row := HBoxContainer.new()
    delete_row.name = "MailDeleteRow"
    mail_detail_content.add_child(delete_row)
    var delete_spacer := Control.new()
    delete_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    delete_row.add_child(delete_spacer)
    mail_delete_button = Button.new()
    mail_delete_button.name = "MailDeleteButton"
    mail_delete_button.custom_minimum_size = Vector2(72.0, 30.0)
    mail_delete_button.text = "删除"
    mail_delete_button.pressed.connect(_on_mail_delete_pressed)
    delete_row.add_child(mail_delete_button)

func _build_gm_help() -> void:
    var chat_vbox := chat_history_panel.get_parent() as VBoxContainer
    gm_help_panel = PanelContainer.new()
    gm_help_panel.name = "GMHelpPanel"
    chat_vbox.add_child(gm_help_panel)
    chat_vbox.move_child(gm_help_panel, chat_input.get_parent().get_index())
    var help_margin := MarginContainer.new()
    help_margin.add_theme_constant_override("margin_left", 8)
    help_margin.add_theme_constant_override("margin_top", 6)
    help_margin.add_theme_constant_override("margin_right", 8)
    help_margin.add_theme_constant_override("margin_bottom", 6)
    gm_help_panel.add_child(help_margin)
    var help_vbox := VBoxContainer.new()
    help_vbox.add_theme_constant_override("separation", 4)
    help_margin.add_child(help_vbox)
    for command_text in GM_COMMAND_TEMPLATES:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 6)
        help_vbox.add_child(row)
        var command_edit := LineEdit.new()
        command_edit.custom_minimum_size = Vector2(0.0, 26.0)
        command_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        command_edit.editable = false
        command_edit.text = command_text
        command_edit.context_menu_enabled = true
        row.add_child(command_edit)
        gm_template_edits.append(command_edit)
        var fill_button := Button.new()
        fill_button.custom_minimum_size = Vector2(52.0, 26.0)
        fill_button.text = "填入"
        fill_button.pressed.connect(_fill_gm_command.bind(command_text))
        row.add_child(fill_button)
        gm_template_fill_buttons.append(fill_button)
    chat_input.placeholder_text = "输入 GM 命令"

func _new_pager_button(node_name: String, label_text: String) -> Button:
    var button := Button.new()
    button.name = node_name
    button.custom_minimum_size = PAGER_BUTTON_SIZE
    button.focus_mode = Control.FOCUS_NONE
    button.text = label_text
    return button

func _queue_page_size_refresh() -> void:
    if _page_size_refresh_queued:
        return
    _page_size_refresh_queued = true
    call_deferred("_refresh_page_sizes")

func _refresh_page_sizes() -> void:
    _page_size_refresh_queued = false
    var warehouse_page_size := _calculate_warehouse_page_size()
    var mail_page_size := _calculate_mail_page_size()
    var warehouse_page_size_changed := warehouse_page_size != _warehouse_page_size
    var mail_page_size_changed := mail_page_size != _mail_page_size
    _warehouse_page_size = warehouse_page_size
    _mail_page_size = mail_page_size
    if warehouse_page_size_changed and _current_collection_tab_index == ASSET_PET_WAREHOUSE_TAB_INDEX:
        _show_current_collection()
    if mail_page_size_changed and asset_tabs.current_tab == ASSET_MAIL_TAB_INDEX:
        _refresh_mailbox()

func _calculate_warehouse_page_size() -> int:
    return _calculate_list_page_size(
        pet_scroll.get_parent() as VBoxContainer,
        collection_pager,
        WAREHOUSE_LIST_ITEM_HEIGHT,
        WAREHOUSE_LIST_ITEM_SEPARATION
    )

func _calculate_mail_page_size() -> int:
    return _calculate_list_page_size(
        mail_list.get_parent() as VBoxContainer,
        mail_page_label.get_parent() as HBoxContainer,
        MAIL_LIST_ITEM_HEIGHT,
        MAIL_LIST_ITEM_SEPARATION
    )

func _calculate_list_page_size(
    list_vbox: VBoxContainer,
    pager: HBoxContainer,
    item_height: float,
    item_separation: float
) -> int:
    if list_vbox == null or pager == null or item_height <= 0.0 or item_separation < 0.0:
        return 1
    var pager_height := maxf(pager.size.y, pager.get_combined_minimum_size().y)
    var list_height := list_vbox.size.y - pager_height - float(list_vbox.get_theme_constant("separation"))
    return maxi(1, floori((maxf(0.0, list_height) + item_separation) / (item_height + item_separation)))

# TabContainer 管理十个真实页面. 人·宠与宠·仓复用详情区, 道具页提供GM增加道具入口, 任务页按已接、可接、已完成展示服务端权威任务记录及步骤奖励, 地图页按测试、练级和任务地图分类进入地图并实时展示当前地图中的其他单人和队伍, 队伍页管理当前会话队伍, 战况显示角色权威战斗日志, 聊天使用独立输入区, 图鉴按宠物系别展示配置中的全部宠物, 邮箱显示当前在线角色的系统邮件.
func _configure_tabs() -> void:
    asset_tabs.set_tab_title(ASSET_PET_TAB_INDEX, "人·宠")
    asset_tabs.set_tab_title(ASSET_PET_WAREHOUSE_TAB_INDEX, "宠·仓")
    asset_tabs.set_tab_title(ASSET_ITEM_TAB_INDEX, "道具")
    asset_tabs.set_tab_title(ASSET_TASK_TAB_INDEX, "任务")
    asset_tabs.set_tab_title(ASSET_MAP_TAB_INDEX, "地图")
    asset_tabs.set_tab_title(ASSET_COMBAT_LOG_TAB_INDEX, "战况")
    asset_tabs.set_tab_title(ASSET_CHAT_TAB_INDEX, "聊天")
    asset_tabs.set_tab_title(ASSET_CATALOG_TAB_INDEX, "图鉴")
    asset_tabs.set_tab_title(ASSET_MAIL_TAB_INDEX, "邮箱")
    asset_tabs.set_tab_disabled(ASSET_PET_WAREHOUSE_TAB_INDEX, false)
    asset_tabs.set_tab_title(ASSET_TEAM_TAB_INDEX, "队伍")
    asset_tabs.set_tab_tooltip(ASSET_PET_WAREHOUSE_TAB_INDEX, "显示账号宠物仓库.")
    asset_tabs.set_tab_disabled(ASSET_ITEM_TAB_INDEX, false)
    asset_tabs.set_tab_tooltip(ASSET_ITEM_TAB_INDEX, "选择道具和数量后通过GM命令增加道具.")
    asset_tabs.set_tab_disabled(ASSET_TASK_TAB_INDEX, false)
    asset_tabs.set_tab_tooltip(ASSET_TASK_TAB_INDEX, "查看并操作当前角色的运行任务.")
    asset_tabs.set_tab_disabled(ASSET_MAP_TAB_INDEX, false)
    asset_tabs.set_tab_tooltip(ASSET_MAP_TAB_INDEX, "查看测试、练级、任务地图及当前地图中的其他角色和队伍.")
    asset_tabs.set_tab_disabled(ASSET_COMBAT_LOG_TAB_INDEX, false)
    asset_tabs.set_tab_tooltip(ASSET_COMBAT_LOG_TAB_INDEX, "显示当前角色最近一场服务端权威战斗日志.")
    asset_tabs.set_tab_disabled(ASSET_CHAT_TAB_INDEX, false)
    asset_tabs.set_tab_tooltip(ASSET_CHAT_TAB_INDEX, "显示当前角色的聊天和 GM 命令消息.")
    asset_tabs.set_tab_disabled(ASSET_CATALOG_TAB_INDEX, false)
    asset_tabs.set_tab_disabled(ASSET_TEAM_TAB_INDEX, false)
    asset_tabs.set_tab_tooltip(ASSET_TEAM_TAB_INDEX, "管理当前会话中的队伍.")
    asset_tabs.set_tab_tooltip(ASSET_CATALOG_TAB_INDEX, "按系别浏览宠物图鉴.")
    asset_tabs.set_tab_disabled(ASSET_MAIL_TAB_INDEX, true)
    asset_tabs.set_tab_tooltip(ASSET_MAIL_TAB_INDEX, "角色上线后可查看邮箱.")
    asset_tabs.current_tab = ASSET_PET_TAB_INDEX

func _configure_gm_controls() -> void:
    catalog_grade_selector.clear()
    for grade in range(int(GPB.PetGrade.PetGrade_Common), int(GPB.PetGrade.PetGrade_Max)):
        catalog_grade_selector.add_item(_grade_label(grade).trim_prefix("品阶·"), grade)
    catalog_grade_selector.select(0)
    catalog_level_input.min_value = float(GPB.Constants.Constants_Level_Min)
    catalog_level_input.max_value = float(GPB.Constants.Constants_Level_Max)
    catalog_level_input.set_value_no_signal(float(GPB.Constants.Constants_Level_Min))
    catalog_pet_add_button.disabled = true

    item_selector.clear()
    var item_ids := GCfgMgr.item_config.get_ids()
    item_ids.sort()
    for item_id in item_ids:
        if not Share.is_item_id(item_id):
            continue
        var item_entry := GCfgMgr.item_config.get_by_id(item_id)
        assert(item_entry != null, "道具GM列表引用了不存在的配置: item:%d" % item_id)
        item_selector.add_item("%s (%d)" % [item_entry.name, item_id], item_id)
    item_add_button.disabled = item_selector.item_count == 0
    item_quantity_input.set_value_no_signal(1.0)

func _configure_map_controls() -> void:
    _test_map_entries = CharacterMapCatalog.get_new_entries()
    _training_map_entries = []
    _task_map_entries = []
    _map_item_panel_by_id.clear()
    _map_enter_button_by_id.clear()
    for child in test_map_list.get_children():
        test_map_list.remove_child(child)
        child.queue_free()
    for child in training_map_list.get_children():
        training_map_list.remove_child(child)
        child.queue_free()
    for child in task_map_list.get_children():
        task_map_list.remove_child(child)
        child.queue_free()

    test_map_family_button.text = "▶ 已发布新地图"
    test_map_family_button.disabled = _test_map_entries.is_empty()
    _apply_catalog_family_button_theme(test_map_family_button)
    test_map_family_button.pressed.connect(_toggle_test_map_family)
    for entry in _test_map_entries:
        _create_map_item(int(entry["map_id"]), str(entry["display_name"]), test_map_list, "Test")

    training_map_family_button.text = "▶ 练级"
    training_map_family_button.visible = false
    training_map_family_button.disabled = _training_map_entries.is_empty()
    _apply_catalog_family_button_theme(training_map_family_button)
    training_map_family_button.pressed.connect(_toggle_training_map_family)
    for entry in _training_map_entries:
        _create_map_item(int(entry["map_id"]), str(entry["display_name"]), training_map_list, "Training")

    task_map_family_button.text = "▶ 任务地图"
    task_map_family_button.visible = false
    task_map_family_button.disabled = _task_map_entries.is_empty()
    _apply_catalog_family_button_theme(task_map_family_button)
    task_map_family_button.pressed.connect(_toggle_task_map_family)
    for entry in _task_map_entries:
        _create_map_item(int(entry["map_id"]), str(entry["display_name"]), task_map_list, "Task")
    _refresh_map_controls()
    _refresh_current_map_roster()

func _create_map_item(map_id: int, display_name: String, target_list: VBoxContainer, name_prefix: String) -> void:
    var item_panel := PanelContainer.new()
    item_panel.name = "%sMapItem%d" % [name_prefix, map_id]
    item_panel.custom_minimum_size = Vector2(0.0, 32.0)
    item_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    target_list.add_child(item_panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 6)
    margin.add_theme_constant_override("margin_top", 3)
    margin.add_theme_constant_override("margin_right", 4)
    margin.add_theme_constant_override("margin_bottom", 3)
    item_panel.add_child(margin)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 4)
    margin.add_child(row)

    var name_label := Label.new()
    name_label.name = "%sMapName%d" % [name_prefix, map_id]
    name_label.text = display_name
    name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    name_label.add_theme_font_size_override("font_size", 13)
    name_label.add_theme_color_override("font_color", TEXT_COLOR)
    row.add_child(name_label)

    var enter_button := Button.new()
    enter_button.name = "%sMapEnterButton%d" % [name_prefix, map_id]
    enter_button.custom_minimum_size = Vector2(48.0, 22.0)
    enter_button.focus_mode = Control.FOCUS_NONE
    enter_button.text = "进入"
    enter_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    _apply_training_map_enter_button_theme(enter_button)
    enter_button.pressed.connect(_on_map_enter_pressed.bind(map_id))
    row.add_child(enter_button)

    _map_item_panel_by_id[map_id] = item_panel
    _map_enter_button_by_id[map_id] = enter_button

func _toggle_test_map_family() -> void:
    _test_map_family_expanded = not _test_map_family_expanded
    test_map_children.visible = _test_map_family_expanded
    test_map_family_button.set_pressed_no_signal(_test_map_family_expanded)
    test_map_family_button.text = "%s 已发布新地图" % ("▼" if _test_map_family_expanded else "▶")

func _toggle_training_map_family() -> void:
    _training_map_family_expanded = not _training_map_family_expanded
    training_map_children.visible = _training_map_family_expanded
    training_map_family_button.set_pressed_no_signal(_training_map_family_expanded)
    training_map_family_button.text = "%s 练级" % ("▼" if _training_map_family_expanded else "▶")

func _toggle_task_map_family() -> void:
    _task_map_family_expanded = not _task_map_family_expanded
    task_map_children.visible = _task_map_family_expanded
    task_map_family_button.set_pressed_no_signal(_task_map_family_expanded)
    task_map_family_button.text = "%s 任务地图" % ("▼" if _task_map_family_expanded else "▶")

func _on_map_enter_pressed(map_id: int) -> void:
    if not CharacterMapCatalog.is_character_map(map_id):
        push_warning("忽略不存在的可进入地图请求.")
        return
    map_enter_requested.emit(map_id)

# 地图页只展示服务端确认的地图和其他分组. 等待响应时保留旧快照, 仅锁定全部进入按钮.
func set_map_state(state: Dictionary) -> void:
    if not is_node_ready():
        return
    var next_map_id := int(state.get("map_id", 0))
    if next_map_id != _current_map_id:
        _expanded_current_map_team_by_identity.clear()
    _map_online = bool(state.get("online", false))
    _map_in_combat = bool(state.get("in_combat", false))
    _map_own_team_member = bool(state.get("own_team_member", false))
    _map_pending_id = int(state.get("pending_map_id", 0))
    _current_map_id = next_map_id
    _current_map_team_list = (state.get("team_list", []) as Array).duplicate()
    _prune_current_map_expanded_teams()
    _refresh_map_controls()
    _refresh_current_map_roster()

func _refresh_map_controls() -> void:
    _refresh_map_entry_controls(_test_map_entries)
    _refresh_map_entry_controls(_training_map_entries)
    _refresh_map_entry_controls(_task_map_entries)

func _refresh_map_entry_controls(entries: Array[Dictionary]) -> void:
    for entry in entries:
        var map_id := int(entry["map_id"])
        var item_panel := _map_item_panel_by_id.get(map_id) as PanelContainer
        var enter_button := _map_enter_button_by_id.get(map_id) as Button
        if item_panel == null or enter_button == null:
            continue
        var is_current := map_id == _current_map_id
        var is_pending_target := _map_pending_id > 0 and map_id == _map_pending_id
        enter_button.text = "进入中" if is_pending_target else ("当前" if is_current else "进入")
        enter_button.disabled = not _map_online or _map_in_combat or _map_pending_id > 0 or is_current
        item_panel.add_theme_stylebox_override(
            "panel",
            _style_box(SELECTED_COLOR, GOLD_COLOR, 2, 3) if is_current else _style_box(BACKGROUND_COLOR, BORDER_COLOR, 1, 3)
        )

func _refresh_current_map_roster() -> void:
    _clear_map_container(current_map_roster)
    var map_name := CharacterMapCatalog.get_display_name(_current_map_id)
    if map_name.is_empty():
        current_map_title.text = "当前地图"
        _show_current_map_empty("当前未进入测试、练级或任务地图")
        return
    current_map_title.text = "当前地图: %s" % map_name
    if _current_map_team_list.is_empty():
        _show_current_map_empty("当前地图暂无其他角色或队伍")
        return

    var rendered_team_count := 0
    for team_index in range(_current_map_team_list.size()):
        var team = _current_map_team_list[team_index]
        if team == null:
            push_warning("当前地图列表包含空队伍.")
            continue
        var character_list := team.get_character_list() as Array
        if character_list.is_empty():
            push_warning("当前地图列表包含无角色分组.")
            continue
        rendered_team_count += 1
        if character_list.size() == 1:
            var solo_info = character_list[0]
            current_map_roster.add_child(
                _create_current_map_info_panel(
                    _current_map_character_text(solo_info, true, true),
                    false,
                    "CurrentMapSolo%d" % team_index,
                    solo_info,
                    bool(solo_info.get_in_combat()),
                    1,
                    "CurrentMapSoloJoinButton%d" % team_index,
                )
            )
            continue
        _create_current_map_team_rows(team_index, character_list)

    if rendered_team_count == 0:
        _show_current_map_empty("当前地图暂无其他角色或队伍")
        return
    current_map_empty.visible = false
    current_map_roster_scroll.visible = true

func _create_current_map_team_rows(team_index: int, character_list: Array) -> void:
    var leader_info = character_list[0]
    var team_identity := _map_character_info_identity(leader_info)
    if team_identity.is_empty():
        push_warning("当前地图队伍缺少有效队长身份.")
        return
    var expanded := bool(_expanded_current_map_team_by_identity.get(team_identity, false))
    var team_in_combat := _current_map_team_in_combat(character_list)
    var row := HBoxContainer.new()
    row.name = "CurrentMapTeamRow%d" % team_index
    row.custom_minimum_size = Vector2(0.0, 32.0)
    row.add_theme_constant_override("separation", 4)
    current_map_roster.add_child(row)

    var team_button := Button.new()
    team_button.name = "CurrentMapTeamButton%d" % team_index
    team_button.custom_minimum_size = Vector2(0.0, 32.0)
    team_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    team_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    team_button.toggle_mode = true
    team_button.set_pressed_no_signal(expanded)
    team_button.text = "%s %s [%d人]" % ["▼" if expanded else "▶", _current_map_character_text(leader_info, false, false), character_list.size()]
    if team_in_combat:
        team_button.text += " [vs]"
    team_button.text += " %s" % _current_map_team_status_text(leader_info)
    _apply_current_map_team_button_theme(team_button)
    team_button.pressed.connect(_toggle_current_map_team.bind(team_identity))
    row.add_child(team_button)
    row.add_child(
        _create_current_map_join_button(
            leader_info,
            team_in_combat,
            character_list.size(),
            "CurrentMapTeamJoinButton%d" % team_index,
        )
    )
    if not expanded:
        return
    for member_index in range(1, character_list.size()):
        current_map_roster.add_child(
            _create_current_map_info_panel(
                _current_map_character_text(character_list[member_index], false, false),
                true,
                "CurrentMapMember%d_%d" % [team_index, member_index],
                null,
                false,
                1,
                "CurrentMapMemberJoinButton%d_%d" % [team_index, member_index],
            )
        )

func _toggle_current_map_team(team_identity: String) -> void:
    if team_identity.is_empty():
        return
    if bool(_expanded_current_map_team_by_identity.get(team_identity, false)):
        _expanded_current_map_team_by_identity.erase(team_identity)
    else:
        _expanded_current_map_team_by_identity[team_identity] = true
    _refresh_current_map_roster()

func _prune_current_map_expanded_teams() -> void:
    var surviving_team_identity_set: Dictionary = {}
    for team in _current_map_team_list:
        if team == null:
            continue
        var character_list := team.get_character_list() as Array
        if character_list.size() > 1:
            var identity := _map_character_info_identity(character_list[0])
            if not identity.is_empty():
                surviving_team_identity_set[identity] = true
    for raw_identity in _expanded_current_map_team_by_identity.keys():
        if not surviving_team_identity_set.has(str(raw_identity)):
            _expanded_current_map_team_by_identity.erase(raw_identity)

func _show_current_map_empty(message: String) -> void:
    current_map_empty_label.text = message
    current_map_empty.visible = true
    current_map_roster_scroll.visible = false

func _clear_map_container(container: Container) -> void:
    for child in container.get_children():
        container.remove_child(child)
        child.queue_free()

func _create_current_map_info_panel(
    text: String,
    indented: bool,
    node_name: String,
    target_info,
    target_in_combat: bool,
    team_size: int,
    join_button_name: String,
) -> PanelContainer:
    var panel := PanelContainer.new()
    panel.name = node_name
    panel.custom_minimum_size = Vector2(0.0, 30.0)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.add_theme_stylebox_override("panel", _style_box(BACKGROUND_COLOR, BORDER_COLOR, 1, 3))
    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 22 if indented else 8)
    margin.add_theme_constant_override("margin_right", 4)
    margin.add_theme_constant_override("margin_top", 4)
    margin.add_theme_constant_override("margin_bottom", 4)
    panel.add_child(margin)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 4)
    margin.add_child(row)
    var label := Label.new()
    label.name = "%sLabel" % node_name
    label.text = text
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    label.add_theme_font_size_override("font_size", 13)
    label.add_theme_color_override("font_color", SECONDARY_TEXT_COLOR if indented else TEXT_COLOR)
    row.add_child(label)
    row.add_child(_create_current_map_join_button(target_info, target_in_combat, team_size, join_button_name))
    return panel

func _create_current_map_join_button(target_info, target_in_combat: bool, team_size: int, node_name: String) -> Button:
    var button := Button.new()
    button.name = node_name
    button.custom_minimum_size = Vector2(76.0, 22.0)
    button.focus_mode = Control.FOCUS_NONE
    button.text = "队伍已满" if team_size >= 5 else "加入队伍"
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    _apply_training_map_enter_button_theme(button)
    var target_key = null if target_info == null else target_info.get_character()
    var target_aid := 0 if target_key == null else int(target_key.get_aid())
    var target_character_uuid := 0 if target_key == null else int(target_key.get_character_uuid())
    button.disabled = (
        target_info == null
        or target_aid <= 0
        or target_character_uuid <= 0
        or not _map_online
        or _map_in_combat
        or _team_in_combat
        or _map_pending_id > 0
        or _team_pending
        or _map_own_team_member
        or not bool(target_info.get_team_enabled())
        or target_in_combat
        or team_size >= 5
    )
    if target_aid > 0 and target_character_uuid > 0:
        button.pressed.connect(_on_current_map_team_join_pressed.bind(target_aid, target_character_uuid))
    return button

func _on_current_map_team_join_pressed(target_aid: int, target_character_uuid: int) -> void:
    if target_aid <= 0 or target_character_uuid <= 0:
        return
    team_join_requested.emit(target_aid, target_character_uuid)

func _current_map_character_text(info, include_team_status: bool, include_combat: bool) -> String:
    if info == null:
        return "无效角色"
    var nick := str(info.get_nick()).strip_edges()
    if nick.is_empty():
        nick = "未命名角色"
    var rebirth_count := int(info.get_rebirth_count())
    var level := int(GCfgMgr.experience.get_level(int(info.get_exp())))
    var text := "%s %d转%d级" % [nick, rebirth_count, level]
    if include_combat and bool(info.get_in_combat()):
        text += " [vs]"
    if include_team_status:
        text += " %s" % _current_map_team_status_text(info)
    return text

func _current_map_team_in_combat(character_list: Array) -> bool:
    for info in character_list:
        if info != null and bool(info.get_in_combat()):
            return true
    return false

func _current_map_team_status_text(info) -> String:
    return "[可组队]" if info != null and bool(info.get_team_enabled()) else "[拒绝组队]"

func _map_character_info_identity(info) -> String:
    if info == null or info.get_character() == null:
        return ""
    var key = info.get_character()
    var aid := int(key.get_aid())
    var character_uuid := int(key.get_character_uuid())
    if aid <= 0 or character_uuid <= 0:
        return ""
    return "%d:%d" % [aid, character_uuid]

func _apply_training_map_enter_button_theme(button: Button) -> void:
    button.add_theme_font_size_override("font_size", 12)
    button.add_theme_color_override("font_color", GOLD_COLOR)
    button.add_theme_color_override("font_hover_color", GOLD_COLOR)
    button.add_theme_color_override("font_pressed_color", GOLD_COLOR)
    button.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
    button.add_theme_stylebox_override("normal", _map_status_button_style_box(DISABLED_COLOR, GOLD_COLOR, 1))
    button.add_theme_stylebox_override("hover", _map_status_button_style_box(HOVER_COLOR, GOLD_COLOR, 1))
    button.add_theme_stylebox_override("pressed", _map_status_button_style_box(SELECTED_COLOR, GOLD_COLOR, 1))
    button.add_theme_stylebox_override("focus", _map_status_button_style_box(Color.TRANSPARENT, GOLD_COLOR, 1))
    button.add_theme_stylebox_override("disabled", _map_status_button_style_box(DISABLED_COLOR, BORDER_COLOR, 1))

func _map_status_button_style_box(fill_color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
    var style := _style_box(fill_color, border_color, border_width, 3, 5.0)
    style.content_margin_top = 2.0
    style.content_margin_bottom = 2.0
    return style

func _apply_current_map_team_button_theme(button: Button) -> void:
    button.add_theme_font_size_override("font_size", 13)
    button.add_theme_color_override("font_color", TEXT_COLOR)
    button.add_theme_color_override("font_hover_color", TEXT_COLOR)
    button.add_theme_color_override("font_pressed_color", TEXT_COLOR)
    button.add_theme_color_override("font_focus_color", TEXT_COLOR)
    button.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3, 8.0))
    button.add_theme_stylebox_override("hover", _style_box(HOVER_COLOR, GOLD_COLOR, 1, 3, 8.0))
    button.add_theme_stylebox_override("pressed", _style_box(SELECTED_COLOR, GOLD_COLOR, 2, 3, 8.0))
    button.add_theme_stylebox_override("focus", _style_box(Color.TRANSPARENT, GOLD_COLOR, 1, 3, 8.0))

# 动作项直接复用公共宠物动作顺序和运行期枚举 ID, 下拉框无需维护另一套索引映射.
func _configure_catalog_preview_controls() -> void:
    catalog_pet_action_selector.clear()
    for action in Constants.PET_ACTION_VALUES:
        assert(CATALOG_PET_ACTION_LABEL_BY_ENUM.has(action), "图鉴宠物动作缺少显示名称: action:%d" % action)
        catalog_pet_action_selector.add_item(str(CATALOG_PET_ACTION_LABEL_BY_ENUM[action]), action)
    var stand_index := catalog_pet_action_selector.get_item_index(GPB.PetAction.PetAction_Stand)
    assert(stand_index >= 0, "图鉴宠物动作列表缺少站立动作.")
    catalog_pet_action_selector.select(stand_index)
    catalog_pet_action_selector.disabled = true

func _move_content_to_page(tab_index: int) -> void:
    if tab_index not in [ASSET_PET_TAB_INDEX, ASSET_PET_WAREHOUSE_TAB_INDEX]:
        return
    var target_page := pet_page if tab_index == ASSET_PET_TAB_INDEX else pet_warehouse_page
    if content_row.get_parent() != target_page:
        content_row.reparent(target_page, false)
    content_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _on_tab_changed(tab_index: int) -> void:
    _hide_character_item_detail()
    if _ignore_tab_change or tab_index not in [ASSET_PET_TAB_INDEX, ASSET_PET_WAREHOUSE_TAB_INDEX, ASSET_ITEM_TAB_INDEX, ASSET_TASK_TAB_INDEX, ASSET_MAP_TAB_INDEX, ASSET_TEAM_TAB_INDEX, ASSET_COMBAT_LOG_TAB_INDEX, ASSET_CHAT_TAB_INDEX, ASSET_CATALOG_TAB_INDEX, ASSET_MAIL_TAB_INDEX]:
        return
    task_page.set_view_active(tab_index == ASSET_TASK_TAB_INDEX)
    if tab_index in [ASSET_PET_TAB_INDEX, ASSET_PET_WAREHOUSE_TAB_INDEX]:
        _current_collection_tab_index = tab_index
        _move_content_to_page(tab_index)
        _show_current_collection()
    elif tab_index == ASSET_COMBAT_LOG_TAB_INDEX:
        call_deferred("_scroll_combat_log_to_bottom")
    elif tab_index == ASSET_CHAT_TAB_INDEX:
        call_deferred("_focus_chat_input")
    elif tab_index == ASSET_CATALOG_TAB_INDEX:
        _sync_catalog_preview_geometry()
        call_deferred("_layout_catalog_preview")
    tab_selected.emit(tab_index)

# 图鉴树只读取 ConfigPet 的轻量元数据, 初始化时不会提前加载宠物动画 PNG 或共享图鉴 PNG.
# 系别节点初始全部收起, 每个系别独立保存展开状态; 宠物子节点只显示配置名称.
func _build_catalog_family_list() -> void:
    for child in catalog_family_list.get_children():
        catalog_family_list.remove_child(child)
        child.queue_free()
    _catalog_family_names.clear()
    _catalog_pet_ids_by_family.clear()
    _catalog_family_button_by_name.clear()
    _catalog_family_children_by_name.clear()
    _catalog_pet_button_by_id.clear()
    _catalog_expanded_family_names.clear()
    _selected_catalog_pet_id = 0
    catalog_pet_add_button.disabled = true
    catalog_pet_action_selector.disabled = true

    # ConfigPet 已按声明顺序排除测试宠物, 正式宠物允许复用 bestiary frame.
    for pet_id in GCfgMgr.pet_config.get_bestiary_ids():
        var family_name := GCfgMgr.pet_config.get_family_name(pet_id)
        if not _catalog_pet_ids_by_family.has(family_name):
            _catalog_family_names.append(family_name)
            _catalog_pet_ids_by_family[family_name] = []
        (_catalog_pet_ids_by_family[family_name] as Array).append(pet_id)

    for family_index in range(_catalog_family_names.size()):
        var family_name := _catalog_family_names[family_index]
        var pet_ids := _catalog_pet_ids_by_family[family_name] as Array
        var button := Button.new()
        button.name = "CatalogFamilyButton%d" % family_index
        button.text = _catalog_family_button_text(family_name, false)
        button.custom_minimum_size = Vector2(0.0, 32.0)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.toggle_mode = true
        button.focus_mode = Control.FOCUS_ALL
        button.tooltip_text = "%s · %d只" % [family_name, pet_ids.size()]
        _apply_catalog_family_button_theme(button)
        button.pressed.connect(_toggle_catalog_family.bind(family_name))
        catalog_family_list.add_child(button)
        _catalog_family_button_by_name[family_name] = button

        var child_margin := MarginContainer.new()
        child_margin.name = "CatalogFamilyChildren%d" % family_index
        child_margin.visible = false
        child_margin.add_theme_constant_override("margin_left", 14)
        catalog_family_list.add_child(child_margin)
        _catalog_family_children_by_name[family_name] = child_margin

        var child_list := VBoxContainer.new()
        child_list.add_theme_constant_override("separation", 4)
        child_margin.add_child(child_list)
        for pet_id in pet_ids:
            var pet_entry := GCfgMgr.pet_config.get_metadata_by_id(int(pet_id))
            assert(pet_entry != null, "图鉴树引用了不存在的宠物配置: pet:%d" % int(pet_id))
            var pet_button := _create_catalog_pet_button(int(pet_id), pet_entry, family_name)
            child_list.add_child(pet_button)
            _catalog_pet_button_by_id[int(pet_id)] = pet_button

    if _catalog_family_names.is_empty():
        catalog_detail_empty_label.text = "暂无宠物配置."

func _create_catalog_pet_button(pet_id: int, pet_entry, family_name: String) -> Button:
    var pet_button := Button.new()
    pet_button.name = "CatalogPetButton%d" % pet_id
    pet_button.text = pet_entry.name
    pet_button.custom_minimum_size = Vector2(0.0, 28.0)
    pet_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    pet_button.toggle_mode = true
    pet_button.tooltip_text = "%s · %s" % [pet_entry.name, family_name]
    _apply_catalog_pet_button_theme(pet_button, _rarity_color(pet_entry.rarity))
    pet_button.pressed.connect(_select_catalog_pet.bind(pet_id))

    var element_icon_row := ElementIconRow.new()
    element_icon_row.name = "CatalogPetElementIconRow%d" % pet_id
    element_icon_row.show_values = false
    element_icon_row.custom_minimum_size = ElementIconRow.ICON_SLOT_SIZE * Vector2(2.0, 1.0) + Vector2(ElementIconRow.ICON_GAP, 0.0)
    element_icon_row.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
    element_icon_row.offset_left = -42.0
    element_icon_row.offset_top = -8.0
    element_icon_row.offset_right = -8.0
    element_icon_row.offset_bottom = 8.0
    pet_button.add_child(element_icon_row)
    element_icon_row.set_elemental(
        int(pet_entry.elemental[0]),
        int(pet_entry.elemental[1]),
        int(pet_entry.elemental[2]),
        int(pet_entry.elemental[3])
    )
    return pet_button

func _catalog_family_button_text(family_name: String, expanded: bool) -> String:
    var marker := "▼" if expanded else "▶"
    return "%s %s (%d)" % [marker, family_name, (_catalog_pet_ids_by_family[family_name] as Array).size()]

func _toggle_catalog_family(family_name: String) -> void:
    if not _catalog_family_children_by_name.has(family_name):
        return
    var expanded := not bool(_catalog_expanded_family_names.get(family_name, false))
    _catalog_expanded_family_names[family_name] = expanded
    (_catalog_family_children_by_name[family_name] as MarginContainer).visible = expanded
    var button := _catalog_family_button_by_name[family_name] as Button
    button.set_pressed_no_signal(expanded)
    button.text = _catalog_family_button_text(family_name, expanded)

# 点击宠物名称后才加载一张共享图鉴和当前宠物动画图集, 并刷新右侧单宠资料.
func _select_catalog_pet(pet_id: int) -> void:
    var entry := GCfgMgr.pet_config.get_metadata_by_id(pet_id)
    if entry == null:
        return
    _selected_catalog_pet_id = pet_id
    catalog_pet_add_button.disabled = false
    catalog_pet_action_selector.disabled = false
    for current_pet_id in _catalog_pet_button_by_id.keys():
        (_catalog_pet_button_by_id[current_pet_id] as Button).set_pressed_no_signal(int(current_pet_id) == pet_id)

    catalog_detail_empty.visible = false
    catalog_pet_top_row.visible = true
    catalog_detail_scroll.visible = true
    catalog_bestiary_image.texture = GCfgMgr.pet_config.get_bestiary_texture(pet_id)
    catalog_bestiary_image.scale = Vector2.ONE
    catalog_pet_preview_family_label.text = "%s·" % entry.family_name
    catalog_pet_preview_config_name_label.text = entry.name
    catalog_pet_preview_config_name_label.add_theme_color_override("font_color", _rarity_color(entry.rarity))
    catalog_pet_name_label.text = entry.name
    catalog_pet_name_label.add_theme_color_override("font_color", _rarity_color(entry.rarity))
    catalog_element_icon_row.set_elemental(
        int(entry.elemental[0]),
        int(entry.elemental[1]),
        int(entry.elemental[2]),
        int(entry.elemental[3])
    )
    _show_catalog_panel_reference(entry.panel_reference)
    catalog_pet_skill_label.text = _catalog_skill_names(entry.skill_slots)
    _show_catalog_pet_preview(pet_id)

func _show_catalog_panel_reference(reference: ConfigGrowthAttribute.PanelReferenceEntry) -> void:
    assert(reference != null, "图鉴宠物缺少 panelReference.")
    catalog_level1_hp_average.text = _format_panel_average(reference.level1_common_average.hp, reference.level1_mythic_average.hp)
    catalog_level1_attack_average.text = _format_panel_average(reference.level1_common_average.attack, reference.level1_mythic_average.attack)
    catalog_level1_defense_average.text = _format_panel_average(reference.level1_common_average.defense, reference.level1_mythic_average.defense)
    catalog_level1_agility_average.text = _format_panel_average(reference.level1_common_average.agility, reference.level1_mythic_average.agility)
    catalog_level140_hp_average.text = _format_panel_average(reference.level140_common_average.hp, reference.level140_mythic_average.hp)
    catalog_level140_attack_average.text = _format_panel_average(reference.level140_common_average.attack, reference.level140_mythic_average.attack)
    catalog_level140_defense_average.text = _format_panel_average(reference.level140_common_average.defense, reference.level140_mythic_average.defense)
    catalog_level140_agility_average.text = _format_panel_average(reference.level140_common_average.agility, reference.level140_mythic_average.agility)
    catalog_growth_rate_label.text = "成长率: %.3f-%.3f" % [reference.growth_rate_min, reference.growth_rate_max]

func _format_panel_average(common_average: int, mythic_average: int) -> String:
    return "%d-%d" % [common_average, mythic_average]

func _catalog_skill_names(skill_slots: Array[int]) -> String:
    var skill_names: Array[String] = []
    for skill_id in skill_slots:
        if skill_id == 0:
            continue
        var skill_entry = GCfgMgr.skill.get_by_id(skill_id)
        assert(skill_entry != null, "图鉴宠物引用了不存在的技能: skill:%d" % skill_id)
        skill_names.append(skill_entry.name)
    return " / ".join(skill_names) if not skill_names.is_empty() else "无"

func _show_catalog_pet_preview(pet_id: int) -> void:
    _clear_catalog_pet_preview()
    _catalog_preview_direction = GPB.AssetDirection.AssetDirection_DownLeft
    _catalog_preview_player = PetFramePlayerScript.new() as PetFramePlayer
    _catalog_preview_player.name = "CatalogPetPlayer"
    catalog_pet_preview_area.add_child(_catalog_preview_player)
    _play_selected_catalog_pet_action()
    call_deferred("_layout_catalog_preview")

# 动作选择和旋转交互共用此入口. play_pet 会从第一帧开始播放当前动作和方向.
func _play_selected_catalog_pet_action() -> void:
    if _selected_catalog_pet_id <= 0 or _catalog_preview_player == null or not is_instance_valid(_catalog_preview_player):
        return
    var action := catalog_pet_action_selector.get_selected_id()
    if action not in Constants.PET_ACTION_VALUES:
        return
    _catalog_preview_player.play_pet(_selected_catalog_pet_id, _catalog_preview_direction, action, Vector2.ZERO)
    _layout_catalog_preview()

func _on_catalog_pet_action_selected(_index: int) -> void:
    _play_selected_catalog_pet_action()

# 只接受落在当前绘制帧矩形内的左键按下事件, 点击展示框空白处不会改变宠物朝向.
func _on_catalog_pet_preview_area_gui_input(event: InputEvent) -> void:
    var mouse_button := event as InputEventMouseButton
    if mouse_button == null or mouse_button.button_index != MOUSE_BUTTON_LEFT or not mouse_button.pressed:
        return
    if _catalog_preview_player == null or not is_instance_valid(_catalog_preview_player):
        return
    var frame_rect := _catalog_preview_player.get_current_frame_rect()
    frame_rect.position += _catalog_preview_player.position
    if not frame_rect.has_point(mouse_button.position):
        return
    _catalog_preview_direction = _next_clockwise_direction(_catalog_preview_direction)
    _play_selected_catalog_pet_action()
    catalog_pet_preview_area.accept_event()

# 普通详情和图鉴使用同一份八方向顺序, 保证两处点击立绘后的旋转方向完全一致.
func _next_clockwise_direction(direction: int) -> int:
    var direction_index := Constants.DIRECTION_VALUES.find(direction)
    assert(direction_index >= 0, "预览方向不在公共方向顺序中: direction:%d" % direction)
    return int(Constants.DIRECTION_VALUES[(direction_index + 1) % Constants.DIRECTION_VALUES.size()])

func _layout_catalog_preview() -> void:
    _layout_preview_identity_panel(catalog_pet_preview_identity_panel, catalog_pet_preview_area)
    if _catalog_preview_player == null or not is_instance_valid(_catalog_preview_player):
        return
    _catalog_preview_player.scale = Vector2.ONE
    _catalog_preview_player.position = _preview_anchor(catalog_pet_preview_area.size)

func _sync_catalog_preview_geometry() -> void:
    if preview_panel.size.x <= 0.0 or preview_panel.size.y <= 0.0:
        return
    catalog_pet_preview_panel.custom_minimum_size = preview_panel.size

func _preview_anchor(preview_size: Vector2) -> Vector2:
    return Vector2(preview_size.x * 0.5, preview_size.y - PREVIEW_BOTTOM_PADDING)

func _clear_catalog_pet_preview() -> void:
    if _catalog_preview_player != null and is_instance_valid(_catalog_preview_player):
        if _catalog_preview_player.get_parent() != null:
            _catalog_preview_player.get_parent().remove_child(_catalog_preview_player)
        _catalog_preview_player.queue_free()
    _catalog_preview_player = null

func show_character(
    character_record,
    preferred_carried_asset_key: int = CHARACTER_SELECTION_KEY,
    pet_warehouse_record_map: Dictionary = {},
    preferred_warehouse_pet_uuid: int = 0,
    preferred_tab_index: int = ASSET_PET_TAB_INDEX,
    character_attribute_add_enabled: bool = false,
    character_attribute_add_pending: bool = false,
    character_attribute_reset_enabled: bool = false,
    character_attribute_reset_pending: bool = false,
    character_effective_attribute = null,
) -> int:
    _reset_panel_data()
    _character_attribute_add_enabled = character_attribute_add_enabled
    _character_attribute_add_pending = character_attribute_add_pending
    _character_attribute_reset_enabled = character_attribute_reset_enabled
    _character_attribute_reset_pending = character_attribute_reset_pending
    _character_record = character_record
    _character_effective_attribute = character_effective_attribute
    task_page.set_character(character_record, _task_operation_state, _task_error_message)
    _pet_warehouse_record_map = pet_warehouse_record_map.duplicate()
    _selected_asset_key_by_tab[ASSET_PET_TAB_INDEX] = (
        CHARACTER_SELECTION_KEY if preferred_carried_asset_key == 0 else preferred_carried_asset_key
    )
    _selected_asset_key_by_tab[ASSET_PET_WAREHOUSE_TAB_INDEX] = preferred_warehouse_pet_uuid
    if character_record != null:
        var item_count_map: Dictionary = {} if character_record.get_item_bag() == null else character_record.get_item_bag().get_item_count_map()
        _load_pet_exp_items(item_count_map)
        _load_character_exp_items(item_count_map)
        _load_pet_loyalty_items(item_count_map)

    var target_tab_index := preferred_tab_index
    if target_tab_index not in [ASSET_PET_TAB_INDEX, ASSET_PET_WAREHOUSE_TAB_INDEX, ASSET_ITEM_TAB_INDEX, ASSET_TASK_TAB_INDEX, ASSET_MAP_TAB_INDEX, ASSET_TEAM_TAB_INDEX, ASSET_COMBAT_LOG_TAB_INDEX, ASSET_CHAT_TAB_INDEX, ASSET_CATALOG_TAB_INDEX, ASSET_MAIL_TAB_INDEX]:
        target_tab_index = ASSET_PET_TAB_INDEX
    if target_tab_index == ASSET_MAIL_TAB_INDEX and asset_tabs.is_tab_disabled(ASSET_MAIL_TAB_INDEX):
        target_tab_index = ASSET_PET_TAB_INDEX
    _ignore_tab_change = true
    asset_tabs.current_tab = target_tab_index
    _ignore_tab_change = false
    task_page.set_view_active(target_tab_index == ASSET_TASK_TAB_INDEX)
    if target_tab_index in [ASSET_PET_TAB_INDEX, ASSET_PET_WAREHOUSE_TAB_INDEX]:
        _current_collection_tab_index = target_tab_index
        _move_content_to_page(target_tab_index)
        return _show_current_collection()
    return 0

func _show_current_collection() -> int:
    _clear_visible_pet_list()
    if _current_collection_tab_index == ASSET_PET_WAREHOUSE_TAB_INDEX:
        collection_pager.visible = true
        pet_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        pet_list.add_theme_constant_override("separation", 0)
        return _show_warehouse_pet_list()
    collection_pager.visible = false
    pet_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    pet_list.add_theme_constant_override("separation", 5)
    return _show_carried_asset_list()

func _show_carried_asset_list() -> int:
    if _character_record == null:
        _show_empty("角色档案为空, 无法读取人·宠信息.")
        push_error("资产面板收到空角色档案.")
        return 0

    var pet_records: Array = _character_record.get_pet_record_list()
    var max_carry_count := int(GPB.PetRecordLimit.PetRecordLimit_MaxCarryCount)
    if pet_records.size() > max_carry_count:
        var message := "随身宠物数量超出协议上限: actual:%d max:%d" % [pet_records.size(), max_carry_count]
        push_error(message)
        _show_empty("宠物档案数量异常, 请检查错误日志.")
        return 0

    # 角色使用负数选择键, 与协议中始终为正数的宠物 UUID 分离, 不会污染宠物请求参数.
    var character_selection_key := _append_asset_list_item(_build_character_data(_character_record))
    var first_valid_pet_uuid := 0
    var battle_pet_uuid := 0
    for pet_record in pet_records:
        var data := _build_pet_data(pet_record, "角色携带宠物")
        data["rename_visible"] = true
        var pet_uuid := _append_asset_list_item(data)
        if pet_uuid == 0:
            continue
        if first_valid_pet_uuid == 0:
            first_valid_pet_uuid = pet_uuid
        if battle_pet_uuid == 0 and int(data["carry_status"]) == GPB.PetCarryStatus.PetCarryStatus_Battle:
            battle_pet_uuid = pet_uuid

    if character_selection_key == 0 and first_valid_pet_uuid == 0:
        _show_empty("角色和宠物档案均无效, 请检查错误日志.")
        return 0

    var target_asset_key := int(_selected_asset_key_by_tab[ASSET_PET_TAB_INDEX])
    if not _asset_data_by_key.has(target_asset_key):
        if character_selection_key != 0:
            target_asset_key = character_selection_key
        else:
            target_asset_key = battle_pet_uuid if battle_pet_uuid != 0 else first_valid_pet_uuid
    _select_asset(target_asset_key, false)
    return target_asset_key

func _build_character_data(character_record) -> Dictionary:
    var base_record = character_record.get_base()
    if base_record == null:
        return _invalid_character_data("基础档案缺失")
    var character_uuid := int(base_record.get_uuid())
    if character_uuid <= 0:
        push_error("角色档案 UUID 非法: %d" % character_uuid)
        return _invalid_character_data("UUID 非法")

    var character_id := int(base_record.get_asset_id())
    if not Share.is_character_id(character_id) or not GCfgMgr.character_config.get_ids().has(character_id):
        push_error("角色档案引用不存在的配置: uuid:%d character:%d" % [character_uuid, character_id])
        return _invalid_character_data("配置不存在")

    var entry: ConfigCharacter.Entry = GCfgMgr.character_config.get_by_id(character_id)
    var attribute = base_record.get_attribute()
    var base_elemental = base_record.get_elemental()
    var vitality := int(attribute.get_vitality()) if attribute != null else 0
    var strength := int(attribute.get_strength()) if attribute != null else 0
    var toughness := int(attribute.get_toughness()) if attribute != null else 0
    var dexterity := int(attribute.get_dexterity()) if attribute != null else 0
    var exp := int(base_record.get_exp())
    var level := GCfgMgr.experience.get_level(exp)
    var level_min_exp := GCfgMgr.experience.get_level_min_exp(level)
    var next_level_exp := GCfgMgr.experience.get_next_level_total_exp(exp)
    var exp_current := 0
    var exp_required := 1
    var exp_text := "MAX"
    if next_level_exp >= 0:
        exp_current = exp - level_min_exp
        exp_required = next_level_exp - level_min_exp
        exp_text = "%d / %d" % [exp_current, exp_required]

    var display_name := str(base_record.get_nick()).strip_edges()
    if display_name.is_empty():
        display_name = entry.name
    var rebirth_count := int(base_record.get_rebirth_count())

    # 角色面板优先显示服务器下发的有效属性; 本地公式只用于有效属性尚未到达时的只读占位, 不写回角色档案.
    var durability := vitality * 4 + strength + toughness + dexterity
    var attack := maxi(1, int(float(strength) + float(toughness) * 0.1 + float(vitality) * 0.1 + float(dexterity) * 0.05))
    var defense := maxi(1, int(float(toughness) + float(strength) * 0.1 + float(vitality) * 0.1 + float(dexterity) * 0.05))
    var agility := maxi(1, dexterity)
    var charm := int(base_record.get_charm())
    var earth := int(base_elemental.get_earth()) if base_elemental != null else 0
    var water := int(base_elemental.get_water()) if base_elemental != null else 0
    var fire := int(base_elemental.get_fire()) if base_elemental != null else 0
    var wind := int(base_elemental.get_wind()) if base_elemental != null else 0
    var weapon_type: int = GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
    if _character_effective_attribute != null and int(_character_effective_attribute.get_character_uuid()) == character_uuid:
        var effective_elemental = _character_effective_attribute.get_elemental()
        durability = int(_character_effective_attribute.get_max_hp())
        attack = int(_character_effective_attribute.get_attack())
        defense = int(_character_effective_attribute.get_defense())
        agility = int(_character_effective_attribute.get_agility())
        charm = int(_character_effective_attribute.get_effective_charm())
        weapon_type = int(_character_effective_attribute.get_weapon_type())
        if effective_elemental != null:
            earth = int(effective_elemental.get_earth())
            water = int(effective_elemental.get_water())
            fire = int(effective_elemental.get_fire())
            wind = int(effective_elemental.get_wind())

    return {
        "valid": true,
        "asset_type": ASSET_TYPE_CHARACTER,
        "selection_key": CHARACTER_SELECTION_KEY,
        "uuid": character_uuid,
        "character_id": character_id,
        "entry": entry,
        "display_name": display_name,
        "config_name": entry.name,
        "family_name": entry.color,
        "carry_status_visible": false,
        "status_label": "",
        "name_color": _character_rebirth_name_color(rebirth_count),
        "level": level,
        "exp_current": exp_current,
        "exp_required": exp_required,
        "exp_text": exp_text,
        "is_max_level": next_level_exp < 0,
        "rebirth_count": rebirth_count,
        "vitality": vitality,
        "strength": strength,
        "toughness": toughness,
        "dexterity": dexterity,
        "max_hp": durability,
        "attack": attack,
        "defense": defense,
        "agility": agility,
        "charm": charm,
        "duel_point": int(base_record.get_duel_point()),
        "available_point": int(base_record.get_available_point()),
        "earth": earth,
        "water": water,
        "fire": fire,
        "wind": wind,
        "weapon_type": weapon_type,
        "tooltip": "%s · %s" % [entry.name, entry.color],
    }

func _invalid_character_data(reason: String) -> Dictionary:
    return {
        "valid": false,
        "asset_type": ASSET_TYPE_CHARACTER,
        "selection_key": CHARACTER_SELECTION_KEY,
        "uuid": 0,
        "display_name": "无效角色档案",
        "carry_status_visible": false,
        "status_label": "",
        "error": reason,
        "tooltip": reason,
    }

func _show_warehouse_pet_list() -> int:
    var max_warehouse_count := int(GPB.AccountRecordLimit.AccountRecordLimit_MaxPetWarehouseCount)
    if _pet_warehouse_record_map.size() > max_warehouse_count:
        push_error(
            "宠物仓库数量超出协议上限: actual:%d max:%d"
            % [_pet_warehouse_record_map.size(), max_warehouse_count]
        )
        _show_empty("宠物仓库数量异常, 请检查错误日志.")
        return 0

    var warehouse_pet_uuids: Array[int] = []
    for raw_pet_uuid in _pet_warehouse_record_map.keys():
        var pet_uuid := int(raw_pet_uuid)
        if pet_uuid <= 0 or warehouse_pet_uuids.has(pet_uuid):
            push_error("宠物仓库包含非法或重复映射键: %s" % str(raw_pet_uuid))
            continue
        warehouse_pet_uuids.append(pet_uuid)
    warehouse_pet_uuids.sort()

    var warehouse_pet_data_list: Array[Dictionary] = []
    for pet_uuid in warehouse_pet_uuids:
        var pet_record = _pet_warehouse_record_map.get(pet_uuid)
        var data := _build_warehouse_pet_data(pet_uuid, pet_record)
        warehouse_pet_data_list.append(data)

    if _pet_warehouse_record_map.is_empty():
        _update_collection_pager(0)
        _show_empty("宠物仓库为空.")
        return 0

    _warehouse_page_size = _calculate_warehouse_page_size()
    var target_uuid := int(_selected_asset_key_by_tab[ASSET_PET_WAREHOUSE_TAB_INDEX])
    var target_index := -1
    if target_uuid > 0:
        for index in range(warehouse_pet_data_list.size()):
            if int(warehouse_pet_data_list[index].get("uuid", 0)) == target_uuid and bool(warehouse_pet_data_list[index].get("valid", false)):
                target_index = index
                break
        if target_index >= 0:
            _warehouse_page_index = floori(float(target_index) / float(_warehouse_page_size))
        else:
            target_uuid = -1

    var page_count := ceili(float(warehouse_pet_data_list.size()) / float(_warehouse_page_size))
    _warehouse_page_index = clampi(_warehouse_page_index, 0, maxi(0, page_count - 1))
    var page_start := _warehouse_page_index * _warehouse_page_size
    var page_end := mini(page_start + _warehouse_page_size, warehouse_pet_data_list.size())
    var first_valid_uuid := 0
    for index in range(page_start, page_end):
        var data := warehouse_pet_data_list[index]
        var valid_uuid := _append_asset_list_item(data)
        var item := pet_list.get_child(pet_list.get_child_count() - 1) as Button
        item.custom_minimum_size.y = WAREHOUSE_LIST_ITEM_HEIGHT
        if first_valid_uuid == 0 and valid_uuid != 0:
            first_valid_uuid = valid_uuid
    _update_collection_pager(warehouse_pet_data_list.size())

    if first_valid_uuid == 0:
        _show_empty("宠物仓库档案或配置无效, 请检查错误日志.")
        return 0

    if target_uuid == 0:
        target_uuid = first_valid_uuid
    elif target_uuid < 0 or not _asset_data_by_key.has(target_uuid):
        _show_empty("请选择宠物.")
        return 0
    _select_asset(target_uuid, false)
    return target_uuid

func _build_warehouse_pet_data(map_pet_uuid: int, pet_record) -> Dictionary:
    if pet_record == null:
        push_error("宠物仓库映射包含空档案: key:%d" % map_pet_uuid)
        return _invalid_pet_data("空宠物档案")
    if int(pet_record.get_uuid()) != map_pet_uuid:
        push_error(
            "宠物仓库映射键与档案 UUID 不一致: key:%d record:%d"
            % [map_pet_uuid, int(pet_record.get_uuid())]
        )
        return _invalid_pet_data("仓库映射键不一致", map_pet_uuid)
    if int(pet_record.get_carry_status()) != GPB.PetCarryStatus.PetCarryStatus_Rest:
        push_error(
            "宠物仓库档案携带状态不是休息: uuid:%d status:%d"
            % [map_pet_uuid, int(pet_record.get_carry_status())]
        )
        return _invalid_pet_data("仓库宠物状态异常", map_pet_uuid)

    var data := _build_pet_data(pet_record, "宠物仓库")
    data["rename_visible"] = false
    data["carry_status_visible"] = true
    data["status_label"] = "取出"
    return data

func _append_asset_list_item(data: Dictionary) -> int:
    var item := PetStatusListItemScene.instantiate() as PetStatusListItem
    pet_list.add_child(item)
    item.setup(data, false, _current_collection_tab_index != ASSET_PET_TAB_INDEX)
    if not bool(data.get("valid", false)):
        return 0

    var selection_key := int(data.get("selection_key", data.get("uuid", 0)))
    if selection_key == 0 or _asset_data_by_key.has(selection_key):
        push_error("资产列表选择键非法或重复: %d" % selection_key)
        item.disabled = true
        return 0
    _asset_data_by_key[selection_key] = data
    _item_by_asset_key[selection_key] = item
    item.pressed.connect(_select_asset.bind(selection_key, true))
    if bool(data.get("rename_visible", false)):
        item.rename_pressed.connect(_show_pet_rename_dialog)
    if int(data.get("asset_type", ASSET_TYPE_PET)) == ASSET_TYPE_PET and bool(data.get("carry_status_visible", true)):
        if _current_collection_tab_index == ASSET_PET_WAREHOUSE_TAB_INDEX:
            item.carry_status_pressed.connect(_request_warehouse_withdraw)
        else:
            item.carry_status_pressed.connect(_show_status_menu)
    return selection_key

func select_pet(pet_uuid: int) -> bool:
    if not _asset_data_by_key.has(pet_uuid):
        return false
    var data := _asset_data_by_key[pet_uuid] as Dictionary
    if int(data.get("asset_type", -1)) != ASSET_TYPE_PET:
        return false
    _select_asset(pet_uuid, true)
    return true

func select_character() -> bool:
    if not _asset_data_by_key.has(CHARACTER_SELECTION_KEY):
        return false
    _select_asset(CHARACTER_SELECTION_KEY, true)
    return true

func get_selected_pet_uuid() -> int:
    var data := _asset_data_by_key.get(_selected_asset_key, {}) as Dictionary
    if int(data.get("asset_type", -1)) != ASSET_TYPE_PET:
        return 0
    return int(data.get("uuid", 0))

func get_selected_pet_uuid_for_tab(tab_index: int) -> int:
    var selection_key := int(_selected_asset_key_by_tab.get(tab_index, 0))
    return selection_key if selection_key > 0 else 0

func get_selected_asset_key() -> int:
    return _selected_asset_key

func get_selected_asset_key_for_tab(tab_index: int) -> int:
    return int(_selected_asset_key_by_tab.get(tab_index, 0))

func get_current_tab_index() -> int:
    return asset_tabs.current_tab

func set_task_operation_state(state: Dictionary, error_message: String = "") -> void:
    _task_operation_state = state.duplicate()
    _task_error_message = error_message
    if task_page != null:
        task_page.set_operation_state(_task_operation_state, _task_error_message)

func set_mailbox_state(online: bool, state: Dictionary) -> void:
    _mailbox_online = online
    asset_tabs.set_tab_disabled(ASSET_MAIL_TAB_INDEX, not online)
    asset_tabs.set_tab_tooltip(ASSET_MAIL_TAB_INDEX, "显示当前角色的系统邮件." if online else "角色上线后可查看邮箱.")
    if not online:
        _mailbox_loaded = false
        _mailbox_loading = false
        _mailbox_error_message = ""
        _mail_record_by_uuid.clear()
        _mail_page_index = 0
        _selected_mail_uuid = 0
        asset_tabs.set_tab_icon(ASSET_MAIL_TAB_INDEX, null)
        _refresh_mailbox()
        if asset_tabs.current_tab == ASSET_MAIL_TAB_INDEX:
            asset_tabs.current_tab = ASSET_PET_TAB_INDEX
        return

    _mailbox_loaded = bool(state.get("loaded", false))
    _mailbox_loading = bool(state.get("loading", false))
    _mailbox_error_message = str(state.get("error_message", ""))
    _mail_record_by_uuid = (state.get("mail_record_by_uuid", {}) as Dictionary).duplicate()
    _mail_page_index = maxi(0, int(state.get("current_page", 0)))
    _selected_mail_uuid = int(state.get("selected_mail_uuid", 0))
    _refresh_mailbox()

func get_mail_page_index() -> int:
    return _mail_page_index

func get_selected_mail_uuid() -> int:
    return _selected_mail_uuid

func _refresh_mailbox() -> void:
    if mail_list == null:
        return
    _mail_item_by_uuid.clear()
    for child in mail_list.get_children():
        mail_list.remove_child(child)
        child.queue_free()

    var mail_uuid_list: Array[int] = []
    for raw_mail_uuid in _mail_record_by_uuid.keys():
        var mail_uuid := int(raw_mail_uuid)
        if mail_uuid > 0:
            mail_uuid_list.append(mail_uuid)
    mail_uuid_list.sort_custom(func(left: int, right: int) -> bool: return left > right)
    _mail_page_size = _calculate_mail_page_size()
    var requested_page_index := _mail_page_index
    var page_count := ceili(float(mail_uuid_list.size()) / float(_mail_page_size))
    _mail_page_index = 0 if page_count == 0 else clampi(_mail_page_index, 0, page_count - 1)
    mail_page_label.text = "0/0" if page_count == 0 else "%d/%d" % [_mail_page_index + 1, page_count]
    mail_page_previous_button.disabled = page_count == 0 or _mail_page_index <= 0
    mail_page_next_button.disabled = page_count == 0 or _mail_page_index >= page_count - 1

    if page_count > 0:
        var page_start := _mail_page_index * _mail_page_size
        var page_end := mini(page_start + _mail_page_size, mail_uuid_list.size())
        for index in range(page_start, page_end):
            var mail_uuid := mail_uuid_list[index]
            var mail_record = _mail_record_by_uuid.get(mail_uuid)
            if mail_record == null:
                continue
            var item := MailListItemScene.instantiate() as MailListItem
            mail_list.add_child(item)
            item.setup(mail_record, _format_mail_timestamp(int(mail_record.get_create_timestamp_ms())), mail_uuid == _selected_mail_uuid)
            item.pressed.connect(_on_mail_item_pressed.bind(mail_uuid))
            _mail_item_by_uuid[mail_uuid] = item

    var has_unread := false
    for mail_record in _mail_record_by_uuid.values():
        if mail_record != null and not bool(mail_record.get_is_read()):
            has_unread = true
            break
    asset_tabs.set_tab_icon(ASSET_MAIL_TAB_INDEX, _mail_unread_dot_icon if _mailbox_online and has_unread else null)

    if _selected_mail_uuid > 0 and _mail_record_by_uuid.has(_selected_mail_uuid):
        _show_mail_detail(_mail_record_by_uuid[_selected_mail_uuid])
    elif _mailbox_loading and _mail_record_by_uuid.is_empty():
        _show_mail_detail_empty("邮件加载中...")
    elif not _mailbox_error_message.is_empty() and _mail_record_by_uuid.is_empty():
        _show_mail_detail_empty("邮箱加载失败, 再次打开邮箱可重试.")
    elif _mailbox_loaded and _mail_record_by_uuid.is_empty():
        _show_mail_detail_empty("暂无邮件.")
    else:
        _show_mail_detail_empty("请选择邮件.")
    if requested_page_index != _mail_page_index:
        mail_page_changed.emit(_mail_page_index)

func _show_mail_detail(mail_record) -> void:
    mail_detail_empty.visible = false
    mail_detail_content.visible = true
    mail_detail_title.text = str(mail_record.get_title())
    mail_detail_create_time.text = "发送时间: %s" % _format_mail_timestamp(int(mail_record.get_create_timestamp_ms()))
    mail_detail_expire_time.text = "过期时间: %s" % _format_mail_timestamp(int(mail_record.get_expire_timestamp_ms()))
    mail_detail_body.text = str(mail_record.get_content())
    mail_delete_button.disabled = not _mailbox_online

func _show_mail_detail_empty(message: String) -> void:
    mail_detail_empty.visible = true
    mail_detail_content.visible = false
    mail_detail_empty_label.text = message

func _on_mail_item_pressed(mail_uuid: int) -> void:
    var mail_record = _mail_record_by_uuid.get(mail_uuid)
    if not _mailbox_online or mail_record == null:
        return
    _selected_mail_uuid = mail_uuid
    for raw_item_uuid in _mail_item_by_uuid.keys():
        (_mail_item_by_uuid[raw_item_uuid] as MailListItem).set_selected(int(raw_item_uuid) == mail_uuid)
    _show_mail_detail(mail_record)
    mail_selected.emit(mail_uuid)
    if not bool(mail_record.get_is_read()):
        mail_read_requested.emit(mail_uuid)

func _on_mail_page_previous_pressed() -> void:
    if mail_page_previous_button.disabled:
        return
    _mail_page_index -= 1
    _selected_mail_uuid = 0
    _refresh_mailbox()
    mail_page_changed.emit(_mail_page_index)
    mail_selected.emit(0)

func _on_mail_page_next_pressed() -> void:
    if mail_page_next_button.disabled:
        return
    _mail_page_index += 1
    _selected_mail_uuid = 0
    _refresh_mailbox()
    mail_page_changed.emit(_mail_page_index)
    mail_selected.emit(0)

func _on_mail_delete_pressed() -> void:
    if not _mailbox_online or _selected_mail_uuid <= 0 or not _mail_record_by_uuid.has(_selected_mail_uuid):
        return
    _mail_delete_dialog.dialog_text = "确定删除这封邮件吗?"
    _mail_delete_dialog.popup_centered()

func _on_mail_delete_confirmed() -> void:
    if _mailbox_online and _selected_mail_uuid > 0 and _mail_record_by_uuid.has(_selected_mail_uuid):
        mail_delete_requested.emit(_selected_mail_uuid)

func _format_mail_timestamp(timestamp_ms: int) -> String:
    if timestamp_ms <= 0:
        return "--"
    var timezone := Time.get_time_zone_from_system()
    var local_unix_time := floori(float(timestamp_ms) / 1000.0) + int(timezone.get("bias", 0)) * 60
    var datetime := Time.get_datetime_dict_from_unix_time(local_unix_time)
    return "%04d-%02d-%02d %02d:%02d" % [
        int(datetime.get("year", 0)),
        int(datetime.get("month", 0)),
        int(datetime.get("day", 0)),
        int(datetime.get("hour", 0)),
        int(datetime.get("minute", 0)),
    ]

func _create_mail_unread_dot_icon() -> ImageTexture:
    var dot_image := Image.create(10, 10, false, Image.FORMAT_RGBA8)
    dot_image.fill(Color.TRANSPARENT)
    for y in range(10):
        for x in range(10):
            if Vector2(float(x) - 4.5, float(y) - 4.5).length_squared() <= 16.0:
                dot_image.set_pixel(x, y, ERROR_COLOR)
    return ImageTexture.create_from_image(dot_image)

func _update_collection_pager(total_count: int) -> void:
    _warehouse_page_size = _calculate_warehouse_page_size()
    var page_count := ceili(float(total_count) / float(_warehouse_page_size))
    _warehouse_page_index = 0 if page_count == 0 else clampi(_warehouse_page_index, 0, page_count - 1)
    collection_page_label.text = "0/0" if page_count == 0 else "%d/%d" % [_warehouse_page_index + 1, page_count]
    collection_page_previous_button.disabled = page_count == 0 or _warehouse_page_index <= 0
    collection_page_next_button.disabled = page_count == 0 or _warehouse_page_index >= page_count - 1

func _on_collection_page_previous_pressed() -> void:
    if collection_page_previous_button.disabled:
        return
    _warehouse_page_index -= 1
    _selected_asset_key_by_tab[ASSET_PET_WAREHOUSE_TAB_INDEX] = -1
    warehouse_pet_selected.emit(-1)
    _show_current_collection()

func _on_collection_page_next_pressed() -> void:
    if collection_page_next_button.disabled:
        return
    _warehouse_page_index += 1
    _selected_asset_key_by_tab[ASSET_PET_WAREHOUSE_TAB_INDEX] = -1
    warehouse_pet_selected.emit(-1)
    _show_current_collection()

func _fill_gm_command(command_text: String) -> void:
    chat_input.text = command_text
    chat_input.caret_column = chat_input.text.length()
    chat_input.grab_focus()

func set_chat_messages(messages: Array) -> void:
    _chat_message_list.clear()
    for raw_message in messages:
        var message := str(raw_message).strip_edges()
        if not message.is_empty():
            _chat_message_list.append(message)
    _refresh_chat_history()

func append_chat_message(raw_message: String) -> void:
    var message := raw_message.strip_edges()
    if message.is_empty():
        return
    _chat_message_list.append(message)
    _refresh_chat_history()

func get_chat_messages() -> Array[String]:
    return _chat_message_list.duplicate()

func set_combat_log(raw_text: String) -> void:
    _combat_log_text = raw_text
    _refresh_combat_log()

func _on_chat_input_text_changed(new_text: String) -> void:
    chat_send_button.disabled = new_text.strip_edges().is_empty()

func _on_chat_input_text_submitted(_submitted_text: String) -> void:
    _submit_chat_message()

func _submit_chat_message() -> void:
    var message := chat_input.text.strip_edges()
    if message.is_empty():
        return
    chat_input.clear()
    chat_message_send_requested.emit(message)

func _on_item_add_button_pressed() -> void:
    var item_id := item_selector.get_selected_id()
    var quantity := roundi(item_quantity_input.value)
    if item_id <= 0 or quantity <= 0:
        return
    chat_message_send_requested.emit("gm item add %d %d" % [item_id, quantity])

func _on_catalog_pet_add_button_pressed() -> void:
    if _selected_catalog_pet_id <= 0:
        return
    var grade := catalog_grade_selector.get_selected_id()
    if grade < int(GPB.PetGrade.PetGrade_Common) or grade >= int(GPB.PetGrade.PetGrade_Max):
        return
    var level := roundi(catalog_level_input.value)
    if level < int(GPB.Constants.Constants_Level_Min) or level > int(GPB.Constants.Constants_Level_Max):
        return
    chat_message_send_requested.emit("gm pet add %d %d %d" % [_selected_catalog_pet_id, grade, level])

func _refresh_chat_history() -> void:
    if chat_history == null:
        return
    chat_history.text = EMPTY_CHAT_TEXT if _chat_message_list.is_empty() else "\n".join(_chat_message_list)
    call_deferred("_scroll_chat_history_to_bottom")

func _scroll_chat_history_to_bottom() -> void:
    if chat_history == null or not is_instance_valid(chat_history):
        return
    chat_history.scroll_to_line(maxi(0, chat_history.get_line_count() - 1))

func _refresh_combat_log() -> void:
    if combat_log_text == null:
        return
    combat_log_text.text = EMPTY_COMBAT_LOG_TEXT if _combat_log_text.is_empty() else _combat_log_text
    call_deferred("_scroll_combat_log_to_bottom")

func _scroll_combat_log_to_bottom() -> void:
    if combat_log_text == null or not is_instance_valid(combat_log_text):
        return
    combat_log_text.scroll_to_line(maxi(0, combat_log_text.get_line_count() - 1))

func _focus_chat_input() -> void:
    if chat_input != null and is_instance_valid(chat_input) and is_visible_in_tree():
        chat_input.grab_focus()

func get_pet_item_count() -> int:
    var count := 0
    for data in _asset_data_by_key.values():
        if int((data as Dictionary).get("asset_type", -1)) == ASSET_TYPE_PET:
            count += 1
    return count

func get_list_item_count() -> int:
    return pet_list.get_child_count()

func get_displayed_pet_data() -> Dictionary:
    var data := get_displayed_asset_data()
    if int(data.get("asset_type", -1)) != ASSET_TYPE_PET:
        return {}
    return data

func get_displayed_character_data() -> Dictionary:
    var data := get_displayed_asset_data()
    if int(data.get("asset_type", -1)) != ASSET_TYPE_CHARACTER:
        return {}
    return data

func get_displayed_asset_data() -> Dictionary:
    return _asset_data_by_key.get(_selected_asset_key, {}) as Dictionary

func are_warehouse_and_catalog_enabled() -> bool:
    return not asset_tabs.is_tab_disabled(ASSET_PET_WAREHOUSE_TAB_INDEX) and not asset_tabs.is_tab_disabled(ASSET_CATALOG_TAB_INDEX)

func get_catalog_family_names() -> Array[String]:
    return _catalog_family_names.duplicate()

func is_catalog_family_expanded(family_name: String) -> bool:
    return bool(_catalog_expanded_family_names.get(family_name, false))

func get_selected_catalog_pet_id() -> int:
    return _selected_catalog_pet_id

func get_catalog_family_child_count(family_name: String) -> int:
    if not _catalog_pet_ids_by_family.has(family_name):
        return 0
    return (_catalog_pet_ids_by_family[family_name] as Array).size()

func _build_pet_data(pet_record, source_label: String) -> Dictionary:
    if pet_record == null:
        push_error("%s列表包含空档案." % source_label)
        return _invalid_pet_data("空宠物档案")

    var pet_uuid := int(pet_record.get_uuid())
    if pet_uuid <= 0:
        push_error("宠物档案 UUID 非法: %d" % pet_uuid)
        return _invalid_pet_data("UUID 非法")
    if _asset_data_by_key.has(pet_uuid):
        push_error("%s UUID 重复: %d" % [source_label, pet_uuid])
        return _invalid_pet_data("UUID 重复", pet_uuid)

    var pet_id := int(pet_record.get_asset_id())
    if not Share.is_pet_id(pet_id) or not GCfgMgr.pet_config.has_id(pet_id):
        push_error("宠物档案引用不存在的配置: uuid:%d pet:%d" % [pet_uuid, pet_id])
        return _invalid_pet_data("配置不存在", pet_uuid)

    var entry := GCfgMgr.pet_config.get_by_id(pet_id)
    var growth_attribute_id := int(pet_record.get_growth_attribute_id())
    if growth_attribute_id <= 0:
        push_error("宠物档案缺少成长属性引用: uuid:%d pet:%d" % [pet_uuid, pet_id])
        return _invalid_pet_data("成长属性引用缺失", pet_uuid)
    var growth_attribute = GCfgMgr.growth_attribute.get_by_id(growth_attribute_id)
    if growth_attribute == null:
        push_error("宠物档案引用不存在的成长属性: uuid:%d pet:%d growthAttribute:%d" % [pet_uuid, pet_id, growth_attribute_id])
        return _invalid_pet_data("成长属性配置不存在", pet_uuid)
    var exp := int(pet_record.get_exp())
    var level := GCfgMgr.experience.get_level(exp)
    var level_min_exp := GCfgMgr.experience.get_level_min_exp(level)
    var next_level_exp := GCfgMgr.experience.get_next_level_total_exp(exp)
    var raw_vitality := int(pet_record.get_raw_vitality())
    var raw_strength := int(pet_record.get_raw_strength())
    var raw_toughness := int(pet_record.get_raw_toughness())
    var raw_dexterity := int(pet_record.get_raw_dexterity())
    var max_hp := GPetCalculator.calculate_pet_hp(raw_vitality, raw_strength, raw_toughness, raw_dexterity)
    var attack := GPetCalculator.calculate_pet_attack(raw_vitality, raw_strength, raw_toughness, raw_dexterity)
    var defense := GPetCalculator.calculate_pet_defense(raw_vitality, raw_strength, raw_toughness, raw_dexterity)
    var agility := GPetCalculator.calculate_pet_agility(raw_vitality, raw_strength, raw_toughness, raw_dexterity)
    var baseline_level := int(pet_record.get_growth_baseline_level())
    var baseline_hp := int(pet_record.get_growth_baseline_hp())
    var baseline_attack := int(pet_record.get_growth_baseline_attack())
    var baseline_defense := int(pet_record.get_growth_baseline_defense())
    var baseline_agility := int(pet_record.get_growth_baseline_agility())

    # 字段 21-24 在改名前保存的是真实 1 级快照. 旧档案没有字段 25 时只在展示数据中补成 1 级, 不修改本地协议对象.
    if baseline_level == 0 and (baseline_hp != 0 or baseline_attack != 0 or baseline_defense != 0 or baseline_agility != 0):
        baseline_level = int(GPB.Constants.Constants_Level_Min)

    var has_growth_baseline := baseline_level >= int(GPB.Constants.Constants_Level_Min) and baseline_level <= level
    if baseline_level != 0 and not has_growth_baseline:
        push_error("宠物成长基准等级非法: uuid:%d baseline:%d current:%d" % [pet_uuid, baseline_level, level])

    var has_growth_sample := has_growth_baseline and level > baseline_level
    if has_growth_sample and (max_hp < baseline_hp or attack < baseline_attack or defense < baseline_defense or agility < baseline_agility):
        push_error("宠物当前属性低于成长基准: uuid:%d" % pet_uuid)
        has_growth_sample = false

    var durability_growth := 0.0
    var attack_growth := 0.0
    var defense_growth := 0.0
    var agility_growth := 0.0
    var total_growth := 0.0
    if has_growth_sample:
        durability_growth = GPetCalculator.calculate_pet_observed_growth(baseline_hp, max_hp, baseline_level, level)
        attack_growth = GPetCalculator.calculate_pet_observed_growth(baseline_attack, attack, baseline_level, level)
        defense_growth = GPetCalculator.calculate_pet_observed_growth(baseline_defense, defense, baseline_level, level)
        agility_growth = GPetCalculator.calculate_pet_observed_growth(baseline_agility, agility, baseline_level, level)
        total_growth = GPetCalculator.calculate_pet_total_growth(attack_growth, defense_growth, agility_growth)

    var custom_nick := str(pet_record.get_nick()).strip_edges()
    var display_name := custom_nick
    if display_name.is_empty():
        display_name = entry.name
    var rebirth_count := int(pet_record.get_rebirth_count())

    var skill_id_list: Array[int] = pet_record.get_skill_id_list()
    if skill_id_list.size() != PET_SKILL_SLOT_COUNT:
        push_error("宠物技能槽数量非法: uuid:%d count:%d" % [pet_uuid, skill_id_list.size()])
        return _invalid_pet_data("技能槽数量非法", pet_uuid)

    var skills: Array[Dictionary] = []
    for slot_index in range(PET_SKILL_SLOT_COUNT):
        var skill_id := int(skill_id_list[slot_index])
        if skill_id == 0:
            skills.append({"id": 0, "name": "", "description": ""})
            continue
        var skill_entry = GCfgMgr.skill.get_by_id(skill_id)
        if skill_entry == null:
            push_error("宠物技能槽引用不存在的技能: uuid:%d slot:%d skill:%d" % [pet_uuid, slot_index, skill_id])
            return _invalid_pet_data("技能配置不存在", pet_uuid)
        skills.append({
            "id": skill_id,
            "name": skill_entry.name,
            "description": skill_entry.description,
        })

    var exp_current := 0
    var exp_required := 1
    var exp_text := "MAX"
    if next_level_exp >= 0:
        exp_current = exp - level_min_exp
        exp_required = next_level_exp - level_min_exp
        exp_text = "%d / %d" % [exp_current, exp_required]

    return {
        "valid": true,
        "asset_type": ASSET_TYPE_PET,
        "selection_key": pet_uuid,
        "uuid": pet_uuid,
        "pet_id": pet_id,
        "entry": entry,
        "display_name": display_name,
        "custom_nick": custom_nick,
        "config_name": entry.name,
        "family_name": entry.family_name,
        "carry_status": int(pet_record.get_carry_status()),
        "carry_status_visible": true,
        "status_label": _carry_status_label(int(pet_record.get_carry_status())),
        "grade": int(pet_record.get_grade()),
        "grade_label": _grade_label(int(pet_record.get_grade())),
        "grade_color": _grade_color(int(pet_record.get_grade())),
        "rarity": int(entry.rarity),
        "name_color": _rarity_color(int(entry.rarity)),
        "hp_color": PetStatusListItem.HP_COLOR,
        "level": level,
        "exp_current": exp_current,
        "exp_required": exp_required,
        "exp_text": exp_text,
        "is_max_level": next_level_exp < 0,
        "loyalty": int(pet_record.get_loyalty()),
        "rebirth_count": rebirth_count,
        "raw_vitality": raw_vitality,
        "raw_strength": raw_strength,
        "raw_toughness": raw_toughness,
        "raw_dexterity": raw_dexterity,
        "max_hp": max_hp,
        "attack": attack,
        "defense": defense,
        "agility": agility,
        "combat_power": int(float(max_hp) / 4.0) + attack + defense + agility,
        "has_growth_baseline": has_growth_baseline,
        "has_growth_sample": has_growth_sample,
        "growth_baseline_level": baseline_level,
        "growth_baseline_hp": baseline_hp,
        "growth_baseline_attack": baseline_attack,
        "growth_baseline_defense": baseline_defense,
        "growth_baseline_agility": baseline_agility,
        "durability_growth": durability_growth,
        "attack_growth": attack_growth,
        "defense_growth": defense_growth,
        "agility_growth": agility_growth,
        "total_growth": total_growth,
        "earth": int(growth_attribute.elemental[0]),
        "water": int(growth_attribute.elemental[1]),
        "fire": int(growth_attribute.elemental[2]),
        "wind": int(growth_attribute.elemental[3]),
        "skills": skills,
        "tooltip": "%s · %s" % [entry.name, entry.family_name],
    }

func _invalid_pet_data(reason: String, pet_uuid: int = 0) -> Dictionary:
    return {
        "valid": false,
        "asset_type": ASSET_TYPE_PET,
        "selection_key": pet_uuid,
        "uuid": pet_uuid,
        "display_name": "无效宠物档案",
        "status_label": "错误",
        "error": reason,
        "tooltip": reason,
    }

func _select_asset(selection_key: int, should_emit: bool) -> void:
    if not _asset_data_by_key.has(selection_key):
        return

    _selected_asset_key = selection_key
    _selected_asset_key_by_tab[_current_collection_tab_index] = selection_key
    for item_asset_key in _item_by_asset_key.keys():
        var item := _item_by_asset_key[item_asset_key] as PetStatusListItem
        item.set_selected(int(item_asset_key) == selection_key)
    var data := _asset_data_by_key[selection_key] as Dictionary
    _show_detail(data)
    if should_emit:
        if _current_collection_tab_index == ASSET_PET_WAREHOUSE_TAB_INDEX:
            warehouse_pet_selected.emit(int(data["uuid"]))
        elif int(data.get("asset_type", -1)) == ASSET_TYPE_CHARACTER:
            character_selected.emit()
        else:
            pet_selected.emit(int(data["uuid"]))

func _show_detail(data: Dictionary) -> void:
    detail_empty.visible = false
    detail_content.visible = true
    if int(data.get("asset_type", -1)) == ASSET_TYPE_CHARACTER:
        _show_character_detail(data)
        return
    _show_pet_detail(data)

func _show_character_detail(data: Dictionary) -> void:
    pet_name_label.text = ""
    pet_name_label.visible = false
    pet_identity_label.text = ""
    pet_identity_label.visible = false
    pet_preview_identity_panel.visible = false
    grade_badge.visible = false
    mini_grid.visible = false
    combat_power_label.visible = false
    combat_power_value.visible = false
    loyalty_label.visible = false
    loyalty_value.visible = false
    loyalty_add_button.visible = false
    _loyalty_item_menu.hide()
    _loyalty_item_menu_pet_uuid = 0
    rebirth_badge.text = "%d转" % int(data["rebirth_count"])
    element_icon_row.set_elemental(
        int(data["earth"]),
        int(data["water"]),
        int(data["fire"]),
        int(data["wind"])
    )
    skill_list.visible = false
    skill_area_panel.visible = false
    growth_matrix_panel.visible = false
    growth_grid.visible = false
    character_equipment_grid.visible = true
    character_lower_row.visible = true
    character_stats_grid.visible = true
    character_item_bag_grid.visible = true
    character_dp_label.visible = true
    exp_row.visible = true
    _use_character_exp_layout()
    _show_experience(data)
    _update_exp_add_button(data)
    character_durability_value.text = str(int(data["max_hp"]))
    character_attack_value.text = str(int(data["attack"]))
    character_defense_value.text = str(int(data["defense"]))
    character_agility_value.text = str(int(data["agility"]))
    character_vitality_value.text = str(int(data["vitality"]))
    character_strength_value.text = str(int(data["strength"]))
    character_toughness_value.text = str(int(data["toughness"]))
    character_dexterity_value.text = str(int(data["dexterity"]))
    character_charm_value.text = str(int(data["charm"]))
    character_dp_label.text = "DP:%d" % int(data["duel_point"])
    _update_character_attribute_add_buttons(data)
    _update_character_attribute_reset_button(data)
    _show_character_equipment()
    _show_character_item_bag()
    _show_preview(data)

func _show_pet_detail(data: Dictionary) -> void:
    _hide_character_item_detail()
    summary_vbox.move_child(pet_name_label, 0)
    pet_name_label.text = str(data["display_name"])
    pet_name_label.visible = true
    pet_name_label.add_theme_color_override("font_color", data["name_color"] as Color)
    var identity_text := "%s·%s" % [str(data["family_name"]), str(data["config_name"])]
    pet_identity_label.text = identity_text
    pet_identity_label.visible = false
    pet_preview_identity_panel.visible = true
    pet_preview_family_label.text = "%s·" % str(data["family_name"])
    pet_preview_config_name_label.text = str(data["config_name"])
    pet_preview_config_name_label.add_theme_color_override("font_color", data["name_color"] as Color)
    grade_badge.visible = true
    grade_badge.text = str(data["grade_label"])
    grade_badge.add_theme_color_override("font_color", data["grade_color"] as Color)
    mini_grid.visible = true
    combat_power_label.visible = true
    combat_power_value.visible = true
    combat_power_value.text = str(int(data["combat_power"]))
    loyalty_label.visible = true
    loyalty_value.visible = true
    loyalty_value.text = "%d" % int(data["loyalty"])
    _update_loyalty_add_button(data)
    rebirth_badge.text = "%d转" % int(data["rebirth_count"])
    element_icon_row.set_elemental(
        int(data["earth"]),
        int(data["water"]),
        int(data["fire"]),
        int(data["wind"])
    )
    skill_list.visible = true
    skill_area_panel.visible = true
    growth_matrix_panel.visible = true
    growth_grid.visible = true
    character_equipment_grid.visible = false
    character_lower_row.visible = false
    character_stats_grid.visible = false
    character_item_bag_grid.visible = false
    character_available_point_label.visible = false
    character_dp_label.visible = false
    exp_row.visible = true
    _use_pet_exp_layout()
    _show_experience(data)
    _update_exp_add_button(data)
    _show_growth_table(data)
    _show_skills(data["skills"] as Array[Dictionary])
    _show_preview(data)

func set_character_attribute_add_state(enabled: bool, pending: bool) -> void:
    _character_attribute_add_enabled = enabled
    _character_attribute_add_pending = pending
    var data = _asset_data_by_key.get(_selected_asset_key)
    if data is Dictionary and int((data as Dictionary).get("asset_type", -1)) == ASSET_TYPE_CHARACTER:
        _update_character_attribute_add_buttons(data as Dictionary)

func set_character_attribute_reset_state(enabled: bool, pending: bool) -> void:
    _character_attribute_reset_enabled = enabled
    _character_attribute_reset_pending = pending
    var data = _asset_data_by_key.get(_selected_asset_key)
    if data is Dictionary and int((data as Dictionary).get("asset_type", -1)) == ASSET_TYPE_CHARACTER:
        _update_character_attribute_reset_button(data as Dictionary)

func _update_character_attribute_reset_button(data: Dictionary) -> void:
    var total_point := (
        int(data.get("vitality", 0))
        + int(data.get("strength", 0))
        + int(data.get("toughness", 0))
        + int(data.get("dexterity", 0))
        + int(data.get("available_point", 0))
    )
    var total_point_valid := total_point >= CHARACTER_ATTRIBUTE_RESET_MIN_ALLOCATED_POINT and total_point <= CHARACTER_ATTRIBUTE_RESET_MAX_TOTAL_POINT
    character_attribute_reset_button.disabled = not _character_attribute_reset_enabled or _character_attribute_reset_pending or not total_point_valid
    if _character_attribute_reset_pending:
        character_attribute_reset_button.tooltip_text = "属性重置请求正在等待服务端响应."
    elif not _character_attribute_reset_enabled:
        character_attribute_reset_button.tooltip_text = "角色需在线且不在战斗中才能重置属性."
    elif not total_point_valid:
        character_attribute_reset_button.tooltip_text = "当前角色可重置总点数必须在 20 至 1000 之间."
    else:
        character_attribute_reset_button.tooltip_text = "重新分配体力、腕力、耐力和速度."

func _update_character_attribute_add_buttons(data: Dictionary) -> void:
    var available_point := int(data.get("available_point", 0))
    character_available_point_label.visible = available_point > 0
    character_available_point_label.text = "可加点 %d" % available_point
    var button_visible := available_point > 0
    var button_disabled := not _character_attribute_add_enabled or _character_attribute_add_pending
    for button in _character_attribute_add_buttons():
        button.visible = button_visible
        button.disabled = button_disabled
        if _character_attribute_add_pending:
            button.tooltip_text = "属性请求正在等待服务端响应."
        elif not _character_attribute_add_enabled:
            button.tooltip_text = "角色需在线且不在战斗中才能加点."
        else:
            button.tooltip_text = "增加 1 点属性."

func _character_attribute_add_buttons() -> Array[TextureButton]:
    return [
        character_vitality_add_button,
        character_strength_add_button,
        character_toughness_add_button,
        character_dexterity_add_button,
    ]

func _on_character_attribute_add_pressed(attribute_type: int) -> void:
    var data = _asset_data_by_key.get(_selected_asset_key)
    if not (data is Dictionary) or int((data as Dictionary).get("asset_type", -1)) != ASSET_TYPE_CHARACTER:
        return
    if int((data as Dictionary).get("available_point", 0)) <= 0 or not _character_attribute_add_enabled or _character_attribute_add_pending:
        return
    character_attribute_add_requested.emit(attribute_type)

func _build_character_attribute_reset_dialog() -> void:
    _character_attribute_reset_dialog = ConfirmationDialog.new()
    _character_attribute_reset_dialog.name = "CharacterAttributeResetDialog"
    _character_attribute_reset_dialog.title = "重置角色属性"
    _character_attribute_reset_dialog.ok_button_text = "确认"
    _character_attribute_reset_dialog.cancel_button_text = "取消"
    _character_attribute_reset_dialog.min_size = Vector2i(330, 280)
    _character_attribute_reset_dialog.get_label().hide()

    var content := VBoxContainer.new()
    content.name = "CharacterAttributeResetContent"
    content.add_theme_constant_override("separation", 8)
    _character_attribute_reset_available_point_label = Label.new()
    _character_attribute_reset_available_point_label.name = "CharacterAttributeResetAvailablePointLabel"
    _character_attribute_reset_available_point_label.add_theme_font_size_override("font_size", 14)
    _character_attribute_reset_available_point_label.add_theme_color_override("font_color", AVAILABLE_POINT_COLOR)
    content.add_child(_character_attribute_reset_available_point_label)

    var grid := GridContainer.new()
    grid.name = "CharacterAttributeResetGrid"
    grid.columns = 7
    grid.add_theme_constant_override("h_separation", 6)
    grid.add_theme_constant_override("v_separation", 4)
    content.add_child(grid)
    for minimum_width in [28, 48, 28, 36]:
        grid.add_child(_new_character_attribute_reset_label("", Vector2(minimum_width, 0), TEXT_COLOR))
    for increment in [1, 10, 100]:
        var header_label := _new_character_attribute_reset_label("%d点" % increment, Vector2(26, 0), SECONDARY_TEXT_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
        header_label.name = "CharacterAttributeResetAdd%dHeader" % increment
        grid.add_child(header_label)
    var normal_texture := GCfgMgr.common_sprite_config.get_static_texture_by_id(CHARACTER_ATTRIBUTE_ADD_NORMAL_SPRITE_ID)
    var pressed_texture := GCfgMgr.common_sprite_config.get_static_texture_by_id(CHARACTER_ATTRIBUTE_ADD_PRESSED_SPRITE_ID)
    var row_list := [
        {"key": "vitality", "combat_key": "Durability", "combat_name": "耐久", "base_name": "体力", "color": HP_COLOR},
        {"key": "strength", "combat_key": "Attack", "combat_name": "攻击", "base_name": "腕力", "color": FIRE_COLOR},
        {"key": "toughness", "combat_key": "Defense", "combat_name": "防御", "base_name": "耐力", "color": EARTH_COLOR},
        {"key": "dexterity", "combat_key": "Agility", "combat_name": "敏捷", "base_name": "速度", "color": WIND_COLOR},
    ]
    for row_data in row_list:
        var key := str(row_data["key"])
        var color := row_data["color"] as Color
        var combat_name_label := _new_character_attribute_reset_label(str(row_data["combat_name"]), Vector2(28, 0), color)
        grid.add_child(combat_name_label)
        var combat_value_label := _new_character_attribute_reset_label("0", Vector2(48, 0), color, HORIZONTAL_ALIGNMENT_RIGHT)
        combat_value_label.name = "CharacterAttributeReset%sValue" % str(row_data["combat_key"])
        _character_attribute_reset_combat_value_label_by_key[key] = combat_value_label
        grid.add_child(combat_value_label)
        grid.add_child(_new_character_attribute_reset_label(str(row_data["base_name"]), Vector2(28, 0), color))
        var base_value_label := _new_character_attribute_reset_label("0", Vector2(36, 0), color, HORIZONTAL_ALIGNMENT_RIGHT)
        base_value_label.name = "CharacterAttributeReset%sValue" % key.capitalize()
        _character_attribute_reset_value_label_by_key[key] = base_value_label
        grid.add_child(base_value_label)
        for increment in [1, 10, 100]:
            var button_slot := CenterContainer.new()
            button_slot.custom_minimum_size = Vector2(26, 22)
            var add_button := TextureButton.new()
            add_button.name = (
                "CharacterAttributeReset%sAddButton" % key.capitalize()
                if increment == 1
                else "CharacterAttributeReset%sAdd%dButton" % [key.capitalize(), increment]
            )
            add_button.custom_minimum_size = Vector2(26, 16)
            add_button.ignore_texture_size = true
            add_button.focus_mode = Control.FOCUS_NONE
            add_button.texture_normal = normal_texture
            add_button.texture_pressed = pressed_texture
            add_button.texture_disabled = normal_texture
            add_button.tooltip_text = "增加 %d 点属性." % increment
            add_button.pressed.connect(_on_character_attribute_reset_add_pressed.bind(key, increment))
            button_slot.add_child(add_button)
            grid.add_child(button_slot)

    var hint := Label.new()
    hint.name = "CharacterAttributeResetHint"
    hint.text = "提示: 请至少分配 20 点基础属性后再确认."
    hint.add_theme_font_size_override("font_size", 12)
    hint.add_theme_color_override("font_color", AVAILABLE_POINT_COLOR)
    content.add_child(hint)
    _character_attribute_reset_dialog.add_child(content)
    _character_attribute_reset_dialog.confirmed.connect(_submit_character_attribute_reset)
    _character_attribute_reset_dialog.canceled.connect(_reset_character_attribute_reset_dialog)
    _character_attribute_reset_dialog.close_requested.connect(_reset_character_attribute_reset_dialog)
    add_child(_character_attribute_reset_dialog)

func _new_character_attribute_reset_label(text_value: String, minimum_size: Vector2, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
    var label := Label.new()
    label.text = text_value
    label.custom_minimum_size = minimum_size
    label.horizontal_alignment = alignment
    label.add_theme_font_size_override("font_size", 14)
    label.add_theme_color_override("font_color", color)
    return label

func _show_character_attribute_reset_dialog() -> void:
    var data = _asset_data_by_key.get(_selected_asset_key)
    if not (data is Dictionary) or int((data as Dictionary).get("asset_type", -1)) != ASSET_TYPE_CHARACTER:
        return
    if character_attribute_reset_button.disabled:
        return
    _character_attribute_reset_total_point = (
        int(data.get("vitality", 0))
        + int(data.get("strength", 0))
        + int(data.get("toughness", 0))
        + int(data.get("dexterity", 0))
        + int(data.get("available_point", 0))
    )
    for key in _character_attribute_reset_values:
        _character_attribute_reset_values[key] = 0
    _refresh_character_attribute_reset_dialog()
    _character_attribute_reset_dialog.popup_centered()

func _on_character_attribute_reset_add_pressed(attribute_key: String, increment: int) -> void:
    if not _character_attribute_reset_values.has(attribute_key) or increment <= 0:
        return
    var remaining_point := _character_attribute_reset_total_point - _character_attribute_reset_allocated_point()
    if remaining_point <= 0:
        return
    _character_attribute_reset_values[attribute_key] = int(_character_attribute_reset_values[attribute_key]) + mini(increment, remaining_point)
    _refresh_character_attribute_reset_dialog()

func _refresh_character_attribute_reset_dialog() -> void:
    var vitality := int(_character_attribute_reset_values["vitality"])
    var strength := int(_character_attribute_reset_values["strength"])
    var toughness := int(_character_attribute_reset_values["toughness"])
    var dexterity := int(_character_attribute_reset_values["dexterity"])
    for key in _character_attribute_reset_value_label_by_key:
        (_character_attribute_reset_value_label_by_key[key] as Label).text = str(int(_character_attribute_reset_values[key]))
    (_character_attribute_reset_combat_value_label_by_key["vitality"] as Label).text = str(vitality * 4 + strength + toughness + dexterity)
    (_character_attribute_reset_combat_value_label_by_key["strength"] as Label).text = str(maxi(1, int(float(strength) + float(toughness) * 0.1 + float(vitality) * 0.1 + float(dexterity) * 0.05)))
    (_character_attribute_reset_combat_value_label_by_key["toughness"] as Label).text = str(maxi(1, int(float(toughness) + float(strength) * 0.1 + float(vitality) * 0.1 + float(dexterity) * 0.05)))
    (_character_attribute_reset_combat_value_label_by_key["dexterity"] as Label).text = str(maxi(1, dexterity))
    var available_point := _character_attribute_reset_total_point - _character_attribute_reset_allocated_point()
    _character_attribute_reset_available_point_label.text = "可加点 %d" % available_point
    _character_attribute_reset_dialog.get_ok_button().disabled = _character_attribute_reset_allocated_point() < CHARACTER_ATTRIBUTE_RESET_MIN_ALLOCATED_POINT

func _character_attribute_reset_allocated_point() -> int:
    return (
        int(_character_attribute_reset_values["vitality"])
        + int(_character_attribute_reset_values["strength"])
        + int(_character_attribute_reset_values["toughness"])
        + int(_character_attribute_reset_values["dexterity"])
    )

func _submit_character_attribute_reset() -> void:
    var allocated_point := _character_attribute_reset_allocated_point()
    if allocated_point < CHARACTER_ATTRIBUTE_RESET_MIN_ALLOCATED_POINT or allocated_point > _character_attribute_reset_total_point:
        return
    character_attribute_reset_requested.emit(
        _character_attribute_reset_values.duplicate(),
        _character_attribute_reset_total_point - allocated_point,
    )
    _reset_character_attribute_reset_dialog()

func _reset_character_attribute_reset_dialog() -> void:
    _character_attribute_reset_dialog.hide()
    _character_attribute_reset_total_point = 0
    for key in _character_attribute_reset_values:
        _character_attribute_reset_values[key] = 0

func _show_experience(data: Dictionary) -> void:
    exp_progress.max_value = float(max(1, int(data["exp_required"])))
    exp_progress.value = float(int(data["exp_current"]))
    exp_value.text = str(data["exp_text"])

func _show_growth_table(data: Dictionary) -> void:
    current_level_value.text = str(int(data["level"]))
    current_durability_value.text = str(int(data["max_hp"]))
    current_attack_value.text = str(int(data["attack"]))
    current_defense_value.text = str(int(data["defense"]))
    current_agility_value.text = str(int(data["agility"]))

    if bool(data["has_growth_baseline"]):
        initial_level_value.text = str(int(data["growth_baseline_level"]))
        initial_durability_value.text = str(int(data["growth_baseline_hp"]))
        initial_attack_value.text = str(int(data["growth_baseline_attack"]))
        initial_defense_value.text = str(int(data["growth_baseline_defense"]))
        initial_agility_value.text = str(int(data["growth_baseline_agility"]))
    else:
        initial_level_value.text = UNAVAILABLE_VALUE_TEXT
        initial_durability_value.text = UNAVAILABLE_VALUE_TEXT
        initial_attack_value.text = UNAVAILABLE_VALUE_TEXT
        initial_defense_value.text = UNAVAILABLE_VALUE_TEXT
        initial_agility_value.text = UNAVAILABLE_VALUE_TEXT

    if bool(data["has_growth_sample"]):
        total_growth_value.text = _format_growth(float(data["total_growth"]))
        durability_growth_value.text = _format_growth(float(data["durability_growth"]))
        attack_growth_value.text = _format_growth(float(data["attack_growth"]))
        defense_growth_value.text = _format_growth(float(data["defense_growth"]))
        agility_growth_value.text = _format_growth(float(data["agility_growth"]))
    else:
        total_growth_value.text = UNAVAILABLE_VALUE_TEXT
        durability_growth_value.text = UNAVAILABLE_VALUE_TEXT
        attack_growth_value.text = UNAVAILABLE_VALUE_TEXT
        defense_growth_value.text = UNAVAILABLE_VALUE_TEXT
        agility_growth_value.text = UNAVAILABLE_VALUE_TEXT

    var current_level := int(data["level"])
    var max_level := int(GPB.Constants.Constants_Level_Max)
    prediction_level_input.min_value = float(current_level)
    prediction_level_input.max_value = float(max_level)
    prediction_level_input.tooltip_text = "填写预测等级, 范围 %d-%d" % [current_level, max_level]
    prediction_level_input.set_value_no_signal(float(clampi(roundi(prediction_level_input.value), current_level, max_level)))
    _update_growth_prediction(data)

func _on_prediction_level_changed(_value: float) -> void:
    if not _asset_data_by_key.has(_selected_asset_key):
        return
    var data := _asset_data_by_key[_selected_asset_key] as Dictionary
    if int(data.get("asset_type", -1)) != ASSET_TYPE_PET:
        return
    _update_growth_prediction(data)

func _update_growth_prediction(data: Dictionary) -> void:
    if not bool(data["has_growth_sample"]):
        predicted_durability_value.text = UNAVAILABLE_VALUE_TEXT
        predicted_attack_value.text = UNAVAILABLE_VALUE_TEXT
        predicted_defense_value.text = UNAVAILABLE_VALUE_TEXT
        predicted_agility_value.text = UNAVAILABLE_VALUE_TEXT
        return

    var target_level := roundi(prediction_level_input.value)
    var baseline_level := int(data["growth_baseline_level"])
    predicted_durability_value.text = str(GPetCalculator.predict_pet_attribute(
        int(data["growth_baseline_hp"]),
        float(data["durability_growth"]),
        baseline_level,
        target_level
    ))
    predicted_attack_value.text = str(GPetCalculator.predict_pet_attribute(
        int(data["growth_baseline_attack"]),
        float(data["attack_growth"]),
        baseline_level,
        target_level
    ))
    predicted_defense_value.text = str(GPetCalculator.predict_pet_attribute(
        int(data["growth_baseline_defense"]),
        float(data["defense_growth"]),
        baseline_level,
        target_level
    ))
    predicted_agility_value.text = str(GPetCalculator.predict_pet_attribute(
        int(data["growth_baseline_agility"]),
        float(data["agility_growth"]),
        baseline_level,
        target_level
    ))

func _format_growth(value: float) -> String:
    return "%.3f" % value

func _show_empty(message: String) -> void:
    _selected_asset_key = 0
    _selected_asset_key_by_tab[_current_collection_tab_index] = 0
    detail_empty.visible = true
    detail_content.visible = false
    empty_label.text = message
    exp_add_button.visible = false
    exp_add_button.disabled = true
    exp_add_button.tooltip_text = "没有可选择的宠物."
    loyalty_add_button.visible = false
    loyalty_add_button.disabled = true
    loyalty_add_button.tooltip_text = "没有可选择的宠物."
    _clear_preview()

func _reset_panel_data() -> void:
    _hide_character_item_detail()
    _clear_visible_pet_list()
    _character_record = null
    _character_effective_attribute = null
    _character_equipment_records.clear()
    for icon in _character_equipment_icons.values():
        icon.texture = null
    _cancel_character_equipment_drag()
    _pet_warehouse_record_map.clear()
    _selected_asset_key_by_tab[ASSET_PET_TAB_INDEX] = CHARACTER_SELECTION_KEY
    _selected_asset_key_by_tab[ASSET_PET_WAREHOUSE_TAB_INDEX] = 0
    _pet_exp_item_ids.clear()
    _pet_exp_item_count_by_id.clear()
    _character_exp_item_ids.clear()
    _character_exp_item_count_by_id.clear()
    _pet_loyalty_item_ids.clear()
    _pet_loyalty_item_count_by_id.clear()
    _character_attribute_add_enabled = false
    _character_attribute_add_pending = false
    _character_attribute_reset_enabled = false
    _character_attribute_reset_pending = false
    if _character_attribute_reset_dialog != null:
        _reset_character_attribute_reset_dialog()

func _clear_visible_pet_list() -> void:
    _pet_rename_dialog.hide()
    _reset_pet_rename_dialog()
    _status_menu.hide()
    _status_menu_pet_uuid = 0
    _exp_item_menu.hide()
    _exp_item_menu_asset_key = 0
    _loyalty_item_menu.hide()
    _loyalty_item_menu_pet_uuid = 0
    _asset_data_by_key.clear()
    _item_by_asset_key.clear()
    _selected_asset_key = 0
    for child in pet_list.get_children():
        pet_list.remove_child(child)
        child.queue_free()
    _clear_preview()

func _build_status_menu() -> void:
    _status_menu = PopupMenu.new()
    _status_menu.name = "PetCarryStatusMenu"
    _apply_popup_menu_theme(_status_menu)
    _status_menu.id_pressed.connect(_on_status_menu_id_pressed)
    add_child(_status_menu)

func _build_pet_rename_dialog() -> void:
    _pet_rename_dialog = ConfirmationDialog.new()
    _pet_rename_dialog.name = "PetRenameDialog"
    _pet_rename_dialog.title = "修改宠物昵称"
    _pet_rename_dialog.ok_button_text = "确定"
    _pet_rename_dialog.cancel_button_text = "取消"
    _pet_rename_dialog.min_size = Vector2i(320, 150)
    _pet_rename_dialog.get_label().hide()
    var rename_content := VBoxContainer.new()
    rename_content.name = "PetRenameContent"
    rename_content.add_theme_constant_override("separation", 8)
    var rename_hint := Label.new()
    rename_hint.name = "PetRenameHint"
    rename_hint.text = "昵称为空时恢复配置名称."
    rename_content.add_child(rename_hint)
    _pet_rename_edit = LineEdit.new()
    _pet_rename_edit.name = "PetRenameEdit"
    _pet_rename_edit.max_length = PET_NICK_MAX_LENGTH
    _pet_rename_edit.caret_blink = true
    rename_content.add_child(_pet_rename_edit)
    _pet_rename_dialog.add_child(rename_content)
    _pet_rename_dialog.register_text_enter(_pet_rename_edit)
    _pet_rename_dialog.confirmed.connect(_submit_pet_rename)
    _pet_rename_dialog.canceled.connect(_reset_pet_rename_dialog)
    _pet_rename_dialog.close_requested.connect(_reset_pet_rename_dialog)
    add_child(_pet_rename_dialog)

func _show_pet_rename_dialog(pet_uuid: int) -> void:
    if _current_collection_tab_index != ASSET_PET_TAB_INDEX or not _asset_data_by_key.has(pet_uuid):
        return
    var data := _asset_data_by_key[pet_uuid] as Dictionary
    if not bool(data.get("valid", false)) or not bool(data.get("rename_visible", false)):
        return
    _pet_rename_pet_uuid = pet_uuid
    _pet_rename_edit.text = str(data.get("custom_nick", ""))
    _pet_rename_edit.placeholder_text = str(data.get("config_name", ""))
    _pet_rename_dialog.popup_centered()
    _pet_rename_edit.call_deferred("grab_focus")
    _pet_rename_edit.call_deferred("select_all")

func _submit_pet_rename() -> void:
    var pet_uuid := _pet_rename_pet_uuid
    var nick := _pet_rename_edit.text.strip_edges()
    if pet_uuid <= 0 or nick.length() > PET_NICK_MAX_LENGTH:
        _reset_pet_rename_dialog()
        return
    pet_nick_set_requested.emit(pet_uuid, nick)
    _pet_rename_dialog.hide()
    _reset_pet_rename_dialog()

func _reset_pet_rename_dialog() -> void:
    _pet_rename_pet_uuid = 0
    if _pet_rename_edit != null:
        _pet_rename_edit.clear()

func _build_exp_item_menu() -> void:
    _exp_item_menu = PopupMenu.new()
    _exp_item_menu.name = "ExpItemMenu"
    _apply_popup_menu_theme(_exp_item_menu)
    _exp_item_menu.id_pressed.connect(_on_exp_item_menu_id_pressed)
    add_child(_exp_item_menu)

func _build_loyalty_item_menu() -> void:
    _loyalty_item_menu = PopupMenu.new()
    _loyalty_item_menu.name = "PetLoyaltyItemMenu"
    _apply_popup_menu_theme(_loyalty_item_menu)
    _loyalty_item_menu.id_pressed.connect(_on_loyalty_item_menu_id_pressed)
    add_child(_loyalty_item_menu)

func _build_skill_description_dialog() -> void:
    _skill_description_dialog = AcceptDialog.new()
    _skill_description_dialog.name = "PetSkillDescriptionDialog"
    _skill_description_dialog.ok_button_text = "确定"
    _skill_description_dialog.min_size = Vector2i(300, 130)
    add_child(_skill_description_dialog)

func _build_skill_management_controls() -> void:
    _skill_menu = PopupMenu.new()
    _skill_menu.name = "PetSkillMenu"
    _apply_popup_menu_theme(_skill_menu)
    _skill_menu.id_pressed.connect(_on_skill_menu_id_pressed)
    add_child(_skill_menu)

    _skill_confirm_dialog = ConfirmationDialog.new()
    _skill_confirm_dialog.name = "PetSkillConfirmDialog"
    _skill_confirm_dialog.ok_button_text = "确定"
    _skill_confirm_dialog.cancel_button_text = "取消"
    _skill_confirm_dialog.min_size = Vector2i(360, 150)
    _skill_confirm_dialog.confirmed.connect(_on_skill_confirmed)
    add_child(_skill_confirm_dialog)

func _build_mail_delete_dialog() -> void:
    _mail_delete_dialog = ConfirmationDialog.new()
    _mail_delete_dialog.name = "MailDeleteDialog"
    _mail_delete_dialog.title = "删除邮件"
    _mail_delete_dialog.ok_button_text = "删除"
    _mail_delete_dialog.cancel_button_text = "取消"
    _mail_delete_dialog.min_size = Vector2i(300, 130)
    _mail_delete_dialog.confirmed.connect(_on_mail_delete_confirmed)
    add_child(_mail_delete_dialog)

func _apply_popup_menu_theme(menu: PopupMenu) -> void:
    menu.add_theme_font_size_override("font_size", 12)
    menu.add_theme_color_override("font_color", TEXT_COLOR)
    menu.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
    menu.add_theme_color_override("font_hover_color", TEXT_COLOR)
    menu.add_theme_stylebox_override("panel", _style_box(BACKGROUND_COLOR, BORDER_COLOR, 1, 3))

func _show_status_menu(pet_uuid: int) -> void:
    if _current_collection_tab_index != ASSET_PET_TAB_INDEX or not _asset_data_by_key.has(pet_uuid):
        return

    var data := _asset_data_by_key[pet_uuid] as Dictionary
    if int(data.get("asset_type", -1)) != ASSET_TYPE_PET:
        return
    _status_menu_pet_uuid = pet_uuid
    _status_menu.clear()
    var current_status := int(data["carry_status"])
    for carry_status in [
        GPB.PetCarryStatus.PetCarryStatus_Battle,
        GPB.PetCarryStatus.PetCarryStatus_Mount,
        GPB.PetCarryStatus.PetCarryStatus_Wait,
        GPB.PetCarryStatus.PetCarryStatus_Rest,
    ]:
        _status_menu.add_item(_carry_status_label(carry_status), carry_status)
        var item_index := _status_menu.get_item_count() - 1
        _status_menu.set_item_checked(item_index, carry_status == current_status)
        _status_menu.set_item_disabled(
            item_index,
            carry_status == current_status or carry_status == GPB.PetCarryStatus.PetCarryStatus_Mount
        )
        if carry_status == GPB.PetCarryStatus.PetCarryStatus_Mount:
            _status_menu.set_item_tooltip(item_index, "骑乘权限和运行态暂未接入.")
    _status_menu.add_item("入库", PET_WAREHOUSE_DEPOSIT_MENU_ID)

    var item := _item_by_asset_key[pet_uuid] as PetStatusListItem
    var anchor_rect := _control_screen_rect(item.status_button)
    var popup_position := Vector2i(roundi(anchor_rect.position.x), roundi(anchor_rect.end.y + 2.0))
    _status_menu.popup(Rect2i(popup_position, Vector2i(92, 0)))

func _on_status_menu_id_pressed(carry_status: int) -> void:
    if _current_collection_tab_index != ASSET_PET_TAB_INDEX or not _asset_data_by_key.has(_status_menu_pet_uuid):
        return
    if carry_status == PET_WAREHOUSE_DEPOSIT_MENU_ID:
        warehouse_deposit_requested.emit(_status_menu_pet_uuid)
        return
    if carry_status not in [
        GPB.PetCarryStatus.PetCarryStatus_Rest,
        GPB.PetCarryStatus.PetCarryStatus_Battle,
        GPB.PetCarryStatus.PetCarryStatus_Wait,
    ]:
        return

    var data := _asset_data_by_key[_status_menu_pet_uuid] as Dictionary
    if int(data["carry_status"]) == carry_status:
        return
    var pet_uuid := _status_menu_pet_uuid
    carry_status_selected.emit(pet_uuid, carry_status)

func _request_warehouse_withdraw(pet_uuid: int) -> void:
    if _current_collection_tab_index != ASSET_PET_WAREHOUSE_TAB_INDEX or not _asset_data_by_key.has(pet_uuid):
        return
    warehouse_withdraw_requested.emit(pet_uuid)

func _load_pet_exp_items(item_count_map: Dictionary) -> void:
    for raw_item_id in item_count_map.keys():
        var item_id := int(raw_item_id)
        var item_count := int(item_count_map[raw_item_id])
        if item_count <= 0:
            continue
        var entry = GCfgMgr.item_config.get_by_id(item_id)
        if entry == null:
            push_error("角色档案引用不存在的道具配置: item:%d" % item_id)
            continue
        if not entry.is_pet_exp_item():
            continue
        _pet_exp_item_ids.append(item_id)
        _pet_exp_item_count_by_id[item_id] = item_count
    _pet_exp_item_ids.sort_custom(_is_exp_item_before)

func _is_exp_item_before(left_item_id: int, right_item_id: int) -> bool:
    var left_entry = GCfgMgr.item_config.get_by_id(left_item_id)
    var right_entry = GCfgMgr.item_config.get_by_id(right_item_id)
    if int(left_entry.use_exp) == int(right_entry.use_exp):
        return left_item_id < right_item_id
    return int(left_entry.use_exp) < int(right_entry.use_exp)

func _load_character_exp_items(item_count_map: Dictionary) -> void:
    for raw_item_id in item_count_map.keys():
        var item_id := int(raw_item_id)
        var item_count := int(item_count_map[raw_item_id])
        if item_count <= 0:
            continue
        var entry = GCfgMgr.item_config.get_by_id(item_id)
        if entry != null and entry.is_character_exp_item():
            _character_exp_item_ids.append(item_id)
            _character_exp_item_count_by_id[item_id] = item_count
    _character_exp_item_ids.sort_custom(_is_exp_item_before)

func _load_pet_loyalty_items(item_count_map: Dictionary) -> void:
    for raw_item_id in item_count_map.keys():
        var item_id := int(raw_item_id)
        var item_count := int(item_count_map[raw_item_id])
        if item_count <= 0:
            continue
        var entry = GCfgMgr.item_config.get_by_id(item_id)
        if entry != null and entry.is_pet_loyalty_item():
            _pet_loyalty_item_ids.append(item_id)
            _pet_loyalty_item_count_by_id[item_id] = item_count
    _pet_loyalty_item_ids.sort_custom(_is_pet_loyalty_item_before)

func _is_pet_loyalty_item_before(left_item_id: int, right_item_id: int) -> bool:
    var left_entry = GCfgMgr.item_config.get_by_id(left_item_id)
    var right_entry = GCfgMgr.item_config.get_by_id(right_item_id)
    if int(left_entry.use_loyalty) == int(right_entry.use_loyalty):
        return left_item_id < right_item_id
    return int(left_entry.use_loyalty) < int(right_entry.use_loyalty)

func _update_loyalty_add_button(data: Dictionary) -> void:
    loyalty_add_button.visible = (
        _current_collection_tab_index == ASSET_PET_TAB_INDEX
        and int(data.get("asset_type", -1)) == ASSET_TYPE_PET
    )
    if not loyalty_add_button.visible:
        _loyalty_item_menu.hide()
        _loyalty_item_menu_pet_uuid = 0
        return
    if int(data["loyalty"]) >= PET_MAX_LOYALTY:
        loyalty_add_button.disabled = true
        loyalty_add_button.tooltip_text = "宠物忠诚度已满, 不能使用宠物罐头."
        return
    if _pet_loyalty_item_ids.is_empty():
        loyalty_add_button.disabled = true
        loyalty_add_button.tooltip_text = "没有可用的宠物罐头."
        return
    loyalty_add_button.disabled = false
    loyalty_add_button.tooltip_text = "选择一个宠物罐头增加当前宠物忠诚度."

func _on_loyalty_add_button_pressed() -> void:
    if (
        _current_collection_tab_index != ASSET_PET_TAB_INDEX
        or loyalty_add_button.disabled
        or not _asset_data_by_key.has(_selected_asset_key)
    ):
        return
    var data := _asset_data_by_key[_selected_asset_key] as Dictionary
    if int(data.get("asset_type", -1)) != ASSET_TYPE_PET or int(data["loyalty"]) >= PET_MAX_LOYALTY:
        return

    _loyalty_item_menu_pet_uuid = int(data["uuid"])
    _loyalty_item_menu.clear()
    for item_id in _pet_loyalty_item_ids:
        var entry = GCfgMgr.item_config.get_by_id(item_id)
        var item_count := int(_pet_loyalty_item_count_by_id.get(item_id, 0))
        if entry == null or item_count <= 0:
            continue
        _loyalty_item_menu.add_item(
            "%s x%d (+%d 忠诚)" % [entry.name, item_count, int(entry.use_loyalty)],
            item_id
        )

    if _loyalty_item_menu.get_item_count() == 0:
        loyalty_add_button.disabled = true
        loyalty_add_button.tooltip_text = "没有可用的宠物罐头."
        return
    var anchor_rect := _control_screen_rect(loyalty_add_button)
    var popup_position := Vector2i(roundi(anchor_rect.position.x), roundi(anchor_rect.end.y + 2.0))
    _loyalty_item_menu.popup(Rect2i(popup_position, Vector2i(260, 0)))

func _on_loyalty_item_menu_id_pressed(item_id: int) -> void:
    if _current_collection_tab_index != ASSET_PET_TAB_INDEX or not _asset_data_by_key.has(_loyalty_item_menu_pet_uuid):
        return
    var data := _asset_data_by_key[_loyalty_item_menu_pet_uuid] as Dictionary
    if int(data.get("asset_type", -1)) != ASSET_TYPE_PET or int(data["loyalty"]) >= PET_MAX_LOYALTY:
        return
    if int(_pet_loyalty_item_count_by_id.get(item_id, 0)) <= 0:
        return
    var entry = GCfgMgr.item_config.get_by_id(item_id)
    if entry == null or not entry.is_pet_loyalty_item():
        return
    pet_loyalty_item_selected.emit(_loyalty_item_menu_pet_uuid, item_id)

func _update_exp_add_button(data: Dictionary) -> void:
    var asset_type := int(data.get("asset_type", -1))
    exp_add_button.visible = _current_collection_tab_index == ASSET_PET_TAB_INDEX and asset_type in [ASSET_TYPE_CHARACTER, ASSET_TYPE_PET]
    if not exp_add_button.visible:
        _exp_item_menu.hide()
        _exp_item_menu_asset_key = 0
        return
    if bool(data["is_max_level"]):
        exp_add_button.disabled = true
        exp_add_button.tooltip_text = "角色已满级, 不能使用经验道具." if asset_type == ASSET_TYPE_CHARACTER else "宠物已满级, 不能使用经验道具."
        return
    var has_exp_item := not _character_exp_item_ids.is_empty() if asset_type == ASSET_TYPE_CHARACTER else not _pet_exp_item_ids.is_empty()
    if not has_exp_item:
        exp_add_button.disabled = true
        exp_add_button.tooltip_text = "没有可用的角色经验道具." if asset_type == ASSET_TYPE_CHARACTER else "没有可用的宠物经验道具."
        return
    exp_add_button.disabled = false
    exp_add_button.tooltip_text = "选择一个道具为当前角色增加 EXP." if asset_type == ASSET_TYPE_CHARACTER else "选择一个道具为当前宠物增加 EXP."

func _on_exp_add_button_pressed() -> void:
    if (
        _current_collection_tab_index != ASSET_PET_TAB_INDEX
        or exp_add_button.disabled
        or not _asset_data_by_key.has(_selected_asset_key)
    ):
        return
    var data := _asset_data_by_key[_selected_asset_key] as Dictionary
    var asset_type := int(data.get("asset_type", -1))
    if asset_type not in [ASSET_TYPE_CHARACTER, ASSET_TYPE_PET] or bool(data["is_max_level"]):
        return

    _exp_item_menu_asset_key = _selected_asset_key
    _exp_item_menu.clear()
    var item_ids: Array[int] = _character_exp_item_ids if asset_type == ASSET_TYPE_CHARACTER else _pet_exp_item_ids
    var item_count_by_id := _character_exp_item_count_by_id if asset_type == ASSET_TYPE_CHARACTER else _pet_exp_item_count_by_id
    for item_id in item_ids:
        var entry = GCfgMgr.item_config.get_by_id(item_id)
        var item_count := int(item_count_by_id.get(item_id, 0))
        if entry == null or item_count <= 0:
            continue
        _exp_item_menu.add_item(
            "%s x%d (+%d EXP)" % [entry.name, item_count, int(entry.use_exp)],
            item_id
        )

    if _exp_item_menu.get_item_count() == 0:
        exp_add_button.disabled = true
        exp_add_button.tooltip_text = "没有可用的角色经验道具." if asset_type == ASSET_TYPE_CHARACTER else "没有可用的宠物经验道具."
        return
    var anchor_rect := _control_screen_rect(exp_add_button)
    var popup_position := Vector2i(roundi(anchor_rect.position.x), roundi(anchor_rect.end.y + 2.0))
    _exp_item_menu.popup(Rect2i(popup_position, Vector2i(280, 0)))

func _on_exp_item_menu_id_pressed(item_id: int) -> void:
    if _current_collection_tab_index != ASSET_PET_TAB_INDEX or not _asset_data_by_key.has(_exp_item_menu_asset_key):
        return
    var data := _asset_data_by_key[_exp_item_menu_asset_key] as Dictionary
    var asset_type := int(data.get("asset_type", -1))
    var entry = GCfgMgr.item_config.get_by_id(item_id)
    if asset_type == ASSET_TYPE_CHARACTER:
        if int(_character_exp_item_count_by_id.get(item_id, 0)) <= 0 or entry == null or not entry.is_character_exp_item():
            return
        character_exp_item_selected.emit(item_id)
        return
    if asset_type == ASSET_TYPE_PET:
        if int(_pet_exp_item_count_by_id.get(item_id, 0)) <= 0 or entry == null or not entry.is_pet_exp_item():
            return
        pet_exp_item_selected.emit(int(data["uuid"]), item_id)

func _show_skills(skills: Array[Dictionary]) -> void:
    for child in skill_list.get_children():
        skill_list.remove_child(child)
        child.queue_free()

    for slot_index in range(PET_SKILL_SLOT_COUNT):
        var skill_data: Dictionary = skills[slot_index] if slot_index < skills.size() else {}
        var skill_id := int(skill_data.get("id", 0))
        var button := Button.new()
        button.name = "PetSkillSlot%dButton" % (slot_index + 1)
        button.custom_minimum_size = Vector2(0.0, 22.0)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.focus_mode = Control.FOCUS_NONE
        button.add_theme_font_size_override("font_size", 11)
        button.add_theme_color_override("font_color", TEXT_COLOR)
        button.add_theme_color_override("font_hover_color", TEXT_COLOR)
        button.add_theme_color_override("font_pressed_color", TEXT_COLOR)
        button.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 2, 3.0))
        button.add_theme_stylebox_override("hover", _style_box(HOVER_COLOR, GOLD_COLOR, 1, 2, 3.0))
        button.add_theme_stylebox_override("pressed", _style_box(SELECTED_COLOR, GOLD_COLOR, 1, 2, 3.0))
        button.add_theme_stylebox_override("focus", _style_box(Color.TRANSPARENT, GOLD_COLOR, 1, 2, 3.0))
        if skill_id == 0:
            button.text = "✚"
            button.tooltip_text = "点击学习宠物技能."
        else:
            var skill_name := str(skill_data.get("name", ""))
            var skill_description := str(skill_data.get("description", ""))
            button.text = skill_name
            button.tooltip_text = "%s\n点击查看、替换或遗忘." % skill_description
        button.pressed.connect(_show_skill_menu.bind(slot_index, button))
        skill_list.add_child(button)

func _show_skill_menu(slot_index: int, anchor_button: Button) -> void:
    if (
        _synthesis_active
        or _current_collection_tab_index != ASSET_PET_TAB_INDEX
        or slot_index < 0
        or slot_index >= PET_SKILL_SLOT_COUNT
        or not _asset_data_by_key.has(_selected_asset_key)
    ):
        return
    var data := _asset_data_by_key[_selected_asset_key] as Dictionary
    var skills := data.get("skills", []) as Array
    if int(data.get("asset_type", -1)) != ASSET_TYPE_PET or slot_index >= skills.size():
        return

    var current_skill := skills[slot_index] as Dictionary
    _skill_menu_pet_uuid = int(data["uuid"])
    _skill_menu_slot_index = slot_index
    _skill_menu_current_skill_id = int(current_skill.get("id", 0))
    _skill_menu.clear()
    if _skill_menu_current_skill_id != 0:
        var current_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(_skill_menu_current_skill_id)
        if current_entry != null and current_entry.processing and _skill_menu_current_skill_id == PET_PROCESSING_SKILL_ID:
            _skill_menu.add_item("使用加工", PET_SKILL_MENU_PROCESSING_ID)
        _skill_menu.add_item("技能说明", PET_SKILL_MENU_DESCRIPTION_ID)
        _skill_menu.add_item("遗忘技能", PET_SKILL_MENU_FORGET_ID)
        _skill_menu.add_separator()

    for store_entry in GCfgMgr.store_config.get_entries_by_type(ConfigStore.STORE_TYPE_PET_SKILL):
        var skill_id: int = store_entry.id
        var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
        if entry == null or not entry.usable_by_pet or not store_entry.is_purchasable() or skill_id == _skill_menu_current_skill_id:
            continue
        var action := "学习" if _skill_menu_current_skill_id == 0 else "替换为"
        _skill_menu.add_item("%s %s (%s)" % [action, entry.name, GCfgMgr.store_config.format_costs(store_entry)], skill_id)

    if _skill_menu.get_item_count() == 0:
        return
    var anchor_rect := _control_screen_rect(anchor_button)
    var popup_position := Vector2i(roundi(anchor_rect.position.x), roundi(anchor_rect.end.y + 2.0))
    _skill_menu.popup(Rect2i(popup_position, Vector2i(260, 0)))

func _on_skill_menu_id_pressed(item_id: int) -> void:
    if not _is_current_skill_menu_target_valid():
        return
    if item_id == PET_SKILL_MENU_DESCRIPTION_ID:
        var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(_skill_menu_current_skill_id)
        if entry != null:
            _show_skill_description(entry.name, entry.description)
        return
    if item_id == PET_SKILL_MENU_PROCESSING_ID:
        var processing_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(_skill_menu_current_skill_id)
        if processing_entry != null and processing_entry.processing and _skill_menu_current_skill_id == PET_PROCESSING_SKILL_ID:
            _enter_synthesis_mode()
        return
    if item_id == PET_SKILL_MENU_FORGET_ID:
        if _skill_menu_current_skill_id != 0:
            _show_skill_confirm_dialog(0)
        return
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(item_id)
    var store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(item_id)
    if entry == null or not entry.usable_by_pet or store_entry == null or store_entry.type != ConfigStore.STORE_TYPE_PET_SKILL or not store_entry.is_purchasable() or item_id == _skill_menu_current_skill_id:
        return
    _show_skill_confirm_dialog(item_id)

func _is_current_skill_menu_target_valid() -> bool:
    if (
        _current_collection_tab_index != ASSET_PET_TAB_INDEX
        or _selected_asset_key != _skill_menu_pet_uuid
        or not _asset_data_by_key.has(_skill_menu_pet_uuid)
        or _skill_menu_slot_index < 0
        or _skill_menu_slot_index >= PET_SKILL_SLOT_COUNT
    ):
        return false
    var data := _asset_data_by_key[_skill_menu_pet_uuid] as Dictionary
    var skills := data.get("skills", []) as Array
    return (
        int(data.get("asset_type", -1)) == ASSET_TYPE_PET
        and _skill_menu_slot_index < skills.size()
        and int((skills[_skill_menu_slot_index] as Dictionary).get("id", 0)) == _skill_menu_current_skill_id
    )

func _show_skill_confirm_dialog(skill_id: int) -> void:
    var current_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(_skill_menu_current_skill_id)
    var next_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    var next_store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(skill_id)
    if skill_id == 0:
        if current_entry == null:
            return
        _skill_confirm_dialog.title = "遗忘宠物技能"
        _skill_confirm_dialog.dialog_text = "确定遗忘“%s”吗? 遗忘免费, 已支付的石币不会返还." % current_entry.name
    elif next_entry == null or not next_entry.usable_by_pet or next_store_entry == null or next_store_entry.type != ConfigStore.STORE_TYPE_PET_SKILL or not next_store_entry.is_purchasable():
        return
    elif current_entry == null:
        _skill_confirm_dialog.title = "学习宠物技能"
        _skill_confirm_dialog.dialog_text = "确定学习“%s”吗? 将消耗 %s." % [next_entry.name, GCfgMgr.store_config.format_costs(next_store_entry)]
    else:
        _skill_confirm_dialog.title = "替换宠物技能"
        _skill_confirm_dialog.dialog_text = "确定将“%s”替换为“%s”吗? 将消耗 %s, 原技能费用不会返还." % [current_entry.name, next_entry.name, GCfgMgr.store_config.format_costs(next_store_entry)]

    _skill_confirm_pet_uuid = _skill_menu_pet_uuid
    _skill_confirm_slot_index = _skill_menu_slot_index
    _skill_confirm_skill_id = skill_id
    _skill_confirm_dialog.popup_centered()

func _on_skill_confirmed() -> void:
    if (
        _skill_confirm_pet_uuid <= 0
        or _skill_confirm_slot_index < 0
        or _skill_confirm_slot_index >= PET_SKILL_SLOT_COUNT
    ):
        return
    var pet_uuid := _skill_confirm_pet_uuid
    var slot_index := _skill_confirm_slot_index
    var skill_id := _skill_confirm_skill_id
    _skill_confirm_pet_uuid = 0
    _skill_confirm_slot_index = -1
    _skill_confirm_skill_id = 0
    pet_skill_set_requested.emit(pet_uuid, slot_index, skill_id)

func _show_skill_description(skill_name: String, skill_description: String) -> void:
    if skill_name.is_empty() or skill_description.is_empty():
        return
    _skill_description_dialog.title = skill_name
    _skill_description_dialog.dialog_text = skill_description
    _skill_description_dialog.popup_centered()

func _show_preview(data: Dictionary) -> void:
    if int(data.get("asset_type", -1)) == ASSET_TYPE_CHARACTER:
        _show_character_preview(data)
        return
    _show_pet_preview(data)

func _show_pet_preview(data: Dictionary) -> void:
    _clear_preview()
    var entry = data["entry"]
    _preview_asset_id = int(data["pet_id"])
    _preview_direction = GPB.AssetDirection.AssetDirection_DownLeft
    var play_info = entry.get_play_info(_preview_direction, GPB.PetAction.PetAction_Stand)
    var preview_bounds := _calculate_preview_bounds(entry, play_info.ids)
    if preview_bounds.size.x <= 0.0 or preview_bounds.size.y <= 0.0:
        push_error("宠物站立动画没有可用显示范围: pet:%d" % _preview_asset_id)
        return

    var pet_player := PetFramePlayerScript.new() as PetFramePlayer
    _preview_player = pet_player
    preview_area.add_child(pet_player)
    pet_player.play_pet(
        _preview_asset_id,
        _preview_direction,
        GPB.PetAction.PetAction_Stand,
        Vector2.ZERO
    )
    call_deferred("_layout_preview")

func _show_character_preview(data: Dictionary) -> void:
    _clear_preview()
    var entry: ConfigCharacter.Entry = data["entry"] as ConfigCharacter.Entry
    _preview_asset_id = int(data["character_id"])
    _preview_direction = GPB.AssetDirection.AssetDirection_Down
    var preview_weapon := Constants.character_animation_weapon_type(int(data.get("weapon_type", GPB.CharacterWeaponType.CharacterWeaponType_Unarmed)))
    _preview_character_weapon_type = preview_weapon
    var play_info := entry.get_play_info(_preview_direction, preview_weapon, GPB.CharacterAction.CharacterAction_Stand)
    var preview_bounds := _calculate_preview_bounds(entry, play_info.ids)
    if preview_bounds.size.x <= 0.0 or preview_bounds.size.y <= 0.0:
        push_error("角色站立动画没有可用显示范围: character:%d" % _preview_asset_id)
        return

    var character_player := CharacterFramePlayerScript.new() as CharacterFramePlayer
    _preview_player = character_player
    preview_area.add_child(character_player)
    character_player.play_character(
        _preview_asset_id,
        preview_weapon,
        _preview_direction,
        GPB.CharacterAction.CharacterAction_Stand,
        Vector2.ZERO
    )
    call_deferred("_layout_preview")

# 普通详情只在左键按下且命中当前实际绘制帧时旋转, 展示框空白和名称框不会改变方向.
func _on_preview_area_gui_input(event: InputEvent) -> void:
    var mouse_button := event as InputEventMouseButton
    if mouse_button == null or mouse_button.button_index != MOUSE_BUTTON_LEFT or not mouse_button.pressed:
        return
    if _preview_player == null or not is_instance_valid(_preview_player):
        return
    var frame_rect := _preview_player.get_current_frame_rect()
    frame_rect.position += _preview_player.position
    if not frame_rect.has_point(mouse_button.position):
        return
    _preview_direction = _next_clockwise_direction(_preview_direction)
    if _preview_player is CharacterFramePlayer:
        (_preview_player as CharacterFramePlayer).play_character(
            _preview_asset_id,
            _preview_character_weapon_type,
            _preview_direction,
            GPB.CharacterAction.CharacterAction_Stand,
            Vector2.ZERO
        )
    else:
        (_preview_player as PetFramePlayer).play_pet(
            _preview_asset_id,
            _preview_direction,
            GPB.PetAction.PetAction_Stand,
            Vector2.ZERO
        )
    _layout_preview()
    preview_area.accept_event()

func _calculate_preview_bounds(entry, frame_ids: Array[int]) -> Rect2:
    var has_frame := false
    var bounds_min := Vector2.ZERO
    var bounds_max := Vector2.ZERO
    for frame_id in frame_ids:
        var frame := entry.frame_by_id.get(int(frame_id), null) as TexturePackerFrame
        if frame == null:
            continue
        var frame_min := -frame.anchor_position
        var frame_max := frame_min + frame.region.size
        if not has_frame:
            bounds_min = frame_min
            bounds_max = frame_max
            has_frame = true
        else:
            bounds_min = bounds_min.min(frame_min)
            bounds_max = bounds_max.max(frame_max)
    if not has_frame:
        return Rect2()
    return Rect2(bounds_min, bounds_max - bounds_min)

func _layout_preview() -> void:
    _layout_pet_preview_identity_panel()
    _layout_grade_badge()
    if _preview_player == null or not is_instance_valid(_preview_player):
        return
    _preview_player.scale = Vector2.ONE
    if preview_area.size.x <= 0.0 or preview_area.size.y <= 0.0:
        return

    # 详情预览始终使用资源真实比例, 即使动画超出预览区域也不缩放或裁切.
    _preview_player.position = _preview_anchor(preview_area.size)

func _layout_pet_preview_identity_panel() -> void:
    _layout_preview_identity_panel(pet_preview_identity_panel, preview_area)

func _layout_preview_identity_panel(identity_panel: PanelContainer, identity_area: Control) -> void:
    if not identity_panel.visible or identity_area.size.x <= 0.0 or identity_area.size.y <= 0.0:
        return
    identity_panel.size = identity_panel.get_combined_minimum_size()
    identity_panel.position = identity_area.size - identity_panel.size - Vector2(4.0, 4.0)

func _layout_grade_badge() -> void:
    if not grade_badge.visible or preview_area.size.x <= 0.0 or preview_area.size.y <= 0.0:
        return
    grade_badge.size = grade_badge.get_combined_minimum_size()
    grade_badge.position = Vector2(preview_area.size.x - grade_badge.size.x - 4.0, 4.0)

func _clear_preview() -> void:
    if _preview_player != null and is_instance_valid(_preview_player):
        if _preview_player.get_parent() != null:
            _preview_player.get_parent().remove_child(_preview_player)
        _preview_player.queue_free()
    _preview_player = null
    _preview_asset_id = 0
    _preview_direction = GPB.AssetDirection.AssetDirection_Unspecified

func _carry_status_label(status: int) -> String:
    match status:
        GPB.PetCarryStatus.PetCarryStatus_Rest:
            return "休息"
        GPB.PetCarryStatus.PetCarryStatus_Battle:
            return "战斗"
        GPB.PetCarryStatus.PetCarryStatus_Wait:
            return "等待"
        GPB.PetCarryStatus.PetCarryStatus_Mount:
            return "骑乘"
        _:
            return "未知"

func _grade_label(grade: int) -> String:
    match grade:
        GPB.PetGrade.PetGrade_Common:
            return "品阶·普通"
        GPB.PetGrade.PetGrade_Rare:
            return "品阶·稀有"
        GPB.PetGrade.PetGrade_Epic:
            return "品阶·史诗"
        GPB.PetGrade.PetGrade_Legendary:
            return "品阶·传说"
        GPB.PetGrade.PetGrade_Mythic:
            return "品阶·神话"
        _:
            return "品阶·未知"

func _grade_color(grade: int) -> Color:
    match grade:
        GPB.PetGrade.PetGrade_Rare:
            return Color("#45A7FF")
        GPB.PetGrade.PetGrade_Epic:
            return Color("#AD6CFF")
        GPB.PetGrade.PetGrade_Legendary:
            return Color("#F2A23A")
        GPB.PetGrade.PetGrade_Mythic:
            return ERROR_COLOR
        _:
            return Color("#C7CCD1")

func _character_rebirth_name_color(rebirth_count: int) -> Color:
    match rebirth_count:
        GPB.CharacterRebirthNameColor.CharacterRebirthNameColor_Yellow:
            return Color("#FFD84A")
        GPB.CharacterRebirthNameColor.CharacterRebirthNameColor_Green:
            return Color("#63B84A")
        GPB.CharacterRebirthNameColor.CharacterRebirthNameColor_Blue:
            return Color("#45A7FF")
        GPB.CharacterRebirthNameColor.CharacterRebirthNameColor_Red:
            return Color("#FF4A4A")
        GPB.CharacterRebirthNameColor.CharacterRebirthNameColor_Purple:
            return Color("#AD6CFF")
        _:
            return Color.WHITE

func _rarity_color(rarity: int) -> Color:
    match rarity:
        GPB.PetRarity.PetRarity_Unspecified:
            return Color("#9AA0A6")
        GPB.PetRarity.PetRarity_Common:
            return Color("#F2F2F2")
        GPB.PetRarity.PetRarity_Rare:
            return Color("#45A7FF")
        GPB.PetRarity.PetRarity_Epic:
            return Color("#B56CFF")
        GPB.PetRarity.PetRarity_Legendary:
            return Color("#FF9F43")
        GPB.PetRarity.PetRarity_Mythic:
            return Color("#FF4A6E")
        _:
            return Color("#9AA0A6")

func _apply_theme() -> void:
    asset_tabs.add_theme_constant_override("side_margin", 0)
    asset_tabs.add_theme_font_size_override("font_size", ASSET_TAB_FONT_SIZE)
    asset_tabs.add_theme_color_override("font_selected_color", TEXT_COLOR)
    asset_tabs.add_theme_color_override("font_unselected_color", TEXT_COLOR)
    asset_tabs.add_theme_color_override("font_hovered_color", TEXT_COLOR)
    asset_tabs.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
    asset_tabs.add_theme_stylebox_override("tab_selected", _tab_style_box(SELECTED_COLOR, GOLD_COLOR, 2))
    asset_tabs.add_theme_stylebox_override("tab_unselected", _tab_style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1))
    asset_tabs.add_theme_stylebox_override("tab_hovered", _tab_style_box(HOVER_COLOR, GOLD_COLOR, 1))
    asset_tabs.add_theme_stylebox_override("tab_disabled", _tab_style_box(DISABLED_COLOR, BORDER_COLOR, 1))
    asset_tabs.add_theme_stylebox_override("tab_focus", _tab_style_box(Color.TRANSPARENT, GOLD_COLOR, 1))
    asset_tabs.add_theme_stylebox_override("panel", _style_box(Color.TRANSPARENT, Color.TRANSPARENT, 0))
    left_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    detail_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    preview_panel.add_theme_stylebox_override("panel", _style_box(BACKGROUND_COLOR, BORDER_COLOR, 1, 4))
    training_map_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    current_map_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    current_map_title.add_theme_font_size_override("font_size", 14)
    current_map_title.add_theme_color_override("font_color", TEXT_COLOR)
    current_map_empty_label.add_theme_font_size_override("font_size", 13)
    combat_log_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    combat_log_text.add_theme_font_size_override("normal_font_size", 13)
    combat_log_text.add_theme_color_override("default_color", TEXT_COLOR)
    combat_log_text.add_theme_color_override("font_selected_color", TEXT_COLOR)
    combat_log_text.add_theme_color_override("selection_color", SELECTED_COLOR)
    chat_history_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    chat_history.add_theme_font_size_override("normal_font_size", 13)
    chat_history.add_theme_color_override("default_color", TEXT_COLOR)
    chat_history.add_theme_color_override("font_selected_color", TEXT_COLOR)
    chat_history.add_theme_color_override("selection_color", SELECTED_COLOR)
    chat_input.add_theme_font_size_override("font_size", 13)
    chat_input.add_theme_color_override("font_color", TEXT_COLOR)
    chat_input.add_theme_color_override("font_placeholder_color", SECONDARY_TEXT_COLOR)
    chat_input.add_theme_color_override("caret_color", GOLD_COLOR)
    chat_input.add_theme_color_override("selection_color", SELECTED_COLOR)
    chat_input.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3, 8.0))
    chat_input.add_theme_stylebox_override("focus", _style_box(ALTERNATE_PANEL_COLOR, GOLD_COLOR, 1, 3, 8.0))
    chat_send_button.add_theme_font_size_override("font_size", 13)
    chat_send_button.add_theme_color_override("font_color", TEXT_COLOR)
    chat_send_button.add_theme_color_override("font_hover_color", TEXT_COLOR)
    chat_send_button.add_theme_color_override("font_pressed_color", TEXT_COLOR)
    chat_send_button.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
    chat_send_button.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3))
    chat_send_button.add_theme_stylebox_override("hover", _style_box(HOVER_COLOR, GOLD_COLOR, 1, 3))
    chat_send_button.add_theme_stylebox_override("pressed", _style_box(SELECTED_COLOR, GOLD_COLOR, 1, 3))
    chat_send_button.add_theme_stylebox_override("disabled", _style_box(DISABLED_COLOR, BORDER_COLOR, 1, 3))
    chat_send_button.add_theme_stylebox_override("focus", _style_box(Color.TRANSPARENT, GOLD_COLOR, 1, 3))
    gm_help_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    for command_edit in gm_template_edits:
        command_edit.add_theme_font_size_override("font_size", 12)
        command_edit.add_theme_color_override("font_color", TEXT_COLOR)
        command_edit.add_theme_color_override("font_uneditable_color", TEXT_COLOR)
        command_edit.add_theme_color_override("selection_color", SELECTED_COLOR)
        command_edit.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3, 6.0))
        command_edit.add_theme_stylebox_override("read_only", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3, 6.0))
    for fill_button in gm_template_fill_buttons:
        _apply_gm_action_button_theme(fill_button)
    mail_list_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    mail_detail_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    mail_detail_empty_label.add_theme_font_size_override("font_size", 13)
    mail_detail_empty_label.add_theme_color_override("font_color", SECONDARY_TEXT_COLOR)
    mail_detail_title.add_theme_color_override("font_color", TEXT_COLOR)
    mail_detail_create_time.add_theme_color_override("font_color", SECONDARY_TEXT_COLOR)
    mail_detail_expire_time.add_theme_color_override("font_color", SECONDARY_TEXT_COLOR)
    mail_detail_body.add_theme_color_override("default_color", TEXT_COLOR)
    mail_detail_body.add_theme_color_override("font_selected_color", TEXT_COLOR)
    mail_detail_body.add_theme_color_override("selection_color", SELECTED_COLOR)
    _apply_gm_action_button_theme(mail_delete_button)
    for pager_button in [collection_page_previous_button, collection_page_next_button, mail_page_previous_button, mail_page_next_button]:
        _apply_gm_action_button_theme(pager_button)
    for pager_label in [collection_page_label, mail_page_label]:
        pager_label.add_theme_font_size_override("font_size", 12)
        pager_label.add_theme_color_override("font_color", SECONDARY_TEXT_COLOR)
    item_gm_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    for selector in [item_selector, catalog_grade_selector, catalog_pet_action_selector]:
        _apply_gm_selector_theme(selector)
    for button in [item_add_button, catalog_pet_add_button]:
        _apply_gm_action_button_theme(button)
    var item_quantity_line_edit := item_quantity_input.get_line_edit()
    item_quantity_line_edit.add_theme_font_size_override("font_size", 13)
    item_quantity_line_edit.add_theme_color_override("font_color", TEXT_COLOR)
    item_quantity_line_edit.add_theme_color_override("caret_color", GOLD_COLOR)
    item_quantity_line_edit.add_theme_color_override("selection_color", SELECTED_COLOR)
    item_quantity_line_edit.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3, 8.0))
    item_quantity_line_edit.add_theme_stylebox_override("focus", _style_box(ALTERNATE_PANEL_COLOR, GOLD_COLOR, 1, 3, 8.0))
    var catalog_level_line_edit := catalog_level_input.get_line_edit()
    catalog_level_line_edit.add_theme_font_size_override("font_size", 13)
    catalog_level_line_edit.add_theme_color_override("font_color", TEXT_COLOR)
    catalog_level_line_edit.add_theme_color_override("caret_color", GOLD_COLOR)
    catalog_level_line_edit.add_theme_color_override("selection_color", SELECTED_COLOR)
    catalog_level_line_edit.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3, 8.0))
    catalog_level_line_edit.add_theme_stylebox_override("focus", _style_box(ALTERNATE_PANEL_COLOR, GOLD_COLOR, 1, 3, 8.0))
    catalog_family_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    catalog_pets_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR, 1, 4))
    catalog_pet_preview_panel.add_theme_stylebox_override("panel", _style_box(BACKGROUND_COLOR, BORDER_COLOR, 1, 4))
    catalog_panel_reference_panel.add_theme_stylebox_override("panel", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3))
    var rebirth_badge_style := _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3, 1.0)
    rebirth_badge_style.content_margin_top = 1.0
    rebirth_badge_style.content_margin_bottom = 1.0
    rebirth_badge.add_theme_stylebox_override("normal", rebirth_badge_style)
    var skill_area_style := _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3, 4.0)
    skill_area_style.content_margin_top = 4.0
    skill_area_style.content_margin_bottom = 4.0
    skill_area_panel.add_theme_stylebox_override("panel", skill_area_style)
    growth_matrix_panel.add_theme_stylebox_override("panel", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3))
    var pet_identity_style := _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 2, 2.0)
    pet_identity_style.content_margin_top = 1.0
    pet_identity_style.content_margin_bottom = 1.0
    pet_preview_identity_panel.add_theme_stylebox_override("panel", pet_identity_style)
    catalog_pet_preview_identity_panel.add_theme_stylebox_override("panel", pet_identity_style)
    exp_progress.add_theme_stylebox_override("background", _style_box(DISABLED_COLOR, BORDER_COLOR, 1, 3))
    exp_progress.add_theme_stylebox_override("fill", _style_box(EXP_COLOR, EXP_COLOR, 0, 3))
    for add_button: Button in [exp_add_button, character_charm_add_button]:
        add_button.add_theme_font_size_override("font_size", 15)
        add_button.add_theme_color_override("font_color", TEXT_COLOR)
        add_button.add_theme_color_override("font_hover_color", TEXT_COLOR)
        add_button.add_theme_color_override("font_pressed_color", TEXT_COLOR)
        add_button.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
        add_button.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3))
        add_button.add_theme_stylebox_override("hover", _style_box(HOVER_COLOR, GOLD_COLOR, 1, 3))
        add_button.add_theme_stylebox_override("pressed", _style_box(SELECTED_COLOR, GOLD_COLOR, 1, 3))
        add_button.add_theme_stylebox_override("disabled", _style_box(DISABLED_COLOR, BORDER_COLOR, 1, 3))
        add_button.add_theme_stylebox_override("focus", _style_box(Color.TRANSPARENT, GOLD_COLOR, 1, 3))
    _apply_gm_action_button_theme(character_attribute_reset_button)
    character_attribute_reset_button.add_theme_font_size_override("font_size", 14)

    for label in get_tree().get_nodes_in_group("asset_primary_text"):
        if is_ancestor_of(label):
            (label as Label).add_theme_color_override("font_color", TEXT_COLOR)
    for label in get_tree().get_nodes_in_group("asset_secondary_text"):
        if is_ancestor_of(label):
            (label as Label).add_theme_color_override("font_color", SECONDARY_TEXT_COLOR)

    var character_row_color_by_group := {
        "character_durability_text": HP_COLOR,
        "character_attack_text": FIRE_COLOR,
        "character_defense_text": EARTH_COLOR,
        "character_agility_text": WIND_COLOR,
        "character_charm_text": Color.WHITE,
    }
    for group_name: String in character_row_color_by_group:
        for label in get_tree().get_nodes_in_group(group_name):
            if is_ancestor_of(label):
                (label as Label).add_theme_color_override("font_color", character_row_color_by_group[group_name] as Color)

    exp_value.add_theme_color_override("font_color", Color.WHITE)
    for durability_label in [initial_durability_value, current_durability_value, predicted_durability_value]:
        durability_label.add_theme_color_override("font_color", HP_COLOR)
    character_available_point_label.add_theme_color_override("font_color", AVAILABLE_POINT_COLOR)
    character_dp_label.add_theme_color_override("font_color", GOLD_COLOR)
    combat_power_label.add_theme_color_override("font_color", GOLD_COLOR)
    combat_power_value.add_theme_color_override("font_color", GOLD_COLOR)
    for growth_label in [total_growth_value, durability_growth_value, attack_growth_value, defense_growth_value, agility_growth_value]:
        growth_label.add_theme_color_override("font_color", EARTH_COLOR)
    catalog_growth_rate_label.add_theme_color_override("font_color", EARTH_COLOR)
    var prediction_line_edit := prediction_level_input.get_line_edit()
    prediction_line_edit.add_theme_font_size_override("font_size", 12)
    prediction_line_edit.add_theme_color_override("font_color", TEXT_COLOR)
    prediction_line_edit.add_theme_color_override("caret_color", GOLD_COLOR)
    prediction_line_edit.add_theme_color_override("selection_color", SELECTED_COLOR)
    prediction_line_edit.add_theme_stylebox_override("normal", _style_box(DISABLED_COLOR, BORDER_COLOR, 1, 3))
    prediction_line_edit.add_theme_stylebox_override("focus", _style_box(DISABLED_COLOR, GOLD_COLOR, 1, 3))
    grade_badge.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3, 2.0))

func _apply_catalog_family_button_theme(button: Button) -> void:
    button.add_theme_font_size_override("font_size", 13)
    button.add_theme_color_override("font_color", TEXT_COLOR)
    button.add_theme_color_override("font_hover_color", TEXT_COLOR)
    button.add_theme_color_override("font_pressed_color", TEXT_COLOR)
    button.add_theme_color_override("font_focus_color", TEXT_COLOR)
    button.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3))
    button.add_theme_stylebox_override("hover", _style_box(HOVER_COLOR, GOLD_COLOR, 1, 3))
    button.add_theme_stylebox_override("pressed", _style_box(SELECTED_COLOR, GOLD_COLOR, 2, 3))
    button.add_theme_stylebox_override("focus", _style_box(Color.TRANSPARENT, GOLD_COLOR, 1, 3))

func _apply_gm_selector_theme(selector: OptionButton) -> void:
    selector.add_theme_font_size_override("font_size", 13)
    selector.add_theme_color_override("font_color", TEXT_COLOR)
    selector.add_theme_color_override("font_hover_color", TEXT_COLOR)
    selector.add_theme_color_override("font_pressed_color", TEXT_COLOR)
    selector.add_theme_color_override("font_focus_color", TEXT_COLOR)
    selector.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3, 8.0))
    selector.add_theme_stylebox_override("hover", _style_box(HOVER_COLOR, GOLD_COLOR, 1, 3, 8.0))
    selector.add_theme_stylebox_override("pressed", _style_box(SELECTED_COLOR, GOLD_COLOR, 1, 3, 8.0))
    selector.add_theme_stylebox_override("focus", _style_box(Color.TRANSPARENT, GOLD_COLOR, 1, 3, 8.0))

func _apply_gm_action_button_theme(button: Button) -> void:
    button.add_theme_font_size_override("font_size", 13)
    button.add_theme_color_override("font_color", TEXT_COLOR)
    button.add_theme_color_override("font_hover_color", TEXT_COLOR)
    button.add_theme_color_override("font_pressed_color", TEXT_COLOR)
    button.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
    button.add_theme_stylebox_override("normal", _style_box(ALTERNATE_PANEL_COLOR, BORDER_COLOR, 1, 3))
    button.add_theme_stylebox_override("hover", _style_box(HOVER_COLOR, GOLD_COLOR, 1, 3))
    button.add_theme_stylebox_override("pressed", _style_box(SELECTED_COLOR, GOLD_COLOR, 1, 3))
    button.add_theme_stylebox_override("disabled", _style_box(DISABLED_COLOR, BORDER_COLOR, 1, 3))
    button.add_theme_stylebox_override("focus", _style_box(Color.TRANSPARENT, GOLD_COLOR, 1, 3))

func _apply_catalog_pet_button_theme(button: Button, name_color: Color) -> void:
    button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    button.add_theme_font_size_override("font_size", 13)
    button.add_theme_color_override("font_color", name_color)
    button.add_theme_color_override("font_hover_color", name_color)
    button.add_theme_color_override("font_pressed_color", name_color)
    button.add_theme_color_override("font_focus_color", name_color)
    button.add_theme_stylebox_override("normal", _catalog_pet_button_style_box(BACKGROUND_COLOR, BORDER_COLOR, 1))
    button.add_theme_stylebox_override("hover", _catalog_pet_button_style_box(HOVER_COLOR, GOLD_COLOR, 1))
    button.add_theme_stylebox_override("pressed", _catalog_pet_button_style_box(SELECTED_COLOR, GOLD_COLOR, 2))
    button.add_theme_stylebox_override("focus", _catalog_pet_button_style_box(Color.TRANSPARENT, GOLD_COLOR, 1))

func _catalog_pet_button_style_box(fill_color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
    var style := _style_box(fill_color, border_color, border_width, 3, 8.0)
    style.content_margin_right = 48.0
    return style

func _tab_style_box(fill_color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
    var style := _style_box(fill_color, border_color, border_width, 4, ASSET_TAB_HORIZONTAL_MARGIN)
    style.content_margin_top = ASSET_TAB_VERTICAL_MARGIN
    style.content_margin_bottom = ASSET_TAB_VERTICAL_MARGIN
    return style

func _style_box(fill_color: Color, border_color: Color, border_width: int, corner_radius: int = 0, horizontal_padding: float = 0.0) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill_color
    style.border_color = border_color
    style.border_width_left = border_width
    style.border_width_top = border_width
    style.border_width_right = border_width
    style.border_width_bottom = border_width
    style.corner_radius_top_left = corner_radius
    style.corner_radius_top_right = corner_radius
    style.corner_radius_bottom_right = corner_radius
    style.corner_radius_bottom_left = corner_radius
    style.content_margin_left = horizontal_padding
    style.content_margin_right = horizontal_padding
    return style
