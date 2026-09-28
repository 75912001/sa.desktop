# sa.desktop
sa 桌面版

## 项目定位

地图编辑器的 NPC「挑战」选项可配置胜利后整队传送的地图 ID 与坐标; 仅该选项发起的战斗获胜时生效. 任务编辑器继续配置任务挑战与战斗胜利条件, 不维护胜利传送目标.

`sa.desktop` 是 Windows-only Godot 4.6 桌面宠物客户端. 第一版目标是实现类似 QQ 宠物的桌面挂机体验: 宠物平时以小透明窗口在桌面上播放动作, 可拖拽移动, 可停靠屏幕边缘, 并通过系统托盘管理窗口行为.

## Windows Godot 桌面宠物 MVP

### MVP 范围

- 主运行场景为 `scenes/main.window.tscn`. `MainWindow` 启动后准备主透明窗口和系统托盘; 角色上线后按槽位缓存业务场景, `CharacterWindowManager` 将最小在线槽位挂到主窗口、其余槽位挂到独立原生窗口, 不重建场景和网络连接. 登录只接管 gateway, 不自动加载 `game.tscn`.
- `CharacterCreateRes` 只返回新创建的完整 `CharacterRecord`, 不重复返回客户端已知的 `AccountRecord`, 也不返回仅由服务端持久化维护的 `used_uuid`. 由于当前 gateway 包头 `SessionID` 固定为 0, 客户端同一时间只允许一个角色创建请求, 本地暂存请求槽位; 成功响应到达后校验角色记录并替换对应空槽, 其他账号档案字段保持不变.
- 第一版不再维护本地记录文件, 客户端不创建本地默认账号或角色记录; 必须先完成联网登录, 角色和宠物初始数据由 server/online 在用户显式 `CharacterCreateReq` 中初始化, 桌面端只把服务端 `AccountRecord` 缓存在本次运行内存中; 窗口位置、缩放、透明度和穿透状态统一保存到本地运行期 `tray.yaml`.
- 每个在线角色使用最大 `640x480` 的透明无边框独立窗口. 最小在线槽位复用主窗口, 其余槽位创建独立原生窗口; 1-5 标签只聚焦对应角色窗口.
- `MainWindow` 启动时会同步创建系统托盘入口. 托盘菜单只管理主窗口、设置窗口入口和选项窗口入口, 不依赖宠物控制器.
- 宠物按原始资源大小显示, 默认播放待机动画, 并支持随机挂机动作.
- 支持桌面拖拽, 释放后靠近屏幕边缘时自动吸附.
- 支持系统托盘常驻、完整联网登录、1-5 号角色创建/上线/下线和多角色页面切换. 每个有效角色槽位独立显示自动遇敌/自动战斗开关; 多个在线角色分别缓存 game/combat 场景, 当前标签只决定显示目标, 不影响后台角色继续遇敌、战斗和自动提交. 快速战斗和详细战斗策略按角色 UUID 保存在本地 `setting.combat.characters`, 组队/决斗只保存在 online 当前登录会话且重新登录后默认关闭.
- 缩放和透明度都使用设置窗口滑动条控制, 最小 `10%`, 最大 `100%`; 缩放会改变真实主窗口尺寸, `100%` 对应 `640x480`, 调整时以当前窗口中心为锚点.
- 支持开关式鼠标穿透, 开启后通过设置窗口恢复可点击.

第一版不实现完整背包, 技能, 完整战斗数值, 多宠物同时管理和外部游戏自动化. 道具页只提供从配置选择道具和数量后提交现有GM增加命令的调试入口, 不承担普通道具背包操作; 人·宠角色详情按协议容量显示30个随身物品位置, 按装备 UUID 升序显示背包装备, 空余位置保留原版背景板. 当前开放武器位 r2c1, 胸甲位 r2c2, 头盔位 r1c2, 盾牌位 r2c3, 腰带位 r3c2, 靴子位 r3c3, 首饰位1 r1c1和首饰位2 r1c3. 背包装备可双击或拖到合法部位完成装备或替换, 已装备物品可双击或拖到空背包格卸下. 六类首饰共用两个首饰位且禁止同类型同时穿戴. 双击首饰按同类型替换, 空位, 首饰位1的顺序选择部位; 双击其他已开放装备固定选择各自部位. 鼠标悬停装备时在独立 native 动态面板中显示图像、名称、实例固化词条及配置 `[min,max]`, 面板可越出设置窗口但会限制在当前屏幕内, 当前格使用循环闪烁的绿色描边. 其中多宠物同时管理指多个权威宠物档案的并行业务操作, 不限制图鉴按配置系别浏览宠物. MVP 的重点是先跑通透明窗口, 托盘, 账号和角色展示闭环.

### 资源管线

现有资源继续作为源数据使用, 不重新生成或复制 PNG.

共享游戏配置通过`./cp.config.from.server.sh`从`SERVER_CONFIG_DIR`指向的server `config/`单向同步, 可复制文件以脚本的`SYNC_CONFIG_FILES`为准. `character.yaml`、`character.sprite.yaml`、`enemy.group.yaml`、`task.yaml`、`reward.yaml`、`技能.yaml`、`商店.yaml`、8个`道具.武器.<类型>.yaml`和7个`item.equipment.<类型>.yaml`由对应编辑器按C/S分别生成, 不从server复制到客户端. 客户端只校验自身资源, PNG、`.tpsheet`和frame完整性不由server校验.

Godot编辑器是上述运行时同步流程的明确例外: `make_ai`从RAW只生成server运行配置; `make_character`、`make_pet`、`make_enemy`、`make_task`、`make_weapon`和`make_armor`从各自RAW生成server/client运行配置, 生成后不能再用server文件覆盖客户端版本.

原版合成素材集中保存在`config.raw/道具.素材.yaml`. 当前目录包含34个素材系、509条记录: 461条`type=16`基础/状态/稀有素材, 以及48条`type=11, acode=By`镶嵌宝石. 石、木、骨、牙、皮、爪、贝壳、壳、线、花、黏土、鳞、叶、水晶的11-20级共140条保留原版证据并处于草稿状态, 未进入当前83个唯一资源帧的素材图集. 两端`config/道具.素材.yaml`当前仅包含120条已发布素材, 统一引用`assets/item/道具.素材.png/.tpsheet`. `config.raw/item.other.yaml`仍保留这140条的旧普通道具归属, 以便草稿阶段维持现有运行时现代ID; 待这些草稿发布时再与合成目录引用一并迁移. `config.raw/item.synthesis.rule.yaml`保存当前合成资料采用的原版规则子集, `config.raw/item.synthesis.original.yaml`保存11271条原版道具证据, 均为只读基准. `config.raw/item.synthesis.catalog.yaml`是合成编辑器维护的当前有效源, 使用现代ID保存6254条配置、5585种产物资格、规则和状态. 服务端`config/item.synthesis.yaml`只由编辑器或离线工具导出已发布记录, 不加载旧ID或运行时映射表. 普通道具、素材、货币和装备是同级分类; 货币固定使用`3490000-3499999`, 由`item.currency.yaml`独立维护.

`config.raw/pet.synthesis.correction.yaml`由8.0 `enemy1.txt`和`enemybase.txt`确定性生成, 把当前490种宠物逐条关联到加工原子修正证据: 300种能对应8.0模板, 其中291种共1399组修正、9种明确无修正; 其余190种后续宠物标记为`unmapped`, 不猜测修正值. 该表当前是后续合成编辑器和宠物加工入口的数据源, 尚未进入客户端运行期加载.

2026-09-09资源审计按`item.synthesis.original.yaml`的1116个唯一帧, 对资源工作区的正式`已合成精灵集`和`原资源`进行联合核对: 已覆盖1101帧, 缺失`397004-397018`共15帧. 草稿分析目录存在同号候选, 但画面语义与对应的公仔身体、手、头记录不能可靠对齐, 因此不纳入正式资源. 缺失图片不影响合成资格、原子累计、候选匹配、随机选择或服务端结算; 只影响这15帧对应道具的客户端图标展示和正式资源发布, 在核对完成前不得用同号图片或相近图片替代.

地图唯一工作区位于`map/`. 现有地图是只读原图; `make_map`仅编辑100000-200000的新地图. 新图可通过`裁剪新图`按预览范围缩小尺寸并平移出生点、实体、BGM标记、同地图传送落点和遇敌区域, 操作支持撤销. 草稿和已发布是地图状态: 点击`保存`会写入`map/maps/<map_id>`、`map.catalog.json`和遇敌配置; 已发布地图还会同步更新`map/published/maps/<map_id>`及`../server/config/scene/<map_id>.yaml`. 将地图状态改为已发布时也会生成运行配置. 客户端和服务端运行时只加载已发布新图, 原图与草稿仅供编辑器使用; 服务端场景配置包含阻挡、全地图默认遇敌、矩形区域覆盖规则、NPC功能选项和传送. 区域可指定独立敌人组或关闭遇敌, 区域外沿用全地图规则, 区域不允许重叠. 两端均在下次重启后使用发布结果. 同步后的 `enemy.group.yaml` 仅用于任务挑战形象的成员校验和等级展示, 出怪与战斗规则仍由服务端负责.

- `assets/pet/人龙系.利则诺顿.277.png`: 宠物图集, 文件名格式为 `{系别}.{宠物名}.{sprite_id}.png`.
- `assets/pet/人龙系.利则诺顿.277.tpsheet`: TexturePacker 图集切帧数据, 与 PNG 使用相同基名.
- `assets/character/吉米.1000005.png`: 角色图集, 文件名格式为 `{角色名}.{角色ID}.png`.
- `assets/character/吉米.1000005.tpsheet`: 角色 TexturePacker 图集切帧数据, 与 PNG 使用相同基名.
- `assets/character/吉米.左迪洛斯.4000338.png/.tpsheet`: 同名角色共用骑宠资源, 文件名格式为 `{角色名}.{骑宠名}.{petID}`.
- `assets/character/吉米.1000000.布林帖斯.4000322.png/.tpsheet`: 颜色专属骑宠资源, 文件名格式为 `{角色名}.{角色ID}.{骑宠名}.{petID}`.
- `assets/common/战场.png/.tpsheet`: `common/战场` 通用精灵资源分类, 同基名 PNG 和 TexturePacker 切帧数据组成一组图集; `common.sprite.yaml` 必须显式填写完整相对路径. 该图集同时包含白色普通伤害、红色暴击伤害、绿色HP恢复和黄色MP恢复四组数字帧, 每组按0-9顺序排列.
- `assets/common/战场.击中.png/.tpsheet`、`战场.技能.png/.tpsheet` 和 `状态.png/.tpsheet`: 分别提供受击、技能和状态类通用精灵帧.
- `assets/common/宠物.图鉴.png/.tpsheet`: 宠物静态图鉴共享图集, 与其他通用资源一起扫描并复用同一帧表; `config/pet.yaml` 的 `bestiary` 字段直接引用其中的 frame ID, 每张图鉴保持 `96x104` 原始尺寸展示.
- `assets/npc/*.png/.tpsheet`: 任务等界面使用的独立静态 NPC 图集, 由 `AssetsConfig` 扫描并按全目录唯一 frame ID 索引, 不依赖地图运行包的 NPC atlas.
- `assets/item/*.png/.tpsheet`: 道具、素材、货币、武器和装备图集, 各自配置使用相对 `assets` 的 `item/...` 无扩展名路径引用; 缺少图集或帧会阻止启动, 未被配置引用的图集和帧会汇总报告.
- `scenes/asset.panel.tscn`: 最小显示尺寸 `720x440` 的内嵌资产面板, 使用 Godot 原生 Control 和深灰金色主题; 根 Control 不绘制额外背景或外边距, 内部页签直接贴合角色序号页, 页签统一使用 16 号字、左右 6px 和上下 3px 内容边距; `人·宠` 页固定显示角色首项及随身宠物, 右侧按角色或宠物切换只读详情并播放对应真实站立动画, 动画始终保持 100% 原始比例, 超出预览区域时不缩小也不裁切, 不依赖截图底图; 人物、随身宠物和仓库宠物立绘均可在点击实际绘制范围后按八方向顺时针旋转一次; `道具` 页从 `ConfigItem` 选择道具和数量后提交现有GM增加命令; `图鉴` 页按 `config/pet.yaml` 声明顺序在左侧显示可独立展开或收起的宠物系别, 子节点只显示按稀有度着色的宠物名称, 右侧按需显示选中宠物的配置资料, 并可选择普通至神话品阶及1-140级目标等级后提交现有GM增加宠物命令, 不单独显示系别和稀有度, 宠物名称显示在宠物展示框右侧, 地水火风数值位于名称下方; 图鉴选择攻击、倒地、受伤、防御、站立或行走动作后立即从第一帧播放, 左键点击宠物立绘可按八方向顺时针旋转一次; 角色以及人·宠、宠·仓和图鉴中的宠物动画统一使用 `160x180` 同尺寸、同位置展示区, 角色和宠物均使用水平居中且距展示区底部 `48px` 的固定锚点, 图鉴宠物展示行位于资料滚动区域之外, 动画越出展示框时与人·宠和宠·仓一样不裁切, 三处宠物展示框右下角统一显示 `系别·宠物名称`, `96x104` 原尺寸静态图鉴叠放在整个右侧详情区右上角.

角色详情把纯黄色 `#FFFF00` 的 `可加点 N` 显示在立绘左上角转生次数右侧, `N=0` 时隐藏; 立绘左下角显示 `DP:数值`. 立绘下方按体力、腕力、耐力、速度、魅力排列基础属性原始值, 数字保留三位宽并右对齐; 前四项在有可加点时显示 9195/9196 状态的加点按钮, 魅力不提供按钮. 按钮只在角色在线、非战斗且没有同角色请求等待时启用, 仅在按钮内抬起时发送单点请求; 客户端等待服务端权威变化通知更新档案, 不做乐观加点. 魅力行的重置按钮打开四项基础属性重新分配弹窗, 弹窗按 `1点/10点/100点` 三列复用 9195/9196 按钮, 大档加点超过剩余点数时按剩余点数封顶.
- `scenes/pet.status.list.item.tscn`: 内嵌资产面板左侧复用的角色和宠物列表项, 角色名称和宠物名称统一使用 16 号字, Lv 和 HP 使用 14 号字, 宠物 HP 使用蓝色; 元素只显示资源图标, 不显示数值, 每个图标在固定 `16x16` 槽内居中, 双元素图标间隔 `2px`; 人·宠和宠·仓使用固定 `34px` 元素区靠列表右侧排列, 保证每行第一个元素图标竖向对齐; 列表项统一处理选中、悬停、禁用和固定列宽, 角色首项隐藏状态按钮, 随身宠物继续显示独立状态按钮.
- `config.raw/pet.yaml`、`config.raw/pet.sprite.yaml`: 宠物主体和动画的唯一编辑源, 分别使用 `sa-pet-catalog-v1`、`sa-pet-sprite-catalog-v1` 格式标记并共享 `published|draft` 状态; 由宠物编辑器保存后同步生成双端运行配置.
- `config.raw/character.yaml`、`config.raw/character.sprite.yaml`: 角色主体、武器/骑宠精灵引用和动画元数据的唯一编辑源; 由角色编辑器保存后同步生成双端运行配置.
- `config/pet.yaml`: 宠物主体配置, `pet.<系别>[]` 保存基础字段并通过 `growthAttributeId` 引用 `growth.attribute.yaml` 中的元素、固有属性、成长参数和 `panelReference`; 通过 `sprite` 引用动画 ID, 通过 `bestiary` 引用共享静态图鉴 frame ID, `skill` 保存新宠物的固定7槽出生技能; 可选 `testStatus` 只供 `make_pet` 编辑器记录测试状态, 缺省为0未测试, 1表示通过, 2表示未通过, 客户端运行时忽略该字段. 客户端不保存或执行宠物生成、升级、AI及图鉴参考值算法, 面板参考值由成长属性配置统一管理并由 server 权威校验.
- 宠物图鉴在名称和元素下方、资料字段上方显示5列表格, 表头依次为耐久、攻击、防御、敏捷, 数据行依次为1级平均和140级平均; 每项按“普通品阶平均-神话品阶平均”显示白色数值. 表格下方显示绿色总成长率上下限, 总成长只计攻击、防御、敏捷, 并显示灰色口径说明. 表格位于资料滚动区内.
- `config/pet.sprite.yaml`: 宠物动画及攻击表现配置, 按 sprite ID 保存八方向动作帧、原版逐动作 FPS、攻击动作声音、命中帧和逐命中音效 ID, 以及可选的 Walk 动作声音帧; 可选 `testStatus` 是与宠物主体相互独立的0未测试、1通过、2未通过编辑器状态, 客户端运行时忽略.
- `config/character.yaml`: 角色基础配置和武器到动画 ID 的引用; 可选 `testStatus` 只供 `make_character` 编辑器记录角色主体测试状态, 客户端运行时忽略.
- `config/character.sprite.yaml`: 角色和角色骑宠动画配置, 按动画 ID 保存八方向动作帧、逐动作 FPS、攻击声音、当前命中表现、Throw释放/声音事件及不生效的原版 Raw 参考数据; 可选 `testStatus` 独立记录整套sprite在全部引用上下文中的人工测试状态, 客户端运行时忽略.
- `config/common.sprite.yaml`: 通用精灵资源映射, 按精灵 ID 保存可选 `atlas` 资源分类和有序帧号; 未声明 `atlas` 时默认使用 `战场`. 通用多帧序列默认由客户端以 8 FPS 播放, 具体投射物可以显式覆盖帧率; 回旋镖8590条目保存8590-8597顺时针方向序列并由专用投射物以48 FPS循环. 受击火花和暴击星星的 `value` 是60Hz逐帧时间线; 暴击8723条目使用前14帧小星、后13帧大星近似原版448ms生命周期, 五颗星的方向、速度和扩散由表现控制器负责.
- `config/技能.yaml`: 角色与宠物共用技能配置, 由 `ConfigSkill` 缓存并通过 `GCfgMgr.skill` 查询.
- `config/information.yaml`: 从 STW1.13 `Mission.txt` 转换的 489 条 UTF-8 情报记录, 由 `ConfigInformation` 校验完整路径和正文后组装成只读主题树.
- `config/exp.yaml`: 经验等级配置, 每级只配置累计总经验上界 `max`, `GCfgMgr.experience` 会派生等级下界并按总经验推导当前等级、下一等级总经验和是否最高等级.
- `config/item.yaml`: 普通道具展示配置.
- `config/道具.素材.yaml`: 合成素材展示配置, 当前包含34系共120条已发布素材.
- `config/item.currency.yaml`: 石币、银币和金币的独立展示配置.
- `config/道具.武器.<类型>.yaml`: 8个武器展示配置.
- `config/item.equipment.<类型>.yaml`: 铠甲, 头盔, 盾牌, 手套, 腰带, 鞋子和首饰7个展示配置. 每个文件使用唯一 `equipment<Type>` 分组; 首饰的 `accessory_type` 必须与 proto 类型和 ID 子区间匹配, 供商店首饰页和两个首饰位统一使用.
- `config/tray.yaml.tpl`: 托盘、窗口和设置窗口 UI 状态配置模板, 包含 `window.position`, `window.debug_border`, `menu.font_size`, `menu.colors` 和 `setting`; `setting.combat.default` 保存旧账号级快速战斗和详细策略迁移后的默认值, `setting.combat.characters`按角色 UUID 保存本地覆盖值. 自动遇敌/自动战斗以及组队/决斗不写入模板或运行期 `tray.yaml`; 组队/决斗只存在于 online 当前登录会话. 其余窗口、登录和菜单字段仍按模板整体读写.
- `assets/pack_png_to_tpsheet.py`: 轻量图集合成脚本, 读取指定目录内数字命名 PNG 和 `偏移信息.txt`, 生成同目录 `{目录名}.png` 与 `{目录名}.tpsheet`; 脚本输出现有 TexturePacker 风格 JSON 字段, 不调用 TexturePackerGUI, 不自动安装 Pillow.
- `assets/audio/sfx/sad_01.wav`, `sad_02.wav`, `sad_03.wav`, `sad_04.wav`, `sad_05.wav`: 从原版客户端导入的角色和宠物攻击命中音效, 分别对应原版音效 ID `250-254`; `.wav.import` 固定使用 PCM 无压缩, 避免 Godot 默认 Quite OK Audio 压缩改变原版波形.
- `scripts/audio/original.audio.catalog.gd`: 原版客户端唯一的全局音效目录, 统一保存 `soundId -> WAV` 映射. 角色、宠物和编辑器都按同一个 ID 查询, 不再维护宠物/角色同号但不同文件的音效库.
- `assets/audio/sfx/sap_01/02/03/04/05/08/09/10/11/12/13/14.wav`、`sae_*`、`sam_04/15.wav`、`sad_*`、`saam_02.wav`、`sa1_04.wav` 和 `sak_91.wav`: 从原版客户端导入的全局音效资源. 低位 ID `1-14` 按原版表映射到 `sap_*`, 其中 `12 -> sap_14.wav`、`13 -> sap_12.wav`、`14 -> sap_13.wav`; 到达配置帧即播放且不依赖命中结果.
- 音效 ID 130 在原版全局表中未定义; ID 409指向`sak_93.wav`, 但原版资源缺少该文件. 两者均保留事件 ID 并静音, 不使用`sak_92.wav`或其他相近文件冒充.
- `assets/audio/sfx/sap_11.wav` 和 `sae_16.wav`: 原版死亡击飞音效, 仅在所属角色开启“声音”时播放.
- `assets/audio/sfx/sap_06.wav`: 原版普通倒地音效; 只在 `Faint` 完成且三颗死亡星星成功开始环绕时播放一次, 累计过量直接击飞和单次过量反弹击飞均不播放; 保持原版 16 位单声道 11025Hz PCM 格式.
- `assets/audio/sfx/sas_15.wav`: 原版进入战斗转场音效 ID 215, 是否播放只取决于所属角色“声音”开关, 与窗口焦点无关.
- `assets/audio/bgm/`: 原版全部26份唯一BGM; 音乐表索引5是循环战斗曲 `sabgm_b0.wav`, 索引0是单次结束曲 `sabgm_s0.wav`. 原版音效独立存放在 `assets/audio/sfx/`.
- 阿布洞窟七楼守护者的挑战战斗由客户端 NPC 展示配置选择原版音乐表索引6, 对应 `assets/audio/bgm/sabgm_b1.wav`; 服务端的宠物、敌组和场景配置不保存或下发 BGM.
- `addons/codeandweb.texturepacker`: 项目保留的 TexturePacker 插件; 第一版不要启用它批量导入全部 `.tpsheet`, 否则会生成大量 `.tres` 并拖慢编辑器.
- `addons/yaml`: 项目启用的 Godot YAML 2.2.0 GDExtension, 通过全局 `YAML` 类为运行时配置提供解析和序列化能力; 不启用其可选编辑器插件, 避免 headless 编辑器退出时重复注销 ResourceFormatLoader/Saver. GDExtension 在 Autoload 初始化前注册, 运行时启动顺序为 `GPB` Autoload -> `GPetCalculator` Autoload -> `GCfgMgr` Autoload -> `GTrayConfig` Autoload -> `GRecord` Autoload -> `GCombatFormation` Autoload -> `GMainWindowGuideDrawer` Autoload -> `GMainWindow` Autoload -> `GTray` Autoload -> 主场景. `GPetCalculator` 只负责服务端 Raw 四维的面板换算和实际成长展示; `GCfgMgr` 在主场景运行前触发 `ConfigManager` 初始化. `ConfigManager` 先通过 `AssetsConfig` 扫描宠物和角色资源, 随后按 `config load -> config check -> assemble` 初始化共享配置; 配置 YAML 必须使用标准空格缩进和 LF 换行, 读取阶段不修正 tab 缩进.

通用精灵沿用同一初始化顺序: `AssetsConfig` 扫描 `assets/common` 顶层全部同基名 PNG 和 `.tpsheet`, 按文件基名建立资源分类并建立全局唯一的 `frame ID -> FrameTable` 索引, 业务代码可只按原版 frame ID 定位所属图集, 宠物图鉴直接复用其中的 `宠物.图鉴` 帧表; `ConfigCommonSprite` 读取 `config/common.sprite.yaml`, 在 `check()` 中按条目的 `atlas` 逐帧确认图集引用, 在 `assemble()` 中挂载对应共享帧表并按需加载贴图. `GCfgMgr.common_sprite_config` 是通用精灵播放序列的只读入口.

角色骑宠资源也在 `AssetsConfig.load()` 中一次性扫描: 三段名进入 `角色名称 -> pet ID -> FrameTable` 共用池, 四段名进入 `角色 ID -> pet ID -> FrameTable` 颜色专属池. `ConfigCharacter.assemble()` 按 `character.yaml mounts[]` 为每个角色生成完整 `mount_resource_by_pet_id`, 初始化时要求每个绑定只能命中共用或专属资源中的一份; 运行时通过 `GCfgMgr.character_config.get_mount_resource(character_id, pet_id)` 单次索引, 不执行找不到后的回退查询. `mounts` 必须显式存在但允许0-N条, 配置条目即表示对应骑乘能力, 空数组表示没有骑乘动画能力. 当前76个角色的600个骑宠绑定共享217份帧表对象; 帧表和索引常驻内存, PNG atlas 在首次使用时由共享 `FrameTable` 懒加载并缓存.

当前第一版使用 `GCfgMgr`, `GPetCalculator`, `AssetsConfig`, `ConfigSkill`, `ConfigPetSprite`, `ConfigCharacterSprite`, `ConfigPet`, `ConfigCharacter` 和 `ConfigExp` 作为运行期配置入口. 各配置加载器只读取并校验客户端实际消费的字段, YAML 中其他字段直接忽略. `GCfgMgr` 在主场景之前触发共享配置初始化, 业务代码通过 `GCfgMgr.skill`, `GCfgMgr.pet_config`, `GCfgMgr.character_config` 和 `GCfgMgr.experience` 读取配置. `GPetCalculator` 只将服务端记录的 Raw 四维换算为面板值, 并计算实际成长和预测值.

`ConfigPet.load()` 按 `pet.<系别>[]` 读取 `config/pet.yaml`, 建立宠物 ID 索引并保存 `family_name`、sprite ID 和 `growthAttributeId`, 同时忽略编辑器专用 `testStatus`. `ConfigPet.check()` 校验成长属性、技能槽位和动画引用, `ConfigPet.assemble()` 挂接 `ConfigGrowthAttribute` 的元素、固有属性和 `panel_reference`, 再合成播放缓存并挂载资源帧表. 客户端不包含宠物或敌人的随机生成、升级和图鉴参考值算法.

`ConfigCommonSprite` 和 `ConfigItem` 也是当前运行期配置入口, 分别通过 `GCfgMgr.common_sprite_config` 和 `GCfgMgr.item_config` 暴露给通用精灵播放与道具展示.

`GPetCalculator.calculate_pet_observed_growth()` 使用成长基准与当前快照按实际等级差计算单项成长, `calculate_pet_total_growth()` 只合计攻击、防御和敏捷成长, `predict_pet_attribute()` 使用未截断的成长值线性预测目标等级属性并在最终结果四舍五入为整数. 资产面板只负责把成长格式化为小数点后 3 位并展示计算结果.

角色偏移测试使用 `ConfigCharacter.Entry` 中的角色播放缓存. `AssetsConfig.load()` 扫描 `assets/character` 的 `{角色名}.{角色ID}.png/.tpsheet`, 读取 `.tpsheet` sprite 内联 offset 并换算为 `anchor_position`, 再按角色 ID 建立包含真实图集路径的 `FrameTable` 索引. `ConfigCharacterSprite.load()` 解析 `config/character.sprite.yaml` 的动画 ID、八方向、动作帧、逐动作 FPS、攻击声音以及Throw投射物释放帧和动作声音元数据; 4组事件 Raw 列表与按需出现的 `<action>Raw` 原版动作只做严格校验, 不创建 `PlayInfo` 或参与播放. `ConfigCharacter.load()` 解析 `config/character.yaml` 的角色基础字段及 `weapon -> sprite ID` 引用; `ConfigCharacter.check()` 校验动画引用, `assemble()` 合成 `direction_weapon_action_frames[Vector3i(direction, weapon, action)]`, 挂载资源帧表和真实图集路径, 并逐帧校验生效动作引用. `get_by_id()` 首次访问时按扫描得到的路径懒加载图集. 测试场景按角色资产段起点每 20 个 ID 聚合一组, 四个颜色变体按 5 递增, 例如 `1000000/1000005/1000010/1000015`. 当前可切换 12 个资源完整的角色组.

角色骑宠动作继续引用 `config/character.sprite.yaml` 中 `mounts[].spriteId` 对应的八方向动作帧和同一套 FPS/声音元数据. 装配阶段逐帧校验生效动作 frame ID 存在于对应骑宠 `.tpsheet`, 并把宠物名称、pet ID、sprite ID、动作配置和共享帧表组织为 `ConfigCharacter.MountResource`; 骑宠切换只按 pet ID 读取已经装配的对象, Raw 参考数据不进入骑宠资源.

战斗内容脚本位于 `scripts/scene.combat.gd`, `scenes/combat.tscn` 作为透明战斗展示入口绑定 `CombatScene` 脚本. 当前只接入单人和组队 PVE, PVP 全流程留到后续明确开发. `MainWindow` 分别以角色槽位缓存 `game_scenes_by_slot` 和 `combat_scenes_by_slot`; 后台角色开战直接完成单位就位并运行隐藏战斗场景, 不抢占当前标签. 当前可见角色开战时, `CombatTransitionController` 只采集一次当前窗口下方桌面并与 viewport 透明前景合成截图, 先把旧画面切成 8x6 方格随机向下掉落, 黑场 150ms, 再复用同一截图从上方随机拼回; 随后发起方和防守方分别从最终站位的右下方和左上方各偏移 `(300,300)`, 双方只启动一次按各自动作配置FPS播放的Walk动画, 再以300px/s的60Hz物理Tween同步移动到最终站位, 每次物理更新只写入整数绘制坐标. `CombatScene` 在收到开战快照时立即创建全部队员、可选战宠和敌人的共享战场, 但只允许当前场景对应的本地角色和战宠提交动作; 转场与阵营入场完成前隐藏回合号、禁止自动或超时动作提交, 并按到达顺序缓存回合结果. 标签切换会立即取消当前转场, 直接完成原角色单位就位或游戏页恢复, 后台战斗继续运行. `GatewayClient` 根据开战快照为同一`battle_id`建立每个本地参战角色的独立路由, 后续ActionRes按角色、Result按`recipient_character_uuid`投递; 单个角色收到结算或自己的`UnitLeave(Escape/Defeated/Detached)`时只移除该角色路由, 离线响应会清理该角色关联的全部战斗路由, 不影响其他本地参与者. 服务端没有Prepare/Ready通知. `CombatScene` 显示战斗单位动画、顶部居中的回合号、白色普通伤害、红色暴击伤害、绿色HP恢复、黄色MP恢复数字和己方原版HP/MP状态条; 选招期间用原尺寸白色数字显示客户端50秒倒计时, 本地单位全部提交或进入战报、离场、结算阶段后隐藏; 独立CombatActionPanel显示原版九宫按钮、装备咒术列表、原版战宠7槽技能弹框、明确目标提示和等待确认状态. 人物操作按钮及战宠技能槽悬浮时以绿色呼吸边框标出当前选项; 战宠技能说明只显示在弹框下方且不创建宠物预览或系统tooltip. 当前角色随身宠物达到5只时, 捕获按钮禁用并覆盖原版8701红叉, 悬停原因只显示在操作面板上方, 不创建重复系统tooltip; 普通逃跑在主动单位头顶显示8819并原地加速Walk, 成功时由UnitLeave(Escape)列出的角色和战宠共同走出画面, 失败时减速Walk、显示8813, 角色播放Sad并转回战场; 角色和战宠动作可由手动操作、自动战斗设置或回合超时默认动作提交, 统一发送 `CombatRoundActionReq`. 自动单体敌方目标按`9,7,5,6,8,4,2,0,1,3`逐位选择第一个仍在场的存活单位, 并跳过空位; 请求提交后不再区分自动或手动, 执行时目标失效仍由服务端随机改选. 结果按`event_list -> action_step_list -> effect_list`数组顺序消费. `UnitStateDelta`只更新数值和状态, `UnitLeave`负责实际移除角色及其战宠; `Detached`在同一结果的其他播放前预处理, `Escape/Defeated/Captured`分别在对应逃跑、击飞或捕获表现后处理. 动作读取实际`skill_id/actor_unit_key/action_target_unit_key_list`和`cause`; 反击链只按`action_step_list`顺序播放, 不读取反击深度. 同一顶层事件中相邻、同来源、同技能的主动直接伤害步骤组成一次连续攻击, 客户端不读取段号或计划总段数: 首段接近目标, 同目标后续段留在攻击位置继续, 目标由B变为C时从攻击者当前位置直接接近C, 仅最后一个实际段结束后归位; 攻击者已经死亡时不继续播放剩余段或归位. 原子效果读取`effect_source_unit_key/affected_unit_key_list`、`unit_delta_list`和`detail` oneof. 服务端不发送接近、归位或并行播放字段; 客户端根据顶层声明来源数量及顺序自行编排合击动画. 近战当前行动者从接近阶段开始成为注视目标, 对方阵营中存活、可见且处于站立状态的角色和宠物按原版32方向节拍渐进朝向其实时位置; 同阵营以及正在移动、攻击、受击、防守、倒地或击飞的单位不受影响. 连续攻击与反击按当前实际行动者切换, 合击在并行接近时先跟踪首名有效声明成员, 再按实际成员动作和最终归位顺序切换; 正常归位持续跟踪至原阵位且不额外重置观察者方向, 行动者飞出战场后当前客户端会让当时空闲的对方单位恢复阵营默认方向. 实际目标进入受击、格挡、闪避等方向性反应时仍由对应动作接管朝向. 未执行动作不下发, 状态实际变化仍按顺序播放. 宠物待机是技能`8100000`, 只锁定输入并生成无效果的实际动作步骤; 客户端保持当前动作和位置, 不新增提示, 特效或Wait动作. 破除防御是技能`8100003`, 成功和失败都在攻击方头顶显示单帧8822 `Guard Break!`; 失败结果不再追加8812 `Miss...`或受击动作. 收到结算或本地角色个人离场结果并播放完当前结果后停留300ms, 当前可见角色即时生成战斗页和游戏页截图, 以2x2方格向四角散开、黑场150ms、再逆向拼回游戏页; 后台角色直接恢复. 只有结算路径在游戏页恢复后发送一次`CombatFlowCompleteReq`; 个人离场不伪造结算或完成确认, 其他参与者继续. 转场截图失败时直接完成场景交接, 不生成伪背景; 转场期间的新飘字只保留最后一条并在完成或取消后显示. 正式遇敌、成员入场、宠物和敌人生成以及战斗权威均在 server/online, 客户端只消费服务端快照和有序结果.

