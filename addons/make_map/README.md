# make.map v2 石器地图编辑器

新图状态的 `已发布*` 表示当前地图数据与运行中的发布快照不同. 状态比较会先过滤发布时排除的未启用原版 NPC 功能, 因而这些仅供编辑器留存的资料不会单独造成星号. 点击`保存`或在状态列再次选择`已发布`都会更新客户端快照和服务端场景.

`make.map`是独立Godot编辑器插件, 默认入口为`make.map.v2.tscn`. 插件不注册到主场景或Autoload, F5不会创建编辑器节点.

地图编辑器和客户端共用项目内`res://map`工作区. 原图留在`map/maps`, 新地图草稿也保存在该目录; 已发布新地图的运行快照保存在`map/published/maps`. 工作区包含现有原图、共享frame索引和图集页, 不使用旧的`map/runtime`或`assets/map.v2`副本.

## 打开方式

1. 使用Godot 4.6.3打开`project.godot`.
2. 在`项目 -> 项目设置 -> 插件`启用“石器地图编辑器”.
3. 点击顶部“地图”.
4. 插件自动加载`res://map`, 并在存在时打开地图2000.

地图工作区固定为`res://map`. 插件不读取外部目录、环境变量或`user://`路径设置.

## 工作区

```text
map/
  map.workspace.yaml
  map.catalog.json
  frame.atlas.json
  maps/<map_id>/
    map.project.yaml
    map.source.bin
    map.entity.yaml
    map.encounter.json       # 仅新地图草稿
  published/maps/<map_id>/   # 仅已发布新地图快照
  atlas/{map,npc,npc_patch}/.../{page.NNN.png,page.NNN.tpsheet}
  reports/
  .build/
```

- `map.source.bin`使用`SAM2`版本2小端格式, 保存ground uint32、building uint32、behavior uint16和blocked bitset.
- `map.entity.yaml`保存NPC、传送和交互物.
- `map.catalog.json`按map_id升序保存名称和尺寸.
- `.tpsheet`维护frame_id、图集矩形、offset、建筑占地、`hit_flag`和`priority_type`.
- `reports`保存迁移证据, 编辑器和客户端运行时不读取.
- `.build`预留给以后生成`map.data`; 当前新地图的发布副本位于`published/maps`.

工作区通过`map/.gdignore`避免Godot自动导入全部资源; 编辑器和客户端使用文件系统直接加载.

## 编辑操作

左侧有`原图列表`、`实体/服务端场景`和`显示层`三个页签. 原图列表按`地图 -> 地面/建筑 -> frame_id`组织. 地图节点显示`map_id · 中文名 · 宽x高格`, 双击打开. frame节点显示引用次数并可高亮当前可见引用格. 搜索框支持map_id、地图名称、NPC名称和全局frame_id; 输入NPC名称时显示包含匹配NPC的地图. 原图详情页只读显示尺寸、出生格、BGM与实体数量, 可查看NPC、传送、交互物JSON及原有服务端场景配置; 左侧`显示层`页签的开关仅控制原图画布. 右侧新图列表按ID、名称筛选, 显示发布状态.

编辑器四栏会同时占满Godot主屏的可用宽度和高度, 从左到右依次为原图信息、原图画布、新图画布和新图信息. 左右两侧均可切换列表、实体/服务端场景及显示层页签, 两侧显示层分别控制各自画布. 栏间分隔线用于调整宽度, 新图实体列表与JSON编辑区之间也可调整高度. 切换并排、原图独占或新图独占时, 各画布保留自己的视图位置.

- `选择`: 只选择地图格.
- `画笔`: 写入地面frame_id、建筑frame_id、behavior或0/1阻挡.
- `擦除`: 当前层写入0.
- `取样`: 读取当前格; 右键也可取样.
- 中键平移, 滚轮缩放.
- `撤销`、`重做`覆盖地图格和实体修改.
- `裁剪新图`根据地面、建筑、实体、出生点、BGM标记及同地图传送落点建议保留范围, 可修改左上角和宽高. 黄色轮廓预览保留区域; 裁剪后格子图层与相关坐标整体平移, 并支持撤销. 若范围会丢失地面、建筑、实体、出生点或BGM标记, 操作会被拒绝; 范围外的阻挡和behavior会被丢弃. 仅能裁剪右侧新地图; 已发布地图点击保存后更新运行配置. 其他地图指向本图的传送落点不会自动改写, 改变坐标原点后须检查这些引用.
- `纯黑透明`只影响编辑器内存预览.

右侧可以独立显示地面、建筑、behavior、阻挡、传送、NPC、网格和建筑锚点. 建筑锚点用紫色圆点标记, 不写入地图数据.

