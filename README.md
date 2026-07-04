# sa.desktop
sa 桌面版

## 项目定位

`sa.desktop` 是 Windows-only Godot 4.6 桌面宠物客户端. 第一版目标是实现类似 QQ 宠物的桌面挂机体验: 宠物平时以小透明窗口在桌面上播放动作, 可拖拽移动, 可停靠屏幕边缘, 并通过系统托盘管理窗口行为.

## Windows Godot 桌面宠物 MVP

### MVP 范围

- 主运行场景为 `scenes/main.window.tscn`, 当前负责同一个透明窗口内的内容挂载. `MainWindow` 启动后只准备透明窗口和系统托盘, 按 `setting.login.click_through` 应用鼠标穿透后立即最小化主透明业务窗口, `ContentRoot` 保持为空; 账号凭据从 `托盘 -> 选项... -> 登入` 编辑, 手动点击该页 `登入` 或在 `tray.yaml` 中启用 `setting.login.auto_login` 后使用 email/password 请求 login HTTP, 成功后继续连接 gateway TCP 完成 `AccountVerifyReq`, 再通过 `AccountRecordReq` 获取服务端 `AccountRecord`; 登录只接管 gateway 并按 `隐藏石器` 配置恢复或保持主窗口外壳, 不加载 `game.tscn`; 角色创建由客户端显式发起, `CharacterCreateReq` 可携带角色槽位、角色资源 ID、昵称和地水火风元素.
- 第一版不再维护本地记录文件, 客户端不创建本地默认账号或角色记录; 必须先完成联网登录, 角色和宠物初始数据由 server/online 在用户显式 `CharacterCreateReq` 中初始化, 桌面端只把服务端 `AccountRecord` 缓存在本次运行内存中; 窗口位置、缩放、透明度和穿透状态统一保存到本地运行期 `tray.yaml`.
- 当前游戏入口使用同一个最大 `800x600` 的透明无边框窗口, 角色上线成功后按槽位缓存对应 `game.tscn` 实例, 战斗页作为临时覆盖场景挂到 `MainWindow/ContentRoot`, 不创建新 OS 窗口.
- `MainWindow` 启动时会同步创建系统托盘入口. 托盘菜单只管理主窗口、设置窗口入口和选项窗口入口, 不依赖宠物控制器.
- 宠物按原始资源大小显示, 默认播放待机动画, 并支持随机挂机动作.
- 支持桌面拖拽, 释放后靠近屏幕边缘时自动吸附.
- 支持系统托盘常驻, 托盘固定提供 `设置...`, `选项...` 和 `退出`; `选项... -> 登入` 中的地址, 邮箱和密码来自 `setting.login`, 点击密码下方的 `登入` 或在 `tray.yaml` 中启用 `setting.login.auto_login` 会执行 login HTTP -> gateway TCP -> AccountRecord 联网登录链路, 成功后只准备主窗口外壳和 gateway 会话, 并在设置页 `全局` 分组标题后显示 `aid:xxx`, 在其下方的 `角色` 标签页显示 1-5 号角色槽位; 切换 1-5 标签时显示对应槽位角色的 80% 向下站立动画, 下方显示 uuid, 昵称, 等级和在线状态, 已有角色槽位会把设置窗口标题更新为 `设置-uuid:xxx-昵称-lv:xxx`, 空槽标题为 `设置-未创建角色`, 空槽显示 `创建` 按钮并弹出创建角色对话框选择玩家角色模板、填写 1-12 字符昵称, 用滑条分配地水火风四项元素和体力/腕力/耐力/速度基础状态; 已有角色槽显示 `上线/下线` 按钮, 角色上线成功后才创建该槽位的 `game.tscn`, 多个在线角色会保留多个槽位场景实例, 当前激活标签决定显示哪个在线角色场景, 下线会释放对应场景; 登录和创建不会自动上线; 设置页和选项页标签左对齐, 选中标签蓝底白字, 未选中标签和标签内容面板透明; 缩放和透明滑动条控制主窗口尺寸和内容透明度, `调试` 控制主窗口红色调试边框, `隐藏石器` 控制主窗口显隐, `鼠标穿透` 控制主窗口点击穿透; `自动遇敌` 在已登录后通过 `AutoEncounterSetReq` 同步到 online, 客户端不再本地生成开战数据; `战斗设置` 是主控页里的按钮, 点击后弹出独立 `战斗设置` 窗口, 第一版先实现 `人物设置` 页并把控件状态保存到 `setting.combat.character`; `config/tray.yaml.tpl` 提供默认托盘配置模板, 首次启动生成本地 `tray.yaml`, 运行期文件保存窗口位置, 缩放, 透明度, 鼠标穿透, 字体大小, 颜色主题, 调试边框开关, login HTTP 明文开发凭据和设置/选项窗口 UI 状态.
- 缩放和透明度都使用设置窗口滑动条控制, 最小 `10%`, 最大 `100%`; 缩放会改变真实主窗口尺寸, `100%` 对应 `800x600`, 调整时以当前窗口中心为锚点.
- 支持开关式鼠标穿透, 开启后通过设置窗口恢复可点击.

第一版不实现背包, 技能, 完整战斗数值, 多宠物同时管理和外部游戏自动化. MVP 的重点是先跑通透明窗口, 托盘, 账号和角色展示闭环.

### 资源管线

现有资源继续作为源数据使用, 不重新生成或复制 PNG.

共享游戏配置由 server 维护: `config/character.yaml`, `config/enemy.group.yaml`, `config/exp.yaml`, `config/pet.skill.yaml` 和 `config/pet.yaml` 通过 `./config/sync.sh` 从 `SERVER_CONFIG_DIR` 指向的 server `config/` 单向同步. 客户端只校验自身资源, PNG, `.tpsheet` 和 frame 完整性不由 server 校验.

- `assets/pet/4000101.png`: 宠物图集.
- `assets/pet/4000101.tpsheet`: TexturePacker 图集切帧数据.
- `config/pet.yaml`: 宠物配置, 包含动作、方向和帧 ID.
- `config/pet.skill.yaml`: 宠物技能配置, 由 `ConfigPetSkill` 缓存并通过 `GCfgMgr.petskill` 查询.
- `config/exp.yaml`: 经验等级配置, 每级只配置累计总经验上界 `max`, `GCfgMgr.experience` 会派生等级下界并按总经验推导当前等级、下一等级总经验和是否最高等级.
- `config/tray.yaml.tpl`: 托盘、窗口和设置/选项窗口 UI 状态配置模板, 包含 `window.position`, `window.debug_border`, `menu.font_size`, `menu.colors` 和 `setting`; `window.debug_border` 控制 `设置... -> 主控 -> 全局` 第一行左侧 `调试` 复选框和主窗口红色调试边框, `setting.window.scale` 控制 `设置... -> 隐藏石器` 下方缩放滑动条的主窗口缩放状态, `setting.window.opacity` 控制其下方 `透明` 滑动条的内容透明度状态, `setting.login.server_url/email/password` 控制 `选项... -> 登入` 中的 login HTTP 邮箱密码登录配置, `setting.login.auto_login` 控制启动时是否自动执行完整联网登录, `setting.login.hide_stoneage` 控制 `设置... -> 隐藏石器` 的主窗口显隐状态, `setting.login.click_through` 控制同一行 `鼠标穿透` 状态, `setting.combat.auto_encounter` 登录后会同步到 online, 不触发客户端本地开战, `setting.combat.character` 保存 `战斗设置 -> 人物设置` 弹窗控件状态; 首次启动时复制生成本地运行期 `tray.yaml`; `tray.yaml` 会被程序整体覆盖写回, 字段注释和默认结构以模板为准; `setting.login.password` 是开发期明文密码, 不适合生产真实账号; `window/menu` 必须完整配置, 缺失或类型错误会在启动读取时 assert; `setting` 是随界面删改变化的本地 UI 状态, 旧 `window.scale` 会迁移为 `setting.window.scale`, 旧 `window.opacity` 会迁移为 `setting.window.opacity`, 旧 `battle_dialog` 会迁移为 `setting` 并保留可识别字段; 不配置托盘菜单项, 菜单宽度, 宠物 ID, 设置窗口, 选项窗口和退出入口.
- `assets/pack_png_to_tpsheet.py`: 轻量图集合成脚本, 读取指定目录内数字命名 PNG 和 `偏移信息.txt`, 生成同目录 `{目录名}.png` 与 `{目录名}.tpsheet`; 脚本输出现有 TexturePacker 风格 JSON 字段, 不调用 TexturePackerGUI, 不自动安装 Pillow.
- `addons/codeandweb.texturepacker`: 项目保留的 TexturePacker 插件; 第一版不要启用它批量导入全部 `.tpsheet`, 否则会生成大量 `.tres` 并拖慢编辑器.
- `addons/miniyaml`: 项目启用的 YAML 插件, 通过 `YAML` autoload 为运行时配置读取和写回提供解析能力; 运行时启动顺序为 `YAML` Autoload -> `GPB` Autoload -> `GPetCalculator` Autoload -> `GCfgMgr` Autoload -> `GTrayConfig` Autoload -> `GRecord` Autoload -> `GCombatFormation` Autoload -> `GMainWindowGuideDrawer` Autoload -> `GMainWindow` Autoload -> `GTray` Autoload -> 主场景, `GPB` 指向 Godobuf 生成并补上 `class_name PB` 和 `extends Node` 的 `proto/sa.pb.gd`, `GPetCalculator` 作为宠物属性计算全局入口生成 SavedBase/Raw 和战斗面板属性, 初始化阶段只随机化 RNG, 不读取配置; `GCfgMgr` 会在主场景运行前触发 `ConfigManager` 初始化, `GRecord` 在完整联网登录成功后保存本次 session 和服务端 `AccountRecord`, `GCombatFormation` 提供战斗双方固定站位和绘制层级计算, `GMainWindowGuideDrawer` 提供主窗口调试辅助线和坐标标注绘制入口, `GMainWindow` 保存 `MainWindow._ready()` 注册的真实主窗口实例, `MainWindow` 管理 ContentRoot 下的业务页面切换, 并创建内部 `WindowController` helper 管理真实 OS 窗口, `GTrayConfig` 作为全局托盘配置入口从 `config/tray.yaml.tpl` 初始化本地 `tray.yaml`, `GTray` 作为全局托盘流程入口通过 `GMainWindow.main_window` 读取 `TrayController` 和 `WindowController`; `ConfigManager` 会先通过 `AssetsConfig` 统一扫描 `assets/pet` 和 `assets/character`, 绑定同 ID `.tpsheet` 和内联 offset, 建立运行期 `id -> FrameTable` 帧表索引; 宠物和角色都使用 `.tpsheet` sprite 内联 `offset: [x, y]`; 随后按 `config load -> config check -> assemble` 初始化 `ConfigPetSkill`, `ConfigPet`, `ConfigCharacter`, `ConfigEnemyGroup` 和 `ConfigExp`, 宠物和角色 Entry 挂载 `FrameTable.frame_by_id` 引用, 宠物技能配置挂载为 `GCfgMgr.petskill`, 经验配置挂载为 `GCfgMgr.experience`; 图集路径由资源 ID 和资源目录常量计算, Entry 在 `get_by_id()` 首次访问时按需懒加载 atlas, 不常驻保存路径字符串; 托盘配置使用 MiniYAML 读取并整体覆盖写回本地运行期文件. 配置 YAML 源文件必须使用标准空格缩进和 LF 换行, 读取阶段不修正 tab 缩进.