角色操作期间, 九宫格作为一级界面固定保留在上方; 咒术使用原版347553底板, 最多5个精灵分别以透明点击区落在底板自带的5条横线上, 不重复绘制标题. 悬停精灵时在下方按原始像素尺寸显示载体道具, 并显示`消耗MP/当前MP`纯数值和效果说明. 道具和换宠继续使用各自原版底板并显示在九宫格下方. 二级窗口和角色咒术/道具目标选择期间仍可直接点击九宫格切换主指令, 无需先关闭窗口或按Esc; 切换时先收起旧二级窗口, 新指令需要二级窗口时再打开对应窗口. 道具进入目标选择后会收起道具窗口, 避免遮挡战场目标, 取消选择时仍按原入口恢复. 角色提交完成后的战宠七槽阶段继续独立显示并隐藏角色九宫格.

客户端回合倒计时结束时, 为尚未提交的角色和宠物分别提交`8000002`防御; 宠物技能栏没有防御或完全为空时也直接提交, 不回退待机或生活技能. 服务端仍保留最终超时防御兜底. 角色主动提交逃跑后, 服务端会分别确认角色逃跑和战宠防御, 客户端据此跳过宠物选择.

弓攻击是连续攻击分组中的专用远程表现. 弓手保持原站位, 动作第11项播放`sap_10`, 第12项发射; 每支非末箭都把下一项动画游标回退3项并重播第10至12项, 不存在固定5箭分批. 每支箭使用`common/战场.武器`中的8762-8777箭体和8778-8793箭影, 根据真实32方向除以2选帧, 独立预走、按发射距离锁定14ms倒计时并以抛物线飞行; 飞行中每次更新都朝目标实时脚点转向, 但目标移动不延长倒计时. 后箭无需等待前箭命中且可因距离较短先到; 单箭命中的局部停顿不暂停弓手发射, 全部箭及各自权威结果完成后才恢复站立. 详细原版证据与轨迹见`docs/原版本说明.md`.

投掷石攻击使用独立远程表现. 角色留在原站位播放空手资源中的Throw, 按角色配置的`throwReleaseFrameNumber`释放8671石体和8672影子; 飞行复用弓箭的速度码`0x20`、影子预走3次、28px初始高度、20px截止、14ms锁定倒计时、实时目标追踪和抛物线. 到达后在实际落点播放`8664,8665,8666,8666,8667,8668`共700ms碎裂动画, 并生成3块8669/8670碎片按32方向移动30次, 即420ms. Hit、Miss和Dodge均保留落地碎裂, 目标反应仍只消费服务端权威结果. 多步骤严格逐次投掷, 最后只恢复一次Stand; 创建失败、清场和异常退出均有结果与引用兜底. 详细资源语义、`BB w2`证据及时序见`docs/原版本说明.md`.

投掷斧攻击使用`common/战场.武器`中的8636-8659斧体和8660-8663影子. 角色原地播放Throw并按自身释放帧投掷; 斧体按八方向各三帧循环, 影子按原版方向表显示, 两层沿投掷弹道同步飞行并在到达时清理. 每个权威攻击步骤只处理指定目标, 前后排不会自行追加第二次攻击; 多步骤按服务端顺序完成. 原版资源映射和单目标依据见`docs/原版本说明.md`.

回旋镖攻击也是连续攻击分组中的专用远程表现, 但一次权威动作只创建一个镖体. 角色留在原站位并播放一次Throw; 释放帧和Throw音效不使用固定下标, 而是读取从原版`spr_115.bin`生成的角色级`throwReleaseFrameNumber`和Throw声音列表. Throw方向先把来源指向控制点A的原版32方向量化为8方向; 下方阵营站位0攻击上方前排时因此朝正上投掷. 镖体以原版速度码、14ms逻辑步进、跨阵营每2次更新最多转动一个32方向扇区, 沿双方阵营和目标排对应的两个屏内控制点依次飞行, 再按服务端`CombatActionStep`顺序穿过同行目标并返回实时来源脚点. 每次到达目标时只暂停镖体和旋转, 等该目标的命中停顿结束后即恢复飞往下一目标, 不等待受击收尾; 回程进入80px时显示并冻结角色Wave第1帧、播放`sap_14`, 进入10px时移除, Wave首帧保持原版16次14ms更新, 即约224ms, 而不是播放完整Wave动作. `common/战场.武器`中的8590-8597按左上、上、右上、右、右下、下、左下、左排列; 当前改良显示固定以48 FPS持续按该顺序顺时针循环. 上方和下方阵营都使用同一顺时针帧序, 阵营只改变飞行曲线和目标穿越顺序. 武器来源只允许阵营内角色站位0-4, 站位5-9属于宠物排. 详细逆向证据与坐标见`docs/原版本说明.md`.

每个角色槽位由 `MainWindow` 持有一个独立音乐播放器. 可同时开启多个角色并重叠播放地图、战斗和结束音乐; 战斗曲使用原版索引5的 `sabgm_b0.wav`, 结算使用 `sabgm_s0.wav`, 返回地图后恢复自己的地图BGM; 该角色从未取得地图BGM时停止战斗音乐. 标签和窗口焦点不影响播放.

客户端战斗表现统一锁定为 60Hz, `project.godot` 的 `run/max_fps=60` 是所有战斗动画、特效、停顿和位移的可见时序基准. 原版客户端的14ms逻辑更新只作为原始时长与状态变化证据, 复刻到当前客户端时统一使用 `round(原版更新次数 × 0.014 × 60)` 换算渲染帧数, 例如8次映射为7帧、32次映射为27帧、84次映射为71帧. 每个60Hz渲染帧最多推进一次可见状态, 禁止在同一帧补算多次原版更新后让位移或变帧互相抵消; 后续新增或调整任何战斗动画时必须先按此基准换算并在测试中锁定帧数.

战斗单位动画包含服务端结果驱动的特效表现. 角色和宠物攻击动作从必填的 `attackImpactFrameNumberList` 读取 1-based 命中帧, 并从允许同时为空的 `attackActionSoundFrameNumberList` 和 `attackActionSoundIdList` 读取独立动作声音; 非空 `attackImpactSoundIdList` 按索引提供逐命中原版音效, 角色弓原版命中声音ID 255没有WAV时保持空列表. 攻击动作声音到达配置帧时按攻击者X位置请求播放, 不依赖命中、Miss 或 Dodge; 原版只有一张全局 `soundId` 表, 角色和宠物的同号事件都解析为同一 WAV, 低位 ID `1-14`按原版映射到`sap_*`, 不按播放者切换音效库. 每个有效命中目标都在对应表现命中帧单独请求播放一次 `sad_*.wav`, 多目标攻击按未 Miss、未 Dodge 的受击目标重复请求; 所有原版战斗音效按音效ID独立执行5次14ms逻辑更新冷却, 相同ID在约70ms内只播放首次请求, 并遵守 `setting.audio.characters[].enabled` 的所属角色声音设置. 每个表现命中帧分别播放普通受击 8729、暴击五颗星四阶段扩散或镜精/光精/守护精结果特效, `Hurt` 只在首个命中帧启动, HP delta 和伤害数字只在最后命中帧应用. `Miss`和`Dodge`读取`CombatDamageDetail.outcome`, 暴击和防御分别读取`critical`与`guarded`; Miss只在目标头顶静止显示8812且不创建文字飘字, Dodge沿受击方向后退24px并在攻击动作结束后返回. `guarded`在首个表现命中帧同时启动防守循环和一个静止8818提示, 多段攻击不重复启动, 防守循环保持到攻击动作结束; 8818按原版84次14ms逻辑更新独立显示约1.176秒. 稍后出现的独立Guard事件只保留主动防御语义和权威delta, 不重复播放姿态或提示. 命中时只冻结当前攻击方与对应受击方, 特效和其他单位继续更新; 原版普通命中与暴击或致死命中分别持续8/32次14ms逻辑更新, 当前60Hz分别映射为7/27个渲染帧, 多段攻击中间命中固定7帧, 仅最后命中的暴击或致死使用27帧. 受击方每个渲染帧最多更新一次可见位置, 在原位与沿攻击方向4px的位置之间固定往返, 停顿结束时强制归位. 普通倒地在27帧致死停顿后完成受击、按需返位, 再播放 `Faint` 并显示三颗椭圆轨道星星. 累计过量伤害保持冻结帧, 沿32方向运动轨迹直接飞出并在起飞时播放一次 `sap_11.wav`; 单次过量伤害沿相同32方向轨迹运动, 使用既有8方向 `Hurt` 帧快速轮转, 每14ms固定移动15.75px, 每次命中640x480原版边界时反射并播放 `sae_16.wav`, 第3次反射后不再碰撞并从对侧离开106px后清除. 两种击飞音效同样遵守原版音效ID冷却和 `setting.audio.characters[].enabled`. 玩家角色实际Ultimate击飞在Knockback表现完成后按`UnitLeave(Defeated)`移除角色及战宠, 随后的`CharacterMapEnterRes(map_id=0)`让本人返回“未进入任何地图”状态; 其他参战成员继续. 施法按 `7004 -> 7092 -> 技能ID对应结果特效` 播放, 治疗的正HP/MP delta分别用于不带加号的绿色/黄色数字, 不决定特效大小; 中毒、麻痹、睡眠、石化、泥醉和混乱跟随`CombatStatusDelta`的类型、变化方式及结构化时长, 属性反转、场地属性、攻防敏修正、独立闪避提升、狐狸/狼变身和恐吓离场分别读取`element_reverse`、`field_attribute`、`attribute_modifier`、`dodge_boost`、`transformation`和`unit_leave`, 不解析展示文本或维护第二份业务状态.

防御受击在首个表现命中帧切入 Defense 并在当前防守帧头顶静止显示8818. 命中停顿先完成沿受力方向4px的固定往返; 当前逻辑攻击步骤最后一处命中停顿结束后, 防守者保持 Defense 向后滑退, 停留后以 Walk 返回受击前的脚点. 这段完整滑退与4px命中停顿位移, 以及 Dodge 的24px后退分别属于不同表现.

普通近战连续攻击遵循原版状态5: 下一段仍攻击同一存活目标时, 攻击者保持当前攻击位置, 等上一段目标受击恢复, 归位并回到 Stand 后才开始下一段. 改打其他目标时, 旧目标继续独立恢复, 攻击者从当前位置接近新目标. 段间只等待上一段目标的恢复完成标记, 整组末段再通过共享任务计数等待全部目标收尾. 原版同目标等待分支和恢复坐标证据见 `docs/原版本说明.md`.

普通近战反击链的末次反击命中原主动攻击者且其存活时, 受击收尾直接接入现有600px/s近战归位移动. 例如A攻击B, B反击A后, A从滑退和停留结束的位置直接回到本方原阵位, 不先走回攻击B的停靠点, 链尾也不重复等待或归位; 留在本方阵位的B在自身反击动画结束后立即恢复Stand, 与A的受击和归位收尾并行, 不等待A回到原阵位. 若该次反击被A闪避, A同样从24px闪避后退的实际位置只播放一次Walk直接归阵, 不先折返攻击停靠点. 仍有后续Counter时保持交战位置; 最后由A反击B或末次反击没有启动普通受击恢复时, 仍由链尾统一完成A的归位. `tests/test_combat_effects.tscn`覆盖1次, 2次和3次反击的完整播放, 以及末次反击Dodge的逐帧归位轨迹, 检查最后反击者在对方归位前恢复Stand、双方攻击位置、最终归位轨迹、最终Stand动作、Walk次数和行动者注视清理, 防止只检查最终坐标而漏掉中途折返或动作恢复过晚.

`CombatActionCause.Counter` 在反击动画的首个命中事件帧, 于当前反击者头顶显示一次 `8815 Counter!`. 提示复用 `common/状态` 和固定提示生命周期, 静止显示84次原版14ms逻辑更新, 约1.176秒后销毁; Miss/Dodge反击同样显示, 主动攻击不显示. `tests/test_combat_effects.tscn`验证1-3次连续反击的提示次数, 出手帧, 头顶位置和层级, 多命中帧不重复, Miss/Dodge反击以及提示到期释放.

普通倒地只在三颗死亡星星成功开始环绕时播放一次 `sap_06.wav`; 重复死亡 token 不重播. 累计过量直接击飞和单次过量反弹击飞均不创建死亡星星, 因此都不播放 `sap_06.wav`. 三种死亡音效统一遵守 `setting.audio.characters[].enabled`.

锚点播放使用同一宠物名称或角色资源 ID 绑定的 PNG、`.tpsheet`、YAML 动作帧表和 `.tpsheet` sprite 内联 offset. offset 只作为加载阶段输入, 没有 offset 的帧使用零偏移; 播放器直接绘制图集 region, 并把 offset 换算成裁剪帧内部的 `anchor_position`, 用于修正帧裁剪尺寸变化导致的动画抖动.

宠物和角色资源都不再使用独立 offsets JSON. 每帧偏移写在同基名 `.tpsheet` 的 sprite `offset: [x, y]` 字段中, 没有该字段的帧按零偏移播放.

阿布守护者图集 `394/402/399` 各有 224 帧, 发布后须将 `../server/docs/offset.yaml` 中对应的偏移写入 `.tpsheet`, 同时校验原图宽高等于 `region` 尺寸加 `margin` 尺寸. 只保留 TexturePacker 的裁剪字段会让帧左上角被误当成锚点, 同时影响战斗和图鉴. 这三个图集的 672 帧偏移已补齐, PNG 和业务位置坐标保持不变; 更新资源后需重启客户端加载新的帧表. 回归测试只读原始元数据, 不把该总表作为客户端运行依赖.

`project.godot` 默认禁用编辑器插件自动导入. 如果需要调试 TexturePacker 插件, 只针对少量资源临时启用, 不要让编辑器导入整个 `assets/character` 和 `assets/pet` 目录.

### 窗口与桌面行为

- 每个在线角色始终显示在独立 Windows 原生窗口中; 最小在线槽位复用主窗口, 第二个及后续角色创建额外窗口.
- 使用 Godot `DisplayServer` 管理窗口透明、无边框、置顶、大小和位置; 所有角色窗口在拖拽期间允许自由横跨显示器, 松手后按窗口中心选择目标显示器并限制在排除任务栏的可用区域内; 主桌宠窗口默认永远置顶, 会保持在 GoLand 等普通应用窗口上方.
- Windows 原生窗口样式依赖外置 `native/windows_click_through_helper.exe`: 主窗口和角色窗口通过它设置点击穿透、`WS_EX_TOOLWINDOW` 和置顶样式, 因此额外角色窗口不进入任务栏和 Alt+Tab; 设置窗口最大化按钮也由它移除.
- 导出运行时需要让 `native/windows_click_through_helper.exe` 跟随 `sa.exe` 一起发布, 保持 `native/` 相对路径不变.
- 启用 per-pixel transparency, 并让 root viewport 使用透明背景.
- 拖拽时移动整个小窗口, 而不是只移动窗口内部节点; 窗口范围内未被业务 UI 消费的空白区域可拖动整个窗口, 调试红框只用于观察窗口范围. 正常地图模式下点击 NPC 始终由地图消费, 即使该 NPC 没有可用挑战选项也不会触发窗口拖拽.
- 设置窗口的透明滑动条作用于 `ContentRoot`, 因此当前挂载的游戏页面会整体透明; MainWindow 透明外壳和调试红框不受该透明度影响.
- 窗口松手、缩放和恢复持久化位置时限制在目标显示器可用区域内, 避免宠物移出屏幕; 目标显示器按窗口中心确定, 中心位于显示器间隙时选择距离最近的显示器, 并支持主屏左侧或上方的负坐标显示器.
- 缩放、内容透明度、显示模式和调试边框是全部角色窗口共享的全局设置. `setting.window.display_mode` 只能取 `正常/透明/鼠标穿透/隐藏` 并默认 `正常`; 主窗口位置持久化, 其他独立角色窗口位置只在本次运行中保留.
- 其余 `tray.yaml` 配置继续由 `config/tray.yaml.tpl` 初始化并整体写回, 包括 `setting.login` 的登录字段以及按角色 UUID 保存的 `setting.combat.characters`.
- `设置... -> 全局 -> 显示` 使用单一下拉框切换四种互斥模式: `正常` 显示角色场景和地图背景, `透明` 隐藏地图背景但保留输入, `鼠标穿透` 在透明背景上启用现有 Windows 点击穿透, `隐藏` 最小化隐藏全部角色窗口. 切换立即同步全部已创建窗口并持久化, 新建角色窗口继承当前模式; 未登录时只保存选择且不提前显示空窗口. Godot 主窗口不调用 `Window.hide()` 切换可见性.
- 系统托盘右键菜单使用强制 native 的 Godot 自绘菜单窗口, 不设置 `StatusIndicator.menu` 或原生托盘 popup 属性, 避免菜单打开期间阻塞主循环, 并让菜单项点击直接触发窗口控制逻辑; 所有托盘菜单项均为固定功能, 窗口状态、字体大小、颜色主题、调试边框开关和设置窗口 UI 状态由 `tray.yaml` 参数化配置; 菜单宽度按实际文本和字体大小自适应; 菜单项支持鼠标悬停高亮, `设置...` 打开固定 `760x720` 的深石墨设置与角色资产管理面板, `选项...` 打开只含关于页的 Godot 非阻塞标签窗口, 菜单失去焦点后会自动关闭.
- `设置...` 的全局页不再提供“屏蔽声音”. 每个有效角色页提供独立“声音”复选框, 默认不勾选并按UUID保存到 `setting.audio.characters`; 多个角色可同时勾选.
- 角色标签只聚焦并置前对应独立角色窗口, 不交换场景、不关闭其他窗口. 所有独立窗口各自播放进入/退出战斗转场.
- 独立窗口在主窗口所在显示器的可用区域内按右下、左下、右上、左上顺序展开, 空间不足时以 32px 级联; 拖拽可自由跨越显示器, 松开后在目标显示器内钳制并在 48px 内吸附屏幕边缘或其他角色窗口的四边.
- 设置窗口原生标题持续显示当前账号和选中角色, 格式为 `设置 [aid:...][uuid:...][昵称:...][lv:...]`; 未登录或空角色槽使用 `-` 保持固定字段结构, 切换 `全局/角色/情报/脚本` 不清空标题, 切换角色槽位或角色档案变化时刷新. 标签栏右侧固定显示普通、稀有、史诗、传说、神话稀有度图例, 每组方块和文字使用对应的 `PetRarity` 颜色, 并独立右对齐而不参与页签与内容布局. 新配置默认打开 `全局` 页, 旧 `主控/副控` 页签值统一迁移为 `角色`; `角色` 页不再显示 `角色 uuid:... 昵称:... lv:...` 摘要行.
- 每个有效角色槽位直接懒加载并缓存一个最小 `720x440` 的 `AssetPanel`, 不再显示 `资产` 按钮或创建独立资产窗口. 面板使用原生 `TabContainer` 在顶部从左到右管理 `人·宠/宠·仓/道具/任务/地图/队伍/战况/聊天/图鉴/邮箱` 十个真实页面, 当前启用 人·宠/宠·仓/道具/任务/地图/队伍/战况/聊天/图鉴, 邮箱按角色上线状态启用; 人·宠页和宠·仓页复用同一套列表及详细信息内容区, 地图页左侧提供默认收起的"已发布新地图"分类及各地图"进入"按钮, 当前地图使用棕金边框和禁用的"当前"按钮; 右侧按服务端顺序显示当前测试、练级或任务地图中的其他单人和队伍, 队长可独立展开成员, 自己所在队伍继续只在队伍页显示, 两侧各自垂直滚动. 在线且非战斗角色通过 `CharacterMapEnterReq` 进入地图, 等待响应时目标显示"进入中"并锁定全部地图按钮; `CharacterMapEnterRes` 成功后替换当前地图和名单, 普通业务失败保留旧快照, `Internal` 或无法可信解析时清空地图状态, 结果飘字路由到对应角色窗口; `CharacterMapEventNotify` 实时同步加入、离开、离队、解散和资料更新, 聊天页使用独立消息区和输入区, 图鉴页左侧按配置顺序显示可独立展开或收起的系别及只含名称的宠物子节点, 右侧按需加载选中宠物的 `96x104` 原尺寸静态图鉴、100% 原比例站立动画和配置资料; 战况页按角色显示最近一场服务端权威战斗日志, 新战斗开始时覆盖旧日志, 战斗结束后继续保留, 角色下线或 gateway 断开时清空, 单场 UTF-8 文本上限为 1 MiB, 超限明确显示截断标记. 人·宠页左侧第一项固定为当前角色并在首次打开时默认选中, 左上显示角色昵称, 右上不显示宠物状态按钮, 下方显示等级、耐久和元素图标; 后续最多显示协议允许的 5 只随身宠物. 选中角色时, 右侧播放真实角色向下站立动画, 不显示配置名称和角色昵称, 地水火风元素行上移到立绘右侧顶部, 元素行下方按原始像素尺寸显示3列 x 3行装备底板, 并继续显示转生、EXP和元素图标数值; 下半区左侧以190px显示压缩后的耐久、攻击、防御、敏捷、魅力、四项基础属性和EXP, 基础属性仍取档案原始值, 右侧以242302原版 `51x38` 背景板显示6列 x 5行共30个随身物品位置, 按装备 UUID 升序显示背包装备, 空位保留背景板; 鼠标悬停装备时使用不受设置窗口边界限制的动态详情面板显示图像、名称和自动换行描述, 面板高度随内容变化, 当前格显示循环闪烁的绿色描边; 两区间隔9px且不增加滚动条; EXP与魅力左对齐, EXP和魅力 `✚` 与四个属性 `[up]` 的右边缘对齐; 不显示品阶、忠诚、技能或宠物成长矩阵; 立绘左下显示 `CharacterRecord.duel_point`. 资产内部页签、角色与随身宠物选择、宠仓选择、最近一场战况和最多 200 条聊天消息都按角色 UUID 独立记住本次运行内的状态. 宠物选中项继续使用与顶部当前页签一致的棕色底和金色 2px 边框; 左侧摘要不显示忠诚和元素数值, 使用固定列宽对齐最多三位等级、四位 HP 和元素图标; 右侧角色、宠物与图鉴统一显示元素图标及保持既有颜色的数值, 图标与数值间隔 `2px`, 两个元素组间隔 `8px`. 单属性使用大图; 双属性相等时都使用中图; 双属性不等时较大值使用中图、较小值使用小图; 顺序固定为地、水、火、风. 左侧宠物名称与右侧用户昵称使用稀有度颜色, 右侧显示用户昵称, 宠物展位右下角显示系别·配置名, 右上角显示动态品阶; 人·宠和宠·仓选中宠物时, 在忠诚上方以黄色显示战力, 按 `floor(HP / 4) + 攻击 + 防御 + 敏捷` 计算, 并保留 EXP、忠诚、转生、元素、技能及成长矩阵. 宠物预览使用真实左下站立动画且始终保持 100% 原始比例, 超出预览区域时不缩小也不裁切, 不显示宠物 UUID 或资源 ID, 不提供丢弃操作. 随身宠物昵称右侧显示 `✏️`, 点击后弹出修改框并回填当前自定义昵称; 确定后发送 `PetNickSetReq`, 取消不发送, 清空昵称并确定会清除 `PetRecord.nick` 并恢复显示配置名称. 仓库宠物不显示改名按钮. 人·宠页的宠物状态使用独立描边按钮, 点击后可选择休息、战斗或等待; 骑乘可见但保持禁用. 每次合法状态选择都通过 `PetCarryStatusSetReq` 直接发送给服务端, 不禁用状态按钮或阻止后续选择; 客户端按有序到达的成功响应应用权威增量并更新本地 `AccountRecord`, 失败保持原状态并在主窗口飘字. 宠·仓页读取账号共享的 `AccountRecord.pet_warehouse_record_map`, 最多显示 100 只宠物, 按 UUID 排序; 仓库宠物不显示携带状态, EXP 进度条右侧不显示 `✚`. 聊天页上方只读区域显示本角色发送内容和服务端结果, 下方输入框支持 Enter 或 `发送` 按钮提交; 当前普通聊天协议尚未接入, 在线角色可将 `gm item add <id> <cnt>`、`gm pet add <petid> <petGrade> <level>` 和 `gm mail add <主题>|<正文>` 解析为结构化 `GMCommandReq.item_add/pet_add/mail_add`, 成功或失败结果都回显到同一角色消息区. `CharacterNotify.item_changed` 到达时, 客户端在应用最终数量前计算正向差值, 成功应用后用金色 `获得道具: 道具名 x数量` 飘字统一展示 GM、奖励等获得路径; 数量减少或不变不飘字. `CharacterNotify.pet_changed` 对已知 UUID 继续覆盖更新, 对完整合法且账号内未知的新 UUID 在容量校验后追加到随身列表末尾, 不读取或更新仅由服务端维护的 `used_uuid`, 保留当前选择, 成功后显示金色 `获得宠物: 宠物名` 飘字. 角色、宠物或道具权威记录变化时只合并刷新对应角色已经创建的面板.
- `CharacterMapEnterRes(map_id=0)`表示角色当前不在任何地图. GatewayClient允许服务端在玩家角色Ultimate击飞后主动下发该响应; 地图页清空当前地图和队伍列表并显示“已离开当前地图.”, map0不得携带非空队伍列表.
- 队伍页位于道具和战况之间. 组队开关每次登录默认关闭且不写入 `tray.yaml`; 服务端拒绝普通成员改变该开关. 加入入口位于同地图角色列表, 点击允许组队且非战斗的单人或实际队长后提交完整`CharacterKey`; 服务端不读取面对、坐标、距离或地图移动. 队伍页按服务端`CharacterMapTeam`顺序显示本人队伍, 队长可踢出普通成员或解散, 普通成员可离开. 战斗中普通成员的主动离队按钮保持可用且只改变队伍关系, 加入、解散、踢出和切换组队开关继续禁用; 本场CombatRoom和参战资格不变. 单人及组队PVE共享一个战场, 当前不实现队伍聊天.
- 加入队伍成功时, 服务端立即关闭新队员的自动遇敌. 客户端不新增本地队长标记, 而是按 `team_join` 下发的完整自有队伍顺序识别普通队员: 普通队员的自动遇敌始终显示为关闭并置灰, 队长保持可用; `team_join`/`team_leave`/`team_disband` 命中本角色时立即刷新角色操作区(原 UUID-only 队伍变化通知已裁剪).
- 角色武器拖拽只在角色在线且不在战斗时发送 `CharacterEquipmentReplaceReq`; 背包武器拖到武器位时携带实际装备 UUID, 已装备武器拖到任一空背包格时携带0. 拖动图像半透明, 拖拽开始时全部合法落点同步显示循环呼吸的绿色描边, 非法落点不发送请求; GatewayClient只校验请求结构, 武器是否仍在角色背包由服务端权威校验; 请求期间不显示黄色边框、不禁止后续请求, 也不预改本地档案. 成功响应一次性替换完整背包、局部更新目标穿戴部位并替换有效属性, 卸下时目标装备字段不设置; 失败只显示错误且保持现有权威数据.
- 装备详情面板使用固定宽度、内容自适应高度和自动换行. `idTier`从客户端武器配置读取并显示为`武器等级`, `level`继续独立显示为`需要等级`. 18项实例属性显示服务端下发的基础值、普通附加修正和附加异常精灵技能实时派生修正的合计值及基础配置 `[min,max]`, 并分层显示非0修正来源; 反击、伤害加成和暴击伤害加成从万分比转换为百分比. 元素读取实例 `element_attribute`, 配置技能与实例单值 `additional_skill_id` 附加技能分开显示, 攻击次数、额外伤害/防御、等级/职业和套装继续分区展示. 全部八类武器的实例名称由客户端实时组合为`异常精灵前缀+Lv等级+元素前缀+配置name`, 精灵前缀按五系单体/全体技能ID段映射, 元素前缀依次为塔耳塔、尼克斯、弗烈顿和亚伊欧. 铠甲/服实例同样实时使用配置`name`, 仅为治愈、滋润、恩惠Lv1-Lv5依次添加哈鲁、芙雷雅、提欧前缀. 头盔的防具/兜实例仅按五系净化精灵预留的Lv1-Lv5技能ID段依次添加美鲁菲、爱鲁菲、所鲁菲、渥鲁菲、米鲁菲前缀. 铠甲与头盔共用泰尔克斯、阿葵丽雅、沙拉曼达和弗斯温蒂四种元素前缀; 其他防具与首饰维持原显示名. 所有实例名称均不写回协议、档案或配置, 没有实例的商店目录和配置预览继续沿用原显示名. 武器和非武器装备的`effectstring`都只保存无法结构化生成的补充说明, 在实例详情中作为独立末行显示; 普通道具维持原语义. 商店中的装备说明由客户端根据配置区间生成: 非固定范围使用整数中值并追加`?`, 固定攻击1次和零值属性不显示, 非空补充说明以空格追加.
- 人·宠页的宠物成长矩阵在 `等级` 左侧、`初始` 上方显示 `重生` 按钮, 当前仅保留操作入口, 不绑定任何功能. 人·宠和宠·仓页的宠物系别及配置名不再占用右侧摘要空间, 改为使用紧凑边框显示在宠物展位右下角; 边框与文字的横向内边距为 2px, 纵向内边距为 1px. 角色详情不显示配置名称和昵称, 地水火风元素行位于立绘右侧顶部, 元素行下方显示3列 x 3行装备底板; 下半区右侧按6列 x 5行显示30个原始 `51x38` 随身物品背景板.
- 宠物昵称和宠物配置名称统一按 `PetRarity` 显示颜色: `Unknow #9AA0A6`, `Common #F2F2F2`, `Rare #45A7FF`, `Epic #B56CFF`, `Legendary #FF9F43`, `Mythic #FF4A6E`; `Max` 不作为业务显示值并回退未知灰色. 该规则覆盖人·宠、宠·仓、左侧列表、右侧昵称及空昵称回退的配置名称. 展位右下角仅配置名称使用稀有度色, `宠物系·` 保持辅助文字色.
- 人·宠页的角色和宠物 EXP 行统一使用 `✚`. 宠物 EXP 保留左右 4px 内边距和 42px 居中标题, 整组继续使用可用区域左侧 `2/5` 加 20px 的宽度; 角色 EXP 移入 190px 属性列, `EXP` 与魅力左对齐, 右侧 `✚` 与四个属性 `[up]` 及魅力 `✚` 的右边缘对齐. 角色和宠物满级或没有对应经验道具时保留 `✚` 但禁用.
- 人·宠和宠·仓页的宠物技能区固定显示 `PetRecord.skill_id_list` 的 7 个实例槽位. 人·宠页按 `商店.yaml` 中同 ID 技能商品的多资源价格学习或替换, 遗忘免费且不返还旧技能费用, 允许遗忘最后一个有效技能并保留全空技能栏; 没有技能商品的技能不进入学习菜单. 宠·仓页只读显示实例技能, 取出后才能管理.
- 人·宠和宠·仓页的 6列 x 5行成长矩阵使用统一深色外框区分区域, 外框为 1px 边框和 3px 圆角, 矩阵内容与外框四边保持 4px 间隔; 不给单个单元格重复加框.
- 人·宠和宠·仓页成长矩阵中的总成长、耐久成长、攻击成长、防御成长和敏捷成长统一使用绿色 `#63B84A`, 其他数值颜色不变.
- 宠物仓库存取使用服务端权威响应驱动: 人·宠页点击随身宠物状态按钮时, 状态菜单固定按战斗、骑乘、等待、休息、入库排列, 其中骑乘保持禁用; 宠·仓页不显示携带状态, 原状态按钮位置直接显示 `取出`. 客户端分别发送 `PetWarehouseDepositReq` 和 `PetWarehouseWithdrawReq`, 请求发出后不提前修改本地档案; 成功响应携带 `pet_uuid`, `GRecord` 再原子迁移随身列表和账号共享仓库映射并刷新所有已创建角色面板. 入库后的仓库状态固定为 `Rest`; 服务端拒绝或响应非法时保持原位置并在主窗口飘字.
- `设置... -> 角色` 不再显示当前选中槽位的 `角色 uuid:xxx 昵称:xxx lv:xxx` 摘要行; aid、uuid、昵称和等级只持续显示在原生窗口标题. 角色页除内嵌资产面板自身的详情动画外, 不再额外显示角色预览或重复显示 uuid、昵称、等级和在线状态文本.
- `选项...` 窗口标题为 `选项`, 使用独立普通不透明 native Window 显示非阻塞标签窗口, 并继续使用自身的浅色主题, 不跟随设置窗口的深石墨主题. 窗口只保留 `关于` 页展示极简项目信息; 登录凭据、手动登入和调试边框入口统一位于 `设置... -> 全局`.
- Godot-only 优先. 如果纯 Godot 无法稳定隐藏 Windows 任务栏按钮, 先记录为已知限制, 后续再评估 Win32/GDExtension.