实体面板保留 NPC、传送、交互物下拉选择. NPC 列表显示`ID / 名称 / 状态`, 可新增 NPC, 双击名称列直接改名, 或将已有 NPC 设为已发布、草稿、删除. 新 NPC 默认草稿; 旧数据缺少状态字段时按已发布处理. 删除前会确认, 可用撤销恢复. 草稿 NPC 在画布中半透明显示. 列表与详情之间的分隔线可拖动, 位置保存到本机设置. 三类实体共享地图内稳定正整数ID. 静态 NPC 保存一个frame_id; 新版动态 NPC 选择角色或宠物资源, 角色另选武器, 动作和朝向使用中文下拉列表, 运行时按正式资源配置播放并默认循环. 已有原版动画仍保留原帧数据.

选中右侧 NPC 后, 详情区显示`基本 / 聊天 / 服务器说明 / 家族 / 售卖 / 挑战`标签. 基本页可编辑坐标和视觉. 聊天页每行一句, 可选择`对话框`或`屏幕说话`输出形式, 预览按钮每点击一次推进一句; 旧配置缺少`presentation.outputMode`时默认`dialog`(对话框), `screen`表示屏幕说话. 服务器说明页用页面 JSON 配置完整多级对话; 每页有`id`、`lines`、`links`、`linkEvents`、`windowType`和`buttonTypes`, 其中`links`与`linkEvents`按位置对应, 记录跳转目标和触发按钮. 家族页选择家族管理或家族账户, 勾选固定服务操作, 并配置对应的说明页面. 三页均可从当前 NPC 已导入的 2006 原版证据显式转化; 转化后须点击应用, 原始`legacy`功能仍保留且禁用. 新功能也默认禁用. 转化索引由`addons/make_map/tools/build_npc_legacy_catalog.py`从 2006 地图已嵌入的原版资料生成, 以原始内容 SHA-256 匹配, 未收录的原版资料会明确报错. 售卖页引用现有商店中的道具商品 ID, 商品数量和价格从商店配置只读显示; 商店宣传语可多行编辑, 应用后写入 `config.presentation.promotion`, 在原版商品页顶部展示. 旧 `config.itemId` 售卖选项也会回显商品. 挑战页保留敌人组、战斗 BGM 和已有功能选项, 可编辑独立台词及第几句后显示确定/取消, 并在编辑器中逐句预览. 挑战选项可单独配置胜利后整队传送的目标地图和坐标, 发布时校验目标, 只有从该选项发起并获胜的战斗才传送. 内容与预览之间的分隔线可拖动, 位置保存到本机. 聊天、服务器说明和家族当前只保存编辑器配置, 游戏交互尚未接入; 售卖选项启用后, 点击 NPC 显示首层对话与商品页, 点击商品后可在原版数量菜单通过现有商店购买协议提交; 已有挑战执行方式保持不变. `完整 JSON`页签仍可编辑整个 NPC. 未应用的表单或 JSON 改动须先应用或放弃, 才能切换实体、页签或保存地图.

聊天和服务器说明共用 `NpcFunctionID_Dialog=1`, 表现字段分别为 `presentation.lines/outputMode` 和 `presentation.pages/outputMode`. 家族管理与家族账户共用 `NpcFunctionID_Family=11`, 由 `config.serviceType` 的 `manager`/`bank` 区分, `config.actions` 固定为管理操作 `create/join/leave` 或账户操作 `personal/shared`, 多级文字仍在 `presentation.pages`. 保存新地图时, `presentation` 保留在客户端地图实体和发布快照中; 服务端场景仅导出家族类型与操作列表, 不导出表现字段.

“服务端场景”页签读取`../server/config/enemy.group.yaml`, 可以配置全地图默认遇敌规则, 并通过“框选新增”在新地图画布拖拽矩形区域. 选中区域后可修改起点坐标、宽高、独立遇敌开关和敌人组相对权重; 关闭遇敌的区域是安全区, 区域外沿用全地图规则, 区域之间不得重叠. 画布用橙色显示遇敌区域、绿色显示安全区, 白色标出当前选中区域. 裁剪地图时相交区域会截取并平移, 完全在外的区域会移除, 裁剪撤销会恢复区域. NPC的`functionOptions`可在地图实体的聊天、服务器说明、家族、售卖和挑战标签编辑, 完整实体JSON仍可在相邻页签编辑. 保存时遇敌设置写入`map.encounter.json`; 地图处于已发布状态时还会更新`scene/<map_id>.yaml`.

## 保存

当前已有地图全部作为只读原图. 只有100000-200000(含两端)的新地图可编辑. 默认打开2000号原图, 其他原图从左侧列表双击打开; 原图列表和画布只供查阅及取样. 右侧新图列表按武器编辑器的表格方式显示`ID / 名称 / 状态`三列. 双击新图列表中的地图可在右侧画布打开; 选中ID或名称单元格后按Enter可直接编辑, 状态列下拉选择已发布(绿色)、草稿和删除; 已发布但有未发布修改时显示`已发布*`. 空白新建时建议下一个空闲ID; 勾选“完整复制左侧原图”时自动填入`100000 + 原图ID`、原图名称和宽高, ID仍可手动修改. 改 ID 仅支持草稿; 已发布地图需先撤回, 且其他新图引用旧ID时须先修改传送目标. 改名后点击保存, 草稿地图只更新编辑数据, 已发布地图同步更新运行版本. 删除需确认, 会移除该新图的草稿、发布快照、服务端场景及总表记录; 地图目录含额外文件时拒绝删除. 两张画布可并排或让任意一张独占中间区域, 可开启联动对照. 界面复用武器编辑器的`StoneEditorTheme`.

