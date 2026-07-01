# 托盘菜单-配置模板
# 首次启动时, 程序会把本文件复制为 tray.yaml.
# tray.yaml 是本地运行期文件, 后续会被程序整体覆盖写回.
# 需要查看字段说明和默认结构时, 以本模板为准.

window:
  # 主窗口左上角屏幕坐标.
  # 首次启动使用模板值; 拖拽或重置窗口位置后会写回 tray.yaml.
  position:
    x: 0
    y: 0
  # 调试用红色边框开关, 由 `设置... -> 主控 -> 全局 -> 调试` 控制.
  # true 表示启动时默认显示 2px 红边, 用来确认透明主窗口的实际范围.
  debug_border: false

menu:
  # 菜单文字字号. 有效范围 8-32; 菜单宽度和高度会按字号和文本内容自动计算.
  font_size: 14
  # 菜单颜色使用 #RRGGBB 或 #RRGGBBAA. AA 为透明度, FF 表示完全不透明.
  colors:
    # 菜单面板背景色.
    panel: "#FAFAFAFF"
    # 菜单窗口边框颜色.
    border: "#858F9FFF"
    # 普通菜单项文字颜色.
    text: "#0D0F14FF"
    # 鼠标悬浮或保持高亮时的文字颜色.
    hover_text: "#FFFFFFFF"
    # 鼠标悬浮或子菜单入口保持高亮时的背景色.
    highlight: "#1A61D1FF"
    # 菜单项按下时的背景色.
    pressed: "#1247A3FF"
    # 禁用菜单项文字颜色.
    disabled_text: "#949BA8FF"

setting:
  # setting 保存托盘 `设置...` 和 `选项...` 共享的本地 UI 状态.
  # setting.window.scale/opacity, login.hide_stoneage 和 login.click_through 控制设置窗口里的主窗口行为.
  # login.auto_login 只作为启动自动登入配置保留, 当前设置窗口不再提供对应复选框.
  # login.server_url/email/password 由 `选项... -> 登入` 编辑, 并被选项页手动登入和启动自动登入流程读取.
  # login.password 是开发期明文密码, 会被复制到本地 tray.yaml 并整体写回; 不要在生产环境提交真实用户密码.
  # setting.combat.auto_encounter 登录后会同步到 online; 客户端不再本地生成自动遇敌战斗.
  mode: "主控"
  window:
    # 主窗口缩放比例, 0.1 表示 10%, 1.0 表示 100% 即 800x600.
    scale: 1.0
    # 内容透明度, 0.1 表示 10%, 1.0 表示 100%.
    opacity: 1.0
  login:
    # login HTTP 服务地址, 在 `选项... -> 登入` 中编辑; 只填写 base URL, 不包含 /api/login/emailSession.
    server_url: "http://127.0.0.1:30401"
    # email/password 在 `选项... -> 登入` 中编辑, 会直接作为 /api/login/emailSession 请求体字段.
    email: "75912001@qq.com"
    password: "111111"
    # 设为 true 后会在启动时使用 `选项... -> 登入` 的 server_url/email/password 完整执行 login HTTP -> gateway TCP -> UserRecord 流程.
    auto_login: false
    mute_sound: true
    # 勾选 `隐藏石器` 后立即最小化隐藏主窗口, 取消勾选后恢复显示.
    hide_stoneage: false
    # 是否启用鼠标穿透; 用户通过设置窗口勾选后会写回.
    click_through: false
  general: {}
  combat:
    auto_combat: false
    quick_combat: false
    # 登录后同步到 online, 由服务端权威触发遇敌和下发战斗状态.
    auto_encounter: false
    detail_info: false
    auto_capture: false
    escape_on_encounter: false
    auto_escape: false
    lock_pet: false
    specified_attack: false
    specified_escape: false
    switch_pet: "1:无"
    ground_lock: false
    show_exp: true
    # `战斗设置 -> 人物设置` 的本地 UI 状态; 当前只保存界面选择, 不直接驱动 online 战斗出手.
    character:
      first_action_enabled: false
      first_action_type: "攻击"
      first_spirit_target: "帽子精灵"
      first_enemy_count_limit: "不限制"
      first_enemy_level_limit: "不限制"
      normal_action_type: "攻击"
      normal_spirit_target: "帽子精灵"
      normal_enemy_count_limit: "不限制"
      normal_enemy_level_limit: "不限制"
      pet_first_action_enabled: false
      pet_first_skill: "1. 无"
      pet_first_enemy_count_limit: "不限制"
      pet_normal_skill: "1. 无"
      pet_normal_enemy_count_limit: "不限制"
      low_hp_spirit_enabled: true
      low_hp_spirit_skill: "衣服精灵"
      low_hp_spirit_character_percent: 80
      low_hp_spirit_pet_percent: 89
      use_meat_item_heal_enabled: false
      use_meat_item_character_percent: 60
      use_meat_item_pet_percent: 70
      pet_skill_heal_enabled: false
      pet_skill_heal_skill: "水之滋润"
      pet_skill_heal_character_percent: 50
      pet_skill_heal_pet_percent: 50
      ride_pet_enabled: true
      battle_pet_exp_threshold_enabled: true
      battle_pet_exp_threshold: 8000
      auto_spirit_revive_enabled: false
      auto_item_revive_enabled: false
      smart_mp_heal_enabled: true
      smart_mp_heal_amount: 20
      low_mp_item_enabled: true
  status:
    current_coord: ""
    cash: ""
    game_time: ""
  bottom:
    team: false
    duel: false
    trade: false
    card: false