`ConfigItem` 同样参与 `ConfigManager` 的 `load -> check -> assemble` 生命周期, 并作为运行期配置入口挂载到 `GCfgMgr.item_config`. 它按 `items.<group>.<id>` 读取ID、名称、sprite、atlas、可选使用效果、武器等级、职业/需要等级限制、武器类型、攻击次数、元素、额外伤害/防御、套装、附带魔法和18项固化范围. `sprite=0` 时不进入图片资源加载流程, 非零sprite在启动时校验图集和帧并挂载共享帧表; 客户端配置只负责展示和拖放预判, 道具是否可用和实际效果仍由服务端权威校验.

道具仓库当前只接入协议和档案数据层, 不启用背包或仓库 UI. `GatewayClient` 分别发送 `ItemWarehouseDepositReq` 和 `ItemWarehouseWithdrawReq`; 单次请求携带一种普通道具的 ID 与数量, 或一件装备 UUID. 请求发出后不预改档案, 成功响应只携带实际存入或取出的 `asset_id/count` 或 `equipment_uuid`; `GRecord` 按响应方向在角色 `item_bag` 与账号 `item_warehouse` 之间移动对应数据并发出 `item_warehouse_changed`. 服务端错误或响应中的来源数据不存在时保持本地档案不变.

### 角色邮箱

每个角色的资产面板新增位于图鉴右侧的 `邮箱` 页. 邮箱页只消费服务端完整快照和增量通知, 客户端按邮件 UUID 倒序显示, 不向服务端提交排序或分页参数. 左侧根据固定可用高度、邮件项高度和间距计算每页容量并尽量填满, 不显示纵向滚动条; 底部使用 `< 当前页/总页数 >` 固定翻页, 空邮箱显示 `0/0`, 删除或过期移除导致总页数减少时自动夹紧当前页. 邮件项主题使用 16 号字并省略超长文本, 时间使用 12 号字, 未读显示红点. 右侧详情显示 16 号主题、12 号时间和 14 号可选择换行正文, 删除前二次确认.

角色上线成功后自动获取邮箱, 打开本地邮箱不重复请求; 加载失败时保留失败状态, 下次重新进入邮箱页再请求. `CharacterNotify.system_mail_changed` 携带完整邮件并直接合并, 不跳页; 顶部邮箱标签只在存在未读邮件时显示红点, 不显示数量也不提供刷新按钮. 已读和删除都在服务端成功响应后才更新本地状态. read/delete 返回邮件不存在时显示 `邮件已不存在`, 移除本地记录并夹紧页码. 角色离线或 gateway 断开时清空邮箱会话状态、禁用邮箱页并切回 `人·宠`.

`宠·仓` 左侧同样根据固定可用高度、宠物项高度和间距计算每页容量并尽量填满, 不显示纵向滚动条, 使用相同的固定页码和边界夹紧规则. 取出成功后保持在 `宠·仓`, 清空详情且不自动选择随身宠物. `人·宠` 和 `图鉴` 的既有列表与滚动行为保持不变.

聊天页在历史记录与输入框之间固定显示 3 条只读、可选择的 GM 示例及各自的 `填入` 按钮: `gm item add 3000001 1`、`gm pet add 4000277 5 140`、`gm mail add 系统测试|这是一封系统测试邮件`. 填入只回填输入框, 不自动发送. 宠物命令依次提交宠物ID、品阶和1-140级目标等级; 邮件命令按第一个 `|` 分隔主题和正文, 后续 `|` 属于正文; 客户端提交结构化 `GMCommandReq.mail_add`, 成功结果仍回显到当前角色聊天区.

## 项目目录

- `addons/`: Godot 插件, 包含 TexturePacker、Godot YAML、Godobuf、YATI、`make_map` 地图编辑器和 `make_pet` 宠物编辑器等; `addons/miniyaml` 仅保留旧插件源码, 运行期和编辑器不再启用.
- `assets/`: 图片、图集、动画帧、音效、字体等资源.
- `config/`: 游戏配置, 包含宠物、角色、道具、敌人组、经验和托盘模板等配置.
- `config/character.yaml`: 角色基础配置和武器到动画 ID 的引用.
- `config/character.sprite.yaml`: 角色及角色骑宠八方向动作帧、逐动作 FPS、攻击声音和 Raw 参考配置, 由 `ConfigCharacterSprite` 缓存生效字段.
- `config/技能.yaml`: 角色与宠物共用技能配置, 由 `ConfigSkill` 缓存并通过 `GCfgMgr.skill` 查询.
- `config/pet.yaml`: 按系别保存宠物主体配置和 sprite ID 引用, 由 `ConfigPet` 缓存.
- `config/pet.sprite.yaml`: 宠物八方向动作帧、原版逐动作 FPS、攻击动作声音、命中帧及逐命中音效 ID 配置, 由 `ConfigPetSprite` 缓存.
- `config/exp.yaml`: 经验等级配置, 由 `ConfigExp` 缓存并通过 `GCfgMgr.experience` 查询.
- `config/item.yaml`, `config/道具.素材.yaml`, `config/item.currency.yaml`, 8个`config/道具.武器.<类型>.yaml`和7个`config/item.equipment.<类型>.yaml`: 普通道具、素材、货币、武器与装备展示配置, 由 `ConfigItem` 合并缓存并通过 `GCfgMgr.item_config` 查询.
- `config/enemy.group.yaml`: 任务挑战形象的成员、等级和可能掉落来源, 由 `ConfigEnemyGroup` 只读加载并通过 `GCfgMgr.enemy_group` 查询, 不在客户端生成敌人、判定掉落或结算战斗.
- `config/tray.yaml.tpl`: 托盘菜单、窗口、登录和设置窗口 UI 状态模板. `setting.combat.default` 提供角色快速战斗和详细策略默认值, `setting.combat.characters`保存按角色 UUID 的本地值; 自动遇敌/自动战斗和服务器会话级组队/决斗不在模板中, 本地旧字段会在规范化写回时删除.
- `proto/`: 本地协议生成工作区. `D:\src\github.com\sa.project\server\proto` 是唯一协议源, `cp.proto.from.server.and.gen.sh` 每次生成前会从 server/proto 单向同步共享协议文件, 包括统一 CMD 枚举源 `cmd.proto`; `proto/sa.proto` 只作为 Godobuf 总入口 import 当前需要的协议.
- `proto/sa.pb.gd`: Godobuf 生成的 GDScript 协议脚本. `cp.proto.from.server.and.gen.sh` 会在临时输入目录移除 Godobuf 尚不支持解析的 proto3 `reserved` 声明, 项目内同步后的 proto 文件仍完整保留服务端约束; 生成后给文件头补上 `class_name PB` 和 `extends Node`, 删除临时产物, 让 `sa.pb.gd` 作为唯一提交的 GDScript 协议产物. `reserved` 不参与线格式或生成 API.
- `scenes/`: Godot `.tscn` 场景.
- `scenes/main.window.tscn`: 主运行场景, 根节点为 `MainWindow`, 持有主 `ContentRoot`、`WindowController`、`CharacterWindowManager` 和主窗口转场控制器. 独立角色窗口由管理器运行时创建, 各自持有 `ContentRoot` 和转场控制器.
- `scenes/game.tscn`: 游戏页由 `MainWindow` 按已上线角色槽位创建和缓存. 默认加载项目内已发布 v2 地图102006并在发布快照的默认出生格显示本地角色, 也可切换为透明桌宠模式; 不显示标题、昵称、角色名称、HP、四维或状态提示文字.
- `scenes/combat.tscn`: 透明战斗入口, 绑定 `scripts/scene.combat.gd` 中的 `CombatScene` 展示脚本, 可展示外部传入的 `CombatBattleStartNotify`.
- `scripts/`: Godot `.gd` 脚本.
- `scripts/net/`: 网络客户端脚本, `net.http.gd` 只封装通用 JSON HTTP 传输, `login.client.gd` 封装 login HTTP emailSession 业务语义, `gateway.client.gd` 封装 gateway TCP verify/AccountRecord/CharacterCreate/heartbeat, `auth.client.gd` 编排完整联网登录链路.
- `tests/`: 测试脚本、验证说明或后续自动化测试.

## 配置同步

只有允许原样复制的共享配置从 server 同步. 在客户端仓库根目录 `sa.desktop` 执行, 不在聚合目录 `sa.project` 执行 Git 检查. 同步前检查 `git status --short -- config`, 避免覆盖已有改动.

同步全部共享配置:

```bash
./cp.config.from.server.sh
```

可复制文件以脚本 `SYNC_CONFIG_FILES` 为唯一清单. 只同步指定共享配置时传入文件名:

```bash
./cp.config.from.server.sh common.sprite.yaml exp.yaml
```

源目录由 `SERVER_CONFIG_DIR` 覆盖, 未设置时使用脚本默认的 server/config 路径. 脚本在复制前检查所有请求文件和源文件, 跳过内容相同的目标文件; 非清单文件直接报错, 混合请求中出现不支持的文件也不会开始复制. 同步文件必须保持标准空格缩进; 客户端读取阶段不会把 tab 自动修成空格.

`pet.yaml`、`pet.sprite.yaml`、`技能.yaml`、`商店.yaml`、8个 `道具.武器.<类型>.yaml` 和7个 `item.equipment.<类型>.yaml` 不在同步清单中. 这些配置分别由 `make_pet`、`make_skill`、`make_store`、`make_weapon` 和 `make_armor` 从 RAW 按 C/S 规则导出, 必须通过对应编辑器的正式导出流程更新. 服务端`ai.yaml`同样由`make_ai`从RAW单独导出, 不生成客户端副本. `make_store` 的商品列表和上架候选读取 `config.raw/item.yaml` 中的已发布普通道具、`config.raw/道具.素材.yaml` 中的已发布素材、已发布武器、已发布装备及 `implementationStatus=published` 的宠物技能; RAW 中既有但来源未发布的历史定价仍保留, 不在编辑列表显示. 服务端版可能省略客户端展示字段或记录, 即使当前内容相同也不能用服务端版覆盖客户端版. 普通共享配置同步不自动触发写入两端的编辑器导出.

`make_character`维护的共享配置仍按脚本清单同步; `make_pet`、`make_enemy`和`make_task`的运行输出由各自编辑器事务同步. 复制完成只表示文件同步成功, 不代表运行时配置业务校验通过.

## 协议生成

共享协议只在 `D:\src\github.com\sa.project\server\proto` 维护. 客户端直接同步 `.proto` 源文件并生成 GDScript PB, 不依赖服务端 Go PB 生成结果. 在本项目根目录运行:

```bash
./cp.proto.from.server.and.gen.sh
```

脚本会先从 `SERVER_PROTO_DIR` 指向的 server/proto 单向同步共享协议到本地 `proto/`, 再复制到临时输入目录并仅移除 Godobuf 不支持的 proto3 `reserved` 声明, 通过 Godot headless 模式运行 `addons/godobuf/godobuf_cmdln.gd`, 以临时 `sa.proto` 作为总入口生成 `proto/sa.pb.gd`, 最后给文件头补上 `class_name PB` 和 `extends Node`. 项目内 `proto/*.proto` 始终保留完整 `reserved` 约束; 该声明不参与线格式和生成 API. 默认会从 PATH 依次查找 `Godot_v4.6.3-stable_win64_console.exe`, `Godot_v4.6.3-stable_win64.exe`, `Godot.exe` 和 `Godot`, 需要确保 Godot 所在目录已加入 Git Bash 的 PATH, 也可通过 `GODOT_BIN` 覆盖为绝对路径或其他 PATH 中的命令名:

```bash
GODOT_BIN=/path/to/Godot_console.exe ./cp.proto.from.server.and.gen.sh
GODOT_BIN=Godot ./cp.proto.from.server.and.gen.sh
SERVER_PROTO_DIR=D:/src/github.com/sa.project/server/proto ./cp.proto.from.server.and.gen.sh
```

运行期业务代码优先通过 `GPB.XXX` 使用协议. 如果协议枚举需要参与脚本 `const` 初始化, 该脚本可以保留本地 `Proto := preload("res://proto/sa.pb.gd")`, 避免 Autoload 在常量初始化阶段不可用. `GatewayClient` 的全部 TCP CMD 常量统一来自 `Proto.MsgID`, 不再手工维护十六进制副本.

`AccountRecord` 是账号级档案聚合根, cache 建号时写入 `create_timestamp_ms`, 同时创建固定 5 个非 nil 角色槽位和空宠物仓库; `character_record_list` 的数组下标是角色槽位, 空槽使用 `uuid == 0` 的 `CharacterRecord` 占位, 完整角色业务 key 是 `AccountRecord.aid + CharacterRecord.uuid`. 账号不保存昵称, 角色昵称来自 `CharacterRecord.nick`; 客户端读取角色资源 ID 时只使用 `CharacterRecord.asset_id`; `CharacterRecord.asset_id_record_map` 不再承载角色资源 ID、经验、元素、基础属性、创建时间、转生次数和上下线时间戳, 这些基础字段直接读取 `CharacterRecord.asset_id/exp/earth/water/fire/wind/available_point/vitality/strength/toughness/dexterity/create_timestamp_ms/rebirth_count/last_login_timestamp_ms/last_logout_timestamp_ms`; 测试、练级或任务地图 ID 只保存在 GTray.character_map_by_uuid 当前上线会话运行态中, 角色离线时清除且再次上线从0开始, 不写入角色档案; 宠物资源 ID 直接读取 `PetRecord.asset_id`, 宠物经验、忠诚度和 Raw/SavedBase 属性直接读取 `PetRecord`, `asset_record_base_map` 不再承载宠物资源 ID; `PetRecord.nick` 非空时显示用户自定义昵称, 为空时显示 `pet.yaml` 配置名称; `PetRecord.skill_id_list` 是固定 7 槽的实例权威技能栏, 新宠物从 `pet.yaml` 复制初值, 后续不再从模板回退; `CharacterRecord.pet_record_list` 是按携带顺序排列的角色随身宠物列表. 本轮不兼容旧账号档案; 如果旧 cache 档案没有固定 5 个有效角色槽位, 或任一宠物缺少完整 7 个技能槽, 登录校验会失败, 需要清理旧 cache 后重新创建账号.

`CharacterRecord.duel_point/charm/item_bag` 分别保存服务端持久化的 DP、魅力以及随身普通道具和装备. `[3490000,3499999]` 的角色独立资产位于 `CharacterRecord.asset_count_map`, 不占背包容量且不能存入账号共享仓库; 当前 `GPB.AssetID` 定义石币、银币和金币. `GRecord.get_character_item_count()` 和 `set_character_item_count()` 按 ID 范围统一访问两类容器. 设置窗口商店展示 `商店.yaml` 的道具商品, 素材页按现代素材 ID `310GGLL` 中的 `GG` 素材系编码提供自动换行的标签按钮, 只展示当前已售素材系并支持直接切换; `ShopPurchaseReq` 提交角色 UUID、道具 ID 和数量; `ShopPurchaseRes.cost_result_list` 返回全部支付资源的消耗量和最终余额, `GRecord` 一次性同步支付资源、装备背包和账号 UUID 游标, 响应前不预改本地档案.

`EquipmentRecord.record_base_map` 与 `record_modifier_map` 使用 `EquipmentRecordAttribute` 分别保存18项实例基础属性和普通附加修正, 均只存非0值且缺失的已知key按0处理; `element_attribute`原子保存一条元素类型和原版1-100百分比值, `additional_skill_id`只保存配置表之外后期添加的唯一角色可用技能, `0`表示没有附加技能. 五系异常精灵抗性由附加技能实时派生且不写入档案: 唯一附加技能属于异常精灵时, 对应类别固定`+10`, 其他四类固定`-10`; 麻痹、配置自带技能和普通技能不参与. 客户端拒绝显式0值、未知key、超出int32范围的属性值、非法附加技能及非法元素结构, 不读取仅由服务端持有的装备属性配置范围; 本轮不兼容旧装备数据. `AccountRecordRes`、角色上线和基础变化通知下发服务器有效属性, 客户端按角色 UUID 缓存; 角色面板和主场景优先使用服务器的最大HP、攻防敏、魅力、元素和武器类型. `CharacterEquipmentReplaceRes` 到达后, `GRecord.apply_character_equipment_replace()` 在账号副本中替换完整背包并只更新目标穿戴部位, 再完整校验背包、重建后的穿戴记录和有效属性, 全部通过后才一次性提交并发出变化信号.

客户端所有角色共用 `GRecord.account_record` 中的一份当前 `AccountRecord`, 各自的数据位于对应的 `character_record_list` 槽位. `GatewayClient` 只在登录成功信号中交付初始档案, TCP `login_session` 不缓存账号档案或有效属性列表; 登录后的角色、随身宠物和仓库宠物归属校验统一读取 `GRecord` 当前档案并核对会话 aid. 购买和换装仍可先在临时副本上完成校验, 成功后由 `GRecord` 提交为当前档案. 创建角色响应仅传递目标槽位和新 `CharacterRecord`, 由 `GRecord.apply_character_create()` 完成校验和复制后替换该空槽, 保留其他角色的资产、背包、穿戴、宠物和账号 UUID 游标, 随后发布角色变化及创建完成信号. 其他账号连接的迟到创建响应必须拒绝, 不得把登录时的旧账号快照写回.

战斗一级九宫按钮按下、有效选择战宠技能和指定战斗目标时播放原版点击音效217 `sas_17.wav`, 遵守对应角色的声音设置和战斗音效冷却. 空槽、无效技能及空白战场点击不播放选择音效. 宠物收回与放出时均在对应提示出现后、移动开始前播放原版音效216 `sas_16.wav`.

换宠二级菜单的256x320底图显示3个宠物槽位, 对应最多1只战斗宠物和2只待机宠物. 名字位于各槽首行, 等级、HP当前值、HP上限和忠诚度分别填在底图预留位置, 不额外绘制HP斜杠; 当前战宠名字为金色, 待机宠物名字为蓝色, 鼠标悬浮到名字时显示贴合文字的绿色呼吸框. 当前战宠和死亡宠物不可选择.

## 战斗开战前协议

`server/proto/msg.combat.proto` 和 `server/proto/msg.account.proto` 定义 server 权威战斗和账号消息协议; 本项目的 `proto/*.proto` 是生成前从 server/proto 同步来的副本. `CombatBattleStartNotify` 直接包含 server 生成的 UUID 字符串 `battle_id` 和场上可见 `unit_list`; 客户端只比较和透传该不透明标识, 不解析或参与计算. 背包宠物和备用宠物不进入开战快照, 避免把对方不应看到的资源发给客户端; 角色没有设置战斗宠物时只生成玩家角色单位, 客户端必须允许该角色独立参战. 客户端只发送自动遇敌开关, 单位级出手意图, 以及全部战斗动画播放完毕并进入非战斗场景后的 `CombatFlowCompleteReq`; 完成消息只确认客户端流程, 不参与胜负和数值结算. 客户端收到开战通知后从首回合1开始; 100秒deadline、敌方选招、默认动作、回合结果事件链和后续结算都由online控制.

- 战斗玩家单位使用 `CombatUnit.Key.aid + CombatUnit.Key.character_uuid + CombatUnit.Key.pet_uuid` 作为同一场战斗内唯一主键; `position` 只表示阵型/显示槽位, 不参与单位身份.
- 角色单位: `aid=AccountRecord.aid`, `character_uuid=角色记录 UUID`, `pet_uuid=0`, `character_id=角色资源 ID`, `pet_id=0`.
- 玩家可选出战宠物单位: `aid=AccountRecord.aid`, `character_uuid=归属角色记录 UUID`, `pet_uuid=宠物记录 UUID`, `character_id=归属角色资源 ID`, `pet_id=宠物资源 ID`; 没有 `PetCarryStatus_Battle` 宠物时该单位不存在.
- 怪物单位: `aid=0`, `character_uuid=0`, `pet_uuid=本场战斗临时 UUID`, `character_id=0`, `pet_id=服务端权威开战快照中的宠物模板 ID`.
- 发起方 1-5 号位是角色位, 6-10 号位是对应角色可选战斗宠物位; 客户端不再生成本地遇敌战斗, 每角色内存开关通过 `CombatAutoEncounterSetReq.character_uuid` 同步给 online, 由 online 触发带 `character_uuid` 的 `CombatBattleStartNotify`.
- 接受方如果 1-5 号位是角色位, 6-10 号位是对应角色携带宠物位; 如果接受方全是宠物, 则从 1,2,3... 顺延放置.
- `character_id != 0 && pet_id == 0` 表示角色单位, `character_id != 0 && pet_id != 0` 表示玩家宠物单位, `character_id == 0 && pet_id != 0` 表示怪物单位, `character_id == 0 && pet_id == 0` 为非法单位.
- `mount_pet_id != 0` 表示当前单位挂载骑宠资源, `mount_pet_id == 0` 表示没有骑宠; 骑宠记录 UUID 不单独传递.
- `CombatUnit.equipment=30`携带单位入场时的完整`CharacterEquipmentRecord`. `CombatEffect.equipment_changed=20`携带`8000007`更换装备的成败、完整装备、武器类型和有效战斗属性; 客户端按实际目标全量覆盖本场快照, 再应用服务端HP/MP夹紧delta. 账号私有`CharacterEquipmentChanged`通知同时原子更新背包、穿戴和有效属性缓存.
- `CombatUnit.skill_id_list` 只固化玩家战宠开战时来自 `PetRecord` 的 7 槽技能快照, 角色和 PVE 敌人单位均为空. 客户端的自动战斗选择和出招只读取玩家战宠快照, 支持待机、攻击、防御、破除防御和二至十段连续攻击, 不在战斗中回查模板或实时档案; 敌人的战斗技能、权重和目标策略由服务端从敌人显式引用的 AI 深拷贝并独立保存.
- `CombatRoundActionReq` 直接携带 battle ID、round、出手单位`CombatUnitKey`、`skill_id`和可选`arg_*字段`; 客户端只在技能需要目标时填写`arg_target_unit`或`arg_target_camp`. 普通攻击、防御、待机和逃跑都由固定技能ID表达, 不存在外层动作类型或重复的参数类型.
- 服务端只发送 `CombatBattleStartNotify`, `CombatRoundActionRes` 和 `CombatRoundResultNotify`, 没有 Prepare/Ready 通知. Result 返回已结算回合的 `event_list`, 下一回合的 `next_round_auto_action_unit_key_list` 和结束时的 `settlement`; `settlement`存在即表示战斗结束, 没有执行表现的单位不会出现在事件列表. 客户端按全局 `battle_result` 判断发起方或防守方胜利, 正式结算中的 `Unknown` 视为协议错误; `exp_reward_list`、`duel_point_change`和`item_reward_list`分别展示当前接收角色可见的经验、DP变化和道具奖励摘要, 不作为账号状态的权威同步来源.
- `next_round_auto_action_unit_key_list` 由服务端决定下一回合哪些玩家单位自动续招. 客户端播放完成后先重置提交标记并应用本角色的自动锁定, 再启动自动战斗和超时补交. 突击及地球一周的等待、释放回合跳过宠物选择, 释放后的下一回合恢复; 角色继续正常选招, 不由客户端推算跨回合状态.
- `CombatUnitStateDelta.hidden_changed/hidden`是单位隐藏状态的权威增量, `CombatEffect.visibility`说明同一步骤的业务原因. `hidden=true`立即隐藏角色节点、状态条和目标命中区域但不改变alive或在场状态; `hidden=false`必须在同一动作的Damage之前消费. 即时、延迟和后台积压战报都应用该增量.
- 每条 `CombatRoundResultNotify` 必须携带唯一的 `recipient_character_uuid`, 客户端只路由给该角色; 同一 `battle_id` 下不同角色分别接收独立消息, `settlement` 不得包含其他角色的经验、DP、道具或战宠结算. 单个角色收到最终结算或自己的`UnitLeave(Escape/Defeated/Detached)`后只移除自身路由, 其他本地角色继续接收同一战斗结果; 角色离线时清除该角色关联的全部路由.
- 服务端主动重置自动遇敌时复用 `CombatAutoEncounterSetRes(character_uuid, enabled, server_timestamp_ms)`; 普通设置响应和服务端主动推送的包头 `SessionID` 均固定为 0. SceneEnter 的主动 false 状态会同时清除客户端该角色的自动战斗开关.
- `CombatCamp_Initiator=0` 表示战斗发起方, `CombatCamp_Defender=1` 表示被攻击方. 当前客户端战斗链路仅开发 PVE; PVP 的识别、路由和交互全部留到后续明确开发.
- `CombatUnitAttribute.level` 使用服务端实际等级; 精确经验值只保留在角色和宠物持久化档案中, 不进入战斗属性快照.

## 核心模块

- `GatewayClient` 负责邮箱 get/read/delete 协议、系统邮件通知和 3 类 GM 文本到结构化请求的边界校验. `GTray` 按角色 UUID 保存当前运行期邮箱快照、页码、选择和加载状态, 在权威响应或通知到达后发布 `character_mailbox_changed`. `SettingDialogController` 只转发用户操作并将该状态绑定到对应 `AssetPanel`, 不把邮箱写入 `AccountRecord` 或本地配置.