当前第一版使用 `GCfgMgr`, `GPetCalculator`, `AssetsConfig`, `ConfigPetSkill`, `ConfigPet`, `ConfigCharacter`, `ConfigEnemyGroup` 和 `ConfigExp` 作为运行期配置入口. `GCfgMgr` 是 Godot Autoload 全局入口, 在主场景之前触发共享配置初始化, 后续业务代码通过 `GCfgMgr.petskill`, `GCfgMgr.pet_config`, `GCfgMgr.character_config`, `GCfgMgr.enemy_group_config` 和 `GCfgMgr.experience` 读取已准备好的配置数据, 通过 `GPetCalculator.create_pet()`, `GPetCalculator.calculate_pet_hp()`, `GPetCalculator.calculate_pet_attack()`, `GPetCalculator.calculate_pet_defense()`, `GPetCalculator.calculate_pet_agility()` 和 `GPetCalculator.upgrade_pet()` 处理宠物 SavedBase/Raw 和战斗面板属性. `ConfigExp` 读取 `config/exp.yaml` 的 `levels` 段, 每级只允许配置 `max`, 加载时按协议等级范围派生 `min_exp`, 校验等级完整覆盖 1 到 140、`max` 严格递增且派生经验区间连续不重叠, 并提供 `get_level(total_exp)`, `get_level_min_exp(level)`, `get_next_level_total_exp(total_exp)` 和 `is_max_level(total_exp)` 按累计总经验推导等级状态; 最高等级没有下一等级时返回 `-1`. `ConfigPetSkill.load()` 读取 `config/pet.skill.yaml` 的 `skill` 段并建立技能 ID 索引, 宠物技能 ID 使用 `9000001-9999999` 资产段, 技能详情通过 `skill_slots` 中的非 0 技能 ID 调用 `GCfgMgr.petskill.get_by_id(skill_id)` 查询. `AssetsConfig.load()` 会先以 PNG 文件名中的 ID 为主导扫描 `assets/pet` 和 `assets/character`, 每个 PNG 必须具备同 ID `.tpsheet`; `.tpsheet` sprite 使用数字 `frameid` 表示帧号, 内联 offset 只作为源数据输入, 会和 `.tpsheet` region/margin 换算为 `TexturePackerFrame.anchor_position`; 没有 offset 的帧按零偏移参与锚点换算. 随后 `ConfigPet.load()` 读取 `config/pet.yaml` 并建立宠物配置索引, `ConfigPet.check(GCfgMgr.petskill)` 校验宠物技能槽位引用, `ConfigPet.assemble()` 再把同 ID 帧表引用挂到 `ConfigPet.Entry`; Entry 会同时持有名称、稀有度、元素、`attribute` 原始属性、原始成长配置、技能槽位、描述、结构化 `direction_action_frames`, `frame_by_id` 和按需加载的 `atlas`. 单个宠物 `attribute` 固定接受 `poisonResist`, `paralysisResist`, `sleepResist`, `stoneResist`, `drunkResist`, `confusionResist`, `critical`, `counter`, 这些字段来自 `config/doc/pet_growth_8_0.csv`, 加载后保存在 `ConfigPet.Entry.attribute` 并按整数原值保存; 基础四维由 `growth` 和 `GPetCalculator` 生成 SavedBase/Raw, 战斗面板属性由 Raw 换算. YAML 源结构仍是 `direction -> action -> frame ids`, 加载进内存后会转换为 `ConfigPet.Entry.direction_action_frames[Vector2i(direction, action)] -> ConfigPet.PlayInfo`, `ids` 保存帧号顺序, 方向和动作使用协议生成的 `AssetDirection` 和 `PetAction` 枚举值. `ConfigPet.assemble()` 会在配置初始化阶段断言每个宠物都已合成可播放帧表, 并逐帧校验 YAML 引用的 frame_id 存在; 宠物 `PlayInfo` 不再缓存 `bounds_min`, `bounds_max`, `canvas_anchor_position` 或 `base_size`. 旧宠物托盘 ID/动作菜单已移除, `ConfigPet` 继续服务资源校验、宠物偏移测试场景和战斗四维计算输入; 该流程仍然引用现有 PNG, 不复制图集或每帧数据; `AssetsConfig` 和宠物/角色 Entry 共享同一批帧表引用.

角色偏移测试使用 `ConfigCharacter.Entry` 中的角色播放缓存. `AssetsConfig.load()` 会先以 `assets/character` 下 PNG 为主导扫描同 ID `.tpsheet`, 读取 `.tpsheet` sprite 内联 offset 并换算为 `anchor_position`, 再建立角色 ID 到 `frame_by_id` 的帧表索引; 随后 `ConfigCharacter.load()` 通过 MiniYAML 解析标准空格缩进的 `config/character.yaml`, 只消费其中的 `character:` 段, 以 `character_id -> ConfigCharacter.Entry` 形式缓存基础字段和结构化 `direction_weapon_action_frames` 动作帧表; `ConfigCharacter.assemble()` 再把同 ID `frame_by_id` 引用挂到 Entry 并校验动作帧引用, `get_by_id()` 首次访问时按需懒加载图集. YAML 源结构仍是 `weapon -> direction -> action -> frame ids`, 加载进内存后会转换为 `ConfigCharacter.Entry.direction_weapon_action_frames[Vector3i(direction, weapon, action)] -> ConfigCharacter.PlayInfo`, `ids` 保存帧号顺序, 让播放缓存能用方向, 武器类型和动作直接定位帧号表; 角色 `PlayInfo` 不再缓存 `bounds_min`, `bounds_max`, `canvas_anchor_position` 或 `base_size`. `Entry.atlas` 和 `Entry.frame_by_id` 保存角色级共享资源引用, 角色播放速度固定使用 `Constants.ANIMATION_DEFAULT_SPEED`, 角色循环固定使用 `Constants.ANIMATION_DEFAULT_LOOP`, `CharacterFramePlayer` 只处理角色播放入口, 底层逐帧绘制复用 `FramePlayer`. 测试场景按 `character_id / 10` 聚合为四角色颜色组, 例如 `1000011/1000012/1000013/1000014`, 并使用固定预览锚点比较四个颜色变体. 当前可切换 11 个资源完整的角色组, 武器类型下拉框使用角色测试页本地定义的显示列表.

战斗内容脚本位于 `scripts/scene.combat.gd`, `scenes/combat.tscn` 作为透明战斗展示入口绑定 `CombatScene` 脚本, 战斗辅助脚本保留在 `scripts/combat`. `CombatScene` 消费 online 下发的 `CombatBattleStartNotify`, `CombatRoundPrepareNotify`, `CombatRoundReadyNotify` 和 `CombatRoundResultNotify`: Start 只建场, Prepare 刷新回合号、倒计时、HP、可选动作和 ready 状态, Ready 刷新已提交单位, Result 按事件和 effect 顺序显示文字日志, 播放近战攻击动画并在命中点更新 HP; 回合倒计时使用 `assets/combat/time.png` 和 `assets/combat/time.tpsheet` 的数字帧在战斗场景中心显示, 映射为 `8794=1` 到 `8802=9`, `8803=0`; 每个站位周围 8 方向各有一个距离 60px 的固定攻击点, 攻击者会走到目标原阵营站位周围距离自己当前锚点最近的攻击点, 全场存活单位朝向攻击者, 播放攻击/防御/受伤/倒下, 攻击者离开攻击点回走时其他存活单位恢复默认朝向, 攻击者回到原阵营站位后恢复默认朝向. Result 动画播放期间缓存下一回合 Prepare/Ready, 动画结束后才刷新下一回合 UI 并触发自动战斗提交; 战斗结束后停留 2 秒自动回到当前激活且仍在线的角色 game 场景, 若当前激活槽位没有在线场景则保持空内容. `CombatBattleStartFactory` 仅作为迁移期兼容工具保留, 当前游戏页不会自动调用它; 正式战斗权威在 server/online. 宠物和角色播放仍复用 `.png + .tpsheet 内联 offset + yaml` 的锚点换算播放链路, 不复制图集, 不生成 `.sprites` 或 `.tres`.