草稿和已发布是地图状态. 点击“保存”会写入新图的三份工程文件、`map.encounter.json`和`map.catalog.json`; 已发布地图还会校验并更新`map/published/maps/<map_id>`和`../server/config/scene/<map_id>.yaml`. 未保存修改每30秒自动保存编辑源, 自动保存不更新发布内容. 在新图列表的状态列选择“已发布”会校验frame、实体和服务端场景的基础结构, 并生成运行配置; 传送目标的存在性、发布状态和落点范围不阻断发布. NPC 草稿保留在工程文件中, 生成运行配置时从客户端快照和服务端场景排除; 删除的 NPC 从工程文件移除. 状态列选择“草稿”或点击“撤回”会移除运行快照及服务端场景, 保留编辑源. 客户端和服务端均需重启后才读取新的发布状态.

事务先写入`user://make_map_v2_transaction`, 重新解析地图、JSON和YAML后再提交. 提交失败会恢复已经替换的文件.

`scene/<map_id>.yaml`由编辑器生成并带字段注释, 不包含格式版本字段, 包含地图ID、名称、尺寸、阻挡区间、全地图遇敌、矩形区域遇敌、NPC实体及功能选项和传送点. 旧`map.encounter.json`缺少`regions`时按空区域加载. 客户端正式运行时不读取敌人组配置; 服务端按角色权威地图格选择区域规则, 未命中时使用全地图规则.

原版允许传送入口和落点与阻挡格重叠. 编辑器生成服务端配置时只校验传送地图及坐标范围, 不为传送点改写逐格阻挡.

每张地图不保存`map.frame.id.yaml`. `SaMapDataV2`加载时统计地面、建筑和实体动画的frame引用, 再通过全局图集索引计算所需页.

## 原版绘制和碰撞

- 等距锚点为`screen_x=(map_x+map_y)*32`, `screen_y=(map_y-map_x)*24`.
- v2不使用Godot默认YSort. 建筑、NPC和人物按原客户端的中间链表与同层反序流程生成最终绘制顺序.
- `footprint`与`priority_type`用于视觉排序; `hit_flag`保留迁移证据, 三者都不推导新版通行.
- 通行只读取地图独立逐格bitset, `0=可行走`, `1=阻挡`, 不存在255或frame继承.
- 地图2000的原始自动迁移基线为11900个阻挡格, 当前编辑工作区为11912个.
- 地图2006的原始自动迁移基线为941个阻挡格, 当前编辑工作区为949个. 沙发frame_id 5117阻挡2x1, 桌子frame_id 5128阻挡3x2; 当前`(17,8)`阻挡, `(18,8)`可行走.

当前1281张有效客户端DAT地图使用`original_mmo_effective`碰撞. 另外18张服务端恢复地图继续标记`reconstructed_server_fallback`, 尚不能声称原客户端behavior和碰撞已经逐格验证.

## 客户端运行

`SaMapRuntimeV2.open("res://map")`供编辑器加载全部源地图; `open_published("res://map")`供游戏只加载已发布新图, 原图和草稿均不进入游戏地图列表. `SaMapRendererV2`使用后者, F5出生地图为102006, 默认出生坐标取发布快照的`default_position`.

新图发布时会原样保留传送目标, 包括指向原图、草稿、缺失地图或越界落点的已有配置. 这些目标在运行时不可进入, 可在后续编辑地图时逐步修正.

运行时只读取工作区中的新版文件, 不读取DAT、ADRN、REAL、mapset、迁移报告或旧服务端地图.

## 验证

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_sa_map_runtime_v2.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_make_map_v2_editor.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_make_map_server_scene_v1.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_make_map_scene_save_transaction_v1.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_make_map_npc_editor_v1.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_game_scene_map_display.tscn
```

完整查阅说明见[MAP_BROWSING_GUIDE.md](MAP_BROWSING_GUIDE.md), 迁移与验收要求见[MAP_V2_REQUIREMENTS.md](MAP_V2_REQUIREMENTS.md), 原客户端证据见[原版本说明.md](../../docs/原版本说明.md).

## 背景音乐标记

地图编辑器当前不提供BGM标记编辑控件, 但打开和保存时必须原样保留 `map.project.yaml` 的 `bgm_markers`. 编译器从原版DAT地面层、建筑层特殊值40-55生成 `[layer, x, y, code]`; 新地图写 `bgm_markers: []`.