- `WindowController`: `MainWindow` 内部窗口行为 helper, 不作为 Autoload 暴露; 具体执行真实 OS 窗口控制.
- `TrayController`: 控制系统托盘图标和固定功能菜单.
- `SettingDialogController`: 控制固定 `760x720` 的深石墨设置窗口、顶部全局设置、角色 1-5 标签、角色创建/上下线、角色级运行期开关、本地战斗策略和内嵌资产面板. 自动遇敌/自动战斗不进入配置保存入口; 快速战斗和详细战斗策略按角色 UUID 写回 `tray.yaml`; 组队/决斗只在服务器当前登录会话内生效.
- `SettingDialogController` 为每个访问过的有效角色槽位懒加载并缓存一个 `AssetPanel`: 控制器按角色 UUID 管理当前页签、角色/随身宠物选择、仓库宠物选择和当前运行期聊天消息; 内容布局、主题、共享列表/详情、聊天输入、状态菜单、经验道具菜单和数据绑定由 `AssetPanel` 与 `PetStatusListItem` 负责. 面板通过独立信号提交页签、角色或宠物列表选择、聊天文本、宠物状态及经验道具选择, 控制器按需保存状态或把合法业务请求交给 `GTray`, 不直接修改角色/宠物档案、EXP 或道具数量; `GTray.gm_command_message_received` 按角色回传 GM 成功或失败消息, `GRecord.character_changed`、`GRecord.pet_changed`、`GRecord.item_changed` 到达后按角色合并刷新已创建的对应面板. 状态不写本地配置.
- `NetHttp`: 位于 `scripts/net/net.http.gd`, 封装通用 JSON HTTP POST, 负责 HTTPRequest 生命周期、JSON 编解码和网络错误文案; HTTP 状态码对应的业务语义交给上层客户端处理.
- `LoginClient`: 位于 `scripts/net/login.client.gd`, 基于 `NetHttp` 封装 `POST /api/login/emailSession`, 请求体为 `email/password`, 成功响应保存 `account/aid/connectTicket/ticketExpireTimestampMs/gatewayKey/gatewayAddr`.
- `GatewayClient`: 位于 `scripts/net/gateway.client.gd`, 使用 login 返回的 `gatewayAddr/connectTicket` 建立 TCP 连接并处理账号, 角色和战斗协议. 客户端按消息 ID, 包体业务标识和对应的待处理请求处理响应, 各类请求分别维护 pending 状态; 商店购买保持单个待处理请求, 用于匹配可堆叠商品最终数量或新增装备列表的权威响应并锁定购买控件. 客户端请求, 普通响应和服务端主动推送的包头 `SessionID` 均固定为 0. 8 秒超时仅用于建立 TCP 连接, 当前未实现请求响应超时处理.
- `AuthClient`: 位于 `scripts/net/auth.client.gd`, 编排 `LoginClient` 和 `GatewayClient`, 对设置窗口只暴露完整联网登录成功或失败信号; 登录成功后 `GatewayClient` 会释放给 `GTray` 持有, 让战斗推送生命周期不依赖设置窗口.
- `OptionsDialogController`: 控制托盘 `选项...` 打开的标签窗口, 只保留 `关于` 页展示项目信息, 不再持有登录配置、AuthClient 或 GatewayClient.
- `GMainWindow`: Godot Autoload 主窗口实例入口, 全局单例统一使用 `G` 前缀; 只保存 `MainWindow._ready()` 注册的真实主窗口实例, 不执行窗口初始化, 方便托盘和后续窗口相关模块直接通过 `GMainWindow.main_window` 访问主窗口.
- `GTray`: Godot Autoload 全局托盘流程入口, 持有每角色 `online/auto_encounter/auto_combat/pending` 内存状态, 接收按 `character_uuid` 路由的 online 战斗推送, 协调角色槽位标签与 MainWindow 的多 game/combat 场景. 角色、宠物和道具的权威快照通知由 `GTray` 统一交给 `GRecord` 应用; 道具最终数量应用前会与当前档案比较, 仅在成功应用正向差值后显示金色获得道具飘字, 响应消息只确认请求结果, 不再重复修改本地档案. 商店购买由 `GTray` 统一校验登录、在线和非战斗状态, 再把成功响应交给 `GRecord` 原子应用.
- `GTrayConfig`: Godot Autoload 全局托盘配置入口, 全局单例统一使用 `G` 前缀; 负责窗口状态、菜单字体大小、颜色主题、调试边框开关和设置窗口 UI 状态的读取与写回, 本地运行期 `tray.yaml` 缺失或 window/menu 不完整时从模板重建, `setting` 缺失或字段结构落后时会按当前模板补齐并保留可识别值, 旧 `window.scale` 会迁移为 `setting.window.scale`, 旧 `window.opacity` 会迁移为 `setting.window.opacity`, 旧 `battle_dialog` 会迁移为 `setting`; 模板缺失或字段类型错误直接 assert, YAML 序列化或文件写回失败时明确报错并向调用方返回失败.
- `GCombatFormation`: Godot Autoload 全局战斗站位入口, 全局单例统一使用 `G` 前缀; 提供发起方和接受方各 10 个固定窗口坐标, 并按锚点 y 值计算绘制层级.
- `GMainWindowGuideDrawer`: Godot Autoload 主窗口调试辅助绘制入口, 全局单例统一使用 `G` 前缀; 绘制 17 条窗口对角辅助线、双方固定点位和坐标标签, 不新增绘制节点, 不参与鼠标命中和输入分发.
- `MainWindow`: 保存按槽位缓存的 game/combat 场景和按槽位隔离的战斗转场状态; `CharacterWindowManager` 只迁移这些现有场景并管理窗口壳、布局、吸附、显隐和聚焦, 不重建业务状态.
- `GPetCalculator`: Godot Autoload 宠物面板和成长显示计算入口, 全局单例统一使用 `G` 前缀; 提供 `calculate_pet_hp(...)`, `calculate_pet_attack(...)`, `calculate_pet_defense(...)`, `calculate_pet_agility(...)`, `calculate_pet_observed_growth(...)`, `calculate_pet_total_growth(...)` 和 `predict_pet_attribute(...)`. 它只换算服务端记录中的 Raw 四维并处理界面展示, 不生成或升级宠物.
- `GRecord`: Godot Autoload 运行期账号档案入口, 全局单例统一使用 `G` 前缀; 作为 `Node` Autoload 保存当前服务端 `AccountRecord` 和完整登录 session, 只允许在 HTTP + gateway + AccountRecord 流程成功后写入. `get_character_item_count()` 和 `set_character_item_count()` 按 ID 范围统一访问普通背包道具与角色独立资产; `apply_character_base_changed()`、`apply_character_pet_changed()` 和 `apply_character_item_changed()` 分别合并角色基础字段、完整宠物记录和道具最终数量, 再发出 `character_changed`, `pet_changed`, `item_changed` 信号; `apply_pet_skill_set()` 在账号副本中同时校验并替换完整宠物记录与石币终值, 全部成功后才一次提交并发布宠物和道具变化; `apply_item_warehouse_deposit()` 和 `apply_item_warehouse_withdraw()` 只允许在角色背包与账号道具仓库之间移动普通道具或装备, 再发出 `item_warehouse_changed`; `apply_shop_purchase()` 校验服务端成交快照后原子替换账号档案中的支付资源、可堆叠商品或装备背包及 `used_uuid`.
- 武器换装链路: `GatewayClient` 允许同一角色连续发送替换请求并按有序响应消费 pending 记录; `GTray` 只检查登录、角色在线和非战斗状态; `AssetPanel` 负责悬停、拖拽和合法落点; `GRecord` 负责严格校验并原子应用完整权威响应. 请求前、等待中和失败后都不修改账号档案.
- `GPB`: Godot Autoload 协议入口, 指向 `proto/sa.pb.gd`, 运行期业务脚本优先通过 `GPB.AccountRecord`, `GPB.CharacterRecord`, `GPB.AssetIDRecord` 等名字访问 Godobuf 生成类型.
- `GameScene`: 游戏内容场景, 由 `MainWindow` 在角色上线成功后按槽位创建和缓存, 使用 `initialize(slot_index, character_record)` 注入的上线角色记录; 通过 `CharacterRecord.asset_id` 获取角色资源 ID, 再用 `CharacterFramePlayer` 按角色资源 100% 原始尺寸播放空手向下站立动画并显示角色信息; 自动遇敌由 `GTray` 同步给 online 并等待服务端推送开战.
- `Constants`: 集中定义项目配置文件路径、主窗口业务场景路径、窗口尺寸、调试边框参数、宠物/角色/通用精灵资源目录、动画播放默认参数和运行期 proto 枚举顺序数组. 宠物/角色 ID 范围、稀有度范围、方向、元素、动作和武器类型统一来自协议生成枚举; 因这些枚举参与 `const` 初始化, `Constants` 内部保留本地 `Proto` preload, 运行期调用方优先使用 `GPB`; 配置表字符串 key 不放在公共常量中, 只在对应配置解析或显示边界转换为枚举.
- `Share`: 集中放置跨模块复用的轻量工具函数, 包括配置字段读取、基础类型解析和资源 ID 范围判断.
- `GCfgMgr`: Godot Autoload 全局入口, 全局单例统一使用 `G` 前缀; 位于 `GPetCalculator` Autoload 后启动, 在主场景前触发 `ConfigManager` 初始化, 并暴露 `skill`, `pet_config`, `character_config`, `common_sprite_config`, `experience` 和 `item_config`.
- `ConfigManager`: 位于 `config/manager.gd`, 同时作为 `GCfgMgr` Autoload 和共享配置管理器, 集中提供 YAML 读取, `assets load -> config load -> config check -> assemble` 流程和共享配置实例.
- `AssetsConfig`: 位于 `scripts/assets/assets.gd`, 统一扫描 `assets/pet`, `assets/character`, `assets/common` 和 `assets/item`; common与item资源按顶层同基名 PNG 和 `.tpsheet` 建立 `相对assets的无扩展名路径 -> FrameTable` 全局索引, 宠物和角色资源继续按现有复合文件名建立索引; `.tpsheet` sprite 帧号必须使用 `frameid` JSON 数字, 缺失字段、字符串或非整数值会导致加载失败; sprite 内联 offset 必须是 `[x, y]` 两项数组, 加载后会换算成 `TexturePackerFrame.anchor_position`; `FrameTable` 保存资源名称、资源 ID、真实图集路径和 `frame_id -> TexturePackerFrame` 帧表, 各配置对象只挂载引用, 不复制每帧数据, Texture2D首次使用时才加载.
- 角色骑宠资源索引: `AssetsConfig` 额外解析三段共享名和四段专属名, 保存 120 份共用及 96 份专属 `FrameTable`; `FrameTable.get_atlas()` 负责首次使用时加载并缓存贴图, 因此共用骑宠不会为四个颜色角色重复保存帧表或贴图对象.
- `ConfigSkill`: 缓存 `config/技能.yaml` 的角色与宠物共用技能定义并拒绝旧 `cost`; 技能商品和多资源价格由 `ConfigStore` 从 `config/商店.yaml` 统一提供.
- `ConfigInformation`: 校验 `config/information.yaml` 的来源、路径数组和正文, 保留同级重名叶节点, 并在 `assemble()` 阶段按原记录首次出现顺序组装设置窗口使用的主题树.
- `ConfigPetSprite`: 缓存 `config/pet.sprite.yaml` 中 `attack/faint/hurt/defense/stand/walk` 六个宠物动作, 校验 sprite ID、八方向、动作和帧号完整性; `framesPerSecondByAction` 必须恰好包含这六个动作的有限正数, 并写入每个方向的 `PlayInfo.frames_per_second`; `attackActionSoundFrameNumberList` 和 `attackActionSoundIdList` 必填、等长但允许同时为空, 非空帧号从1开始、严格递增、由八方向共享且不得超过任一方向攻击帧数, 音效 ID 必须存在于 `OriginalAudioCatalog.PET_ATTACK_ACTION_SOUND_IDS` 白名单, 原版新增 ID 时必须先补全局映射; `attackImpactFrameNumberList` 和 `attackImpactSoundIdList` 均为必填非空数组, 命中帧遵守相同帧号约束, 命中音效列表必须与命中帧列表等长且只允许原版 ID `250/251/252/254`.
- `ConfigPet`: 按 `pet.<系别>[]` 缓存 `config/pet.yaml` 的客户端展示配置, 提供宠物 ID 和系别查询, `has_id(id)` 和 `get_by_id(id) -> ConfigPet.Entry`; `Entry` 保存名称、`family_name`、sprite ID、稀有度、`growthAttributeId`、技能槽位、组装后的 `direction_action_frames`, `frame_by_id`, `atlas_path` 和按需加载的 `atlas`. `check()` 校验成长属性、非 0 技能槽位和 sprite ID 引用; `assemble()` 从 `ConfigGrowthAttribute` 挂接明确类型的元素、固有属性和 `panel_reference`, 从 `ConfigPetSprite` 合成播放缓存, 再按唯一宠物名称及 sprite ID 关联 `AssetsConfig` 帧表并逐帧校验.
- `PetSynthesisAnimationPlayer`: 通用宠物加工核心动作播放器, 接收任意有效宠物 ID、锚点和初始方向, 始终复用该宠物自身的Stand帧及FPS, 按原版`右邻方向 -> 原方向 -> 左邻方向 -> 原方向`摆动. 默认随机2-15轮, 每轮切向间隔从15个站立序列项递减到最少4个; 重复调用会取消旧宠物播放.
- `PetSynthesisSequencePlayer`: 人·宠加工界面的表现编排器, 合成按素材顺序、附技能/附元素按目标装备后接素材顺序, 驱动同一只宠物Walk到30格背包中的真实位置; 最多接受目标加8种素材共9个锚点, 到达后衔接通用Stand摆动, 动画完成才通知界面发送请求; 响应到达后Walk返回初始预览位置. 原版音效固定使用`212/sas_12.wav`、`204/sas_04.wav`、`216/sas_16.wav`和`115/sam_16.wav`.
- `ConfigPet.PlayInfo`: 宠物单个方向和动作组合的播放缓存, 保存 `ids`、原版 `frames_per_second`、攻击动作声音帧及音效 ID、攻击表现命中帧及逐命中音效 ID; key 为 `Vector2i(direction, action)`, 由 `ConfigPet.Entry.get_play_info(direction, action)` 直接定位. 宠物显示位置由场景或控制器固定锚点决定, 不再由 `PlayInfo` 提供画布尺寸.
- `ConfigCharacter.PlayInfo`: 角色单个方向, 武器类型和动作组合的播放缓存, 保存 `ids`、`frames_per_second`、攻击动作声音帧及音效 ID、攻击表现命中帧及可播放命中音效 ID; key 为 `Vector3i(direction, weapon, action)`, 由 `ConfigCharacter.Entry.get_play_info(direction, weapon, action)` 直接定位. 角色显示位置由场景或控制器固定锚点决定, 不再由 `PlayInfo` 提供画布尺寸.
- `ConfigCharacterSprite`: 缓存 `config/character.sprite.yaml` 的角色和角色骑宠动画配置, 校验动画 ID、八方向、动作和帧号完整性; `framesPerSecondByAction` 必须恰好包含13个有限正数. 攻击动作声音帧与 ID 列表必填、等长且允许同时为空; `attackImpactFrameNumberList` 必填非空, `attackImpactSoundIdList` 必填且允许为空或与命中帧等长. 4组事件 Raw 列表必须按帧位置与声音 ID 等长, 原版无WAV的命中声音ID 255只允许存在于 Raw; `<action>Raw` 只在原版动作与生效动作不同时出现, 加载器校验后不创建播放缓存.
- `ConfigCharacter`: 缓存 `config/character.yaml` 的角色基础配置, 提供 ID 查询和 `get_by_id(id) -> ConfigCharacter.Entry`; `load()` 校验基础字段和全部武器到动画 ID 的引用, `check()` 校验引用存在, `assemble()` 合成方向、武器和动作播放缓存, 并挂载 `AssetsConfig` 按复合文件名扫描得到的帧表与真实图集路径.
- `ConfigCharacter` 骑宠索引: `load()` 要求显式提供数组类型的 `mounts`, 允许0-N条并读取每条 `petId/spriteId`; `check()` 校验重复宠物、宠物和角色动画引用, `assemble()` 按实际条目为每个角色构建 `Entry.mount_resource_by_pet_id`. 空数组合法并表示没有骑乘动画能力; `get_mount_resource(character_id, pet_id)` 是运行时唯一查询入口.
- `ConfigCommonSprite`: 缓存 `config/common.sprite.yaml` 的精灵 ID、必填 `common/...` atlas路径和有序帧号, 校验条目、分类及对应 `.tpsheet` 的实际帧引用, 为每个 Entry 挂载所属共享帧表, 并通过 `GCfgMgr.common_sprite_config` 按需加载该分类的 atlas.
- `FramePlayer`: 底层图集帧播放器基类, 位于 `scripts/animation/player.gd`; 保存 atlas、帧索引、当前帧序列、speed 和 loop, 负责 `_process()` 推进帧、`_draw()` 绘制 atlas region 和辅助线, 并逐项发出 1-based `frame_entered` 与非循环 `playback_finished`; 大 delta 会补发全部跨越帧, 回调暂停或切换动作后立即停止旧序列推进.
- `PetFramePlayer`: 宠物专用播放器, 位于 `scripts/animation/pet.player.gd`; `play_pet(pet_id, direction, action, target_anchor_position)` 按宠物 ID 直接显示动作, 将 `PlayInfo.frames_per_second` 原样传给底层播放器, 并把播放器节点放到调用方指定的目标锚点.
- `CharacterFramePlayer`: 角色专用播放器, 位于 `scripts/animation/character.player.gd`; `play_character(character_id, weapon, direction, action, target_anchor_position)` 按角色 ID, 武器, 方向和动作直接显示角色; 角色播放速度和循环使用默认动画常量.
- `WindowsClickThroughHelper`: 调用 Windows native helper, 对主窗口和独立角色窗口切换真实点击穿透并应用工具窗口样式.
- `ConfigExp`: 缓存 `config/exp.yaml` 的经验等级配置, YAML 每级只声明累计总经验上界 `max`, 加载时派生运行期 `min_exp`; 提供 `get_level(total_exp)`, `get_level_min_exp(level)`, `get_next_level_total_exp(total_exp)` 和 `is_max_level(total_exp)`; 经验参数都是累计总经验, 最高级没有下一等级时返回 `-1`, 迁移期兼容战斗工厂可用 `get_level_min_exp(level)` 写入能推导出指定等级的最低总经验.
- `ConfigItem`: 合并缓存普通道具、素材、货币、8类武器和7类装备配置的`items.<group>.<id>`条目, 提供ID查询、使用效果分类、懒加载纹理及未引用资源明细; 普通道具、素材和货币分别使用`item`、`material`和`currency`分组. 非零sprite必须引用存在的 `item/...` 图集帧. 武器和七类装备必须位于对应协议分组区间、使用非零sprite且禁止配置use; 首饰额外要求 `accessory_type` 匹配六类协议值及对应 ID 子区间. `assets/item` 中完整但未引用的图集和帧只汇总报告, 被引用资源缺失或PNG/tpsheet不成对则启动失败.
- `CombatEffectPlayer`: 位于 `scripts/combat/combat.effect.player.gd`, 使用特效 Entry 所属资源分类的 atlas 和帧表, 以 8 FPS 解释通用 YAML 帧序列, 支持一次播放、循环和停在末帧三种生命周期.
- `CombatEffectController`: 位于 `scripts/combat/combat.effect.controller.gd`, 只管理纯表现特效的创建、跟随、头顶堆叠、暴击五颗星扩散、死亡三颗星轨道和原版 Guard! 单帧生命周期; `clear_unit(token)`在UnitLeave时清理该单位的持续特效和死亡轨道. 状态回合、HP 和技能判定始终由服务端 delta 决定.
- `CombatTransitionController`: `MainWindow` 内部唯一战斗转场 helper, 位于 `scripts/combat/combat.transition.controller.gd`; 负责透明窗口桌面与 viewport 合成截图、进入战斗 8x6 方格动画、退出战斗 2x2 四角动画、黑场、窗口缩放跟随、取消和采集失败降级, 不拦截窗口拖拽输入.
- `CombatScene`: 战斗内容模块脚本, 位于 `scripts/scene.combat.gd`, 消费 online 下发的 Start/ActionRes/Result, 在同一共享战场展示全部队员、可选战宠和敌人的动作、命中帧特效、持续状态、回合号和伤害/治疗/MISS 数字, 但只控制本地角色及战宠; 己方存活单位使用原版8806/8807/8805 HUD显示即时HP, 本地角色额外显示黄色MP, 填充按40px整数截断且不做平滑动画; 顶部居中显示回合号, 选招期间用原尺寸白色数字显示客户端50秒倒计时, 本地单位全部提交或进入战报、离场、结算阶段后隐藏; 独立CombatActionPanel负责原版九宫按钮、咒术列表、战宠7槽、目标提示和等待确认状态. 每场战斗首次进入角色操作时默认保持攻击按下并直接选择敌人; 后续回合只恢复上次成功提交的攻击/精灵/道具/捕获入口, 不恢复具体精灵、道具或目标, 防守/换宠/逃跑返回主面板, 捕获遇到宠物满栏也返回主面板. 开战时先准备权威回合状态, 转场期间缓存结果且不提交动作, 双方以300px/s和60Hz物理Tween入场, Walk直接使用各自动作配置FPS; 入场完成后才显示回合号并正式激活. 角色与宠物动作可由手动操作、自动战斗设置或回合超时默认动作提交 `CombatRoundActionReq`, 并按`event_list -> action_step_list -> effect_list`数组顺序消费逻辑结果; 多来源事件按声明来源列表顺序识别为合击, 客户端自行完成同时接近; 非末成员在最后命中帧放行下一成员, 自己继续完成余下动画和命中停顿, 等待约280ms后独立归位; 最后成员显示总伤害, 完成目标收尾并最终归位. 所有成员保持各自动作配置FPS. 普通/暴击/防守/闪避/击倒/击飞、镜精/光精/守护精、施法结果和状态生命周期都只消费当前动作及效果的服务端字段. 自动战斗选择逃跑时提交技能`8000003`且不携带目标参数; 普通Escape先在主动单位头顶显示8819并按原版节拍原地加速Walk. 成功时同一步骤的`UnitDeltaList`应用角色和战宠的`escaped=true`状态, `UnitLeave(Escape)`列出的单位再共同Walk出画面; 失败时原地减速Walk、显示8813, 角色播放Sad并转回战场, 且不产生状态delta或UnitLeave. 敌人AI普通逃跑复用同一表现; 宠物低忠诚触发的BQ/8821离场仍未接入. `UnitLeave(Defeated)`在Knockback后移除, `UnitLeave(Detached)`在同一回合其他播放前预处理. 本地角色个人离场时播放完当前结果后退出战斗场景且不伪造settlement, 其他参与者继续. 宠物待机生成无效果的实际动作步骤, 客户端不新增提示或特效; 破除防御成功或失败都在攻击方头顶显示8822, 失败不追加8812. 未执行动作不下发. 收到携带`settlement`的结果并播放完动画后停留300ms, 再由`MainWindow`完成退出转场或后台直接恢复.
- `CombatFormation`: 位于 `scripts/combat/combat.formation.gd`, 通过 `GCombatFormation` Autoload 暴露; 按固定窗口坐标计算发起方和接受方各 10 个战斗站位, 按锚点 y 值计算绘制层级, 并保留原版14ms、32方向和speed code纯计算供行为验证; 实际单位移动由CombatScene的60Hz物理Tween负责, 每次更新只写入整数绘制坐标.

## 序列帧播放流程

`FramePlayer` 位于 `scripts/animation/player.gd`, 只负责播放已经解析好的帧号序列. 宠物入口由 `PetFramePlayer` 提供, 角色入口由 `CharacterFramePlayer` 提供; 两个具体播放器负责读取对应配置和校验动作参数, 再把 atlas、`frame_by_id`、`PlayInfo.ids` 和播放 FPS 注入底层 `FramePlayer`. 宠物 FPS 直接来自 `PlayInfo.frames_per_second`, 客户端播放阶段不再按帧数或动作类型计算.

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