锚点播放使用同一资源 ID 对应的 PNG、`.tpsheet`、YAML 动作帧表和 `.tpsheet` sprite 内联 offset. offset 只作为加载阶段输入, 没有 offset 的帧使用零偏移; 播放器直接绘制图集 region, 并把 offset 换算成裁剪帧内部的 `anchor_position`, 用于修正帧裁剪尺寸变化导致的动画抖动.

宠物和角色资源都不再使用独立 offsets JSON. 每帧偏移写在同 ID `.tpsheet` 的 sprite `offset: [x, y]` 字段中, 没有该字段的帧按零偏移播放.

`project.godot` 默认禁用编辑器插件自动导入. 如果需要调试 TexturePacker 插件, 只针对少量资源临时启用, 不要让编辑器导入整个 `assets/character` 和 `assets/pet` 目录.

### 窗口与桌面行为

- 技术上仍然是一个 Windows 原生窗口, 当前游戏页面在同一个透明无边框窗口内显示; 未登录时窗口可以保持空透明状态.
- 使用 Godot `DisplayServer` 管理窗口透明、无边框、置顶、大小和位置; 主桌宠窗口默认永远置顶, 会保持在 GoLand 等普通应用窗口上方.
- Windows 原生窗口样式依赖外置 `native/windows_click_through_helper.exe`: 主窗口点击穿透通过它设置扩展窗口样式, 设置窗口最大化按钮通过它移除 Win32 最大化框; helper 缺失或启动失败时直接 assert 暴露问题, 不再回退到 Godot 鼠标穿透 flag.
- 导出运行时需要让 `native/windows_click_through_helper.exe` 跟随 `sa.exe` 一起发布, 保持 `native/` 相对路径不变.
- 启用 per-pixel transparency, 并让 root viewport 使用透明背景.
- 拖拽时移动整个小窗口, 而不是只移动窗口内部节点; 窗口范围内未被业务 UI 消费的空白区域可拖动整个窗口, 调试红框只用于观察窗口范围.
- 设置窗口的透明滑动条作用于 `ContentRoot`, 因此当前挂载的游戏页面会整体透明; MainWindow 透明外壳和调试红框不受该透明度影响.
- 窗口位置限制在当前屏幕可用区域内, 避免宠物移出屏幕.
- 位置, 缩放, 透明度, 穿透状态, 调试边框状态, login HTTP 地址和明文开发凭据, 自动登入配置以及设置/选项窗口 UI 状态都保存到本地运行期 `tray.yaml`; 主窗口缩放和透明度状态保存到 `setting.window.scale/opacity`, `选项... -> 登入` 的登录地址和凭据保存到 `setting.login.server_url/email/password`, 启动自动登入配置保存到 `setting.login.auto_login`, 主窗口显隐状态保存到 `setting.login.hide_stoneage`, 用户期望的鼠标穿透状态保存到 `setting.login.click_through`; 该文件从 `config/tray.yaml.tpl` 首次生成, 后续会被程序整体覆盖写回; 角色记录只保存在本次运行内存中.
- `设置... -> 隐藏石器` 使用显式窗口可见状态; 启动时主透明业务窗口总是先按 `setting.login.click_through` 应用鼠标穿透, 再最小化隐藏; 登录成功后若 `setting.login.hide_stoneage=false` 才恢复窗口模式, 并继续按 `setting.login.click_through` 应用穿透设置, 若为 `true` 则继续隐藏; 未登录时取消勾选只写回配置, 不提前显示主窗口. Godot 主窗口不调用 `Window.hide()` 切换可见性.
- 系统托盘右键菜单使用强制 native 的 Godot 自绘菜单窗口, 不设置 `StatusIndicator.menu` 或原生托盘 popup 属性, 避免菜单打开期间阻塞主循环, 并让菜单项点击直接触发窗口控制逻辑; 所有托盘菜单项均为固定功能, 窗口状态、字体大小、颜色主题、调试边框开关和设置/选项窗口 UI 状态由 `tray.yaml` 参数化配置; 菜单宽度按实际文本和字体大小自适应; 菜单项支持鼠标悬停高亮, `设置...` 打开复古设置辅助面板, `选项...` 打开 Godot 非阻塞标签窗口, 菜单失去焦点后会自动关闭.
- `设置...` 窗口基础标题为 `设置`, 使用独立普通不透明 native Window 显示复古两栏辅助面板, 并禁用标题栏最大化按钮. `全局` 分组标题后显示当前账号 `aid:xxx`, 未登录显示 `aid:-`, 分割线保留在账号标识右侧; 第一行左侧是 `调试`, 直接控制 2px 红色调试边框并写回 `window.debug_border`; 启动时若 `setting.login.auto_login=true`, 会读取 `选项... -> 登入` 保存的 login HTTP 地址和邮箱密码执行 `/api/login/emailSession` -> gateway TCP `AccountVerifyReq` -> `AccountRecordReq`, 成功后保存服务端 `AccountRecord` 并准备主窗口和 gateway, 不自动进入游戏页; `全局` 分组下方显示 `角色` 标签页, 以 1-5 号标签展示账号角色槽位, 切换 1-5 标签时显示对应槽位角色的 80% 向下站立动画, 下方显示 uuid, 昵称, 等级和在线状态, 已有角色槽位会把设置窗口标题更新为 `设置-uuid:xxx-昵称-lv:xxx`, 空槽或未登录时标题为 `设置-未创建角色`, 空槽显示 `创建` 按钮, 已有角色显示 `上线/下线` 按钮; 角色上线成功后创建该槽位的 `game.tscn`, 切换标签只显示当前激活槽位对应的在线场景, 下线释放对应场景; 设置页主标签、角色槽位标签和战斗设置标签左对齐, 选中标签蓝底白字, 未选中标签和标签内容面板透明; 创建角色对话框只列出 `isRole=true` 的角色模板, 昵称去除首尾空白后限制为 1-12 字符, 地水火风使用 0-10 整数滑条, 初始四项为 0 且元素剩余点数为 10; 操作某元素时先清空与它不相邻的元素并把点数放回剩余, 增加当前元素时优先使用剩余点数, 剩余不足时才从相邻元素扣点; 体力/腕力/耐力/速度使用 0-20 整数滑条, 初始四项为 0 且状态剩余点数为 20; 只有元素总和为 10 且为单元素或相邻双元素, 基础状态总和为 20 时才能确定; 确定后通过当前 gateway 会话发送包含元素和基础状态的 `CharacterCreateReq`, 成功后只刷新账号档案和设置页槽位, 不自动上线, 不自动切换游戏页当前角色; 缩放滑动条会控制主窗口尺寸并写回 `setting.window.scale`, 其下方 `透明` 滑动条会控制 `ContentRoot` 透明度并写回 `setting.window.opacity`, `隐藏石器` 会控制主窗口显隐并写回 `setting.login.hide_stoneage`, `鼠标穿透` 会控制主窗口点击穿透并写回 `setting.login.click_through`; `自动遇敌` 写回 `setting.combat.auto_encounter`, 已登录时立即同步 `AutoEncounterSetReq`; `自动战斗` 写回 `setting.combat.auto_combat`, 战斗回合 Prepare 到达后按 `战斗设置 -> 人物设置` 自动提交角色和战斗宠动作, 战斗中勾选时若当前没有 Result 动画则立即尝试当前回合自动提交, 若上一回合动画仍在播放则等动画结束并应用下一回合 Prepare 后再提交, 第一回合优先使用已勾选的首次动作, 其他情况使用一般动作, 但只提交服务端 `CombatActionOption` 明确允许的动作; `战斗设置` 按钮打开独立 `战斗设置` native Window, 第一版 `人物设置` 页复刻旧版人物动作、宠物动作、贫血和复活控件, 人物动作支持攻击、防御、使用精灵、使用魔法和逃跑, 选择 `使用魔法` 时第二列切换为帽子精灵、衣服精灵、武器精灵、左饰精灵和右饰精灵, 贫血百分比使用 0-100 滑动条, 宠物首次动作和一般动作从当前 `PetCarryStatus_Battle` 战斗宠的非 0 技能槽填充并默认选择第一个技能, 无登录或无战斗宠时显示 `1. 无`; 标签页、复选框、下拉框、滑动条、数值框和文本输入变更后即时写回.
- `选项...` 窗口标题为 `选项`, 使用独立普通不透明 native Window 显示非阻塞标签窗口. `登入/关于` 标签左对齐, 选中标签蓝底白字, 未选中标签和标签内容面板透明; 第一页 `登入` 编辑 `setting.login.server_url/email/password`, 地址、邮箱和密码标签为黑色, 输入框底色与设置页状态输入框一致, 输入变更后即时写回本地 `tray.yaml`, 密码右侧 `👁` 按钮可显示或隐藏密码, 密码下方的 `登入` 按钮使用设置页 `战斗设置` 按钮同款背景和文字颜色并执行 login HTTP -> gateway TCP -> AccountRecord 联网登录链路; `关于` 页保留极简项目信息. 调试边框入口仍在 `设置... -> 主控` 中处理.
- Godot-only 优先. 如果纯 Godot 无法稳定隐藏 Windows 任务栏按钮, 先记录为已知限制, 后续再评估 Win32/GDExtension.

## 项目目录