- `tests/test_make_pet_core.tscn`: headless 自动验证宠物编辑器主题、发布状态、工具栏路径提示、面板参考值、YAML无损编辑, 以及音效下拉菜单按 `ID - WAV文件名` 显示但仍保存数字ID. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . --scene res://tests/test_make_pet_core.tscn`; 必须运行 `.tscn` 场景, 不要通过 `--script` 直接运行继承 `Node` 的 `test_make_pet_core.gd`.
- `tests/test_make_character_core.tscn`: headless 自动验证角色编辑器无损 YAML、固定结构、三态测试状态、撤销/重做、引用索引、兼容sprite筛选和完整资源校验. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_character_core.tscn`.
- `tests/test_make_character_save_transaction.tscn`: headless 自动验证角色编辑器双文件显式保存、外部冲突阻止和提交失败回滚. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_character_save_transaction.tscn`.
- `tests/test_pet_offsets.tscn`: 独立同类宠物偏移播放测试页, 不是主流程场景; 调试时可通过运行当前场景、`--scene` 参数或临时设为 `project.godot` 的 `run/main_scene` 启动.
- 运行方式: 在 Godot 中打开该场景后运行当前场景, 或使用 `--scene res://tests/test_pet_offsets.tscn` 启动, 默认选择 `40001` 同类组, 同屏显示 `4000101` 到 `4000106`.
- 该测试场景启动时会临时恢复普通可调整窗口, 关闭桌宠透明、无边框和置顶标志, 避免沿用主项目的小透明桌宠窗口.
- 控制项: 同类组选择、`attack/faint/hurt/defense/stand/walk` 动作、8 个方向、播放/暂停、上一帧/下一帧、动作上/下、方向左/右、循环、辅助线和 frame/anchor_position/region 信息; 键盘方向键左右切方向, 上下切动作.
- 验证重点: 同类宠物同屏同步播放时, 每个宠物的锚点辅助线应稳定, 用于对比相似宠物的每帧 `anchor_position` 是否能修正动画抖动.
- `tests/test_character_offsets.tscn`: 独立角色偏移播放测试页, 不作为默认启动场景.
- `tests/test_character_mount_assets.tscn`: headless 自动验证76个角色按各自 `mounts` 实际条目生成骑宠资源, 其中角色1600200配置10条, 当前600个绑定只引用217份唯一帧表、121份三段名资源被同名颜色角色共用、96份四段名资源保持角色专属, 且运行时可按角色 ID 和 pet ID 直接索引, 测试过程不提前加载骑宠 PNG. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_character_mount_assets.tscn`.
- 运行方式: 在 Godot 中打开该场景后运行当前场景, 或使用 `--scene res://tests/test_character_offsets.tscn` 启动, 默认选择 `1000000` 角色组, 同时显示 `1000000/1000005/1000010/1000015` 四个颜色变体.
- 控制项: 角色组选择、武器类型选择、`attack/wave/faint/hurt/defense/sad/angry/sit/stand/throw/nod/walk/happy` 动作、8 个方向、播放/暂停、上一帧/下一帧、循环和辅助线; 方向键左右切换方向, 上下切换动作.
- 验证重点: 2x2 四角色同步播放时, 同组不同颜色的锚点辅助线应稳定且动作节奏一致, 用于观察合并后的角色 `anchor_position` 是否能修正动作抖动.
- `tests/test_combat_developer_log.tscn`: headless 自动测试服务端开战快照、回合事件、伤害、状态变化、`AttributeModifier`、`DodgeBoost`、`Transformation`、恐吓离场、全局胜负及经验/DP/道具结算格式化为开发者战况日志, 验证严格使用 `===1回合===` 标题、不同角色日志互相隔离以及单场 UTF-8 文本达到 1 MiB 后显示明确截断标记. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_developer_log.tscn`.
- `tests/test_combat_action_ui.tscn`: headless 自动验证原版战斗九宫、272x292咒术底板、272x281物品/换装弹框、宠物技能弹框和256x320换宠弹框的必需frameid、ADRN offset与640x480坐标; 覆盖九宫格与角色二级窗口同时显示、二级窗口和待选目标时直接切换主指令、15格装备选择、关闭、`arg_equipment_*`, 当前/死亡宠物禁用、51元素阈值、收回/取消、`arg_switch_pet_uuid`, 以及确认锁、战宠7槽、角色指令跨回合恢复、绿色呼吸悬停与按下帧分离、咒术五行透明点击区、可用及不可用精灵行呼吸框、不可用精灵红字/原版无效提示音、精灵悬停时所属装备原尺寸图像、纯数值消耗/当前MP和效果说明、可用及禁用道具格呼吸框与清理、附加精灵及重复技能首来源. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_action_ui.tscn`.
- `tests/test_combat_pet_switch.tscn`: headless 自动验证`UnitLeave(Switch) -> UnitEnter`序列化和效果顺序, 仅收回、直接放出、替换、UnitEnter当前HP; 8809 `Come On!`与8810 `Go!`各出现后等待40次14ms逻辑更新, 再以每次约3px移动宠物. 旧宠Walk到主人后与8809一同消失, 新宠从主人处Walk到战斗站位后恢复Stand、显示状态条并移除8810. 换宠提示由移动结束控制, 其他固定提示仍按84次逻辑更新释放. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_pet_switch.tscn`.
- `tests/test_combat_skill_protocol.tscn`: headless 自动测试角色攻击、防御、逃跑和宠物待机的`CombatRoundActionReq`序列化结果, 验证无战斗宠物时只包含玩家角色和敌方单位的开战快照可正常准备, 并校验 13 个宠物技能的原版价格、二至十段配置、破除防御和连续攻击客户端支持, 以及自动战斗只从玩家战宠的 `CombatUnit.skill_id_list` 实例快照选招而不回退宠物模板. 敌方单位的该字段为空, 敌人技能槽不参与客户端选招. 逃跑结果保留技能ID和主动角色, 成功时角色/战宠按顺序携带两个`escaped=true` delta和`UnitLeave(Escape)`, 失败时没有状态delta或UnitLeave, 并验证`attribute_modifier`、`dodge_boost`和`transformation`三个oneof分支可往返序列化且被识别为施法效果; 同时验证战斗换弓成功后先以弓形象播放一次Throw再恢复Stand, 且下一次普通攻击进入弓攻击表现, 爪在角色表现边界复用原版空手动作, 同来源同技能的三个主动伤害步骤组成一个连续攻击组, 后续反击保持独立协议步骤但共用同一条近战播放链. 无反击时的播放标志为`首段接近不归位 -> 同目标不接近不归位 -> 换目标从当前位置接近并在末段归位`; 有反击时主动末段暂缓归位, 全部Counter步骤结束后仅让最初主动攻击者统一归位. 测试还覆盖攻击者中途死亡后停止剩余段且不归位. `CombatScene`基础UI在顶部居中显示回合Label, 选招期间使用`900000100`数字组原尺寸显示50秒倒计时, 本地单位全部提交或进入战报、离场、结算阶段后隐藏, 且不创建独立倒计时画布. 双方阵营的角色和宠物统一在当前帧头顶显示白色普通伤害或红色暴击 displayed_damage 数字, 正HP/MP delta分别显示不带加号的绿色/黄色数字; 同时恢复时绿色在上、黄色在下间隔4px. 伤害和恢复数字按实际帧宽以1px间距居中拼接后在运行时统一缩放为50%, 用相同时长上飘50px并回落, 回到原位停留0.8秒后消失, 统一技能配置已加载. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_skill_protocol.tscn`.
- `tests/test_combat_charge.tscn`: 验证突击30/31和已发布三重突击605的原版描述、学习费用证据、配置边界、编辑器目录映射、正式C/S配置和客户端技能支持; 通过协议序列化往返及真实战报入口覆盖无动画即时播放, 延迟播放, 后台积压战报, 其他角色单位过滤, 连续3回合锁定, 第4次行动释放后恢复选择. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_charge.tscn`.
- `tests/test_combat_earth_round.tscn`: 验证原版120从编辑器目录排除、121映射`8100121`且已发布、`earthRound`参数边界和正式C/S配置; 覆盖单个敌方目标、隐藏目标排除、Visibility协议序列化、角色与状态条隐藏、发起方`(-106,8)`和防守方`(746,472)`场外现身、普通攻击归位, 以及即时、延迟和后台状态消费. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_earth_round.tscn`.
- `tests/test_combat_guardian.tscn`: 验证忠犬20/21/22的真实RAW、原始名称和2500石币证据、待测试发布门槛、测试配置选招及协议序列化; 覆盖主人声明目标与守护宠实际伤害目标映射、原版速度码16横向穿场、双方阵营方向、存活归位、死亡清理以及即时、延迟和后台积压战报. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_guardian.tscn`.
- `tests/test_combat_no_guard.tscn`: 验证不防守战法150/151/152的真实RAW、原始名称/说明/价格、三字段边界、行为块互斥和待测试发布门槛; 测试配置注入后覆盖手动/自动无目标请求序列化, 以及无效果主动步骤在即时、延迟和后台积压战报中不移动、不切攻击或受击动作. 实际闪避与反击沿用普通Dodge/Counter表现. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_no_guard.tscn`.
- `tests/test_combat_power_balance.tscn`: 验证背水之战50-54的真实RAW、52/53独立映射、原始名称/说明/价格、Tb与道具22045证据、字段边界、行为互斥和待测试发布门槛; 测试配置注入后覆盖手动/自动敌方目标请求、协议序列化及普通物理即时、延迟和后台积压战报. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_power_balance.tscn`.
- `tests/test_combat_escape_presentation.tscn`: 独立验证普通Escape入口会被事件播放队列等待, 人物成功时仅在主动人物头顶显示8819并让UnitLeave列出的角色与战宠共同平移出画面, 其中死亡战宠保持死亡姿态且不切换Walk; 人物失败时按8819 -> 8813顺序执行加速Walk、减速Walk、Sad和转回战场, 敌人AI普通逃跑复用相同提示与场外方向, 且全部权威delta在表现结束后才应用. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_escape_presentation.tscn`.
- `tests/test_combat_result_recipient.tscn`: headless 自动验证同一战斗中A、B分别只收到以自身UUID为`recipient_character_uuid`的独立结果, A的结算或个人UnitLeave只清除A的战斗映射, B继续保留; 同一客户端角色离线时清除该角色关联的全部战斗路由. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_result_recipient.tscn`.
- `tests/test_combat_bow.tscn`: headless 自动验证`common/战场.武器`中的8762-8777箭体和8778-8793箭影方向表、真实32方向选帧、箭影预走3次、箭体上移28px、20px到达距离、14ms倒计时、实时目标追踪和抛物线; 同时验证弓动作第11项`sap_10`、第12项发射、每支非末箭固定回退3项、10箭无5箭分批、前箭未命中即可发射后箭、后发近箭可先到. 端到端部分走`CombatScene`的协议分组、连续换目标、原地发射、独立到达、全部结果等待及最终单次站立. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_bow.tscn`.
- `tests/test_combat_throwing_stone.tscn`: headless 自动验证8664-8672投掷石资源、共用原版弹道、实时目标追踪、700ms碎裂主动画、3块碎片与420ms生命周期; 端到端覆盖角色原地Throw、角色配置释放帧、Hit/Miss/Dodge、多步骤顺序、创建失败兜底、最终单次Stand和无残留节点. 麻痹状态复用`common/状态`图集中的8622-8625帧, 状态Add播放8622特效, Remove停止表现. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_throwing_stone.tscn`.
- `tests/test_combat_throwing_axe.tscn`: headless 验证8636-8663投掷斧本体与影子、八方向帧序、飞行同步和到达清理; 端到端覆盖前后排单目标、Hit/Miss/Dodge、多步骤顺序、Throw释放帧、创建失败兜底、最终单次Stand和无残留节点. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_throwing_axe.tscn`.
- `tests/test_combat_boomerang.tscn`: headless 自动验证`common/战场.武器`中的8590-8597八方向帧按48 FPS持续顺时针循环、上下阵营使用同一旋转方向、四组合法武器路径的原版控制点、下方站位0朝正上Throw、跨阵营每2次原版更新最多转一扇区、初始预走、逐目标到达暂停和恢复、80px接取及10px回收. 轨迹回归覆盖双方角色站位0-4与目标前后排共20组完整回程, 并断言飞行锚点始终位于640x480战场内. 端到端部分验证一次Throw只创建一个镖体、角色级原版释放事件帧、服务端目标步骤顺序、Wave第1帧冻结16次14ms更新、`sap_14`和最终无残留. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_boomerang.tscn`.
- `tests/test_combat_effects.tscn`: headless 自动测试项目战斗表现固定60Hz、`common.sprite.yaml` 多资源分类和实际图集帧引用、`FramePlayer` 跨帧信号、技能 ID 到治疗特效映射、状态 Add/Update/Remove 与属性反转生命周期、头顶堆叠、暴击五颗星的27帧60Hz大小星时间线与扩散距离、暴击与防守同时成立时暴击星覆盖8726防守火花、死亡三颗星轨道及按单位清理、普通7帧与每个逻辑攻击步骤最终暴击/致死27帧的攻受双方局部停顿、动作内非最终命中固定7帧、每渲染帧一次的4px硬往返位移、同目标普通/防守十连击逐段等待归位且后退不累积, 连续攻击换目标后的独立受击恢复和新命中覆盖旧恢复、普通攻击命中帧次数、最终帧 delta、石化非致死震动和死亡解除、`guarded` 首次命中只显示一次8818、玩家战宠和敌方单位待机不新增特效或文字节点, 不切换动作且位置不变、破除防御成功和失败都在攻击方头顶显示8822且失败抑制8812、Guard与Guard Break两种固定提示持续84次原版14ms逻辑更新、独立 Guard 事件不播放姿态或提示、最后反击者在对方归位完成前恢复Stand且双方最终归位、末次反击Dodge后从24px后退位置直接归阵, 反击致死目标从攻击停靠点回自己的原阵位后再播放 Faint, 以及镜精反伤 Hurt/无8729时序. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_effects.tscn`.
- `tests/test_combat_participant_leave.tscn`: headless 自动验证`UnitLeave(Detached)`在同一结果的其他效果前移除角色和战宠, `UnitLeave(Escape)`在Escape事件后移除, 两种路径都清理单位视图、状态和持续特效且不影响剩余参与者. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_participant_leave.tscn`.
- `tests/test_combat_status_bar.tscn`: headless 自动测试原版8806本地角色双槽、8807本地战斗宠单槽和8805己方其他单位单槽HUD, 敌方不显示状态条, HP绿色、MP黄色、40px向下截断、2px高度、脚点上方80px锚点, HP/MP delta即时刷新且HP归零后隐藏空框. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_status_bar.tscn`.
- `tests/test_combat_transition.tscn`: headless 自动测试进入战斗 8x6 方格、退出战斗 2x2 四角位置、转场层输入穿透、完整动画清理和中途取消清理. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_transition.tscn`.
- `tests/test_combat_transition_capture.tscn`: Windows 透明窗口采集 POC, 依次在 100%/50%/10% 窗口尺寸保存桌面截图、viewport 透明前景和 alpha 合成结果, 用于验证 `DisplayServer.screen_get_image_rect()` 只返回窗口下方桌面以及一次桌面采集加 viewport 合成方案. 运行时通过 `COMBAT_TRANSITION_POC_DIR` 指定输出目录.
- `tests/test_setting_general_layout.tscn`: headless 自动测试设置窗口扩宽为 `760x720`, 顶层按 `全局/角色/情报/脚本` 排列, 程序首次打开默认激活 `全局` 并在同一进程内重建窗口内容时恢复上次手动选择的页签, 情报位于脚本之前并使用左侧 `+/-` 树和右侧只读正文, 全局页顶部登入分组完整包含地址、邮箱、隐藏密码、密码显隐和登入按钮, 其他全局控件集中在下方独立分组, 选项窗口只保留关于页, 全局页不重复显示分组标题或 aid, 原生窗口标题使用固定字段持续显示 aid 和当前角色摘要, 角色页不显示 `角色 uuid/昵称/lv` 摘要行, 一般设定及其旧控件移除, 旧 `主控/副控` 页签值迁移到 `角色`, 角色行显示角色级快速战斗、登录会话级决斗和战斗设置, 登录会话级组队开关位于队伍页, 队伍页从地图权威状态显示本人队伍的 `[队长]/[本人]/[队员]` 身份, 服务端成功响应前不修改界面、每次登录默认关闭组队/决斗, 本地快速战斗按角色 UUID 隔离, 并覆盖深石墨分组底色、角色 1-5 标签、每个有效角色的 `AssetPanel` 懒加载和空角色创建入口. 运行命令: `Godot_v4.6.3-stable_win64.exe --headless --path . res://tests/test_setting_general_layout.tscn`.
- `tests/test_information_config.tscn`: headless 自动测试 `information.yaml` 保留 STW1.13 `Mission.txt` 的 489 条记录、8 个根节点、最大6层结构、子记录先于父记录和两个同名装饰性叶节点. 运行命令: `Godot_v4.6.3-stable_win64.exe --headless --path . res://tests/test_information_config.tscn`.
- `tests/test_character_team.tscn`: headless 自动测试队伍消息 ID、缺少完整目标时拒绝加入、`CharacterKey` 的 `aid + character_uuid` 序列化、四种空响应 oneof、响应分支不匹配时清理等待状态、服务端失败结果码透传和可读文案映射, 以及队伍关系变化刷新只递增本地变更序号且不创建成员快照. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_character_team.tscn`.
- `tests/test_npc_battle_challenge.tscn`: headless 自动测试 NPC 交互消息 ID、`character_uuid+npc_entity_id+option_id` 和 `battle_challenge Start` 请求序列化、同角色等待态互斥、成功响应三元组匹配、异常响应与服务端结果码清理, 以及客户端按最小已启用 optionId 选择挑战功能. 同时验证挑战台词逐页显示及按钮点击音效、110007 的 5 号卖水人点击与启用状态、6 号卖水人在已发布时不开店、5 号首层原版帧和按钮悬浮框、商店各按钮及商品行点击音效、商品页宣传语、价格、三币余额、左右翻页按钮悬浮框及按下换帧、下方道具图标与说明仅悬浮时显示、三级数量菜单帧及四按钮悬浮框、向上加一、向下减一、数量边界、总价、取消、重复提交保护、购买成功后商品页和数量页余额刷新, 以及守卫 NPC 点击命中范围. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_npc_battle_challenge.tscn`.
- `tests/test_setting_team_page.tscn`: 轻量 headless 回归, 独立验证设置队伍页不显示目标 aid、角色 UUID 输入框或加入按钮, 本人队伍按顺序显示 `[队长]/[本人]/[队员]` 标记, 队长从成员行踢出其他队员并仅显示解散操作, 普通队员仅显示离开操作, 战斗中普通队员仍可主动离队而其他队伍操作保持禁用, 离线和请求等待期间禁用对应操作. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_setting_team_page.tscn`.
- `tests/test_auto_encounter_team.tscn`: headless 自动测试普通队员身份来自服务端队首顺序, 普通队员自动遇敌保持关闭并置灰且显示禁用原因, 队长仍可开启. 运行命令: `Godot_v4.6.3-stable_win64.exe --headless --path . res://tests/test_auto_encounter_team.tscn`.
- `tests/test_character_map.tscn`: headless 自动测试"测试地图"、"练级"和"任务地图"三类地图树默认收起、9张测试地图、14张练级地图与3张任务地图名称不显示 ID、子项目"进入"按钮、当前地图高亮、等待响应锁定、左右独立滚动、其他单人和队伍资料、`x转x级`、`[x人]`、单人和队伍 `[vs]`、右侧加入按钮、多队伍独立展开及切图收起; 同时覆盖 `CharacterMapEnterReq/Res`、`CharacterMapEventNotify` 消息 ID, 请求等待态, 普通失败保留旧快照, `Internal` 清空不可信状态, 被动队员响应, 服务端主动下发map0后清空地图并显示离开状态, 以及地图加入、队伍合并、离开、离队、解散和角色资料更新. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_character_map.tscn`.
- 地图页每个单人、队长和展开成员行右侧都保留等宽按钮. 仅非战斗、开启组队、未满5人且当前角色未组队时, 单人或队长的“加入队伍”可用; 拒绝组队、战斗中、展开成员、当前角色已组队或请求等待期间保持原文案并置灰, 满队显示置灰的“队伍已满”. 点击队长左侧内容只展开或收起成员, 点击右侧按钮只提交加入请求; 客户端等待服务器回复和 `team_join` 后再更新名单, 成功或失败都在对应角色窗口提示且不显示结果 ID.
- `tests/test_asset_panel.tscn`: headless 自动测试原生 `TabContainer` 的 `人·宠/宠·仓/道具/任务/地图/队伍/战况/聊天/图鉴/邮箱` 十个真实页面、邮箱离线禁用且在线启用、人·宠默认页、资产两页共享内容区和独立恢复选择; 验证道具页按当前配置完整显示可添加道具、数量输入及GM增加命令, 地图页显示默认收起且无数量的"测试地图"、"练级"和"任务地图"三棵树、9张测试地图、14张练级地图与3张任务地图的无 ID 名称、每项"进入"按钮和右侧当前地图名单, 并验证图鉴共享帧完整性、无独立图鉴资源的宠物统一使用默认帧 300859、系别顺序、初始收起、独立展开或收起、只含名称且按稀有度着色的宠物子节点、单宠选择、普通至神话品阶和1-140级等级选择及GM增加命令、右侧独立系别和稀有度移除、展示框右侧宠物名称及其下方元素图标和数值、`96x104` 原尺寸静态图鉴、100% 原比例左下站立动画、动作下拉菜单选择后立即播放、左键点击立绘顺时针旋转和技能资料, 并确认出生地、栖息地和宠物描述控件均不存在; 同时验证角色及三区宠物展示区统一为 `160x180` 且位置一致、角色与宠物均使用水平居中且距底部 `48px` 的固定锚点、普通人龙与雷龙切换时锚点一致、图鉴展示行位于资料滚动区域之外且越界动画不裁切、图鉴宠物展示框右下角按人·宠样式显示 `系别·宠物名称`、静态图鉴固定在整个右侧详情区右上角; 还覆盖聊天页消息显示、输入框、发送按钮和 Enter 提交, 以及角色固定首项、默认角色选择、左侧角色和宠物名称统一使用16号字、角色昵称、隐藏配置名称与状态按钮、元素图标规则、右侧角色昵称移除、3列 x 3行装备底板顺序和纹理、242302原始 `51x38` 背景板组成的6列 x 5行30个随身物品位置、背包装备按 UUID 升序显示且空位不显示图标、悬停武器的独立动态详情面板、自动换行描述和闪烁绿色描边、角色选择信号、真实角色站立预览、角色转生和 EXP、体力/腕力/耐力/速度/魅力档案值和 DP 档案读取、角色不显示技能或宠物成长矩阵、随身宠物改名、仓库宠物、成长矩阵、状态菜单、EXP 道具菜单和角色/宠物/仓库空列表. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_asset_panel.tscn`.
- `tests/test_asset_panel.tscn` 同时覆盖随身背包先按道具 ID 稳定显示可堆叠道具及右下角数量, 再按装备 UUID 显示装备; 可堆叠道具支持悬停名称、说明和持有数量, 但不会进入装备拖拽流程.
- `tests/test_asset_panel.tscn` 同时覆盖角色可加点和 DP 立绘角标、角色下半区190px固定五列属性表和EXP、右侧306x190随身物品位置、耐久/攻击/防御/敏捷与体力/腕力/耐力/速度同行显示、固定宽度右对齐数值、蓝/红/绿/黄整行配色、9195/9196按钮纹理、0点隐藏但保留排版占位、离线/战斗/请求中禁用状态, 以及魅力右侧始终禁用且不发送请求的 `[+]` 后续功能按钮和 `[重置]` 按钮; `tests/test_character_record_changes.tscn` 覆盖 `0x00100B/0x00100C` 加点协议、`0x00100D/0x00100E` 重置协议、各自独立的等待状态和权威通知前不修改本地档案.
- `tests/test_asset_panel.tscn` 的队伍页回归同时验证不显示目标 aid、角色 UUID 输入框或加入按钮, 本人队伍按服务端顺序显示 `[队长]/[本人]/[队员]` 标记, 队长从成员行踢出其他队员并仅显示解散操作, 普通队员仅显示离开操作, 以及在线非战斗状态启用对应身份操作.
- `tests/test_character_attribute_add.tscn`: 角色属性加点与重置轻量 headless 回归, 不遍历完整宠物图鉴, 独立验证角标、DP、四项协议映射、按钮纹理、魅力排除、显示/禁用状态、EXP/魅力/属性按钮对齐、30个随身物品背景板及准确布局尺寸, 以及重置弹窗从 0 分配、无减点按钮、`1点/10点/100点` 三列加点按钮、剩余点数封顶、实时派生属性、至少分配 20 点、黄色剩余点提示和请求只提交四项最终属性. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_character_attribute_add.tscn`.
- `tests/test_element_icon_row.tscn`: 元素图标共享组件轻量 headless 回归, 验证单属性大图、双属性相等中图、双属性不等中/小图、地水火风固定顺序、非法值拒绝、12项配置资源及右侧间距. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_element_icon_row.tscn`.
- 图鉴展开后的宠物名称行在右侧显示与人·宠相同的固定 `34px` 元素图标区, 名称区为图标预留 `48px` 右边距; 人·宠、宠·仓和图鉴各自列表内的元素区均靠右, 同一列表中每行第一个元素图标保持竖向对齐.
- 人·宠和宠·仓共用的右侧详情昵称统一使用16号字, 角色和宠物切换时不改变字号.
- `tests/test_pet_animation_frame_rates.tscn` 同时覆盖全部正式宠物进入图鉴、无独立图鉴资源的宠物使用默认帧 300859, 以及重复 `bestiary` frame ID 时保持唯一性.
- `tests/test_asset_panel.tscn` 同时确认成长矩阵左上角 `重生` 按钮位于 `等级` 左侧、`初始` 上方且当前没有连接任何功能; 并确认人·宠和宠·仓页的宠物系别及配置名移至展位右下角, 使用 1px 边框、横向 2px 和纵向 1px 的紧凑内边距, 角色详情不受影响.
- `tests/test_asset_panel.tscn` 同时确认全部 `PetRarity` 名称颜色与协议注释一致, 宠物昵称、列表名称和展位右下角配置名称共用该映射, 展位中的宠物系别仍使用辅助文字色.
- `tests/test_asset_panel.tscn` 同时确认人·宠和宠·仓页使用独立边框区域包围固定 7 个纵向实例技能位; 人·宠页空槽 `✚` 可按配置价格学习, 已有技能可查看说明、按新技能价格替换或免费遗忘, 最后一个有效技能也可遗忘, 替换和遗忘提示不退款, 请求只发布宠物 UUID、槽位和技能 ID.
- `tests/test_pet_skill_set.tscn`: 轻量 headless 自动测试宠物技能请求、等待态和 `cost_result_list`; `GRecord` 在账号副本中同时应用目标技能槽和全部支付资源终值, 非法终值整体回滚, 免费遗忘不扣款也不退款, 未配置技能商品的技能在客户端请求边界拒绝.
- `tests/test_pet_skill_panel.tscn`: 轻量 headless 自动测试设置页严格显示 `PetRecord` 的 7 个实例技能槽, 空槽学习菜单显示共享配置价格, 已有技能可免费遗忘并提示不退款, 最后一个有效技能也能发布清空槽位请求, 确认操作只发布宠物 UUID、槽位和技能 ID. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_pet_skill_panel.tscn`.
- `tests/test_asset_panel.tscn` 同时确认 6列 x 5行成长矩阵位于统一外框内, 使用 1px 边框、3px 圆角和四边 4px 内间距, 且整体不超出宠物详情区域.
- `tests/test_asset_panel.tscn` 同时确认图鉴5列四维参考表直接显示 `panel_reference`, 位于资料滚动区内且在资料字段上方, 表头和说明为灰色、普通至神话平均值为白色、总成长率上下限为绿色; 并确认人·宠和宠·仓的5项成长值使用同一绿色.
- `tests/test_gm_command.tscn`: headless 自动测试客户端将 `gm item add <id> <cnt>`、`gm pet add <petid> <petGrade> <level>` 和 `gm mail add <主题>|<正文>` 文本解析为对应 `GMCommandReq` oneof, 校验 `msg.gm.proto` 专用消息 ID `0x00F000/0x00F001`、角色 UUID、道具参数、宠物 ID、1-5 品阶、1-140级目标等级、邮件主题和正文, 并验证三类 `GMCommandRes` 成功结果及普通聊天、非法数量、非法品阶、非法等级、非法邮件格式、非法角色不会发送请求. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_gm_command.tscn`.
- `tests/test_shared_account_record.tscn`: headless 回归测试同一账号的角色购买武器、换装、创建后续角色和再次购买, 验证已有角色的石币、背包、穿戴和 UUID 游标不回退. 同时验证网关读取最新共享档案中的角色与宠物归属, 拒绝其他账号的迟到响应, 以及非法创建响应不产生部分修改. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_shared_account_record.tscn`.
- `tests/test_shop_window.tscn`: headless 自动测试商店仅加载当前配置中的开放商品, 武器和防具空分组不可购买, 素材标签分类、属性过滤、分页、购买数量、购买请求字段和等待状态控件锁定, 以及成功后通过 `cost_result_list` 和 `item_remaining_count` 原子同步支付资源与普通背包且不分配装备 UUID.
- `tests/test_character_record_changes.tscn`: headless 自动测试 `CharacterCreateRes` 只返回 `CharacterRecord`、客户端按待处理请求槽位替换空槽且不修改 `used_uuid`, 创建请求按原版百分比传递40水60火并拒绝总和非100的分配; 并覆盖 `msg.item.proto` 专用消息 ID `0x003000-0x003008` 以及角色、宠物和道具权威变化通知; 同时验证外部 aid 不污染本地档案, 以及上线响应中的权威运气状态通过上线完成事件交付; 验证未知但完整合法的新宠物 UUID 追加到随身列表末尾但不读取或同步 `used_uuid`、int32 的负数 SavedBase/Raw/成长基准字段在协议克隆和档案应用后保持原值、重复已知 UUID 只覆盖、不完整新增记录不产生部分修改, 并显示金色 `获得宠物` 飘字; 同时验证普通道具和角色独立资产按 ID 路由到不同容器、归零删除稀疏映射并统一发出 `item_changed`, 嵌套背包中的道具正向最终数量按差值生成一条金色 `获得道具` 飘字、多个道具按 ID 稳定合并、数量减少或不变不飘字, 以及道具仓库存入/取出响应按方向修改角色背包和账号仓库但拒绝角色独立资产. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_character_record_changes.tscn`.
- `tests/test_pet_carry_status_changes.tscn`: headless 自动测试 `msg.pet.proto` 专用消息 ID `0x002000-0x002008`、`GatewayClient` 连续发送合法宠物状态请求、按有序响应解析最小权威增量但不直接修改 `GRecord`, 以及 `GRecord` 原子应用增量、战斗/骑乘唯一性、骑乘忠诚度和非法增量不产生部分修改或信号; 同时覆盖 `PetWarehouseDepositReq/Res`、`PetWarehouseWithdrawReq/Res` 与 `PetNickSetReq/Res` 的字段、响应前不预改档案、成功后昵称权威增量应用、空昵称清除以及随身/仓库原子迁移. `tests/test_asset_panel.tscn` 额外覆盖随身宠物状态菜单的 `入库` 信号、仓库宠物直接显示 `取出` 按钮及改名弹窗交互. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_pet_carry_status_changes.tscn`.
- `tests/test_item_config.tscn`: headless 自动测试6个修炼丹、3个宠物罐头和独立货币分组的加载、协议枚举 ID、名称、使用效果及纹理, 并确认普通道具、素材、货币、八类武器和七类装备统一加载及未引用资源统计. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_item_config.tscn`.
- `tests/test_weapon_effect_description.tscn`: headless 自动测试武器商店区间说明、结构化技能与耗蓝、补充说明、服务端实例实际值、配置范围、攻击次数、元素和万分比转百分比格式, 并覆盖武器十段异常精灵、铠甲三段回复精灵、头盔五段净化精灵的Lv1-Lv5、四元素、组合顺序及不适用装备回退规则. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_weapon_effect_description.tscn`.
- `tests/test_item_material_config.tscn`: headless 自动测试120条已发布合成素材按34系规划加载, 复用83个唯一帧并从`item/道具.素材`装配纹理, 同时确认普通道具、素材和货币分组隔离. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_item_material_config.tscn`.
- `tests/test_sprite_attack_impacts.tscn`: headless 自动测试角色和宠物 sprite 的必填命中配置及允许为空的攻击动作声音配置, 覆盖原版普通近战的64近似距离停止判定、32方向运动步进及原版32到8显示方向映射、八方向共享命中帧、逐命中原版音效 ID、布洛多斯单动作声音、凯比双动作声音、扬奇洛斯改三段动作声音、加比无效事件1000排除、全局音效资源映射、18个非线性命中事件纠正项、加比和加比奥统一第6帧、左迪洛斯多段混合命中音效、非攻击动作保持空列表, 以及组装后的角色和宠物播放缓存继续持有动作声音、命中帧和音效 ID. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_sprite_attack_impacts.tscn`.
- `tests/test_pet_attack_action_sounds.tscn`: 独立验证宠物攻击动作声音, 覆盖布洛多斯动作声音与命中声音的相邻时序、凯比双声音、扬奇洛斯改三段声音、石龟原版ID 80当前显式停用、讦谯龙第6帧音效ID 59、原版同音效ID约70ms冷却、无声音宠物空列表、加比无效事件1000排除、原版全局音效表、查罕·乌尔夫音效ID 114、ID 130/409静音、八方向共享和宠物组装缓存, 不依赖角色动画命中配置. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_pet_attack_action_sounds.tscn`.
- `tests/test_combat_knockback.tscn`: 独立验证普通倒地、累计过量直接击飞和单次过量反弹击飞的三选一映射, 普通倒地星星只触发一次 `sap_06.wav` 且两种击飞不触发, 14ms固定步进, 32方向运动向量与8方向动画轮转, 640x480原版固定边界, 直接飞出零反弹, 反弹飞出恰好碰撞3次且第3次后从对侧离场, 以及三种死亡音效的原版 PCM 参数. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_knockback.tscn`.
- `tests/test_combat_audio.tscn`: 验证 `sabgm_b0.wav`、`sabgm_s0.wav` 以及阿布洞窟守护者挑战索引6对应的 `sabgm_b1.wav` 路径和PCM参数, 普通战斗与NPC挑战分别选择索引5和6, 待选BGM在开战时一次性消费, 两个角色同时播放及独立关闭, 以及无历史地图BGM时退出战斗会停止战斗音乐. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_audio.tscn`.
- `tests/test_combat_formation.tscn`: 独立验证原版640x480战场双方各10个固定锚点、全部点位位于窗口内、绘制层级按锚点y值计算, 并确认窗口调试标记复用同一份战斗站位数据; 同时验证入场300px/s、战斗移动600px/s、Walk保留动作配置FPS、60Hz物理Tween整数坐标、移动只播放一次Walk、逻辑锚点只在终点提交一次、普通近战停在目标前64px及攻击结束等待20次原版更新. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_formation.tscn`.
- `tests/test_abu_guardian_offsets.tscn`: 对照 `../server/docs/offset.yaml` 校验三个阿布守护者图集的全部 672 帧偏移和裁剪尺寸, 验证真实战斗创建入口及全部动作帧的绘制锚点, 图鉴八方向六动作的偏移, 并加载现有 `test_pet_offsets.tscn` 验证守护者系同步切换. 缺少 `offset` 时直接失败, 不以图集自身的数据生成预期值. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_abu_guardian_offsets.tscn`. 如需观察渲染结果, 去掉 `--headless`, 并在命令末尾追加 `-- --guardian-preview-prefix=<输出路径前缀>`, 保存战场和偏移测试页截图.
- `tests/test_combat_focus_facing.tscn`: 独立验证近战当前行动者从接近到归位期间驱动对方存活、可见Stand角色和宠物朝向其实时位置, 同阵营及非空闲单位不受影响, 原版严格可视边界、28ms一个32方向扇区、环形2扇区显示阈值、8方向资源映射、反击与合击来源切换、正常结束保留末方向, 以及行动者飞出后只恢复当时空闲对方单位的阵营默认方向. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_focus_facing.tscn`.
- `tests/test_pet_animation_frame_rates.tscn`: headless 自动测试原版宠物六个运行时动作的逐动作 FPS, 覆盖321的六组配置、244攻击和249站立的八方向众数结果、277缩减站立序列的3.5秒总时长, 乌力斯坦 sprite 242 八方向 Faint 只保留末6项倒地帧并保持16.666667 FPS, `ConfigPet` 组装缓存及 `PetFramePlayer` 对全部动作直接采用配置值. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_pet_animation_frame_rates.tscn`.
- `tests/test_pet_synthesis_animation.tscn`: headless 自动测试原版宠物加工核心Stand摆动, 覆盖布克布克两轮`+1,-1,-1,+1`方向顺序、15至14序列项间隔、回到初始方向、其他宠物复用同一播放入口、重复播放取消和主动取消. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_pet_synthesis_animation.tscn`.
- `tests/test_item_synthesis_client.tscn`: headless 自动测试合成、附技能和附元素3组消息ID及请求序列化、4个原版音效映射、宠物技能及背包空位前置条件、目标装备归属、素材唯一性和数量、3种加工共享pending, 以及武器与防具合成成功、合成返还、附技能未命中和附元素命中响应校验. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_item_synthesis_client.tscn`.
- `tests/test_item_synthesis_asset_panel.tscn`: headless 自动测试已学习`8100200`的宠物显示“使用加工”, 进入后提供合成/附技能/附元素3种模式, 左侧待加工列表独立使用整列高度并延伸到底部, 右侧保留原尺寸30格背包且按“背包、状态提示、操作按钮”纵向排列, “开始加工”贴合右侧背包列下角; 同时覆盖默认合成、切换清空、附加模式先选背包装备再选素材、目标与素材独立高亮、退出时按当前资产类型恢复详情和角色道具栏, 以及在线非战斗29/30允许、战斗和30/30禁用. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_item_synthesis_asset_panel.tscn`.
- `tests/test_character_animation_metadata.tscn`: headless 自动测试597个角色及骑宠 sprite 的13动作 FPS、攻击动作和命中声音、165条Raw命中数量差异、31个sprite的267个ActionRaw方向动作、普通角色和骑宠组装缓存、`CharacterFramePlayer` 对全部动作使用配置速度及战斗声音分发. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_character_animation_metadata.tscn`.
- `tests/test_game_scene_character_center.tscn`: 独立加载真实普通 `GameScene` 和角色站立首帧, 验证场景树中不存在信息文字 `Label`, 且脚底锚点经过可见帧矩形校正后, 角色画面中心位于640x480窗口中心 `(320,240)`. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_game_scene_character_center.tscn`.
- 站位和动作速度规则: 战斗初始站位使用原版640x480窗口坐标; `position_index=0-4`是后排, `position_index=5-9`是前排. 发起方0-4是角色后排, 5-9是对应战宠前排; PVE接受方前5只敌人进入5-9前排, 第6至第10只进入0-4后排. 可见战斗入场时, 发起方从最终站位右下方`+(300,300)`、防守方从左上方`-(300,300)`开始, 双方只启动一次使用各自动作配置FPS的Walk并以300px/s的60Hz物理Tween同步到达最终站位. 普通近战开始接近时只计算一次方向和终点, 终点位于目标前64px; 接近和归位同样只启动一次使用动作配置FPS的Walk, 并以600px/s的60Hz物理Tween移动, 不再逐帧计算32方向、speed code或原版14ms速度. 两种移动在每次物理更新中都只写入整数绘制坐标, 逻辑锚点仍只在终点提交. 全部动作均按角色或宠物资源中的逐动作FPS播放; 动作结束后等待20次原版更新, 即280ms, 再用相同的600px/s物理Tween返回原位并恢复默认朝向. 窗口固定点位标记直接复用`GCombatFormation`的战斗锚点; 开启窗口调试后, 主窗口使用红色圆点显示当前可见战斗最近一次普通近战接近动作最终停下的实际锚点.

- `tests/test_mailbox.tscn`: headless 自动测试邮箱消息 ID `0x005000-0x005006`、get/read/delete 请求和响应、系统邮件通知、`NotFound` 错误、本地已读更新、通知合并以及删除后清空本地邮件选择. 实际高度分页和删除后的页码夹紧由 `tests/test_asset_panel.tscn` 覆盖. 运行命令: `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_mailbox.tscn`.

## 测试清单

- 打开 Godot 4.6 项目, 确认 Godot YAML GDExtension 已注册, Godot YAML、MiniYAML 和 TexturePacker 编辑器插件均未启用.
- 确认运行后不会生成 `*.sprites/`、`*.tres` 或 `*.tpsheet.import` 批量导入产物.
- 确认 Godot YAML GDExtension 已注册全局 `YAML` 类, `project.godot` 中 Autoload 顺序为 `GPB`, `GPetCalculator`, `GCfgMgr`, `GTrayConfig`, `GRecord`, `GCombatFormation`, `GMainWindowGuideDrawer`, `GMainWindow` 和 `GTray`; 运行主场景和测试场景时, 业务脚本通过 `GPB` 访问协议类型, 通过 `GPetCalculator` 换算服务端 Raw 四维并计算成长展示值, 通过 `GCfgMgr` 读取已初始化的配置 Entry 和经验配置, 设置窗口完整联网登录成功时通过 `GRecord` 保存 session 和服务端 `AccountRecord`, 游戏流程消费 `GRecord.account_record`, `CombatScene` 通过 `GCombatFormation` 读取战斗固定站位, `MainWindow._draw()` 通过 `GMainWindowGuideDrawer` 绘制窗口辅助线和坐标标注, `MainWindow._ready()` 把真实主窗口实例注册到 `GMainWindow.main_window`, 窗口行为和窗口内容切换通过 `MainWindow` 控制, 托盘配置通过 `GTrayConfig` 读取 `tray.yaml`, 托盘流程通过 `GTray` 从 `GMainWindow.main_window` 获取主窗口后初始化并响应托盘请求.
- 确认 `GCfgMgr` 启动时触发 `ConfigManager`, `ConfigManager` 按 `assets load -> config load -> config check -> assemble` 初始化配置管理器; `AssetsConfig` 扫描宠物和角色复合文件名的同基名 PNG、`.tpsheet`, 读取 `.tpsheet` sprite 内联 offset, 建立宠物名称或角色 ID 到 `FrameTable` 的索引; `ConfigPetSprite.load()` 和 `ConfigCharacterSprite.load()` 分别读取独立宠物/角色动画表, `ConfigPet.check()` 和 `ConfigCharacter.check()` 校验动画引用, 宠物和角色 Entry 在 assemble 阶段合成播放缓存、挂载帧表并校验动作帧引用.
- 确认同一初始化流程会按同基名加载 `assets/common` 和 `assets/item` 的完整PNG/tpsheet资源对, 以 `common/...` 或 `item/...` 路径写入统一帧表缓存, 宠物图鉴复用同一共享帧表; `ConfigCommonSprite` 严格校验必填atlas和帧引用, `ConfigItem` 严格校验分组、协议区间及已引用图集帧, 并报告未引用的item图集和帧.
- 确认 `ConfigSkill` 能按 ID 返回结构化 `ConfigSkill.Entry`, 角色与宠物共用 `8000000-9999999` 技能资产段, `GCfgMgr.skill.get_by_id(8000001)` 返回“攻击”, `GCfgMgr.skill.get_by_id(8000002)` 返回“防御”, `GCfgMgr.skill.get_by_id(8000003)` 返回“逃跑”, `GCfgMgr.skill.get_by_id(8100000)` 返回“待机”; 运行 `tests/test_combat_skill_protocol.tscn` 确认攻击携带目标, 角色防御、角色逃跑和宠物待机均只提交固定 skill_id 且不携带目标, 协议中不存在 Wait 动作; Escape 效果保留所属 skill_id 和主动角色, `success=true` 时角色和当前战宠都携带 `escaped=true`并按顺序追加`UnitLeave(Escape)`, 失败时不产生状态delta或UnitLeave.
- 确认 `ConfigPet` 能按 ID 返回结构化 `ConfigPet.Entry`, 包含名称、`family_name`、sprite ID、稀有度、`growthAttributeId`、技能槽位、结构化 `direction_action_frames`, `frame_by_id`, `atlas_path` 和按需加载的 `atlas`; `ConfigPet.assemble()` 必须从 `ConfigGrowthAttribute` 挂接明确类型的 `Entry.attribute` 和 `panel_reference`, 后者完整包含1级与140级的普通/神话平均四维和总成长率上下限; 技能详情应通过 `skill_slots` 中的非 0 技能 ID 调用 `GCfgMgr.skill.get_by_id(skill_id)` 查询; 单宠物 `skill` 必须存在且为非空数组, 槽位必须是整数形态, 值只能是 `0` 或合法技能 ID 段, 在 ID 段内但未定义的技能、成长属性和 sprite ID 分别由 `ConfigPet.check()` 暴露; 固有属性、元素、成长参数和面板参考值由 `growth.attribute.yaml` 统一校验, 不在宠物条目内重复解析; `ConfigPetSprite` 将 YAML 字符串方向和动作转换为 `Direction` 和 `PetAction` 枚举 key, 全部宠物动作音效 ID 通过 `OriginalAudioCatalog` 查询原版全局音效表, 且每个 sprite 必须补齐全部规定方向和宠物动作; `ConfigPet.assemble()` 必须校验资源文件名中的 sprite ID 与配置引用一致.
- 确认 `ConfigCharacterSprite.load()` 会暴露动画 ID、方向、动作、帧号、13动作FPS、声音列表、Raw事件配对和ActionRaw错误; Raw字段只校验不进入PlayInfo. `ConfigCharacter.load()` 会暴露角色基础字段、`isRole` 类型及武器到动画 ID 的引用错误; `ConfigCharacter.check()` 校验动画引用, `assemble()` 合成播放缓存并校验资源名称和生效帧引用.
- 运行 `tests/test_character_mount_assets.tscn`, 确认角色骑宠资源总数为共享120份加专属96份, 每个角色按 `mounts` 实际条目生成 `mount_resource_by_pet_id`, 空数组正常生成空索引, 同名角色共享同一 `FrameTable`, 骑宠贴图在首次使用前保持未加载.
- 确认 `ConfigExp.load()` 会暴露 `levels` 段缺失、等级缺失或超出协议范围、缺少 `max`、`max` 非整数、`max` 非严格递增以及派生经验区间反向等配置错误, 且忽略客户端不读取的额外字段; 确认 `GCfgMgr.experience.get_level(0) == 1`, `GCfgMgr.experience.get_level(2) == 2`, `GCfgMgr.experience.get_level_min_exp(2) == 2`, `GCfgMgr.experience.get_next_level_total_exp(0) == 2`, `GCfgMgr.experience.get_level(1224160000) == 140`, 最高级 `get_next_level_total_exp()` 返回 `-1`, 且 `is_max_level()` 返回 `true`.
- 确认 `GPetCalculator.calculate_pet_hp(...)`, `calculate_pet_attack(...)`, `calculate_pet_defense(...)` 和 `calculate_pet_agility(...)` 分别把服务端 Raw 四维换算为面板整数值; 客户端不得提供宠物或敌人随机生成和升级方法.
- 运行 `tests/test_character_record_changes.tscn`, 确认角色基础、宠物和道具三类权威通知分别更新角色 EXP、可分配点、DP、魅力、宠物 EXP 和道具数量, 并分别发出角色、宠物和道具变化信号; 非法变化不得覆盖已有档案.
- 运行 `tests/test_item_config.tscn`, 确认 `GCfgMgr.item_config` 可查询 6 个修炼丹和 3 个宠物罐头的正确名称、使用目标及经验值或忠诚度, `sprite=0` 时返回名称文字. 原有 9 组 item 图集仍被运行配置引用; 新增 `item/装备.首饰` 因当前尚无已发布首饰而作为 1 个未引用图集报告, 未引用帧合计 424, 其中 297 帧来自首饰图集, 并保留可查询明细.
- 运行 `tests/test_sprite_attack_impacts.tscn`, 确认原版普通近战使用64近似距离停止判定、32方向运动步进及原版32到8显示方向映射; 角色攻击表现命中帧必须使用非空的显式 `attackImpactFrameNumberList`, 宠物必须同时配置等长非空的 `attackImpactFrameNumberList` 和 `attackImpactSoundIdList`, 以及等长但允许同时为空的 `attackActionSoundFrameNumberList` 和 `attackActionSoundIdList`, 并把原版动作声音、全局音效 ID、命中帧和音效 ID 正确传递到组装后的播放缓存.
- 运行 `tests/test_combat_formation.tscn`, 确认640x480原版站位、入场300px/s、战斗移动600px/s、Walk保留动作配置FPS、60Hz物理Tween整数坐标、移动只启动一次Walk、逻辑锚点只在终点提交一次、普通近战停在目标前64px和攻击后20次原版更新等待全部保持固定.
- 运行 `tests/test_combat_focus_facing.tscn`, 确认注视效果只作用于当前近战行动者的对方存活、可见Stand角色和宠物, 以实时脚点和原版严格可视边界计算, 每28ms最多推进一个32方向扇区并按环形2扇区阈值映射8方向; 非空闲动作完整接管朝向, 正常归位不强制重置, 行动者飞出后只恢复当时空闲对方单位的阵营默认方向.
- 运行 `tests/test_pet_attack_action_sounds.tscn`, 确认宠物攻击动作声音到帧映射、原版全局 `soundId -> WAV` 资源、静音 ID、空列表、八方向共享、无效事件1000排除和组装缓存全部正确.
- 运行 `tests/test_combat_knockback.tscn`, 确认死亡表现保持三选一, 普通倒地星星只触发一次 `sap_06.wav` 且两种击飞不触发, 击飞每14ms固定移动15.75px并使用640x480原版边界, 累计过量伤害直接飞出且不反弹, 单次过量伤害反弹3次、每次切换旋转方向并在第3次后从对侧飞出, 三种死亡音效保持原版 PCM 参数.
- 运行 `tests/test_combat_audio.tscn`, 确认两个已开启声音的角色可同时播放, 任一角色结算或关闭声音不影响另一个角色, 且无历史地图BGM的角色退出战斗后不会继续播放战斗音乐.
- 运行 `tests/test_npc_battle_challenge.tscn`, 确认 NPC 挑战请求只提交角色、NPC和选项身份, 成功或失败响应都清理对应等待状态.
- 运行 `tests/test_pet_animation_frame_rates.tscn`, 确认 226 个 sprite 的 `framesPerSecondByAction` 均包含六个有限正数, 原版配置 FPS 保留在组装缓存, 八方向共用选定值, 277 的26项站立动画保持3.5秒, 乌力斯坦 sprite 242 八方向 Faint 只保留末6项倒地帧并保持16.666667 FPS, `PetFramePlayer` 的全部运行时动作直接采用配置值.
- 运行 `tests/test_character_animation_metadata.tscn`, 确认597个sprite都包含完整生效元数据和4组Raw事件字段, 165条命中数量差异及267个ActionRaw均只供查阅, 501个sprite具备原版Throw释放事件且355个具备Throw动作音效, 角色和骑宠播放缓存保留FPS/声音/Throw事件, `CharacterFramePlayer` 的全部运行时动作直接采用配置值, 15个角色动作音效映射与命中音效253资源有效.
- 运行 `tests/test_combat_effects.tscn`, 确认项目战斗表现固定60Hz, 战斗特效多资源分类、原版动画序号460动作1的7232至7245道具使用序列、命中帧、状态生命周期、暴击和死亡星星及按单位清理、普通7帧与每个逻辑攻击步骤最终暴击/致死27帧的局部受击停顿、动作内非最终命中固定7帧、同目标普通/防守十连击逐段等待归位且后退不累积, 连续攻击换目标后的独立受击恢复、新命中覆盖旧恢复、每渲染帧一次的4px固定往返位移、石化受击、`guarded` 首击防御姿态与单次8818提示、待机不新增提示或特效且动作和位置不变、破除防御成功和失败都在攻击方头顶显示8822及失败抑制8812、独立Guard无重复表现、末次反击Dodge后从24px后退位置直接归阵, 反击致死目标回到自己的原阵位后再播放 Faint, 以及镜精反伤表现全部通过; 运行`tests/test_combat_participant_leave.tscn`确认Detached优先移除和Escape事件后移除角色及战宠.
- 确认宠物和角色播放数据分别通过 `ConfigPet.Entry.get_play_info()` 和 `ConfigCharacter.Entry.get_play_info()` 获取对应 `PlayInfo`; `PetFramePlayer.play_pet()` 和 `CharacterFramePlayer.play_character()` 负责按业务 ID 播放, 两者把全部动作配置中的 `frames_per_second` 与帧序列直接交给 `FramePlayer.play()`; `CombatScene` 不覆盖Walk播放速度; `FramePlayer` 只作为公共底层序列帧播放器.
- 打开 `tests/test_pet_offsets.tscn`, 验证 `4000101` 到 `4000106` 同类宠物同屏显示; 切换 `attack/faint/hurt/defense/stand/walk` 和 8 个方向, 使用按钮或键盘左右切方向、上下切动作, 验证全部宠物同步更新且锚点稳定.
- 打开 `tests/test_character_offsets.tscn`, 切换角色组、武器类型、`attack/wave/faint/hurt/defense/sad/angry/sit/stand/throw/nod/walk/happy` 和 8 个方向, 验证四个颜色变体同步播放且锚点稳定; 使用键盘右键按 `upleft -> up -> upright -> right -> downright -> down -> downleft -> left` 循环切方向, 左键反向循环, 上下切动作, 验证按钮状态和动画同步更新.
- 在宠物偏移测试页开启辅助线, 验证当前 frame id、anchor_position 和锚点辅助线显示正常; 在角色偏移测试页开启辅助线, 验证锚点辅助线和当前帧矩形显示正常.
- 需要修正宠物锚点时, 修改对应宠物 `.tpsheet` sprite 的 `offset: [x, y]` 字段; 运行期会换算成 `anchor_position`, 修改后通过宠物偏移测试场景确认锚点稳定.
- 需要修正角色锚点时, 修改对应角色 `.tpsheet` sprite 的 `offset: [x, y]` 字段; 运行期会换算成 `anchor_position`, 修改后通过角色偏移测试场景确认锚点稳定.
- 运行主场景, 确认窗口最大为 `640x480` 透明无边框窗口, 未登录时 `ContentRoot` 为空且根 viewport 保持透明背景.
- 运行主场景, 切换到 GoLand 或其他普通应用窗口后, 确认主桌宠窗口仍保持在上层.
- 运行主场景, 打开 `托盘 -> 设置... -> 全局 -> 登入`, 确认地址、邮箱和密码来自 `setting.login.server_url/email/password`, 修改后会即时写回 `tray.yaml`; 点击密码右侧 `👁` 按钮可显示或隐藏密码; 点击分组底部的 `登入` 后确认 login HTTP 成功, gateway TCP `AccountVerifyReq` 成功, `GRecord.login_session` 包含 `aid/connectTicket/gatewayAddr/heartbeatSession/accountRecord`, `GRecord.account_record` 是服务端 `AccountRecord`. 确认设置窗口标题为 `设置 [aid:...][uuid:...][昵称:...][lv:...]`; 在 `全局/角色/情报/脚本` 间切换时标题持续显示, 在 `角色` 页切换 1-5 槽位时同步更新当前角色字段, 空槽使用 `[uuid:-][昵称:-][lv:-]`. 空槽可通过创建角色对话框填写昵称, 用滑条分配地水火风元素和体力/腕力/耐力/速度基础状态, 并在元素剩余点数和状态剩余点数都为 0 后请求服务端创建, 创建后保持离线, 角色页不显示额外的 uuid/昵称/lv 摘要行, 且可点击离线/在线状态图片显式发送上线/下线请求, 且不会创建本地记录文件.
- 重启主场景后确认 `setting.login.auto_login=true` 时会使用 `setting.login` 中的明文开发凭据自动请求 login HTTP, 成功后只准备主窗口外壳和 gateway 会话, 不自动创建 `game.tscn`; login 服务未启动时应显示登录失败且不显示主透明业务窗口.
- 打开 `托盘 -> 设置... -> 全局`, 勾选和取消第一行左侧的 `调试`, 验证 2px 红边、两组窗口对角辅助线和双方固定点位序号坐标标注立即显示或隐藏, 且 `tray.yaml` 中 `window.debug_border` 被同步修改.
- 角色上线并显示对应 `game.tscn` 后, 地图模式显示静态地图和场景角色. 切换为`透明背景`后, 未被业务 UI 消费的空白区域仍可拖动整个窗口. 点击按钮、输入框或其他控件时不得触发窗口拖拽, 关闭`调试`后行为不变. 在真实双显示器环境分别验证主窗口和额外角色窗口可在游戏与战斗状态双向跨屏, 经过交界处时连续且不跳回原屏, 松手后完整进入窗口中心所在显示器并避开任务栏; 左侧或上方负坐标显示器的位置应能持久化并在重启后恢复, 缩放、置顶、透明和鼠标穿透保持不变.
- 角色上线并显示对应 `game.tscn` 后通过 `设置... -> 全局` 中的缩放滑动条切换缩放, 验证 `100%` 时真实窗口为 `640x480`, `50%` 时约为 `320x240`, 且窗口以中心为锚点缩放, 角色动画和当前页面一起缩放.
- 角色上线并显示对应 `game.tscn` 后通过 `设置... -> 全局` 中 `缩放` 下方的 `透明` 滑动条切换透明度, 验证角色动画和 `ContentRoot` 当前页面整体同步变透明, 且调试红框、窗口对角辅助线和双方固定点位标注不随内容透明度变淡.
- 至少上线两个角色, 分别在各自槽位开启自动遇敌和自动战斗, 验证请求都携带对应 `character_uuid`, 响应按消息 ID 和包体中的角色 UUID 交给对应角色处理, 两个角色可同时进入不同 battle ID 的战斗. 当前可见角色开战时应看到 8x6 旧画面随机下落、150ms 黑场、同一画面从上方拼回, 随后双方分别从最终站位右下和左上偏移`(300,300)`的位置只启动一次使用各自动作配置FPS的Walk并以300px/s的60Hz物理Tween同步入场; 每次物理更新只写入整数绘制坐标. 入场完成前只准备回合状态, 不显示回合号、不自动提交或超时提交, 提前到达的 Result 应按顺序缓存. 后台角色开战应直接就位且不得抢焦点, 两个战斗都继续处理 ActionRes/Result 和自动提交. 转场中切换角色标签应立即取消动画并完成原角色交接, 切回后状态稳定; 窗口拖拽、缩放或透明度调整不应被转场控件拦截. 战斗逻辑结束并播放完动画后停留 300ms, 当前角色应看到战斗画面 2x2 向四角散开、150ms 黑场和游戏画面逆向拼回, 后台角色直接恢复. 在游戏页恢复前不得发送 `CombatFlowCompleteReq`, 完成或取消后每场只发送一次, 服务端不得提前开启下一次自动遇敌. 战斗结束只释放对应 combat 场景, 下线一个角色只释放其页面和运行态.
- 在双角色并行战斗中分别勾选“声音”, 验证各自的地图、战斗和结束音乐可重叠播放; 切换标签或焦点不影响进度, 取消某角色声音只停止该角色.
- 手动验证普通近战移动: A只启动一次使用动作配置FPS的Walk并以600px/s的60Hz物理Tween走到B前方64px后开始攻击; 每次物理更新只写入整数绘制坐标, 攻击动画按当前角色或宠物的逐动作FPS完整播放, 结束后停留280ms, 随后转向并使用相同速度和Tween精确返回原位, 最后恢复阵营默认朝向. 整段移动不得出现逐帧方向修正、Walk重播、浮点坐标闪烁或终点附近抖动. 当前近战行动者从接近开始成为对方空闲单位的注视目标; 对方存活、可见Stand角色和宠物按28ms一格的32方向节拍渐进追踪其实时脚点, 同阵营和非空闲单位不得被改向. 连续攻击、反击和合击必须按实际当前行动者切换, 合击前一成员归位时由下一成员接管注视, 最后一名归位时持续跟踪至原阵位. 行动者飞出后只让当时空闲的对方单位恢复阵营默认方向.
- 手动验证战斗表现: 项目必须保持固定60Hz; 普通命中应在每个配置命中帧播放一次 8729, 每个未 Miss、未 Dodge 目标各自播放一次命中声音; 暴击每个命中帧应同时创建五颗星, 前14个60Hz帧显示8723小星、后13帧显示8722大星, 并保持原版方向、随机速度范围和最终扩散距离, 最后命中帧才应用伤害和飘字; `guarded`应在第一个命中帧同时开始防守姿态和单个静止8818提示, 多段攻击不得重复提示, 防守姿态保持到攻击动作结束, 独立Guard事件不得在攻击后补播姿态或8818; `Dodge` 后退一步等待攻击结束再返回, `MISS` 只在目标头顶静止显示8812且不得创建文字飘字. 普通命中时攻击方与受击方冻结7个渲染帧; 每个逻辑攻击步骤的最终命中只要暴击或致死就独立冻结27帧, 只有同一步骤内的非最终命中保持7帧. 受击方每个渲染帧只在两个相距4px的位置间更新一次, 停顿结束时强制归位, 停顿期间受击特效和暴击星星继续播放. 连续攻击的每个逻辑步骤都启动目标自己的受击恢复; 新命中覆盖同一目标的旧恢复而不插入Stand, 改打其他目标后旧目标继续恢复并自行回到Stand, 攻击者仍只在整组结束后归位一次. 普通倒地目标在27帧致死停顿后完成受击并返位, 再播放 `Faint` 和死亡星星. 累计过量伤害应保持冻结帧直接飞出, 起飞时只播放一次 `sap_11.wav` 且不得反弹; 单次过量伤害应轮转既有8方向 `Hurt` 帧, 在640x480原版边界恰好反弹3次并逐次播放 `sae_16.wav`, 第3次反射后从对侧离开106px再清除. 关闭所属角色声音后两类击飞音效都不得播放. 验证 7004/7092 和小中大治疗或净化结果顺序, 中毒/麻痹/睡眠/石化/酒醉/混乱/属性反转的持续、更新和移除不重启动画; 石化非致死只震动不播 Hurt, 死亡时解除石化后再进入 Hurt/Faint.
- 单独验证待机与破除防御表现: `8100000` 保持当前动作和位置, 不新增提示或特效; `8100003` 成功和失败都在攻击方头顶显示单帧8822 `Guard Break!`, 成功继续普通物理受击与伤害表现, 失败不播放8812、受击或防守动作. 8822在84次原版逻辑更新后销毁.
- 单独验证死亡声音分支: 普通倒地在头顶死亡星星真正出现时只播放一次 `sap_06.wav`; 累计过量直接击飞和单次过量反弹击飞都不得播放 `sap_06.wav`; 关闭所属角色声音后全部死亡音效都不得播放.
- 验证离线角色的自动遇敌/自动战斗未勾选且禁用; 上线和 SceneEnter 主动状态重置后两个开关都为 false. 自动遇敌请求失败时恢复原值, 自动战斗开关不写配置. 使用含旧账号级快速战斗和 `setting.combat.character` 的 `tray.yaml` 启动并触发规范化保存后, 验证旧值迁入 `setting.combat.default`, 角色首次修改后写入 `setting.combat.characters`, 已移除的旧键不再保留.
- 角色已开启自动遇敌时加入队伍, 验证新队员立即收到关闭状态、定时任务被取消且开关置灰; 普通队员期间不能操作该开关, 队长保持可用, 离队或解散后的角色恢复可操作.
- 运行主场景, 确认全局页不再显示“屏蔽声音”; 角色1-5的每个有效槽显示默认关闭、可同时勾选的独立“声音”复选框.
- 运行主场景并打开角色设置, 验证每个有效角色槽的“声音”默认关闭、按UUID持久化且可多选; 既有角色资产和战斗控件保持正常.
- 在每个有效角色槽内确认直接显示最小 `720x440` 的资产面板, 不再出现 `资产` 按钮或独立资产窗口; 面板顶部按 `人·宠/宠·仓/道具/任务/地图/队伍/战况/聊天/图鉴/邮箱` 从左到右显示原生页签, 人·宠页和宠·仓页复用同一套列表和详情区; 地图页左侧应显示默认收起且不带数量的"测试地图"、"练级"和"任务地图"分类, 展开后每张地图只显示名称和右侧"进入"按钮, 不显示或提示地图 ID; 当前地图项使用棕金边框并把按钮禁用为"当前", 等待响应时目标显示"进入中"且全部地图按钮禁用. 右侧标题显示当前地图名称, 按服务端顺序显示其他单人和队伍; 单人及队长行显示昵称、`x转x级` 和组队状态, 队长额外显示`[x人]`, 点击队长可独立展开成员, 切图后全部收起, 同地图的幸存队伍保留展开状态. 角色离开、队员离队、队伍解散及资料变化必须实时同步, 进入结果只在对应角色窗口飘字; 打开图鉴时全部系别初始收起, 点击系别展开只含宠物名称且按稀有度着色的子节点, 再次点击收起, 点击宠物名称后右侧显示 `96x104` 原尺寸静态图鉴、100% 原比例左下站立动画和技能, 不显示出生地、栖息地、描述、独立系别或稀有度, 宠物名称显示在宠物展示框右侧, 地水火风数值位于名称下方. 角色及人·宠、宠·仓和图鉴中的宠物动画展示区必须保持相同全局位置并统一为 `160x180`, 角色和宠物均使用水平居中且距展示区底部 `48px` 的固定锚点, 切换角色、普通人龙、改造人龙或雷龙时锚点不得变化, 图鉴宠物展示行必须位于资料滚动区域之外, 动画越出展示框时与人·宠和宠·仓一样不得遮挡或截断, 三处宠物展示框右下角统一以相同边框、内边距和颜色显示 `系别·宠物名称`, 静态图鉴必须位于整个右侧详情区右上角, 不得放入宠物动画展示框. 人·宠页第一项固定为当前角色且首次显示时默认选中, 左上显示角色昵称, 下方显示等级、耐久和非零元素, 右上不显示状态按钮; 选中角色后右侧播放真实向下站立动画, 隐藏角色配置名称和角色昵称, 将地水火风元素行上移到立绘右侧顶部, 在元素行下方按 r1c1 至 r3c3 顺序显示3列 x 3行装备底板, 并继续显示转生及 EXP; 下半区左侧以190px显示压缩后的属性和EXP, 右侧使用242302原始 `51x38` 背景板无间距显示6列 x 5行共30个随身物品位置, 按装备 UUID 升序显示背包装备, 空位保留背景板; 鼠标悬停装备时使用不受设置窗口边界限制的动态详情面板显示图像、名称和自动换行描述, 面板高度随内容变化, 当前格显示循环闪烁的绿色描边; 整体不得增加滚动条或窗口尺寸; EXP与魅力左对齐, EXP和魅力 `✚` 与四个属性 `[up]` 的右边缘对齐; 隐藏品阶、忠诚、技能、宠物成长矩阵和忠诚度 `✚`, 角色属性仅显示耐久、攻击、防御、敏捷、魅力和 DP, 数值必须与角色档案及战斗开场公式一致. 角色项后最多显示 5 只随身宠物; 宠物选中项使用与当前页签一致的棕色底和金色 2px 边框, 左侧等级、HP 和元素列保持对齐, 状态按钮按休息/战斗/等待/骑乘使用白、红、蓝、黄四色; 点击状态按钮可选择休息、战斗或等待, 骑乘保持禁用, 请求仍通过 `PetCarryStatusSetReq` 发送并在服务端响应后只刷新对应角色面板. 右侧宠物详情继续显示真实左下站立动画、昵称、系别、品阶、忠诚、转生、元素、技能、EXP 和成长矩阵, 技能框只显示技能位而不显示重复标题; 角色 EXP `✚` 只列出当前持有的角色经验道具; 宠物 EXP `✚` 只列出当前持有的宠物经验道具, 忠诚度 `✚` 只列出当前持有的宠物罐头, 三者都发送现有 `ItemUseReq` 且客户端不提前修改权威数据. 忠诚度达到 100 时禁用 `✚`. 宠·仓页按 UUID 显示账号共享宠物仓库, 最多 100 只, 不显示携带状态、EXP `✚` 或忠诚度 `✚`; 在角色 1-5 间切换后, 每个角色的内部资产页签、人·宠选择和宠仓选择都应恢复该角色本次运行内的上次状态.
- 在人·宠页选择随身宠物, 验证技能栏严格显示该 `PetRecord` 的 7 个实例槽位, 不从相同宠物模板回退. 点击空槽 `✚` 后菜单只列出带 `cost` 的技能和准确石币价格; 学习确认后响应前技能和石币不变, 成功响应后两者同时刷新. 点击已有技能可查看说明、替换或遗忘; 替换按新技能全价扣款且不退旧技能费用, 遗忘免费且不退款, 仅剩 1 个有效技能时仍可遗忘并形成全空技能栏. 角色离线、战斗中、余额不足或 cache 保存失败时必须保持技能和石币不变.
- 在角色在线且不在战斗时, 开始拖动任一背包武器, 验证九宫格 r2c1 立即显示循环呼吸的绿色描边; 放到 r2c1 后验证请求前装备和背包不变, 当前已有武器时同一成功响应完成替换并把旧武器放回背包. 开始拖动 r2c1 武器时, 所有可见空背包格应同时显示同步呼吸的绿色描边; 放到任一空格后验证发送 `equipment_uuid=0` 并在成功后卸下. 类型不匹配的装备位, 同类首饰冲突, 已占用背包格, 离线或战斗中的换装必须被拒绝. 另验证 r1c1/r1c3 可接收六类首饰, 同部位替换同类允许, 双击依次优先同类型替换, 空位和首饰位1. 连续快速拖拽不应被客户端锁定, 按服务器有序响应更新. 失败只显示错误, 不产生黄色边框或本地恢复步骤.
- 悬停背包或 r2c1 中的武器, 验证绿色框循环闪烁且详情面板可越出设置窗口、不可越出当前屏幕; 宽度固定, 文本自动换行, 高度随词条变化. 每个非 `[0,0]` 固化词条显示服务端`实际值 [min,max]`, 实际值0不得被遗漏; 三项万分比显示为百分比, 攻击次数、元素、额外修正、限制、套装和附带魔法元数据分别展示. 拖动开始时详情面板立即隐藏.
- 上述资产面板手工验证以当前元素图标规则为准: 左侧角色、随身宠物和仓库宠物只显示图标, 不显示元素数值; 右侧角色、宠物和图鉴显示图标及按地绿、水蓝、火红、风黄着色的数值. 单属性用大图, 双属性相等都用中图, 双属性不等时大值用中图、小值用小图, 顺序固定为地、水、火、风. 角色右侧基础属性以体力、腕力、耐力、速度、魅力的档案原始值为准.
- 在人·宠页点击任意随身宠物的状态按钮, 验证菜单新增 `入库`; 点击后在服务端成功响应前列表不变, 成功后宠物从随身列表移入宠·仓页且状态固定为休息. 在宠·仓页验证每只宠物右侧按钮直接显示 `取出`; 点击后在成功响应前列表不变, 成功后宠物从仓库移入当前角色随身列表末尾. 角色处于战斗中、仓库已满、随身已满或服务端保存失败时应显示失败消息并保持原位置.
- 运行主场景, 在任一角色页点击 `战斗设置`, 确认弹出标题为 `角色战斗设置-角色昵称` 的独立窗口; `人物设置` 页只读取该角色的战宠和本地策略, 人物动作第一列包含攻击、防御、使用精灵、使用魔法和逃跑, 选择 `使用魔法` 后第二列切换为五个装备精灵位置, 宠物首次动作和一般动作下拉框只使用当前角色战斗宠 `PetRecord.skill_id_list` 的实例技能并默认选中第一个技能, 贫血设置中对象/宠物百分比滑动条范围为 0-100. 修改后关闭重开, 验证 `tray.yaml` 中 `setting.combat.characters` 按该角色 UUID 写回并恢复, 其他角色保持独立值.
- 运行主场景, 依次切换 `设置... -> 全局 -> 显示` 的 `正常/透明/鼠标穿透/隐藏`: 确认地图背景、Windows 点击穿透和全部独立角色窗口显隐按模式立即变化, 任意时刻只能选中一项, `tray.yaml` 中 `setting.window.display_mode` 即时写回; 重启后恢复最后一次选择.
- 运行主场景, 修改 `设置...` 窗口中的复选框、下拉框、数值框以及 `全局 -> 登入` 中的文本输入, 验证 `tray.yaml` 的 `setting` 会即时写回; 顶层标签页只记录在本次运行内存中, 不写入 `tray.yaml`. 关闭窗口并重新打开后确认控件状态和上次标签页恢复, 重启程序后标签页重新默认 `全局`.
- 使用旧版无 `setting` 但含 `battle_dialog` 的本地 `tray.yaml` 启动, 验证原有 `window/menu` 设置保留, 且程序会迁移为当前 `setting` 默认字段并保留可识别值.
- 运行主场景, 修改 `tray.yaml` 的 `window.position`, `setting.window.scale`, `setting.window.opacity`, `setting.window.display_mode`, `window.debug_border`, `menu.font_size/colors`, `setting.login.server_url/email/password` 或 `setting.login.auto_login` 后重启, 验证窗口状态、显示模式、`设置... -> 全局 -> 登入` 登录配置、自动登入、菜单样式、调试红边开关和设置窗口控件状态按配置生效; 所有托盘菜单项不受配置隐藏影响.

- 运行主场景, 角色离线时确认邮箱标签禁用; 上线成功后自动加载并启用邮箱, 有未读邮件时标签只显示红点. 邮箱左侧应按固定可用高度尽量填满且无纵向滚动条, 按 UUID 倒序显示, 主题/时间字号分别为 16/12; 正文为 14 号可选择纯文本. 翻页按钮在边界禁用, 空列表显示 `0/0`. 放入超过一页容量的邮件, 在第 2 页删除到总数只剩一页时应回到第 1 页并清空详情. `NotFound` 应提示 `邮件已不存在` 并移除本地记录. 新邮件通知不改变当前页, 全部已读后标签红点消失. 离线后清空邮箱并切回 `人·宠`.
- 在 `宠·仓` 放入超过左侧一页实际容量的宠物, 确认列表按固定可用高度尽量填满且无纵向滚动条; 第 2 页取出到总数只剩一页后应保持 `宠·仓`, 回到第 1 页、清空详情且不自动选中随身宠物. `人·宠` 和 `图鉴` 的列表行为不受影响.
- 在聊天页确认 3 条 GM 示例位于历史记录与输入框之间且只读可选择, `填入` 只回填不发送. 分别执行道具、宠物和 `gm mail add <主题>|<正文>`, 确认邮件命令只按第一个 `|` 分隔, 新邮件通知先于成功文本到达.

## 待改进项

- `1000020/1000025/1000030/1000035` 角色组的 `unarmed attack` 需要后续单独适配. 当前四个颜色变体的空手攻击帧数量和帧序列不同, 在四角色同步测试页中不能直接按同一动作节奏判断偏移稳定性. 后续可在测试页支持按角色组屏蔽特定动作, 或为该组增加动作别名/专用播放规则.
- 后续新增角色资源时, 需要在 `config.raw/character.yaml` 补齐角色基础配置和动画 ID 引用, 在 `config.raw/character.sprite.yaml` 补齐动画帧, 并运行 server `tool/character_sprite_metadata.py` 生成FPS、声音和Raw参考字段; 保存RAW并同步C/S后, 再通过角色偏移测试场景校验. 需要修正锚点时在 `.tpsheet` sprite 中补充内联 offset.

## 任务系统与编辑器

`addons/make_task`提供独立Godot任务编辑器插件. 插件已在`project.godot`中默认启用, 打开编辑器后点击顶部`任务`. 它不注册到客户端主场景或Autoload, 正式客户端不会读取任务调研资料.

任务和奖励的唯一编辑源为`config.raw/task.yaml`, 任务工坊保存RAW后将`task.yaml`和`reward.yaml`事务同步到服务端及客户端. 当前包含任务60“阿布洞窟”、两阶段“卡坦的愿望”、任务63“成人仪式”和任务64-67四座属性洞窟. 成人仪式和深红洞窟的不死鸟羽毛均只能首次领取一次, 不允许遗失补领. 深红洞窟按70013、不死鸟羽毛、70014、70015和伊拉提交的固定顺序推进, 最终消耗羽毛并领取火的羽毛饰品[火]. `CharacterRecord.task_record_map`按任务ID保存已接记录, 步骤使用从1连续编号的有序数组; `CharacterTaskChangedNotify.changed_task_record_map`只包含本次变化的任务, 客户端按ID合并, 不覆盖未变化任务. 服务端负责接取、提交、发奖和战斗完成的权威校验与持久化, 客户端不预改任务状态.

设置角色页的`任务`位于`地图`之前, 内部页签顺序为`已接/可接/已完成`. 列表和详情只为主线任务显示主线标记. 可接页的`接取任务`按钮紧跟接取对话; 接取条件、步骤条件、提交内容和奖励等长文本按详情栏宽度自动换行, 不会把形象和操作按钮推到可视区外. 地图入口由各步骤的`navigation`独立配置并显示在所属步骤框内, 未接取或尚未开始的步骤保持禁用. 卡坦任务61的两个步骤进入70001, 任务62的两个步骤进入70002. 卡坦使用`assets/npc/npc.png/.tpsheet`中的帧5879静态展示, 该帧对应原版`graphicname=16033`, 不再依赖地图NPC图集; 交付与奖励宠物使用真实朝左下站立动画动态展示, 并按任务状态显示接取前、进行中、可交付和提交后对白. 点击步骤卡的标题或内容区域都会选中并展开该步骤, 卡内操作按钮继续执行各自操作. 新接取和新完成任务以对应页签红点提醒; 已完成页仅在有待领取步骤奖励时显示`(N待领取)`. 离线、战斗中或等待请求响应时保留查看能力, 任务操作按钮禁用并解释原因. 本地已查看时间保存在`user://task.tab.state.cfg`, 不进入角色档案.