- `addons/`: Godot 插件, 包含 TexturePacker、MiniYAML、Godobuf、YATI 等.
- `assets/`: 图片、图集、动画帧、音效、字体等资源.
- `config/`: 游戏配置, 包含宠物、角色、敌人组、经验和托盘模板等配置.
- `config/pet.skill.yaml`: 宠物技能配置, 由 `ConfigPetSkill` 缓存并通过 `GCfgMgr.petskill` 查询.
- `config/exp.yaml`: 经验等级配置, 由 `ConfigExp` 缓存并通过 `GCfgMgr.experience` 查询.
- `config/tray.yaml.tpl`: 托盘右键菜单样式、窗口状态、调试开关和设置/选项窗口 UI 状态模板, `window` 下保存位置和调试边框, `menu` 下保存 `font_size` 和 `colors`, `setting` 下保存复古设置辅助面板和选项面板控件状态, 其中 `setting.window.scale` 控制主窗口缩放, `setting.window.opacity` 控制内容透明度, `setting.login.server_url/email/password` 控制 `选项... -> 登入` 的 login HTTP 邮箱密码登录配置, `setting.login.auto_login` 控制启动自动执行完整联网登录, 当前不在设置窗口显示复选框, `setting.login.hide_stoneage` 控制主窗口显隐, `setting.login.click_through` 控制鼠标穿透, `setting.combat.auto_encounter` 当前只保存 UI 状态; 所有托盘菜单项都是固定功能, 不在配置中声明; 本地运行期 `tray.yaml` 首次启动自动生成且不入库.
- `config/enemy.group.yaml`: 战斗展示用敌人组配置.
- `proto/`: 本地协议生成工作区. `D:\src\github.com\sa.project\server\proto` 是唯一协议源, `proto/gen.sh` 每次生成前会从 server/proto 单向同步共享协议文件, `proto/sa.proto` 只作为 Godobuf 总入口 import 当前需要的协议.
- `proto/sa.pb.gd`: Godobuf 生成的 GDScript 协议脚本. `proto/gen.sh` 会在生成后给文件头补上 `class_name PB` 和 `extends Node`, 删除生成过程产生的临时 Godot sidecar 文件, 让 `sa.pb.gd` 作为唯一提交的 GDScript 协议产物; 业务代码通过 `GPB.XXX` 使用协议类和枚举.
- `scenes/`: Godot `.tscn` 场景.
- `scenes/main.window.tscn`: 主运行场景, 根节点为 `MainWindow`, 持有 `ContentRoot` 并挂载业务内容; 启动时只创建场景内 `TrayController` 和内部 `WindowController` helper, 并把真实主窗口实例注册到 `GMainWindow.main_window`; 托盘初始化和托盘请求转发由全局 `GTray` 管理, 托盘配置由全局 `GTrayConfig` 管理, 启动和未登录时主透明业务窗口保持隐藏且不加载业务页面.
- `scenes/game.tscn`: 透明游戏页, 由 `MainWindow` 按已上线角色槽位创建和缓存, 使用初始化传入的角色记录播放角色站立动画.
- `scenes/combat.tscn`: 透明战斗入口, 绑定 `scripts/scene.combat.gd` 中的 `CombatScene` 展示脚本, 可展示外部传入的 `CombatBattleStart`.
- `scripts/`: Godot `.gd` 脚本.
- `scripts/net/`: 网络客户端脚本, `net.http.gd` 只封装通用 JSON HTTP 传输, `login.client.gd` 封装 login HTTP emailSession 业务语义, `gateway.client.gd` 封装 gateway TCP verify/AccountRecord/CharacterCreate/heartbeat, `auth.client.gd` 编排完整联网登录链路.
- `tests/`: 测试脚本、验证说明或后续自动化测试.

## 协议生成

共享协议只在 `D:\src\github.com\sa.project\server\proto` 维护. 修改 server/proto 后先在 server 仓库运行:

```bash
python gen.py
```

再在本项目根目录运行:

```bash
./proto/gen.sh
```

脚本会先从 `SERVER_PROTO_DIR` 指向的 server/proto 单向同步共享协议到本地 `proto/`, 再通过 Godot headless 模式运行 `addons/godobuf/godobuf_cmdln.gd`, 以 `proto/sa.proto` 作为总入口生成 `proto/sa.pb.gd`, 并在生成后给文件头补上 `class_name PB` 和 `extends Node`; Godobuf 会按 import 解析依赖协议. 默认会从 PATH 依次查找 `Godot_v4.6.3-stable_win64_console.exe`, `Godot_v4.6.3-stable_win64.exe`, `Godot.exe` 和 `Godot`, 需要确保 Godot 所在目录已加入 Git Bash 的 PATH, 也可通过 `GODOT_BIN` 覆盖为绝对路径或其他 PATH 中的命令名:

```bash
GODOT_BIN=/path/to/Godot_console.exe ./proto/gen.sh
GODOT_BIN=Godot ./proto/gen.sh
SERVER_PROTO_DIR=D:/src/github.com/sa.project/server/proto ./proto/gen.sh
```

运行期业务代码优先通过 `GPB.XXX` 使用协议. 如果协议枚举需要参与脚本 `const` 初始化, 该脚本可以保留本地 `Proto := preload("res://proto/sa.pb.gd")`, 避免 Autoload 在常量初始化阶段不可用.

`AccountRecord` 是账号级档案聚合根, `character_record_list` 的数组下标是角色槽位, 空槽使用 `uuid == 0` 的 `CharacterRecord` 占位, 每个账号最多可用角色槽位数量由 proto 常量 `AccountRecordLimit_MaxCharacterSlotCount` 定义, 完整角色业务 key 是 `AccountRecord.aid + CharacterRecord.uuid`. 账号不保存昵称, 角色昵称来自 `CharacterRecord.nick`; 客户端读取角色资源 ID 时只使用 `CharacterRecord.asset_id`; `CharacterRecord.asset_id_record_map` 不再承载角色资源 ID、经验、元素、基础属性、场景、创建时间、转生次数和上下线时间戳, 这些基础字段直接读取 `CharacterRecord.asset_id/exp/elemental/attribute/scene_id/create_timestamp_ms/rebirth_count/last_login_timestamp_ms/last_logout_timestamp_ms`; 宠物经验、忠诚度和 Raw/SavedBase 属性直接读取 `PetRecord`, 宠物资源 ID 仍从 `PetRecord.asset_record_base_map[AssetIDRecord_AssetID]` 读取; `CharacterRecord.pet_record_list` 是按携带顺序排列的角色随身宠物列表. 旧本地记录协议不再同步到本项目; 如果旧 cache 档案缺少 `CharacterRecord.asset_id` 或仍使用旧账号 ID 字段和缓存 key, 登录校验会失败, 需要清理旧 cache 后重新创建账号.

## 战斗开战前协议

`server/proto/combat.proto` 和 `server/proto/account.proto` 定义 server 权威战斗和账号协议; 本项目的 `proto/*.proto` 是生成前从 server/proto 同步来的副本. `CombatBattleStart` 包含 `battle_id` 和场上可见 `unit_list`; 背包宠物和备用宠物不进入开战快照, 避免把对方不应看到的资源发给客户端. 客户端只发送自动遇敌开关和单位级出手意图, 开战、回合号、100 秒 deadline、敌方选招、默认动作、回合结果事件链和后续结算都由 online 下发.

- 战斗玩家单位使用 `CombatUnit.Key.aid + CombatUnit.Key.character_uuid + CombatUnit.Key.pet_uuid` 作为同一场战斗内唯一主键; `position` 只表示阵型/显示槽位, 不参与单位身份.
- 角色单位: `aid=AccountRecord.aid`, `character_uuid=角色记录 UUID`, `pet_uuid=0`, `character_id=角色资源 ID`, `pet_id=0`.
- 玩家出战宠物单位: `aid=AccountRecord.aid`, `character_uuid=归属角色记录 UUID`, `pet_uuid=宠物记录 UUID`, `character_id=归属角色资源 ID`, `pet_id=宠物资源 ID`.
- 怪物单位: `aid=0`, `character_uuid=0`, `pet_uuid=本场战斗临时 UUID`, `character_id=0`, `pet_id=config/enemy.group.yaml 引用的宠物模板 ID`.
- 发起方 1-5 号位是角色位, 6-10 号位是对应角色携带宠物位; 客户端不再自动生成本地遇敌战斗, `setting.combat.auto_encounter` 会通过 `AutoEncounterSetReq` 同步给 online, 由 online 触发 `CombatBattleStartNotify`.
- 接受方如果 1-5 号位是角色位, 6-10 号位是对应角色携带宠物位; 如果接受方全是宠物, 则从 1,2,3... 顺延放置.
- `character_id != 0 && pet_id == 0` 表示角色单位, `character_id != 0 && pet_id != 0` 表示玩家宠物单位, `character_id == 0 && pet_id != 0` 表示怪物单位, `character_id == 0 && pet_id == 0` 为非法单位.
- `mount_pet_id != 0` 表示当前单位挂载骑宠资源, `mount_pet_id == 0` 表示没有骑宠; 骑宠记录 UUID 不单独传递.
- 开战快照不通过 `CombatBattleStart` 传递宠物技能列表; 客户端按 `pet.yaml` 的技能槽展示战斗宠按钮, 提交时由 online 校验技能必须来自当前战斗宠技能槽.
- `CombatRoundActionReq` 是单位级出手消息, 每次只提交一个 `CombatUnitKey + action_type + action_id + target_key`; 角色首版只允许攻击或防御, 战斗宠首版只允许技能.
- `CombatBattleStartNotify` 只下发 `CombatBattleStart`; 回合号、倒计时、HP 和可操作状态由随后到达的 `CombatRoundPrepareNotify` 承载.
- `CombatRoundPrepareNotify` 对应旧版 `BP/BC/BA` 的 typed pb 表达, 包含当前回合号、server 时间、deadline、全场 `CombatUnitState`、可控单位 `CombatActionOption`、必须提交和已提交单位列表.
- `CombatRoundReadyNotify` 在每次合法出手后推送完整 ready 状态, 客户端据此刷新“已提交几/几”和按钮禁用状态.
- `CombatRoundResultNotify` 只返回已结算回合的 `intent_list`, `event_list`, `battle_finished` 和 `settlement`; 下一回合统一等待新的 `CombatRoundPrepareNotify`. `intent_list` 只表示本回合选择或由服务端默认填充的出手意图, `event_list` 使用 `event_id + parent_event_id` 表达攻击, 反击, 合击和状态触发链, 每个事件的 `effect_list` 按顺序承载 Damage, Guard, UnitAlive 等表现和状态变化. desktop 按 `event_id/effect_id` 顺序回放动画和状态变化, 多来源/多目标首版逐目标串行播放. `battle_finished=true` 时携带空奖励结算, HP 扣减不写回账号档案.
- `CombatCamp_Initiator=0` 表示战斗发起方, `CombatCamp_Defender=1` 表示被攻击方; 双方阵营都存在 `character_id != 0` 的角色或玩家宠物单位时推导为 PVP, 只有一方存在 `character_id != 0` 的单位时推导为 PVE.
- `CombatUnitAttribute` 不传等级字段, 调用方统一使用 `exp` 和配置侧规则推导等级.