任务提交或领奖改变库存时, 服务端通过 `CharacterNotify` 按实际变化域下发权威快照: `container_changed` 携带完整背包与账号UUID游标并原子替换, `item_changed` 增量合并货币资产, `pet_changed` 处理随身宠物增删. 客户端按到达顺序应用这些快照后再合并任务增量, 因此宠物/装备扣除和复合奖励不会在界面产生部分状态.

任务详情中的单个NPC由`npc.visual`选择静态帧、宠物动作或角色动作; 动态形象可设置8方向, 角色还可设置空手、斧、弓、枪、棍. 选中配置了`challenge`的步骤后, 按`npcs`顺序紧凑并排展示各自配置的宠物动作和方向, 共用脚底基线; 挑战形象保持原始像素尺寸, 预览区按完整动作边界自动扩展, 不裁剪大型宠物的头部或尾部. 名称下方显示等级, 并提供`挑战`按钮. `challenge.enemyGroupId`关联`enemy.group.yaml`, 挑战形象仍必须是敌群成员, 等级和可能掉落以敌群配置为唯一来源. 任务工坊和客户端按首次出现顺序合并相同道具, 保留来源敌人及每个掉落槽的独立万分比; 不根据出怪数量和权重伪造整场综合概率. 修改敌群后, 在`敌人`主屏保存RAW并同步C/S, 再重启客户端加载. `challenge.battleBgmIndex`由客户端用于选择本次挑战的战斗BGM, 服务端不负责音乐播放.

Boss 成员必须且只能配置 `enemies[].level` 或 `enemies[].levelRange`, 客户端加载时校验互斥关系和协议等级边界. 普通组成员未指定等级时使用组级规则. 阿布洞窟五名守护者全部按原版配置成员区间, 挑战页中的三个形象分别显示 `39-41级`、`38-40级` 和 `37-39级`; 实际战斗等级由服务端在建房时抽取, 客户端不取中点也不自行随机. 原 `tests/test_character_task.tscn` 因文件整体编码损坏已删除, 挑战页等级区间与任务展示回归待重写后覆盖.

任务已接取且所选挑战步骤已开始后即可挑战, 已完成页中的阿布洞窟仍保留可点击的 `挑战` 按钮, 已完成的历史步骤也可重打. 重打只开启新战斗, 不重新接取, 不清空完成时间或步骤奖励领取时间, 不重复发放任务奖励. 未接取或未开始的步骤不能挑战; 离线, 战斗中或等待请求/开战通知时仍禁用操作. 原 `test_character_task` 覆盖的完成重打、挑战不改档案与 BGM 预选互斥回归待测试重写后恢复.

Godot任务编辑器提供`运行任务/奖励包/原版资料`三页. 标题后的`发布/草稿`保存RAW整体编辑状态; `保存RAW`只写`config.raw/task.yaml`, `同步C/S`从已保存RAW生成双端任务和奖励运行配置. 工具栏复用武器编辑器的状态色、禁用规则和目标路径悬浮提示. 左侧按任务/步骤树选择, 右侧用中文表单编辑, 步骤分为`基本信息/条件与奖励/挑战配置`. 条件、提交扣除和奖励逐行增删, 道具、装备、宠物、角色、任务、敌群和奖励包可按名称或ID搜索选择; 任务NPC支持静态帧、宠物动作和带武器的角色动作, 挑战NPC支持宠物或带武器角色形象, 可逐项设置名称、动作和方向, 并通过明确的`移除`按钮删除已选成员. 同一角色使用不同武器时按不同挑战形象处理. 所有编辑先进入内存, 保存与同步前校验结构及全部跨表引用并检测外部修改; 4个运行文件任一提交失败均回滚. 原版资料页继续只读加载`../server/docs/任务/task.yaml`的70条任务和142个阶段.