## 核心模块

- `WindowController`: `MainWindow` 内部窗口行为 helper, 不作为 Autoload 暴露; 具体执行真实 OS 窗口控制.
- `TrayController`: 控制系统托盘图标和固定功能菜单.
- `SettingDialogController`: 控制托盘 `设置...` 打开的复古设置辅助面板, 使用独立 native Window; `全局` 分组标题后显示当前账号 aid, 启动自动登入时读取 `setting.login.server_url/email/password` 并通过 `AuthClient` 执行 login HTTP -> gateway TCP -> AccountRecord 完整联网登录, 登录凭据和手动登入按钮由 `OptionsDialogController` 的 `登入` 页维护, 登录成功后把服务端 `AccountRecord` 保存到 `GRecord` 并刷新角色 1-5 标签页; 切换 1-5 标签时显示对应槽位角色的 80% 向下站立动画, 下方显示 uuid, 昵称, 等级和在线状态, 同步激活主窗口中对应槽位的在线 game 场景, 并按槽位状态把窗口标题更新为 `设置-uuid:xxx-昵称-lv:xxx` 或 `设置-未创建角色`, 空槽可打开创建角色对话框选择 `isRole=true` 角色模板, 填写昵称并用地水火风滑条分配元素点数, 用体力/腕力/耐力/速度滑条分配基础状态点数, 已有角色可通过 `上线/下线` 按钮显式维护 online 在线状态, 上线由 online 写入角色最后登录时间戳并维护内存在线集合, 下线或账号离线由 online 写入角色最后登出时间戳; 设置页标签左对齐, 选中蓝底白字, 未选中和内容面板透明; 缩放滑动条直接控制主窗口尺寸并写回 `setting.window.scale`, 透明滑动条直接控制 `ContentRoot` 透明度并写回 `setting.window.opacity`, `调试` 直接控制主窗口调试边框并写回 `window.debug_border`, `隐藏石器` 直接控制主窗口显隐并写回 `setting.login.hide_stoneage`, `鼠标穿透` 直接控制主窗口点击穿透并写回 `setting.login.click_through`, `自动遇敌` 写回 UI 状态并在已登录时通知 `GTray` 同步 online, `战斗设置` 按钮打开战斗设置弹窗并维护 `setting.combat.character`, 其他控件只保存本地 UI 状态, 不启动本地业务模拟或外部自动化.
- `NetHttp`: 位于 `scripts/net/net.http.gd`, 封装通用 JSON HTTP POST, 负责 HTTPRequest 生命周期、JSON 编解码和网络错误文案; HTTP 状态码对应的业务语义交给上层客户端处理.
- `LoginClient`: 位于 `scripts/net/login.client.gd`, 基于 `NetHttp` 封装 `POST /api/login/emailSession`, 请求体为 `email/password`, 成功响应保存 `account/aid/connectTicket/ticketExpireTimestampMs/gatewayKey/gatewayAddr`.
- `GatewayClient`: 位于 `scripts/net/gateway.client.gd`, 使用 login 返回的 `gatewayAddr/connectTicket` 建立 TCP 连接, 按 24 字节小端包头发送 `AccountVerifyReq`, 再发送 `AccountRecordReq` 获取账号持久档案; 登录完成后保留心跳, 支持继续发送带地水火风元素和基础状态的 `CharacterCreateReq` 创建空角色槽, 支持 `CharacterOnlineReq/CharacterOfflineReq` 标记角色在线状态并由 online 写入上下线时间戳, 支持 `AutoEncounterSetReq`, `CombatRoundActionReq` 和 session_id=0 的战斗开始/回合结果推送.
- `AuthClient`: 位于 `scripts/net/auth.client.gd`, 编排 `LoginClient` 和 `GatewayClient`, 对设置/选项窗口只暴露完整联网登录成功或失败信号; 登录成功后 `GatewayClient` 会释放给 `GTray` 持有, 让战斗推送生命周期不依赖设置或选项窗口.
- `OptionsDialogController`: 控制托盘 `选项...` 打开的标签窗口, 第一页 `登入` 读取和写回 `setting.login.server_url/email/password`, 复用设置页输入框和按钮主题, 密码右侧提供显示/隐藏按钮, 并在密码下方提供手动 `登入` 按钮和登录状态显示; `关于` 页展示项目信息.
- `GMainWindow`: Godot Autoload 主窗口实例入口, 全局单例统一使用 `G` 前缀; 只保存 `MainWindow._ready()` 注册的真实主窗口实例, 不执行窗口初始化, 方便托盘和后续窗口相关模块直接通过 `GMainWindow.main_window` 访问主窗口.
- `GTray`: Godot Autoload 全局托盘流程入口, 全局单例统一使用 `G` 前缀; 通过 `GMainWindow.main_window` 读取 `TrayController` 和 `WindowController`, 处理账号登录完成后的主窗口显隐、角色上线/下线对应的 game 场景创建释放、角色标签激活和调试边框重绘; 登录成功后持有 `GatewayClient`, 同步自动遇敌开关, 接收 online 战斗推送并切入 `CombatScene`.
- `GTrayConfig`: Godot Autoload 全局托盘配置入口, 全局单例统一使用 `G` 前缀; 负责窗口状态、菜单字体大小、颜色主题、调试边框开关和设置窗口 UI 状态的读取与写回, 本地运行期 `tray.yaml` 缺失或 window/menu 不完整时从模板重建, `setting` 缺失或字段结构落后时会按当前模板补齐并保留可识别值, 旧 `window.scale` 会迁移为 `setting.window.scale`, 旧 `window.opacity` 会迁移为 `setting.window.opacity`, 旧 `battle_dialog` 会迁移为 `setting`, 模板缺失、字段类型错误或写回失败时直接 assert 暴露问题.
- `GCombatFormation`: Godot Autoload 全局战斗站位入口, 全局单例统一使用 `G` 前缀; 提供发起方和接受方各 10 个固定窗口坐标, 并按锚点 y 值计算绘制层级.
- `GMainWindowGuideDrawer`: Godot Autoload 主窗口调试辅助绘制入口, 全局单例统一使用 `G` 前缀; 绘制 17 条窗口对角辅助线、双方固定点位和坐标标签, 不新增绘制节点, 不参与鼠标命中和输入分发.
- `MainWindow`: 主场景控制器, 运行在 `main.window.tscn` 根节点实例上; 持有 `ContentRoot` 和 `WindowController`, 设置透明窗口, 把真实主窗口实例注册到 `GMainWindow.main_window` 后触发 `GTray` 初始化, 绘制可选的 2px 红色调试边框、窗口对角辅助线和双方固定点位下方居中坐标标注, 并替换子场景完成 `game` 切换.
- `GPetCalculator`: Godot Autoload 宠物属性计算入口, 全局单例统一使用 `G` 前缀; 位于 `GPB` 后, `GCfgMgr` 前, 初始化阶段只随机化 RNG, 具体创建和升级方法在调用时读取 `GCfgMgr.pet_config`; 提供 `create_pet(pet_id, level)`, `calculate_pet_hp(...)`, `calculate_pet_attack(...)`, `calculate_pet_defense(...)`, `calculate_pet_agility(...)` 和 `upgrade_pet(...)`, 统一生成 SavedBase/Raw, 换算战斗面板属性并处理宠物升级 Raw 累加.
- `GRecord`: Godot Autoload 运行期账号档案入口, 全局单例统一使用 `G` 前缀; 作为 `Node` Autoload 保存当前服务端 `AccountRecord` 和完整登录 session, 只允许在 HTTP + gateway + AccountRecord 流程成功后写入.
- `GPB`: Godot Autoload 协议入口, 指向 `proto/sa.pb.gd`, 运行期业务脚本优先通过 `GPB.AccountRecord`, `GPB.CharacterRecord`, `GPB.AssetIDRecord` 等名字访问 Godobuf 生成类型.
- `GameScene`: 游戏内容场景, 由 `MainWindow` 在角色上线成功后按槽位创建和缓存, 使用 `initialize(slot_index, character_record)` 注入的上线角色记录; 通过 `CharacterRecord.asset_id` 获取角色资源 ID, 再用 `CharacterFramePlayer` 按角色资源 100% 原始尺寸播放空手向下站立动画并显示角色信息; 自动遇敌由 `GTray` 同步给 online 并等待服务端推送开战.
- `Constants`: 集中定义项目配置文件路径、主窗口业务场景路径、窗口尺寸、调试边框参数、宠物和角色资源目录、动画播放默认参数和运行期 proto 枚举顺序数组. 宠物/角色 ID 范围、稀有度范围、方向、元素、动作和武器类型统一来自协议生成枚举; 因这些枚举参与 `const` 初始化, `Constants` 内部保留本地 `Proto` preload, 运行期调用方优先使用 `GPB`; 配置表字符串 key 不放在公共常量中, 只在对应配置解析或显示边界转换为枚举.
- `Share`: 集中放置跨模块复用的轻量工具函数, 包括配置字段读取、基础类型解析、资源 ID 范围判断和资源图集路径推导.
- `GCfgMgr`: Godot Autoload 全局入口, 全局单例统一使用 `G` 前缀; 位于 `GPetCalculator` Autoload 后启动, 在主场景前触发 `ConfigManager` 初始化, 并暴露 `petskill`, `pet_config`, `character_config`, `enemy_group_config` 和 `exp`.
- `ConfigManager`: 位于 `config/manager.gd`, 同时作为 `GCfgMgr` Autoload 和共享配置管理器, 集中提供 YAML 读取, `assets load -> config load -> config check -> assemble` 流程和共享配置实例.
- `AssetsConfig`: 位于 `assets/assets.gd`, 统一扫描 `assets/pet` 和 `assets/character`, 读取同 ID PNG 和 `.tpsheet`, 合成运行期 `id -> FrameTable` 索引; sprite 帧号只读取数字 `frameid`; 宠物和角色的 `.tpsheet` sprite 内联 offset 必须是 `[x, y]` 两项数组, 加载后会换算成 `TexturePackerFrame.anchor_position`; `FrameTable` 保存资源 ID 和 `frame_id -> TexturePackerFrame` 帧表; 宠物和角色 Entry 挂载 `FrameTable.frame_by_id` 引用, 不复制每帧数据.
- `ConfigPetSkill`: 缓存 `config/pet.skill.yaml` 的宠物技能配置, 提供 `get_ids()`, `has_id(skill_id)` 和 `get_by_id(skill_id) -> ConfigPetSkill.Entry`; 业务代码需要技能详情时通过 `GCfgMgr.petskill.get_by_id(skill_id)` 查询名称和描述.
- `ConfigPet`: 缓存 `config/pet.yaml` 的宠物主体配置, 提供宠物 ID 查询, `has_id(id)` 和 `get_by_id(id) -> ConfigPet.Entry`, 让业务代码可以按 ID 读取名称、稀有度、`Entry.attribute` 原始抗性/暴击/反击属性、原始成长配置、技能槽位、结构化 `direction_action_frames`, `frame_by_id` 和按需加载的 `atlas`; `skill_slots` 只保存技能 ID, `0` 表示空槽位, `load()` 校验单宠物 `skill` 槽位存在、非空、整数形态和宠物技能 ID 段, `check(GCfgMgr.petskill)` 校验非 0 技能槽位引用; `load()` 只读取 YAML, 严格校验单宠物 `attribute` 字段名和整数形态, 并校验 `growth` 基础四维加 SavedBase 最小随机偏移后仍大于 0, 基础四维由 `growth` 和后续公式计算, `assemble()` 消费 `AssetsConfig` 准备好的同 ID 帧表索引并把引用挂到 Entry.
- `ConfigPet.PlayInfo`: 宠物单个方向和动作组合的播放缓存, 只保存 `ids`; key 为 `Vector2i(direction, action)`, 由 `ConfigPet.Entry.get_play_info(direction, action)` 直接定位. 宠物显示位置由场景或控制器固定锚点决定, 不再由 `PlayInfo` 提供画布尺寸.
- `ConfigCharacter.PlayInfo`: 角色单个方向, 武器类型和动作组合的播放缓存, 只保存 `ids`; key 为 `Vector3i(direction, weapon, action)`, 由 `ConfigCharacter.Entry.get_play_info(direction, weapon, action)` 直接定位. 角色显示位置由场景或控制器固定锚点决定, 不再由 `PlayInfo` 提供画布尺寸.
- `ConfigCharacter`: 缓存 `config/character.yaml` 的角色配置, 提供 ID 查询和 `get_by_id(id) -> ConfigCharacter.Entry`; `load()` 解析 YAML, 严格校验 character 段、角色基础字段、`isRole` 类型和每个角色具备全部规定武器类型, 方向和动作, 再把每个 `(direction, weapon, action)` 作为 `direction_weapon_action_frames` 的 key; `assemble()` 消费 `AssetsConfig` 准备好的同 ID 帧表索引, 把 `frame_by_id` 引用挂到 Entry 并校验动作帧引用, `get_by_id()` 首次访问时按需懒加载 atlas.
- `FramePlayer`: 底层图集帧播放器基类, 位于 `scripts/animation/player.gd`; 只保存 atlas, 帧索引, 当前帧序列, speed 和 loop, 并负责 `_process()` 推进帧、`_draw()` 绘制 atlas region 和辅助线; 本节点局部原点就是动画锚点, 不直接读取宠物或角色配置, 也不保存业务画布尺寸.
- `PetFramePlayer`: 宠物专用播放器, 位于 `scripts/animation/pet.player.gd`; `play_pet(pet_id, direction, action, target_anchor_position)` 按宠物 ID 直接显示动作, 并把播放器节点放到调用方指定的目标锚点.
- `CharacterFramePlayer`: 角色专用播放器, 位于 `scripts/animation/character.player.gd`; `play_character(character_id, weapon, direction, action, target_anchor_position)` 按角色 ID, 武器, 方向和动作直接显示角色; 角色播放速度和循环使用默认动画常量.
- `WindowsClickThroughHelper`: 调用 Windows native helper, 对主窗口切换真实点击穿透.
- `ConfigEnemyGroup`: 缓存 `config/enemy.group.yaml` 的敌人组配置, 提供 ID 查询和 `get_enemy_group(id) -> EnemyGroupEntry` 给战斗场景复用; `load()` 严格校验 `enemyGroups` 字段、敌人组 ID、名称、数量范围、等级范围、捕获和宝宝概率、Boss/普通组规则以及 enemy 条目结构, `check()` 只校验 enemy 引用的宠物模板 ID 是否存在.
- `ConfigExp`: 缓存 `config/exp.yaml` 的经验等级配置, YAML 每级只声明累计总经验上界 `max`, 加载时派生运行期 `min_exp`; 提供 `get_level(total_exp)`, `get_level_min_exp(level)`, `get_next_level_total_exp(total_exp)` 和 `is_max_level(total_exp)`; 经验参数都是累计总经验, 最高级没有下一等级时返回 `-1`, 迁移期兼容战斗工厂可用 `get_level_min_exp(level)` 写入能推导出指定等级的最低总经验.
- `CombatScene`: 战斗内容模块脚本, 位于 `scripts/scene.combat.gd`, 消费 online 下发的 Start/Prepare/Ready/Result 战斗推送展示开战单位、HP、回合号、倒计时、可选动作和文字事件日志, 并把每个单位出手作为独立 `CombatRoundActionReq` 提交; 收到 battle_finished 结果后停留 2 秒自动返回游戏页.
- `CombatFormation`: 位于 `scripts/combat/combat.formation.gd`, 通过 `GCombatFormation` Autoload 暴露; 按固定窗口坐标计算发起方和接受方各 10 个战斗站位, 并按锚点 y 值计算绘制层级.