已加入运行任务的条目从原版资料列表及数量统计中永久移除. 编辑器在加载已保存RAW或`保存RAW`成功后按完整任务名称匹配, 将原版任务ID保存在本地`user://make_task.removed_tasks.cfg`; 未保存修改和失败保存不会新增移除记录. 运行任务改名、删除或重启编辑器均不恢复该条目, 原版YAML与阶段证据仍保留. 移除记录异常时明确报错, 不静默恢复列表.

聚焦验证命令:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_task_runtime.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_task_crimson_cave.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_task_editor.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_task_panel_layout.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_task_challenge_drops.tscn
```

详细数据边界和打开方式见[`addons/make_task/README.md`](addons/make_task/README.md).

## 敌人配置编辑器

`addons/make_enemy`提供独立Godot主屏`敌人`, 并已在`project.godot`中默认启用. `config.raw/enemy.group.yaml`是敌群唯一编辑源; 宠物、角色、成长属性、两类动画和普通掉落候选直接读取各自RAW或正式运行引用, 不反向修改C/S输出. 每个成员在`petId/characterId`中二选一并必须选择成长属性; 角色必须选择`unarmed/axe/stick/spear/bow`, 宠物禁止武器字段. 两类成员都支持等级、品质、属性修正、AI、名称覆盖和普通掉落, 预览分别播放宠物或角色动画. `保存RAW`只保存敌群RAW, `同步C/S`事务生成服务端和客户端`config/enemy.group.yaml`, 失败时完整回滚.

工具栏提供整体`发布/草稿`状态以及`保存RAW/同步C/S/新增/重新加载`. 左侧始终按数值ID从小到大展示, 并支持按ID、名称或宠物搜索以及筛选Boss/普通组; 展示排序不会改写RAW中的敌群记录顺序. 第2列通过`发布/草稿`下拉框维护敌群状态, 并可直接编辑敌群ID、名称和类型; 草稿允许保存未完成配置且不进入C/S, 发布敌群必须通过完整校验. 中间不重复这些字段, 只编辑组级战斗规则和最多10个成员; `添加成员`按钮位于成员列表底部, 新成员会出现在按钮原位置, 可直接继续编辑. 右侧Boss复用正式战斗640x480画布中的10个敌方锚点并播放右下站立动画, 按8.5正式运行顺序将成员1-5放入槽位6-10、成员6-10放入槽位1-5后等比预览, 宠物动画锚点和绘制层级与正式战斗一致. 普通组按配置顺序逐项播放右下站立动画, 下方显示名称、正权重池单次抽中率和`level[...]`等级来源; 相同宠物成员不合并, `weight=0`显示为必出. 宠物、AI和普通掉落道具均可按名称或ID搜索选择, 每个成员可配置最多10项独立普通掉落及`[1,10000]`万分比. 修改ID或删除敌群前会扫描任务RAW、任务C/S、服务端场景和地图NPC源数据, 存在引用时拒绝操作并列出文件与行号.

聚焦验证命令:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_enemy_core.tscn
```

详细约定见[`addons/make_enemy/README.md`](addons/make_enemy/README.md).

## 成长属性编辑器

`addons/make_growth_attribute`提供默认启用的Godot主屏`成长属性`. 主屏复用武器编辑器的主题与工具栏, 以类似Excel的横向单表格展示全部记录: 名称、元素、战斗属性和成长参数可直接编辑, 面板参考值作为只读列随成长实时重算, 并支持搜索和状态筛选. `config.raw/growth.attribute.yaml`是元素、固有属性、成长参数和面板参考值的唯一编辑源; 每项独立使用`draft/published`, 运行配置只导出已发布项. 新ID从`nextId`分配并立即递增, 删除草稿不会复用; 已发布项不可改ID、删除或退回草稿, 但允许修正名称和数值.

`保存RAW`和`同步C/S`均使用暂存、重新解析、外部修改检测和失败回滚; 同步目标为客户端与服务端的`config/growth.attribute.yaml`. 聚焦验证命令:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_growth_attribute_core.tscn
```

详细约定见[`addons/make_growth_attribute/README.md`](addons/make_growth_attribute/README.md).

## AI配置编辑器

`addons/make_ai`提供默认启用的Godot主屏`AI`. `config.raw/ai.yaml`保存目录状态、备注和AI编辑源, 每条配置具有独立`发布/草稿/删除`状态、名称与备注; 草稿和删除状态只保留在RAW中, 仅已发布条目通过`导出S`进入`../server/config/ai.yaml`, 不生成客户端配置.

主屏复用武器编辑器主题并采用主从双栏: 左侧按ID显示状态、名称、目标摘要、技能数和敌群引用数, 可按AI、技能、敌人及状态搜索筛选, 名称列自动占用列表剩余宽度; 右侧维护目标策略、有序技能及相对权重, 区域标题保持横向单行显示, 权重占比和敌群引用位置实时更新. 技能候选来自`config.raw/技能.yaml`中会被技能编辑器发布的条目. 修改AI ID前会检查`config.raw/enemy.group.yaml`的全部引用, 已发布敌群引用未发布AI时会阻止生成无效运行配置.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_ai_core.tscn
```

完整约定见[`addons/make_ai/README.md`](addons/make_ai/README.md).

## 宠物配置编辑器

`addons/make_pet` 提供独立 Godot 主屏幕编辑器. 插件在 `project.godot` 中默认启用, 注册顺序位于 `make_map` 之后, 因而顶部 `宠物` 主屏幕显示在 `地图` 右侧. 它面向已有宠物和动画配置的编辑、查阅与测试, 不提供新增、删除或重排宠物及 sprite 条目.

编辑器加载 RAW 权威文件 `config.raw/pet.yaml`、`config.raw/pet.sprite.yaml`, 成长属性选项读取`config.raw/growth.attribute.yaml`, 出生技能选项读取 `config.raw/技能.yaml`. 宠物页只编辑外观主体、默认`growthAttributeId`和出生技能, 不再内联编辑元素、固有属性、成长或面板参考值; 图鉴通过默认引用展示元素和面板值. 宠物 ID、系别和 sprite ID 保持只读, 宠物只能改为引用现有 sprite. 列表分别显示宠物与 sprite 的独立测试状态, 未测试标黄、通过标绿、未通过标红, “宠物”和“精灵”状态单元格可直接下拉选择, “整体”列只读, 并支持搜索和状态筛选.

宠物和 sprite 均在左侧列表内使用独立三态下拉菜单选择 `testStatus`: 0为未测试且省略字段, 1为通过, 2为未通过. 右侧配置区不再显示测试状态. 选择只修改内存, 只有点击 `保存RAW` 或按 `Ctrl+S` 才写入RAW; 修改某个宠物或 sprite 的其他字段会自动恢复为未测试.

动画测试在靠近左侧列表的左上角以3x3紧凑罗盘同时显示同一宠物的八个方向. 网格最大为 `480x330`, 只控制八个动画锚点之间的距离, 方向单元格和外层预览区均不裁切宠物帧, 小窗口按可用空间缩小; 6个动作使用互斥按钮, 鼠标前进/返回侧键分别切换下一个/上一个动作. 播放、逐帧、循环、FPS和辅助线同步作用于八方向, “编辑方向”决定时间线修改目标并显示该方向的帧序号、脚底锚点和边界. 可视化时间线保留重复帧, 支持插入、删除、复制、移动和粘贴帧列表; 动作声音与命中声音默认关闭, 开启后按配置帧自动单次播放; attack 和 walk 均可展示、试听和编辑动作声音, walk 只提供动作音效类型, 不编辑攻击命中事件. 音效下拉菜单显示 `ID - WAV文件名`, 写回配置时仍只保存稳定的数字 ID. 原始 YAML 与内存预览均为只读.

`保存RAW`按双文件事务执行: 先严格校验完整配置、资源、默认成长属性、出生技能及其他跨表引用, 再重新解析候选并检查外部修改. `同步C/S`要求RAW已保存, 去除顶层编辑元数据后原子写入 `config/` 与 `../server/config/` 共4个运行文件; 任一文件失败都会完整回滚. 成长属性运行文件由独立编辑器同步, 不由宠物编辑器重复生成.

聚焦验证命令:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_pet_core.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_pet_save_transaction.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_pet_growth_record.tscn
```

完整操作和边界见[`addons/make_pet/README.md`](addons/make_pet/README.md).

## 角色配置编辑器

`addons/make_character` 提供独立 Godot 主屏幕编辑器. 插件在 `project.godot` 中默认启用, 注册顺序位于 `make_pet` 之后, 顶部显示 `角色`. 它使用与武器编辑器一致的共享石器主题, 直接编辑 `config.raw/character.yaml` 和 `config.raw/character.sprite.yaml` 唯一源.

角色页固定已有角色、5种武器引用和骑宠行, 仅允许修改现有字段. `mounts` 字段必须显式存在, 允许0-N条, 每条表示一项骑乘能力, 空数组表示没有骑乘能力; 编辑器不要求固定行数. 角色 ID、名称和sprite ID只读; 骑宠只能选择当前实际存在的资源, sprite下拉列表只提供在目标角色本体或骑宠图集中包含全部生效帧的兼容项. 当前不兼容引用保持可见并由保存校验阻止, 不自动替换.

全部精灵页可独立编辑8方向x13动作帧、逐动作FPS、攻击和Throw事件; 所有 `*Raw` 参考数据只读并显示差异. 动画页可在角色本体5武器和全部骑宠引用上下文间切换, 编辑时间轴、查看脚底锚点及事件标记并试听声音. 角色和sprite使用独立三态测试状态, 共享sprite标记通过表示全部引用上下文都已人工验证.

`保存RAW`使用双文件事务、完整资源和引用校验、暂存重新解析、外部指纹冲突检测及失败回滚. `同步C/S`要求RAW已保存, 再事务写入客户端和服务端共4个运行文件. 未编辑的注释、顺序、空行和换行风格保持不变.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_character_core.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_character_save_transaction.tscn
```

完整操作和边界见[`addons/make_character/README.md`](addons/make_character/README.md).

## 技能配置编辑器

`addons/make_skill` 提供独立 Godot 主屏幕编辑器, 插件在 `project.godot` 中默认启用, 顶部显示 `技能`. 它只在切换到该主屏时加载 `config.raw/技能.yaml` 唯一编辑源, 不进入正式客户端主场景或 Autoload.

左侧按唯一技能实体显示, 相同现代ID的基础动作和原版来源合并为一行, 未导入的原版技能显示"待分配 · 原版ID". 列表只读显示 `config.raw/技能.yaml` 中的原版学习基础价, 无明确价格时显示`-`; 角色、宠物两个勾选列决定技能可用主体, 已发布技能必须至少勾选一项. 可搜索现代ID、原版ID、历史映射ID、名称、说明、处理器和稳定键, 按功能、首发版本或主来源系统分组. 所有技能的状态列统一提供绿色"已发布"、蓝色"已测试"、橙色"待测试"、灰色"草稿"和红色"删除"; 删除会先弹出二次确认.

首发版本只在左侧版本列选择. 已发布技能右侧默认显示铺满右侧的完整客户端导出 YAML, 可切换到"RAW编辑"无损维护运行参数及注释; 已测试、待测试和草稿技能保留详情、编辑表单和运行配置操作栏. 目录和 YAML 修改先保留在内存, 点击"保存RAW"后写入 `config.raw/技能.yaml`.

已经映射现代ID的技能可编辑 RAW 中的完整运行YAML块; ID保持只读. "导入开发"和"新增技能"创建的运行骨架均从"草稿"开始. "导出C/S"要求RAW无未保存修改, 只导出已发布且至少勾选角色或宠物的技能; `config/技能.yaml` 保留完整字段, `../server/config/技能.yaml` 移除客户端展示用的 `name/description`, 两份文件事务更新. "扫描ID引用"只读扫描两端运行配置并分区显示命中位置.

五系角色异常精灵使用现代ID `8200130-8200139`、`8200150-8200159`、`8200160-8200169`、`8200170-8200179`、`8200180-8200189`. 每个技能在自身 `poisonSpirit`、`stoneSpirit`、`confusionSpirit`、`drunkSpirit` 或 `sleepSpirit` 块中集中维护耗蓝、目标、状态ID、时长、成功率和表现资源; 装备配置通过 `magicid` 提供自带技能, 装备实例通过单值 `additional_skill_id` 保存配置之外后期添加的唯一技能, 两者都不保存耗蓝或成功率. 附加新的异常精灵技能会覆盖实例原有附加技能, 并按唯一技能实时派生五系抗性; 客户端按技能配置提交单体或群体请求并播放施放、受术和持续状态特效, MP与状态变化只应用服务端delta.

五系净化精灵使用现代ID`8200070/8200071`、`8200090/8200091`、`8200100/8200101`、`8200110/8200111`、`8200120/8200121`. Lv1消耗3 MP并选择单个存活友方, Lv2消耗9 MP且由服务端展开己方全部存活单位; 即使目标没有对应状态也完成施放并扣除一次MP. 客户端严格播放`7004 -> 7081 -> 状态移除`, 不插入7092. 毒净化清除普通Poison但保留DeepPoison, 因而覆盖猛毒、毒雾和普通毒攻击, 不覆盖剧毒; 石化净化覆盖硬化、石化和石化攻击写入的共同Stone状态. 当前装备RAW中的1100条历史净化引用已改为现代ID并移除装备侧耗蓝.

治愈、滋润、恩惠使用现代ID `8200000-8200004`、`8200010-8200019`、`8200020-8200031`. 每个技能在自己的 `healingSpirit`、`moistureSpirit` 或 `graceSpirit` 块中集中维护治疗量、耗蓝、目标范围和两段表现ID. 客户端让施法者面向首目标并保持待机, 播放7004后直接在全部目标并行播放7033/7053/7067, 不插入7092; 治疗动画完成后才应用权威HP delta并显示绿色恢复数字. `tests/test_combat_healing_spirit.tscn` 覆盖27条配置、手动/自动目标和动画顺序.

原版626手下留情映射 `8100626`, 已实现并开放学习, 基础价10000石币, 描述保留原文. 配置使用 `showMercy: {}`, 客户端支持已学习宠物手动选招和自动战斗. 服务端完成普通物理判定后, 将本次致死伤害限制为目标当前HP减1; 1HP目标的0伤害仍按权威Normal/Critical/Guard结果处理, 不生成死亡或击飞. 技能不参加合击, 使用者整回合不能反击, 目标按原有规则反击. 动作, 命中特效和声音复用普通物理资源, 不增加协议字段. 修改技能 RAW 后, 通过 `make_skill` 的 `导出C/S` 分别更新双端技能配置. `tests/test_combat_show_mercy.tscn` 验证编辑器映射, 参数校验, 实际请求序列化以及0伤害结果.

伤害和恢复飘字统一只显示正数. 手下留情命中1HP目标后的0伤害, 合击前序成员的0伤害以及Miss/Dodge的0伤害均不创建数字节点. 手下留情保留战报指定的命中, 暴击, Guard和停顿表现; Miss和Dodge继续读取 `CombatDamageDetail.outcome`, 不因伤害为0而改写命中结果. `tests/test_combat_show_mercy.tscn` 检查0伤害不飘字且目标保留1HP, `tests/test_combat_skill_protocol.tscn` 覆盖Hit/Miss/Dodge的普通及暴击零伤害入口和恢复数字边界.

原版宠物30/31的突击和双重突击已映射为 `8100030/8100031`, 归入物理攻击并标记为已实现, 开放学习和战斗选招. 价格4000/8000石币, 显示描述保持原版文字. 1/2次蓄力和+90%/+110%基础攻击力写入 `chargeAttack`, 精确计算方式只作为内部说明. 服务端保存续招, 客户端在蓄力及释放回合直接跳过宠物选择; 蓄力不新增动画或音效, 释放复用单次普通物理表现.

原版宠物605三重突击已映射为 `8100605`, RAW保存3次蓄力和+250%基础攻击力, 显示名称、描述及8500石币原价证据保持原版. 当前编辑器状态为“已发布”(`published`), 已进入正式客户端、服务端和商店配置; 出生模板与敌方AI仍只按各自显式引用开放. 客户端自动化测试直接使用正式配置验证 `chargeAttack` 识别、协议战报锁定和第4次行动释放后的解锁, 不新增动画、音效或协议字段.

原版宠物121“地球一周”映射为`8100121`, RAW保存原说明和`earthRound.damagePercentModifier: 200`, 状态为“已发布”(`published`), 已进入正式C/S和商店配置. 原版120是已被GM取消并替换为背水之战其之2的历史记录, 当前不在技能编辑器目录显示, 但逆向资料继续保留. 第一阶段的`Visibility(hidden=true)`立即隐藏角色节点、状态条及目标命中区域; 下一回合自动释放时, 客户端先在不可见状态移动到发起方`(-106,8)`或防守方`(746,472)`, 再消费`Visibility(hidden=false)`, 接近目标并复用普通攻击、命中和归位链. 出生模板与敌方AI仍只按各自显式引用开放.

原版宠物20“忠犬”、21“T忠犬”和22“T忠犬2”是共用`PETSKILL_Guardian`的三个独立参数等级. 现代ID分别为`8100020/8100021/8100022`, 原始名称`T忠犬/T忠犬2`继续作为证据保留, 现代显示名为“忠犬改/忠犬2”; 三者原价均为2500石币. RAW中的`guardian`参数依次为攻-20%、攻-10%/防+40%、攻+50%/防+100%, 当前均标记“待测试”(`pending_test`), 不进入正式C/S配置、商店、出生模板或敌方AI. 客户端继续使用现有Reaction和Damage协议: 攻击者接近主人声明位置后等待守护宠按原版状态`0x45`、速度码16横向穿场, 受击或死亡只作用于守护宠; 存活时从战场边界穿出并恢复原站位. 不新增动画资源、音效或协议字段.

原版宠物150/151/152“不防守战法”映射为`8100150/8100151/8100152`, RAW参数依次为闪避/反击/会心`30/50/20`、`40/60/30`、`50/70/40`, 当前均为“待测试”(`pending_test`). 客户端从共享配置识别`noGuard`, 手动和自动选招都不发送目标; 主动无效果步骤不移动或切换动画, 实际闪避、反击继续播放普通Dodge和Counter. 会心参数仅保留原版配置证据, 不改变暴击表现. 正式C/S配置、商店、出生模板和敌方AI不包含三项技能.

原版宠物130/607/608“旅程伙伴/旅程伙伴2/旅程伙伴3”映射为`8100130/8100607/8100608`, RAW分别保存`abduct: {}`及忠诚度阈值60/80, 当前均为“待测试”(`pending_test`). 客户端只允许选择存活敌对非角色单位, 自动选目标会跳过人物. 权威Abduct步骤先让施法宠接近目标至约64像素, 再按施法者指向目标的方向离场; 成功时目标同行, 失败时目标留在原位. 动画结束后才应用`UnitLeave(Abducted)`移除视图, 缺视图、后台或即时模式直接应用. 全程不显示捕获、成功、失败或离开浮字, 不播放捕获音乐. 正式C/S配置、商店、出生模板和敌方AI不包含三项技能.

原版宠物50-54“背水之战”映射为`8100050-8100054`, RAW攻防参数依次为`25/-35`、`45/-55`、`80/-50`、`65/-60`和`100/-70`, 当前均为“待测试”(`pending_test`). 52保留`T`显示名和`Tb`学习限制证据, 53保留道具22045引用. 客户端把五项识别为单个敌方目标技能, 继续发送现有技能ID与目标字段, 并完全复用普通物理接近、攻击、命中/闪避、受击/死亡和归位表现. 正式C/S配置、商店、出生模板和敌方AI不包含五项技能.

原版宠物40-42的一击必杀已映射为 `8100040-8100042`, 编辑器显示为已实现. 客户端从 `技能.yaml` 识别 `mightyAttack` 并支持已学习宠物选招及自动战斗, 复用普通物理攻击表现. 宠物39已从目录和生成入口排除, 重新生成不会恢复. 修改技能 RAW 后, 使用 `make_skill` 的 `导出C/S` 更新客户端和服务端各自的运行配置.

原版60毒攻击映射`8100060`, 配置3次毒伤/-30%攻击修正并标记“待测试”; 它只在自动测试中临时注入, 不进入正式客户端/服务端配置、商店、出生技能或敌方AI. 原版61猛毒攻击继续映射已发布的`8100061`, 开放宠物学习、手动选招和自动战斗, 学习价格4000石币; 按实际加载的`petskill2.txt`保存5次/-30%, 不用说明中的-50%覆盖option. 两个技能共用`poisonAttack`全链路, 不是重复记录. 攻击使用宠物既有Attack动作, 目标附毒后循环8605特效: 脚点上方64px, 原始16项换算为202个60Hz帧, 每轮首帧通过全局声音目录触发soundId=1. 毒伤使用黄色8732命中特效及Hurt首帧冻结50个渲染帧, 不抖动或后退. Status Update保持动画进度, Remove, 死亡或离场会清理特效.

HP和时长始终由服务器决定: 毒攻击按原版把3写成初始状态计数4, 前3次生成Damage和Status Update, 第4次只Status Remove; 猛毒攻击把5写成6, 前5次毒伤后第6次只Remove. 最后一次毒伤后仍继续显示毒标记; 纯Remove不播放伤害数字、黄色火花或Hurt. HP=1时0伤害也消耗计数. 合击先播放所有成员的前置状态步骤再接近攻击目标, 连击各段和反击不额外处理毒状态. 当前覆盖人物, 战斗宠物和敌人, 独立骑宠HP承伤尚未接入. 原版证据与60Hz换算详见 `docs/原版本说明.md`.

`tests/test_combat_poison.tscn` 验证60/61配置和导出门槛, 手动/自动选招协议, 202帧骷髅循环和首帧音效, 固定脚点锚定, 时长更新不断播, 黄色毒伤火花, Hurt首帧停顿, 最后一次毒伤后保留标记, 下一次行动纯Remove且不播放受击表现, HP=1时序, 死亡清理, 合击前置状态与即时/延迟/后台积压战报消费. 修改技能 RAW 后通过 `make_skill` 的 `导出C/S` 更新双端技能配置; 修改共享动画配置后用 `./cp.config.from.server.sh common.sprite.yaml` 同步, 再运行:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_poison.tscn
```

原版宠物513/707“剧毒攻击”分别映射现代ID `8100513/8100707`, RAW参数为9次行动/-30%攻击和6次行动/+20%攻击, 当前都由技能编辑器保存为“待测试”(`pending_test`). 历史`9000104`只保留707的旧来源参考, 不复用为现代运行ID. 客户端把两项识别为敌方单体宠物技能, 手动和自动请求仍只提交技能ID与目标单位. DeepPoison 8的Add创建101417循环特效, Update保留当前播放进度, Remove、死亡和离场清理; 原版帧284524/284525/284526及offset `[6,13]/[1,8]/[-12,-14]`已写入`common/状态`, 原版5项1200ms时序按60FPS量化为14/15/43帧并固定在单位脚点上方64px. 普通剧毒跳伤复用黄色状态命中和Hurt首帧停顿, 到期死亡走标准倒地及清理. 两项不进入正式C/S配置, 不手工绕过发布门禁.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_deep_poison_attack.tscn
```

原版80/509“石化攻击”分别映射`8100080/8100509`, RAW保存3/9时长、-30%攻击修正和2300石币证据, 两项均为“待测试”; 原版708数据相同但继续作为未实现草稿. 客户端按`stoneAttack`识别单个存活敌方目标, 复用普通宠物Attack、接近、命中、死亡和归位. Stone Add使用现有8626特效并冻结Stand首帧, Update不重启动画, Remove、死亡或离场清理; 石化单位受击保持石化姿态并仅使用既有震动反馈. 即时、延迟和后台战报均严格消费服务端Damage、Sleep Remove、Stone Add/Update/Remove顺序. 两个现代ID不进入正式C/S配置、商店、出生技能或AI.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_stone_attack.tscn
```

原版90/510“混乱攻击”分别映射`8100090/8100510`, RAW保存3/9时长、-30%攻击修正和2000石币证据, 两项均为“待测试”; 原版709的6次版本保持未实现草稿, 历史`9000106`仅作来源证据. 客户端按`confusionAttack`识别单个存活敌方目标, 主动段复用普通宠物Attack. 服务端混乱改写后的实际目标可以是友方, 客户端严格使用Action目标播放, 不重新限制阵营. Confusion Add复用现有8608头顶循环特效, Update不重启, Remove、死亡或离场清理; 即时、延迟和后台战报共用Damage、Sleep Remove、Confusion Add/Update/Remove消费路径. 两个现代ID不进入正式C/S配置、商店、出生技能或AI.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_confusion_attack.tscn
```

原版110/511“催眠攻击”分别映射`8100110/8100511`, RAW保存3/9时长、-30%攻击修正和2500石币证据, 两项均为“待测试”; 原版710的6次版本保持未实现草稿, 历史`9000107`仅作来源证据. 客户端按`sleepAttack`识别单个存活敌方目标, 主动段复用普通宠物Attack. Sleep Add复用8610头顶循环特效, Update不重启, Remove、正物理唤醒、死亡或离场清理; 即时、延迟和后台战报严格消费Damage、Sleep Remove/Add/Update顺序. 两个现代ID不进入正式C/S配置、商店、出生技能或AI.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_sleep_attack.tscn
```

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_skill_core.tscn
```

完整操作、生成器和数据边界见[`addons/make_skill/README.md`](addons/make_skill/README.md).

原版宠物加工200映射为`8100200`, 使用无参数`processing: {}`且只允许宠物学习, 基础价1500石币. `设置 -> 角色 -> 角色X -> 人·宠`中, 已学习该技能的随身宠物可从技能菜单选择“使用加工”; 统一面板明确提供合成、附技能和附元素3种模式, 左侧待加工列表直接延伸到左栏底部, 右侧保留角色原尺寸30格背包, 单行状态提示和取消/开始加工共同位于背包下方, “开始加工”贴合整个加工区域右下角. 合成直接选择1-8种素材; 两种附加模式先选择一件背包装备作为金色目标, 再选择青色高亮的1-8种素材. 客户端只按玩家选择分别发送`ItemSynthesisReq`、`EquipmentSkillAttachReq`或`EquipmentElementAttachReq`, 3种请求共用互斥pending; 客户端只校验在线、战斗、空位、归属和持有量, 不读取天工配方或根据素材猜测操作. 附加动画先经过目标装备再按选择顺序经过素材, 合成只经过素材; 宠物完成Walk和Stand原版表现后才发包, 等待服务端先推送完整背包通知再接收结果, 最后Walk返回并显示新装备、未改变的原装备或合成返还素材. 完整背包通知在现有`CharacterRecord`内原位提交背包并保留角色对象身份, 使已经打开的角色页和加工页能继续读取同一权威记录; 加工结果到达时还会在离场动画前立即重绘一次加工背包.

## 合成编辑器

`addons/make_synthesis`提供默认启用的Godot主屏插件`合成`. 一个编辑器统一管理素材、普通道具、武器和防具的合成资料; 料理数据和功能由独立料理编辑器维护, 不在合成编辑器展示或编辑. 插件复用石器编辑器主题和UI缩放, 主屏包含`合成资料`、`规则公式`、`合成测试`和`功能状态`四页. 合成资料和合成测试的可投入道具列表均支持名称或现代ID搜索; 测试页选择左侧条目后通过`>>`按钮每次投入一个, 右侧支持双击移除单项或一键清空.

合成资料页按名称、现代ID、类型、合成角色和状态筛选, 左侧状态列通过`已发布/待测试/草稿`下拉选项修改状态, 仅已发布记录进入模拟和服务端导出; 合成角色列通过`材料/产物/材料+产物`下拉选项修改角色; 右侧只编辑1-5种不重复原子并显示原版差异, 同时显示只读名称、类型、32像素图标和缺图警告. 重新加载时直接读取武器RAW中的已发布记录, 一次取得现代ID、原版ID、名称、类型和帧资源; 对原版中具备合成资格但合成目录尚未收录的道具逐条校验后增量补入内存, 原版异常记录会报告并跳过, 不覆盖已有人工编辑或阻断其余内容加载, 保存RAW后才落盘. 规则页维护服务端已支持的输入限制、候选重试、匹配范围、14档累计系数、千分制概率矩阵和20档材料等级; 合成规则数据只包含当前合成资料实际使用的50种原子, 料理等未使用原子已从规则源、编辑源和服务端配置中删除. 测试页直接读取当前内存配置, 常驻标明是否包含未保存修改, 支持固定种子的单次完整流程和100/1000/10000次可取消统计. 功能状态页持续显示8项合成待开发能力及证据和接入说明; 待开发能力不参与测试或导出.

`保存RAW`只保存`config.raw/item.synthesis.catalog.yaml`; `导出服务端`要求RAW已经保存, 再生成`../server/config/item.synthesis.yaml`. 原版基准及宠物修正证据保持只读. 固定随机夹具由Go和GDScript共同读取, 防止基础算法漂移. 验证命令:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_synthesis_core.tscn
cd ../server
python -X utf8 -B -m unittest tool.test_synthesis_catalog
GOCACHE="$PWD/.gocache" go test ./common/gameconfig ./online ./proto/pb
```

完整功能、数据边界、保存和导出说明见[`addons/make_synthesis/README.md`](addons/make_synthesis/README.md).

## 道具编辑器

`addons/make_item`提供默认启用的Godot主屏插件`道具`. `config.raw/item.yaml`是普通道具唯一可写运行源, 初始完整迁移现有`item.yaml`的306条记录, 并追加“仪的玉”、“谜之箱子”、“猜之箱子”、“雅哈奴的日记”、“群青的水”、“深蓝色石头”、“碧青水晶”和“不死鸟的羽毛[火]”; `保存RAW`只写编辑源, `导出C/S`只把published记录事务生成到`config/item.yaml`和`../server/config/item.yaml`. 原`config.raw/item.other.yaml`继续保留合成和原版证据, 不再直接改写运行配置.

普通道具`use.rewardId`可引用奖励包. 这类道具在角色背包中双击后发送现有`ItemUseReq`, 同角色请求完成前会锁定重复使用; 成功后的权威背包、资产和宠物通知继续驱动金色“获得道具/获得宠物”飘字. `3000303`猜之箱子每次消耗1个并获得1只1级随机品质金布伊`4000245`.

主屏直接复用武器编辑器主题和单个全宽横向滚动表格, 支持搜索、发布状态筛选、目录状态与备注、行内编辑、新增、删除、ID引用扫描和名称列sprite缩略图. `sprite`为0与非零图集规则、普通道具ID区间、经验/忠诚度使用效果以及实际图集帧均在保存和导出前校验.

验证命令:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_item_core.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://addons/make_item/headless/item_catalog_cli.gd -- --check
```

完整操作和数据边界见[`addons/make_item/README.md`](addons/make_item/README.md).

## 素材编辑器

`addons/make_material`提供默认启用的独立Godot主屏插件`素材`, 直接维护`config.raw/道具.素材.yaml`, 不嵌入天工司或合成工坊. 素材系筛选默认显示完整34系509条素材, 其中14个基础素材系的11-20级为草稿; 后续直接列出34个具体素材系, 不再提供单独的天工司17类汇总项. 主屏仿照武器编辑器使用单个全宽横向滚动表格, 每条素材占一行, 字段占列并直接编辑; 名称列显示sprite缩略图, 素材系及原版证据字段保持只读, 合成元素使用`元素:数值 + 元素:数值`格式在单元格中维护.