## 序列帧播放流程

`FramePlayer` 位于 `scripts/animation/player.gd`, 只负责播放已经解析好的帧号序列. 宠物入口由 `PetFramePlayer` 提供, 角色入口由 `CharacterFramePlayer` 提供; 两个具体播放器负责读取对应配置和校验动作参数, 再把 atlas, `frame_by_id` 和 `PlayInfo.ids` 注入底层 `FramePlayer`.

```mermaid
flowchart TD
    A[调用方请求播放] --> B{入口类型}

    B -->|宠物测试页| C[FramePlayer.play]
    B -->|角色测试页| D[FramePlayer.play]
    B -->|战斗单位| E{CombatScene 根据 id 判断资源类型}

    E -->|宠物 ID| F[PetFramePlayer.play_pet]
    E -->|角色 ID| G[CharacterFramePlayer.play_character]
    E -->|未知 ID| X[push_error 并跳过单位]

    F --> H[GCfgMgr.pet_config.get_by_id]
    G --> I[GCfgMgr.character_config.get_by_id]

    H --> J[pet_entry.get_play_info direction, pet_action]
    I --> K[character_entry.get_play_info direction, weapon, character_action]

    J --> C
    K --> D

    C --> L[重置底层播放序列]
    D --> L

    L --> M[注入 atlas]
    M --> N[注入 frame_by_id]
    N --> O[注入 frame_ids = play_info.ids]
    O --> P[设置 speed / loop]
    P --> Q[frame_index = 0]
    Q --> R[elapsed = 0]
    R --> S[playing = true]
    S --> T[queue_redraw]

    T --> U[Godot 每帧调用 _process delta]
    U --> V{playing 且 frame_ids 非空 且 speed > 0}
    V -->|否| U
    V -->|是| W[elapsed += delta]
    W --> Y[frame_time = 1 / speed]
    Y --> Z{elapsed >= frame_time}
    Z -->|否| AA[等待下一帧]
    AA --> U

    Z -->|是| AB[elapsed -= frame_time]
    AB --> AC[frame_index += 1]
    AC --> AD{frame_index 越界}
    AD -->|否| AE[queue_redraw]
    AE --> AF[_draw 绘制当前帧]

    AD -->|是, loop=true| AG[frame_index = 0]
    AG --> AE

    AD -->|是, loop=false| AH[frame_index = 最后一帧]
    AH --> AI[playing = false]
    AI --> AE

    AF --> AJ{atlas 存在且 frame_ids 非空}
    AJ -->|否| AK[不绘制]
    AJ -->|是| AL[frame_id = frame_ids frame_index]
    AL --> AM[frame = frame_by_id frame_id]
    AM --> AN{frame 存在}
    AN -->|否| AK
    AN -->|是| AO[frame_position = -frame.anchor_position]
    AO --> AP[frame_rect = Rect2 frame_position, frame.region.size]
    AP --> AQ[draw_texture_rect_region atlas, frame_rect, frame.region]
    AQ --> AR{show_guides}
    AR -->|是| AS[绘制 anchor / frame 辅助线]
    AR -->|否| U
    AS --> U
```

- `frame_index` 是当前播放到序列里的下标, 不是资源帧 ID.
- `frame_ids[frame_index]` 才是真正的 `frame_id`.
- `frame_by_id[frame_id]` 找到的是 `TexturePackerFrame`, 里面包含图集裁剪区域 `region` 和裁剪帧内部锚点 `anchor_position`.
- 宠物和角色侧 `PlayInfo` 都只保存帧号顺序; 外部场景或控制器直接把对应播放器放到目标锚点.
- 真正显示当前帧的是 `draw_texture_rect_region()`, 它从同一张 atlas 中裁出当前帧区域绘制.
- `FramePlayer` 的局部原点就是动画锚点, `-frame.anchor_position` 用来让裁剪帧内部锚点落到本节点原点, 避免不同裁剪尺寸导致动画抖动.

## 测试场景

- `tests/test_pet_offsets.tscn`: 独立同类宠物偏移播放测试页, 不是主流程场景; 调试时可通过运行当前场景、`--scene` 参数或临时设为 `project.godot` 的 `run/main_scene` 启动.
- 运行方式: 在 Godot 中打开该场景后运行当前场景, 或使用 `--scene res://tests/test_pet_offsets.tscn` 启动, 默认选择 `40001` 同类组, 同屏显示 `4000101` 到 `4000106`.
- 该测试场景启动时会临时恢复普通可调整窗口, 关闭桌宠透明、无边框和置顶标志, 避免沿用主项目的小透明桌宠窗口.
- 控制项: 同类组选择、`attack/faint/hurt/defense/stand/walk/attackShort` 动作、8 个方向、播放/暂停、上一帧/下一帧、动作上/下、方向左/右、循环、辅助线和 frame/anchor_position/region 信息; 键盘方向键左右切方向, 上下切动作.
- 验证重点: 同类宠物同屏同步播放时, 每个宠物的锚点辅助线应稳定, 用于对比相似宠物的每帧 `anchor_position` 是否能修正动画抖动.
- `tests/test_character_offsets.tscn`: 独立角色偏移播放测试页, 不作为默认启动场景.
- 运行方式: 在 Godot 中打开该场景后运行当前场景, 或使用 `--scene res://tests/test_character_offsets.tscn` 启动, 默认选择 `100001` 角色组, 同时显示 `1000011/1000012/1000013/1000014` 四个颜色变体.
- 控制项: 角色组选择、武器类型选择、`attack/wave/faint/hurt/defense/sad/angry/sit/stand/throw/nod/walk/happy` 动作、8 个方向、播放/暂停、上一帧/下一帧、循环和辅助线; 方向键左右切换方向, 上下切换动作.
- 验证重点: 2x2 四角色同步播放时, 同组不同颜色的锚点辅助线应稳定且动作节奏一致, 用于观察合并后的角色 `anchor_position` 是否能修正动作抖动.
- 站位规则: 战斗站位当前使用固定窗口坐标; `position_index=0-9` 按顺序映射到配置说明中的 1-10 号点位. 发起方 1-5 是角色位, 6-10 是对应携带宠物位; 接受方如果全是宠物, 则从 1 号位开始顺延.

## 测试清单