`保存RAW`保留`materials:`之前的来源证据、ID策略、素材系、原子值表、资源帧清单及注释, 并执行外部修改冲突检查、候选重读和替换校验. `扫描ID引用`对当前素材现代ID只读扫描`client/config`和`server/config`, 在弹窗中分区显示可复制的文件、行号和命中内容. `导出C/S`要求RAW已保存, 只将`published`素材写入`config/道具.素材.yaml`和`../server/config/道具.素材.yaml`, 失败时回滚已写入的一端. 验证命令:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_material_core.tscn
```

完整字段与操作说明见[`addons/make_material/README.md`](addons/make_material/README.md).

## 天工司编辑器

`addons/make_tiangong`提供默认启用的Godot主屏插件`天工司`. 当前维护装备制造配方、制造后的附技能及地、水、火、风附加属性, 直接读取现有武器RAW、7类装备RAW和素材RAW; 每条配方保存一个成品装备、1至8种制造素材, 每个附技能或附加属性节点再保存自己的素材子节点, 不使用合成原子或中间类型. 主屏复用套装编辑器主题并全屏铺满编辑区, 提供`制造配方/制造测试/附技能测试/附元素测试`4个标签页. 制造配方顶部开放`武器/装备`一级分类; 装备下按`铠甲/头盔/盾牌/手套/腰带/鞋子/首饰`7个子项目展示, `新增配方`按当前子项目列出已发布且尚未配置的装备. 配方主体采用`装备配方 / 制造所需素材 / 附技能 / 附加属性`4列全高布局. 两个新增测试页采用`选择装备 / 选择目标 / 投入素材 / 测试结果`4列布局. 所有4列页面的3条分隔线均可拖动调整列宽. 附技能和附加属性列支持增加父节点、在每个父节点下增加自己的素材及删除任意节点. 单数装备等级开放`猛毒/硬化/混乱/酒/睡眠`, 双数装备等级开放`毒雾/石化/混迷/酩酊/昏睡`, 技能Lv为向上取整的装备等级一半; 武器读取`idTier`, 防具和首饰从`服[1]`或`合成服 1`这类名称读取合成等级, 不使用RAW中的穿戴需求`level`. 可配置附技能的武器、防具和首饰在5个异常精灵之外额外开放同等级的`治愈的精灵/滋润的精灵/恩惠的精灵`, 分别作用于自身、单体和全体. 配方状态为`已发布/待测试/草稿/删除`. 当前天工司只加载`石/木/骨/牙/皮/线/贝壳/壳/花/水晶/地/水/火/风/毒/石化/混乱/酒醉/昏睡/回复`20类已发布素材, 草稿素材不进入制造、附技能或附元素素材选项. 三个测试页均直接读取当前内存配置; 制造测试对相同素材命中的多个产物逐次等概率随机, 附技能和附元素测试先选择装备及目标, 再按素材ID和数量完全匹配, 并支持运行1/100/1000/10000次统计成功、失败和比例.

`保存RAW`悬浮显示并安全写入`config.raw/道具.天工司.yaml`; `导出C/S`悬浮显示两端输出路径, 要求RAW已保存, 且已发布配方引用的装备和素材也必须处于已发布状态, 同时输出`config/道具.天工司.yaml`和`../server/config/道具.天工司.yaml`. 验证命令:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_tiangong_core.tscn
```

完整说明见[`addons/make_tiangong/README.md`](addons/make_tiangong/README.md).

## 元素编辑器

`addons/make_element`提供默认启用的Godot主屏插件`元素`. 该工具只做SA 8.5原版元素结算模拟, 不读取或写入业务配置. 基础属性可选择纯属性或相邻双属性1-99分配, 装备元素支持任意增删和同系累计; 结算页逐步展示正负工作属性、装备增减、原始结果和客户端可见结果. 全组合热图会把当前装备列表实时应用到4种纯属性及4组相邻双属性的全部400种合法创建组合, 使用绿、蓝、红、黄表示地、水、火、风, 灰色表示客户端可见总和距离100的剩余比例, 不代表负值绝对值. 点击色块可回到结算页查看明细.

验证命令:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_element_core.tscn
```

完整说明见[`addons/make_element/README.md`](addons/make_element/README.md).

## 武器配置编辑器

`addons/make_weapon` 提供独立 Godot 主屏幕编辑器, 插件在 `project.godot` 中默认启用, 顶部显示 `武器`. 它按武器类型读取8个`config.raw/道具.武器.<类型>.yaml`, 共保存730条武器, 其中164条已发布、566条草稿, 不再读取Excel. 主屏使用单个可横向滚动的表格直接显示和编辑武器字段, 不再保留右侧详情或YAML预览; `magicMp`仍参与RAW、校验和C/S导出, 但不显示“魔法耗蓝”列. 状态列紧跟ID列, 名称列显示sprite缩略图, published整行使用绿色文字, draft整行使用黄色文字, 列表按ID升序排列. 套装ID列读取套装RAW, 仅提供无套装和已发布套装下拉项; 未发布或不存在的外部历史引用只读显示为无效引用. 武器等级、原版ID、图集、帧ID和只读原版参考价格位于末尾; `idTier`固定导出到C/S并由客户端详情显示, 参考价格不进入运行配置, 也不改变商店实际定价. 用户指定的确定性字段仅显示字段名, 点击不可设置, 悬浮显示固定归属; 其他运行字段继续显示`[C]`、`[S]`或`[C/S]`并可点击设置. `../server/config/道具.武器.<类型>.yaml`和`config/道具.武器.<类型>.yaml`各8个文件是published武器的确定性运行输出, 不允许反向编辑目录.

表格可按名称、ID、原版ID、帧ID和说明搜索, 并按8类武器与draft/published状态过滤. ID列显示完整数字, 状态列提供单条`已发布/草稿/删除`, 名称列显示对应的sprite缩略图. 点击`状态`表头会弹出`发布/草稿`菜单, 并统一修改当前类型、搜索词和状态筛选后实际显示的全部记录; 批量发布先校验整批记录, 失败时不产生部分状态修改. 19组范围字段在源配置、表格和运行配置中统一使用`[min, max]`; 反击、伤害加成和暴击伤害加成按万分比填写, 默认均为`[0,0]`, 当前只进入配置而不接入战斗公式. 职业限制和元素类型按proto枚举提供下拉选项. `id`是程序使用的唯一索引, `originalId`仅关联原版资料且没有对应资料时为`null`或省略; 新增武器必须填写所属类型区间内的唯一ID并从draft开始. 派生的`atlas`仅导出到客户端运行配置, 服务端运行配置不包含该字段. 发布前必须具备ID、名称、帧资源且原版未支持字段为0. `扫描ID引用`仅扫描`sa.desktop/config`和`server/config`, 在同一个较大弹窗内用client/server两个只读文本框上下分割显示, 可分别选择和复制.

“保存RAW”和“导出C/S”是两个独立操作. 保存一次提交8个源文件; 目录有未保存修改时拒绝导出; 导出一次更新server和client各8个运行配置, 不运行Go测试. 测试阶段允许修改published ID, 但编辑器会先扫描server与sa.desktop中的数字引用并二次确认, 不迁移旧存档或自动改写引用. 保存和导出都使用候选重解析、外部指纹检查、事务替换和失败回滚.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_weapon_core.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://addons/make_weapon/headless/weapon_catalog_cli.gd -- --check
Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://addons/make_weapon/headless/weapon_catalog_cli.gd -- --export
```

完整字段、操作和发布边界见[`addons/make_weapon/README.md`](addons/make_weapon/README.md).

## 装备资料编辑器

`addons/make_armor` 提供默认启用的 Godot `装备` 主屏, 使用方式与武器编辑器保持一致. `config.raw/item.armor.meta.yaml` 保存字段、帧和全局元数据; 7 个 `config.raw/道具.装备.<类型>.yaml` 保存铠甲、头盔、盾牌、手套、腰带、鞋子和首饰, 2 个 `config.raw/item.armor.<类型>.yaml` 保存宠装和参考资料, 合计 7554 条资料. 1698 个帧索引中, 983 张尚未打包的原始 PNG 位于 `addons/make_armor/assets/previews/<帧ID>.png`, 709 个六类防具和首饰帧引用 `assets/item/装备.*.png/.tpsheet`, 另有 6 帧复用既有资产和武器图集. 原 Excel 和旧单文件目录在完整迁移校验后移除.

头盔基础系列1-10级使用稳定现代ID: `防具[n] = 3500000 + n * 100`, `兜[n] = 防具[n] + 50`. 目标区间的历史冲突装备已迁至`3501668-3501685`, 合成目录独占冲突记录迁至`3501686`; 装备RAW、原子合成目录和双端运行配置保持一致. 该目录迁移不转换Redis中已经持有旧`asset_id`的装备实例.

主屏提供名称、ID、帧和说明搜索, 9 个类型页签及实际分类筛选, 当前筛选结果全部显示在同一个可滚动图片列表中, 不再分页. 表格按照武器编辑器从`ID / 状态 / 等级 / 名称 / 说明 / 角色等级`开始排列, 鼠标悬浮表头可查看字段导出到C、S、C/S或不导出. 数值范围按 `字段 [min,max]` 显示; 当前不支持合成, 材料页签和 RAW 中的 10 个材料字段均已移除. 顶部提供新增、`扫描ID引用`和`重新加载`. 需要放弃未保存修改时使用`重新加载`. 新增记录归入当前页签, 表单内分类只读. 每行状态列继续提供 `发布 / 草稿 / 删除`; 点击状态表头可将当前页签、搜索和筛选后实际显示的全部记录统一设为`发布`或`草稿`, 批量发布失败时不产生部分修改. 删除确认后从内存移除并在保存时写入源文件. 保存前完成字段、图片、序列化往返和外部修改校验, 失败时显式回滚. 原版重复 ID、空 ID、未确定分类和异常范围继续作为资料保留并显示核对提示. 已打包帧直接使用 `assets/item` 图集, 剩余独立 PNG 在对应图集完成后按同一资源索引迁移.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_armor_core.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://addons/make_armor/headless/armor_catalog_cli.gd -- --check
```

完整操作, 来源, 六类防具与六类首饰 ID 范围和保存边界见[`addons/make_armor/README.md`](addons/make_armor/README.md).

运行 `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_accessory_equipment.tscn` 验证首饰配置, 两个穿戴位, 同类互斥, 自动选择顺序和响应原子应用.

运行 `Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_chest_equipment.tscn` 验证铠甲、头盔、盾牌、腰带与靴子双击穿戴, 对应九宫装备位拖放, 原子替换、卸下和类型拒绝.

装备右侧顶部提供独立的 `ID` 和首饰的 `首饰类型` 下拉框. 类型选项和下方标签直接显示 proto 的六个子区间, 切换类型立即更新提示, 应用或保存时拒绝越界 ID. 首饰类型单独保存在 `accessoryType`, 不改变原表字段. 其他装备继续使用 `3500000-3899999` 中的非首饰区间, 不自动用原版 ID 代填. 列表状态列提供绿色 `发布`、黄色 `草稿` 和需要确认的 `删除`. 全部首饰帧现已使用 `item/装备.首饰` 图集, 不再受临时 PNG 发布限制; 确认类型和 ID 并通过字段校验后即可发布, `保存RAW` 后点击 `导出C/S`. 其他未打包装备仍只能作为预览资料保存, 待接入实际图集后再发布.

导出器按铠甲, 头盔, 盾牌, 手套, 腰带, 鞋子和首饰直接生成服务端与客户端各7个 `item.equipment.<类型>.yaml`. 分组统一为 `equipmentChest`, `equipmentHelmet`, `equipmentShield`, `equipmentGloves`, `equipmentBelt`, `equipmentBoots` 和 `equipmentAccessory`; 首饰条目额外包含 `accessory_type`. 14份文件一起暂存并提交, 失败显式回滚. 只导出已发布条目并按 ID 排序; 宠装和参考资料不导出.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://addons/make_armor/headless/armor_catalog_cli.gd -- --export
```

## 套装配置编辑器

`addons/make_set` 提供默认启用的 Godot `套装` 主屏. 主屏使用独立 `.tscn` 场景, 并复用 `addons/shared/stone_editor_theme.gd` 的公共视觉主题, 采用“赛璐璐结构 + 手绘质感”的明快石器游戏风格: 暖沙纸面、深棕文字、粗轮廓和偏移阴影保持游戏感, 青绿、叶绿、琥珀和珊瑚红分别表达主操作、激活、草稿和危险状态. 左侧套装列表标题行通过 `+ 新增` 创建草稿, 状态列下拉提供 `发布 / 草稿 / 删除`; 已命名套装允许在尚未配置现代效果时先发布, 此时只保留成员关系且不产生属性加成. 中间按2-9件页签维护多个属性效果, 下方只读显示原版参考并允许开发者确认后手动移除, 成员装备区通过 `+ 新增` 搜索全部装备, 已归属项会显示原套装并灰置为不可用, 通过 `− 移出` 后才能改归属; 右侧固定9个装备位置预览多个套装同时穿戴的结果. 同一套装按已达到的件数门槛累计生效, 不同套装的同名属性相加.

套装定义唯一 RAW 源为 `config.raw/道具.装备.套装.yaml`. 成员关系不在套装文件重复保存, 武器和装备统一使用各自 RAW 文件中的 `setId`; 保存时三类 RAW 变更在同一个事务提交. 原版套装效果以每套一份的纯文本 `originalReference` 内联保存在套装 RAW, 不关联外部文档或索引, 不进入运行输出. `config/item.equipment.set.yaml` 和 `../server/config/item.equipment.set.yaml` 只导出已发布套装. 当前只完成编辑器、迁移参考和配置导出, 角色面板及服务端结算尚未接入运行配置.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_set_core.tscn
```

完整操作、17 类属性、发布校验和数据边界见[`addons/make_set/README.md`](addons/make_set/README.md).

## v2 地图运行时与地图编辑器

地图模式下左键点击目标格移动; 普通队员的左键移动直接忽略, 不预走或提交移动请求, 其位置由队长路线控制. 角色静止时, 包括普通队员, 右键点击画面会朝鼠标位置切换八方向站立朝向. 客户端立即显示新方向, 再用单点 `MovePathReq` 提交当前格和方向; 服务端校验并广播给同地图玩家. 行走中右键不改变当前路线.

角色非战斗且全局显示模式为`正常`时, 地图左上角显示原版338382完整底板, 上面依次铺放菜单9219/9220、交换名片9221/9222和加入队伍9223/9224按钮. 悬浮按钮时显示绿色呼吸框, 并在画面左下角用白字依次提示`游戏设定`、`交换名片`或`加入队伍`; 离开按钮或退出正常模式后清除提示. 按下按钮播放原版点击音效217 `sas_17.wav`, 遵守对应角色的声音开关. 普通队员再次点击加入队伍按钮时提交离队请求; 其他角色点击时查找角色正前方相邻格的单人或队伍首位队长, 使用地图名单中的完整角色身份直接提交加入请求; 若前方没有队长, 左下角显示提示, 是否允许加入及角色状态仍由服务端确认. 菜单按钮打开窗口左上角`(20,18)`处的原版二级菜单, 由9152-9160拼接192×240边框, 显示组队、决斗、交换名片、频道和交易五行; 鼠标悬浮任一整行及底部347544按钮时显示绿色呼吸框. 组队和决斗行显示服务端确认的`NO`或`YES`: 组队`YES`允许别人加入自己的队伍, 决斗`YES`表示接受他人挑战的PVP开关, `NO`分别表示拒绝; 点击整行提交相反状态, 收到成功回执后更新文字, 失败时保留原状态并在画面左下角提示原因. 当前玩家挑战和PVP战斗入口尚未接入, 决斗开关不会立即开始战斗. 其余三行仍按截图固定显示, 暂不修改设置. 底部347544按钮、Esc或菜单外点击可关闭; 菜单打开时隐藏一级按钮栏, 菜单点击及关闭菜单的点击不传递地图操作. 离开正常模式或进入战斗时关闭菜单. 交换名片的一级按钮业务功能后续添加; 底板空白区域仍可操作地图, 其他显示模式与战斗页面不显示按钮栏.

非战斗地图模式在顶部按钮栏下方居中显示`地图名称 [x:坐标 y:坐标]`, 名称取当前已发布地图元数据, 坐标在角色到格、服务端校正和切图后刷新; 透明背景模式隐藏该信息.

- 新配置默认使用`玛丽娜丝村`显示模式, 游戏页从项目内 [`map`](map) 工作区加载玛丽娜丝村长家2006号地图, 上线后以服务端场景出生格`(20,15)`及地图快照定位. `透明背景`继续作为显示选项; 已存在的本地`tray.yaml`保留用户上次选择及鼠标穿透偏好, 不会被模板强制覆盖. 透明背景未勾选鼠标穿透时, 左键拖动整个窗口且角色不可移动; 勾选后鼠标穿透到桌面.
- 地图插件右侧`显示层 -> 建筑锚点`用于检查建筑的真实地图格锚点, 默认关闭. 开启后, 编辑器画布会在当前可见建筑的锚点中央绘制带深紫色描边的紫色圆点; 该显示层独立于建筑画面开关, 只用于编辑器调试, 不参与游戏遮挡、通行或地图数据导出.
- v2 地面、建筑、NPC 和交互视觉只使用全局唯一 frame_id. `frame.id.yaml` 和生成后的 `.tpsheet` 为每个 frame 保存尺寸、offset、建筑占地、`hit_flag`及`priority_type`; 其中占地和`priority_type`参与原版遮挡排序, `hit_flag`仅保留迁移来源信息, 这些字段均不提供通行. 运行时通行只读取地图自己的 `blocked_bits`, 不读取原版逻辑图号、DAT、ADRN、REAL、`mapset.txt`、旧 NPC 或旧服务端文件.
- 项目内`map`是编辑器和F5共用的唯一地图工作区, 包含1290张地图、45949个frame、51个共享图集页和`map.catalog.json`总表. 地图文件位于`map/maps/<map_id>`, 图集位于`map/atlas`, 迁移报告位于`map/reports`; `map/.gdignore`阻止Godot自动导入整套离线数据, 加载器仍通过文件系统读取. BIN、PNG和TPSHEET由Git LFS管理, 以后发布二进制统一生成到`map/.build`.
- 当前1281张有效客户端地图以`original_mmo_effective`为碰撞迁移基线, 后续编辑保存在唯一的`blocked_bits`中; 地图2000当前有11911个阻挡格, 地图2006当前有950个. 另外9张地图由服务端LS2MAP重建, 联合清单还有45张地图未恢复. 客户端游戏主场景从已发布地图102006开始, 进入地图和传送均以当前上线会话及服务端快照切换地图和位置, 不读取角色档案. 左键点击目标格使用本地阻挡图做八方向 A* 并立即预走, 单次起点加最多30步, 超长目标不自动续走. 直走耗时`round(200 / speed)`ms, 对角乘1.414后取整, 首版与服务端固定`speed=1`, 即200ms/283ms. 移动中改点立即寻路, 保留当前格间段及已用时间, 到该格终点后转向. 同一角色最多一个在途移动请求, 等待回复时仍可更新预测并保留最新目标, 收到回复即提交, 不等待下一次逐格同步; 重复点击同一活动目标不重启路线.
- 客户端每次点击只在以本次寻路起点为中心的最多`30x30`格窗口建立 A* 网格, 地图边缘将窗口向内平移, 小地图使用实际尺寸. 行走中改点以当前格间段的终点为寻路起点. 目标或必要绕路超出窗口时本次不移动、不发包、不扩大范围重试; 单次路线仍最多走30步.
- 本地已到达格、连续画面位置及服务端确认格分别维护. `MovePathRes`校准服务端接受的路线、截断结果和相对快照时刻的到期时间; 失败响应也携带完整权威快照, 直接撤销被拒绝的预测, 不等待额外MoveSync, 不自动重试旧目标. MoveSync每完成一格发给本人, 正常确认不更改画面位置或重启动画. 旁观者及本地队员按一次路线广播连续插值, 使用首步剩余时间和现有心跳估计的单程延迟接续; 新观察者从快照推导当前格间进度. 正常停止完成末段后落格, 战斗中断清空路线, 传送收到权威通知后切图. 有效传送格保留并截断其后路线, 普通阻挡格不可进入, 不检查对角两侧格; 角色与队员使用同一世界绘制层. NPC和交互物运行逻辑仍未完成.
- 本人视角的连续性分三层保证: 成功回执认可当前格间段时保留本地预测时钟, 仅更新尚未开始的路线及截断终点, 不因上行延迟把剩余距离拉长而突然减速; 格点边界保持Walk, 只有延迟起步尚未到时或最终停止才切Stand; 镜头仍按原版约定取整数像素, 本人绘制矩形补偿该取整的小数差, 使脚底稳定在屏幕中心, 逻辑坐标和遮挡排序锚点继续使用连续坐标. 拒绝、路径不相符和切图仍按权威快照纠正, 其他玩家的绘制位置不加本人的镜头补偿.
- 地图人物行走朝向按等距投影后的画面位移计算: 格子`X+1`朝右上, `Y+1`朝右下, `X+1/Y-1`朝正上. 本地角色和旁观角色均由相邻路径格推导八方向动画; 改点保持当前步方向, 到格后才转向新路线, 最终停止朝向服从服务端通知. `tests/test_game_scene_map_display.tscn`覆盖八方向、200ms/283ms耗时、半格改点、连续点击合并、延迟回执不重复推进、权威格与画面分离、拒绝响应恢复和旁观者插值; 额外模拟上行/下行各50ms, 检查成功回执不改变预测速度、格点不重启Walk、权威后续路线替换、正负镜头偏移下的脚底稳定及最终停止. 地图移动仍沿用现有组队关系与传送规则; 二级菜单的组队允许开关见上文.
- 寻路窗口可单独运行 `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_game_scene_map_display.tscn -- --pathfinding-only`, 覆盖窗口边界、阻挡绕路、传送格、无路不发包及已发布地图100100的实际阻挡数据.
- 地图模式鼠标悬浮时在所在格绘制原版 `frame_id 8828` 选格框, 使用独立 `assets/ui/map.hover.8828.png` 和原版 `[-32,-24]` 锚点偏移. 地图移动时按固定鼠标位置重新选格; 鼠标离开窗口、超出地图或切换到透明背景时不显示. 左键走路和 NPC 挑战都使用选格框所在格, NPC 图片伸出所在格的部分不触发挑战, 选格框本身不拦截点击.
- 地图 NPC 挑战若配置台词, 先逐页显示每句, 仅末页的黄色文字“确定”发送挑战请求. 对话框使用 `9152/9153/9154/9155/9157/9158/9159/9160` 拼接金色边框和半透明底; “上一页”“下一页”“确定”“取消”均为黄色文字点击区, 悬浮显示绿色呼吸框. “取消”、`Esc` 或点击框外地面关闭对话且地面点击不移动. 未配置台词的旧选项直接挑战; 编辑器不再写入旧 `confirmAfterLine`, 已有值不影响末页确认.
- 110007 地图 5 号卖水人点击后显示原版首层对话: 9152-9160 中除 9156 外的八块边框, 347573 买、347572 卖、347571 出去, 三个按钮悬浮时均显示绿色呼吸框. 买打开商品页, 显示地图编辑器“售卖”页可编辑的商店宣传语、阿布的水及配置价格、角色声望; 右上角按金、银、石币排列货币图标及角色实时余额. 商品页未悬浮时用 9247 空白底图, 悬浮商品行时切换 9246, 显示绿色呼吸框及下方道具图标和说明, 移开后恢复空白. 左右使用 9270/9271 和 9272/9273, 悬浮时只显示绿色呼吸框, 按下时切换第二帧; 当前固定 1/1 页, 347545 返回首层. 点击商品打开 9248 数量菜单, 9280/9281 向下每次减少 1 件、9278/9279 向上每次增加 1 件, 范围 1-30; 上下、OK、取消四按钮悬浮时仅显示绿色呼吸框, 图案保持常态, 按下时才切换到各自第二帧. 242300/242301 OK 通过现有 `ShopPurchaseReq` 购买, 232711/232712 取消返回商品页. 商店可操作按钮及商品行点击、NPC 挑战对话按钮按下时播放原版通用选择音效 217 `sas_17.wav`, 遵守角色声音开关; 悬浮和未启用的卖按钮不播放. 成功响应后返回商品页并从最新角色档案刷新余额, 再次打开数量页也显示新余额; 失败时在数量菜单提示原因. 卖暂不响应; Esc、点击地面和切图关闭整组界面. 全局商店的 `ShopPurchaseReq/Res` 不变.
- v2 复刻原版完整世界绘制链路: `FUN_00444720`先按屏幕Y从大到小建立`type=0`动态实体链表; `FUN_004445e0`按地图可见格扫描顺序插入建筑, 并只对已有`type=0`动态实体调用`FUN_00444810`, 遇到`type=1/2`建筑直接跳过; `FUN_00444980`把中间链表提交到全局第10层绘制队列; `FUN_0047d8c0`再按层升序、同层提交序号降序排序; 最后`FUN_0047dc60`顺序绘制. 因此同层世界项的最终像素顺序是中间链表的反序, 不能在`FUN_00444980`处提前结束. 比较器使用人物连续逻辑坐标、建筑逻辑锚点和双方屏幕锚点, 不镜像地图X坐标; `priority_type=1`先按逻辑坐标判断, 有效frame的`priority_type=3`分支不依赖`hit_flag`; 普通建筑位于动态实体屏幕左侧时使用`footprint.x`, 位于右侧时使用`footprint.y`, 再以24px半格高度计算建筑背面排序线, 原版为0的占地也不得强制改为1. 地图2006的人物`(22,11)`与frame_id 5078墙体的最终像素顺序及周围建筑顺序已有固定回归. 原版实机还确认: frame_id 240605架子的真实锚点为`(26,4)`; 人物位于`(29,6)`或`(28,5)`时架子显示在frame_id 5053石板前, 移到`(29,5)`时石板会反过来遮住架子. 该切换属于原版动态绘制结果, 新版以回归测试原样保留. 原始地图、服务端地图和原客户端直接坐标查询形成的自动迁移基线是`(17,8)`可行走、`(18,8)`阻挡; 当前可编辑工作区按后续地图测试调整为`(17,8)`阻挡、`(18,8)`可行走, 原始证据仍保留在迁移文档中. 原客户端本地碰撞由`FUN_00441b90`生成, 原服务端还会使用`mapset.txt`再次校验移动; 新版最终`blocked_bits`取两端可行走结果的交集, 运行时不再依赖旧文件.

启用插件后点击Godot顶部`地图`, 插件会自动加载`res://map`并默认打开玛丽娜丝村2000号地图. 左侧按`地图 -> 地面/建筑 -> frame_id`显示资源树, 地图节点直接显示map_id、中文名和尺寸; 双击地图节点即可打开. 编辑器支持地面、建筑、behavior、0/1阻挡、NPC、传送和交互物的增加、修改、删除, 保存时直接写回`map/maps/<map_id>`.

完整操作、资源路径、格式和批量构建命令见 [`addons/make_map/README.md`](addons/make_map/README.md). 全量需求、迁移流程和剩余问题见 [`addons/make_map/MAP_V2_REQUIREMENTS.md`](addons/make_map/MAP_V2_REQUIREMENTS.md).

相关回归测试:

区域遇敌编辑与裁剪验证: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_make_map_v2_editor.tscn`. 草稿保存、重载与发布验证: `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_make_map_scene_save_transaction_v1.tscn -- --encounter-only`.

地图中实际拥有队员的队长(队伍至少2人)头顶循环显示原版 `8580-8589` 的 L 标记, 使用 `common.sprite.yaml` 中的16项顺序和8 FPS, 本地与可见的其他队长一致. 单人、普通队员、离队或解散后不显示; 仅将组队开关设为 YES 不显示标记. 标记由地图统一世界层随人物移动和遮挡, 战斗页不绘制.

左上角加入队伍按钮、队长 L 标记及二级菜单的组队和决斗切换可单独运行 `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_game_scene_map_display.tscn -- --field-menu-only`.
角色设置回执的组队/决斗 `true` 与 `false` 解码可运行 `Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_character_setting_response.tscn`.

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_game_scene_map_display.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_sa_map_runtime_v2.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_map_v2_editor.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_game_scene_map_display.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_map_display_setting.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_character_window_layout.tscn
Godot_v4.6.3-stable_win64_console.exe --path . res://tests/test_character_window_manager.tscn
```


## 更换装备8000007

人物九宫面板的道具按钮复用原版frame 9180的272x281物品窗、9191的272x34标题和347544关闭按钮. 弹框以5列3行显示每页15格, 鼠标滚轮翻页; 已发布战斗道具和当前角色背包装备进入同一列表. 武器、铠甲、头盔、盾牌、腰带和靴子映射固定部位, 首饰优先替换同类首饰, 其次使用空首饰位, 最后使用首饰位1. 当前客户端按原版交互只提供替换, 不增加独立的战斗卸下入口.

服务端返回成功的`equipment_changed`效果后, 客户端全量覆盖战斗单位装备和属性快照, 同步更新表现层武器类型, 以新武器朝原站立方向的反向完整播放一次Throw, 再按原方向恢复Stand. 后续普通攻击必须读取更新后的表现层武器类型, 进入弓、回旋镖或近战对应的攻击流程.

选择装备后发送`8000007`及`arg_equipment_type,arg_equipment_uuid`, 不预改本地背包或穿戴. 服务端在实际行动执行时重新校验并持久化; 成功效果立即替换本场装备、武器类型和有效属性, 敏捷只影响下一回合排序, 当前HP/MP仅在超过新上限时下降. 私有装备通知再用完整背包、穿戴和有效属性刷新账号档案, 防止战斗外界面保留旧装备.

## 使用道具8000006

人物九宫面板的道具按钮列出当前背包内带`battleUse`的已发布堆叠道具, 按ID升序显示名称和数量. 回复与净化选择存活友方, 复活选择倒下友方, 投毒选择存活敌方, 场地属性道具无需目标直接提交; 请求固定携带`arg_item_uuid=0,arg_item_count=1`, 客户端不提前扣除库存或推算结果.

单位目标道具按配置播放`7232`使用者特效, 再播放回复7033/7053/7067、净化7081、投毒7092或复活7120/7141/7162, 最后应用服务端权威delta并显示恢复数字. 场地属性道具不播放单位特效, 只消费`field_attribute`设置和清除结果. 相关帧均注册在`config/common.sprite.yaml`并来自正式`common/战场.技能`图集.

## 捕获8000004

人物手动战斗操作面板使用原版默认按钮320356和选中按钮320355提交捕获; 自动战斗设置的动作下拉项也支持 `捕获`. 将对应角色的首回合或平时动作设为捕获并开启自动战斗后, 客户端按现有单体目标优先级发送 `8000004` 和目标单位键. 当前角色随身宠物达到 `PetRecordLimit_MaxCarryCount=5` 时, 手动捕获按钮禁用并覆盖原版8701红叉; 悬停只在面板上方显示 `携带宠物已满`, 不使用系统tooltip.

只有 PVE 敌群配置为 `captured: true` 的普通宠物可捕获, 目标等级最多高于角色5级. 成败, 宠物容量, 属性快照和档案保存均由服务端处理. 保存成功后通过既有新增宠物通知刷新宠物栏, 同一步骤的 `UnitLeave(Captured)` 在动画结束后移除敌人, 不移除角色战斗路由. 服务端仍以 `CombatCaptureFailureReason_Capacity=4` 作为并发变化和旧客户端的容量兜底, 客户端显示 `携带宠物已满`; 条件不符或保存失败向发起角色显示对应原因, 概率失败使用原版 Fail... 表现. 捕获不造成伤害, 不扣MP, 被捕获的敌人不计入击杀收益.

表现读取权威 Capture 结果: 人物以原版速度码32接近至64px, 播放 Attack 并在首个配置命中帧显示8820 Capture!, 目标切换Hurt并轮转八方向. Attack结束保持60次14ms更新, 人物与目标以速度码8带回. 成功显示8814 Get!, Happy并保持255次更新, 播放成功音乐后恢复该角色本场战斗BGM. 失败显示8813 Fail..., Angry并保持100次更新, 目标以速度码16 Walk回原位; 途中挣脱时人物再以32归位. 失败途中挣脱的随机只影响表现位置, 不重新决定成败. 持弓或回旋镖的角色仍走捕获流程, 不发射武器弹道.

8820, 8814, 8813均复用 `assets/common/状态.png/.tpsheet`. 补入原版 `sae_26.wav` 和 `sae_29.wav`: 黑乌力354, 扑满乌力584的Walk第1, 4帧使用声音76; 迪亚古斯1152, 马鲁古斯1153, 尔洛普1154, 卡克普1155的Walk第2帧使用声音79, 均覆盖八方向. 声音属于Walk动作, 因而这些宠物的普通战斗移动和捕获失败返回都会触发, 并共享已有角色静音设置和同ID约70ms冷却. 宠物编辑器的walk时间线显示相应声音标记, 可从 `当前帧音效` 选择 `76 - sae_26.wav` 或 `79 - sae_29.wav`, 帧号和音效ID成对更新并执行八方向帧范围校验.

修改服务端协议后运行 `./cp.proto.from.server.and.gen.sh`; 修改通用动画配置后运行 `./cp.config.from.server.sh common.sprite.yaml`, 宠物动画通过宠物编辑器 `保存RAW` 后执行 `同步C/S`. 回归入口:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_capture.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_action_ui.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --audio-driver Dummy --path . res://tests/test_combat_audio.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_pet_core.tscn
```

捕获测试覆盖实际图集和动作播放器, 成功和两种失败路径, 持弓角色, 目标离场顺序, HP不变, 六种宠物的八方向Walk音效与编辑器写回. 音乐测试验证多角色隔离, 静音恢复和NPC战斗BGM恢复. 原版证据与当前能力边界见 `docs/原版本说明.md` 的捕获章节; 尚未接入的睡眠, 捕获加成和特殊道具门槛不由客户端推算.

## 2026-09-04 装备与道具资料边界

`server/docs/item_reference_8_0.xlsx` 继续作为完整道具资源映射参考. 48 条已确认镶嵌材料和 37 条技能关联资料已从装备目录分流到该工作簿的道具分类; `config.raw/item.armor.meta.yaml`、7 个 `道具.装备.<类型>.yaml` 与 2 个 `item.armor.<类型>.yaml` 现保留 7554 条装备资料, 其中首饰文件 1622 条. 原始 type, ID, 帧和图片均保留, 运行配置未新增上述草稿资料.