- 打开 Godot 4.6 项目, 确认 MiniYAML 编辑器插件已启用, TexturePacker 编辑器插件未启用.
- 确认运行后不会生成 `*.sprites/`、`*.tres` 或 `*.tpsheet.import` 批量导入产物.
- 确认 `project.godot` 中 Autoload 顺序为 `YAML` 在前, `GPB` 随后, `GPetCalculator`, `GCfgMgr`, `GTrayConfig`, `GRecord`, `GCombatFormation`, `GMainWindowGuideDrawer`, `GMainWindow` 和 `GTray` 再随后; 运行主场景和测试场景时, 业务脚本通过 `GPB` 访问协议类型, 通过 `GPetCalculator` 生成宠物 SavedBase/Raw 和战斗面板属性, 通过 `GCfgMgr` 读取已初始化的配置 Entry 和经验配置, 设置窗口完整联网登录成功时通过 `GRecord` 保存 session 和服务端 `AccountRecord`, 游戏流程消费 `GRecord.account_record`, `CombatScene` 通过 `GCombatFormation` 读取战斗固定站位, `MainWindow._draw()` 通过 `GMainWindowGuideDrawer` 绘制窗口辅助线和坐标标注, `MainWindow._ready()` 把真实主窗口实例注册到 `GMainWindow.main_window`, 窗口行为和窗口内容切换通过 `MainWindow` 控制, 托盘配置通过 `GTrayConfig` 读取 `tray.yaml`, 托盘流程通过 `GTray` 从 `GMainWindow.main_window` 获取主窗口后初始化并响应托盘请求.
- 确认 `GCfgMgr` 启动时触发 `ConfigManager`, `ConfigManager` 按 `assets load -> config load -> config check -> assemble` 初始化配置管理器; `AssetsConfig` 先扫描同 ID PNG 和 `.tpsheet`, 读取 `.tpsheet` sprite 内联 offset, 建立运行期 `id -> FrameTable` 索引; `ConfigPetSkill.load()`, `ConfigPet.load()`, `ConfigCharacter.load()` 和 `ConfigExp.load()` 只读取 YAML, 宠物技能槽位在 `ConfigPet.check(GCfgMgr.petskill)` 阶段校验, 宠物和角色 Entry 在 assemble 阶段挂载 `FrameTable.frame_by_id` 并校验动作帧引用; `AssetsConfig` 和 Entry 共享同一批帧表引用.
- 确认 `ConfigPetSkill` 能按 ID 返回结构化 `ConfigPetSkill.Entry`, 宠物技能 ID 使用 `9000001-9999999` 资产段, `GCfgMgr.petskill.get_by_id(9000002)` 返回“攻击”, `GCfgMgr.petskill.get_by_id(9000003)` 返回“防御”.
- 确认 `ConfigPet` 能按 ID 返回结构化 `ConfigPet.Entry`, 包含名称、稀有度、`Entry.attribute` 原始属性、原始成长配置、技能槽位、结构化 `direction_action_frames`, `frame_by_id` 和按需加载的 `atlas`; 技能详情应通过 `skill_slots` 中的非 0 技能 ID 调用 `GCfgMgr.petskill.get_by_id(skill_id)` 查询; 单宠物 `skill` 必须存在且为非空数组, 槽位必须是整数形态, 值只能是 `0` 或合法宠物技能 ID 段, 在 ID 段内但未定义的技能由 `ConfigPet.check(GCfgMgr.petskill)` 暴露; 单宠物 `attribute` 固定接受 `poisonResist`, `paralysisResist`, `sleepResist`, `stoneResist`, `drunkResist`, `confusionResist`, `critical`, `counter` 且不允许未知字段; `growth.baseVital/baseStr/baseTough/baseDex` 加 SavedBase 最小随机偏移后必须仍大于 0; 基础四维不再从 `attribute` 范围读取, 后续由 `growth` 和公式计算; YAML 字符串方向和动作在加载后应转换为 `Direction` 和 `PetAction` 枚举 key, 且每个宠物必须补齐全部规定方向和宠物动作.
- 确认 `ConfigCharacter.load()` 会暴露 character 段、角色基础字段、`isRole` 类型和动作帧表结构错误; 确认 `ConfigCharacter.Entry.get_play_info(direction, weapon, action)` 能通过 `Vector3i(direction, weapon, action)` 直接定位并返回只含帧号顺序的 `PlayInfo`; 配置完整性和动作帧引用在 `load()` 与 `assemble()` 阶段暴露, 播放器只消费 Entry 图集, 帧表和 `PlayInfo.ids`.
- 确认 `ConfigExp.load()` 会暴露 `levels` 段缺失、等级缺失或超出协议范围、出现废弃 `min` 字段、缺少 `max`、`max` 非整数、`max` 非严格递增以及派生经验区间反向等配置错误; 确认 `GCfgMgr.experience.get_level(0) == 1`, `GCfgMgr.experience.get_level(2) == 2`, `GCfgMgr.experience.get_level_min_exp(2) == 2`, `GCfgMgr.experience.get_next_level_total_exp(0) == 2`, `GCfgMgr.experience.get_level(1224160000) == 140`, 最高级 `get_next_level_total_exp()` 返回 `-1`, 且 `is_max_level()` 返回 `true`.
- 确认 `GPetCalculator.create_pet(pet_id, level)` 返回 `saved_base_vital/saved_base_str/saved_base_tough/saved_base_dex/raw_vital/raw_str/raw_tough/raw_dex`; `calculate_pet_hp(...)`, `calculate_pet_attack(...)`, `calculate_pet_defense(...)` 和 `calculate_pet_agility(...)` 分别返回对应面板整数值; `upgrade_pet(..., 0, ...)` 返回原 Raw, 正数升级次数返回累加后的 Raw.
- 确认宠物和角色播放数据分别通过 `ConfigPet.Entry.get_play_info()` 和 `ConfigCharacter.Entry.get_play_info()` 获取对应 `PlayInfo`; `PetFramePlayer.play_pet()` 和 `CharacterFramePlayer.play_character()` 负责按业务 ID 播放, 底层帧序列交给 `FramePlayer.play()`; `FramePlayer` 只作为公共底层序列帧播放器.
- 确认 `ConfigEnemyGroup.load()` 会暴露敌人组表内字段、范围、Boss/普通组和 enemy 条目配置错误; `CombatBattleStartFactory` 仅作为迁移期兼容工具保留, `CombatScene` 只消费外部开战快照并展示其中的单位.
- 打开 `tests/test_pet_offsets.tscn`, 验证 `4000101` 到 `4000106` 同类宠物同屏显示; 切换 `attack/faint/hurt/defense/stand/walk/attackShort` 和 8 个方向, 使用按钮或键盘左右切方向、上下切动作, 验证全部宠物同步更新且锚点稳定.
- 打开 `tests/test_character_offsets.tscn`, 切换角色组、武器类型、`attack/wave/faint/hurt/defense/sad/angry/sit/stand/throw/nod/walk/happy` 和 8 个方向, 验证四个颜色变体同步播放且锚点稳定; 使用键盘右键按 `upleft -> up -> upright -> right -> downright -> down -> downleft -> left` 循环切方向, 左键反向循环, 上下切动作, 验证按钮状态和动画同步更新.
- 在宠物偏移测试页开启辅助线, 验证当前 frame id、anchor_position 和锚点辅助线显示正常; 在角色偏移测试页开启辅助线, 验证锚点辅助线和当前帧矩形显示正常.
- 需要修正宠物锚点时, 修改对应宠物 `.tpsheet` sprite 的 `offset: [x, y]` 字段; 运行期会换算成 `anchor_position`, 修改后通过宠物偏移测试场景确认锚点稳定.
- 需要修正角色锚点时, 修改对应角色 `.tpsheet` sprite 的 `offset: [x, y]` 字段; 运行期会换算成 `anchor_position`, 修改后通过角色偏移测试场景确认锚点稳定.
- 运行主场景, 确认窗口最大为 `800x600` 透明无边框窗口, 未登录时 `ContentRoot` 为空且根 viewport 保持透明背景.
- 运行主场景, 切换到 GoLand 或其他普通应用窗口后, 确认主桌宠窗口仍保持在上层.
- 运行主场景, 打开 `托盘 -> 选项... -> 登入`, 确认地址、邮箱和密码来自 `setting.login.server_url/email/password`, 修改后会即时写回 `tray.yaml`; 点击密码右侧 `👁` 按钮可显示或隐藏密码; 点击密码下方 `登入` 后确认 login HTTP 成功, gateway TCP `AccountVerifyReq` 成功, `GRecord.login_session` 包含 `aid/connectTicket/gatewayAddr/heartbeatSession/accountRecord`, `GRecord.account_record` 是服务端 `AccountRecord`, `设置... -> 主控 -> 全局` 分组下方 `角色` 标签页切换 1-5 标签时显示对应槽位角色的 80% 向下站立动画, 下方显示 uuid, 昵称, 等级和在线状态, 已有角色槽位标题显示 `设置-uuid:xxx-昵称-lv:xxx`, 空槽标题显示 `设置-未创建角色`, 空槽可通过创建角色对话框填写昵称, 用滑条分配地水火风元素和体力/腕力/耐力/速度基础状态, 并在元素剩余点数和状态剩余点数都为 0 后请求服务端创建, 创建后保持离线, 已有角色可点击 `上线/下线` 显式发送角色在线标记请求, 且不会创建本地记录文件.
- 重启主场景后确认 `setting.login.auto_login=true` 时会使用 `setting.login` 中的明文开发凭据自动请求 login HTTP, 成功后只准备主窗口外壳和 gateway 会话, 不自动创建 `game.tscn`; login 服务未启动时应显示登录失败且不显示主透明业务窗口.
- 打开 `托盘 -> 设置... -> 主控`, 勾选和取消 `全局` 第一行左侧的 `调试`, 验证 2px 红边、两组窗口对角辅助线和双方固定点位序号坐标标注立即显示或隐藏, 且 `tray.yaml` 中 `window.debug_border` 被同步修改.
- 角色上线并显示对应 `game.tscn` 后按住窗口范围内空白区域拖动, 验证整个透明窗口移动; 点击 game 按钮、输入框或其他控件时不触发窗口拖拽; 关闭 `调试` 后仍可拖拽.
- 角色上线并显示对应 `game.tscn` 后通过 `设置... -> 主控 -> 全局` 中 `隐藏石器` 下方的缩放滑动条切换缩放, 验证 `100%` 时真实窗口为 `800x600`, `50%` 时约为 `400x300`, 且窗口以中心为锚点缩放, 角色、文本和页面控件一起缩放.
- 角色上线并显示对应 `game.tscn` 后通过 `设置... -> 主控 -> 全局` 中 `缩放` 下方的 `透明` 滑动条切换透明度, 验证游戏文本、角色动画和 `ContentRoot` 当前页面整体同步变透明, 且调试红框、窗口对角辅助线和双方固定点位标注不随内容透明度变淡.
- 角色上线并显示对应 `game.tscn` 后开启自动遇敌, 验证 `setting.combat.auto_encounter` 会写回本地配置并同步 `AutoEncounterSetReq`; 等待 online 下发 `CombatBattleStartNotify` 后进入战斗页, 收到 `CombatRoundPrepareNotify` 后刷新回合号、中心数字倒计时、HP、可选动作和 ready 状态, 验证倒计时 `100/99/10/9/0` 使用 `assets/combat/time.tpsheet` 的正确数字帧且 `0` 使用 `8803`; 未勾选自动战斗时选择角色攻击/防御和战斗宠技能后分别发送单位级 `CombatRoundActionReq`; 勾选自动战斗时验证第一回合按已勾选的首次动作提交角色或宠物动作, 其他回合按一般动作提交; 已在当前回合且尚未提交时再勾选自动战斗, 验证当前无 Result 动画时立即按当前回合设置提交, Result 动画播放中则等动画结束并应用下一回合 Prepare 后再提交; 收到 `CombatRoundReadyNotify` 后刷新已提交状态, 收到 `CombatRoundResultNotify` 后按 `event_list.effect_list` 显示事件日志, 播放走到目标站位周围最近 60px 攻击点、全场存活单位朝向攻击者、攻击/防御/受伤、攻击者离开攻击点时其他单位复位、回站位和倒下动画, 并在命中点更新 HP; 战斗结束后验证 2 秒自动回到当前激活且仍在线的角色 game 场景.
- 运行主场景, 验证启动后系统托盘图标出现, 右键菜单可打开且只显示 `设置...`, `选项...` 和退出; 点击 `设置...` 后确认设置窗口显示近似参考图的复古两栏面板, 选择 `角色` 的已有槽位时标题为 `设置-uuid:xxx-昵称-lv:xxx`, 选择空槽位时标题为 `设置-未创建角色`, 切换到 `战况/脚本` 时标题恢复为 `设置`; `全局` 标题后显示 `aid`, `调试` 复选框位于 `全局` 第一行左侧, 缩放滑动条位于 `隐藏石器` 下方, `透明` 滑动条位于 `缩放` 下方, 且 `鼠标穿透` 位于 `隐藏石器` 右侧.
- 运行主场景, 打开 `设置... -> 主控`, 点击 `战斗设置` 按钮后确认弹出标题为 `战斗设置` 的独立窗口; `人物设置` 页展示人物动作、宠物动作设定、贫血设置和自动复活设定, 人物动作第一列包含攻击、防御、使用精灵、使用魔法和逃跑, 选择 `使用魔法` 后第二列切换为五个装备精灵位置, 宠物首次动作和一般动作下拉框使用当前战斗宠技能并默认选中第一个技能, 贫血设置中对象/宠物百分比滑动条范围为 0-100, 修改复选框、下拉框、滑动条和数值框后关闭重开, 验证 `tray.yaml` 中 `setting.combat.character` 已写回并恢复.
- 运行主场景, 勾选 `设置... -> 隐藏石器` 后确认主窗口最小化隐藏, 且不会改变 `setting.login.click_through` 对应的鼠标穿透状态, `tray.yaml` 中 `setting.login.hide_stoneage` 写回为 `true`; 取消勾选后确认主窗口恢复显示, 缩放、透明度和 `setting.login.click_through` 对应的鼠标穿透状态仍按当前配置值生效, 且 `hide_stoneage` 写回为 `false`.
- 运行主场景, 修改 `设置...` 窗口中的标签页、其他复选框、下拉框和数值框, 以及 `选项... -> 登入` 中的文本输入, 验证 `tray.yaml` 的 `setting` 会即时写回; 关闭窗口并重新打开后确认控件状态恢复.
- 使用旧版无 `setting` 但含 `battle_dialog` 的本地 `tray.yaml` 启动, 验证原有 `window/menu` 设置保留, 且程序会迁移为当前 `setting` 默认字段并保留可识别值.
- 运行主场景, 修改 `tray.yaml` 的 `window.position`, `setting.window.scale`, `setting.window.opacity`, `window.debug_border`, `menu.font_size/colors`, `setting.login.server_url/email/password`, `setting.login.auto_login` 或 `setting.login.click_through` 后重启, 验证窗口状态、`选项... -> 登入` 登录配置、自动登入、`setting.login.hide_stoneage` 显隐状态、鼠标穿透状态、菜单样式、调试红边开关和设置/选项窗口控件状态按配置生效; 所有托盘菜单项不受配置隐藏影响.

## 待改进项

- `1000021/1000022/1000023/1000024` 角色组的 `unarmed attack` 需要后续单独适配. 当前四个颜色变体的空手攻击帧数量和帧序列不同, 在四角色同步测试页中不能直接按同一动作节奏判断偏移稳定性. 后续可在测试页支持按角色组屏蔽特定动作, 或为该组增加动作别名/专用播放规则.
- 后续新增角色资源时, 需要同步补齐 `config/character.yaml` 的角色配置表和动作帧映射; 需要修正锚点时在 `.tpsheet` sprite 中补充内联 offset, 并通过角色偏移测试场景校验后再纳入可选角色组.
