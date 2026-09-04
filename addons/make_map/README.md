# make.map v2 石器地图编辑器

`make.map`是独立Godot编辑器插件, 默认入口为`make.map.v2.tscn`. 插件不注册到主场景或Autoload, F5不会创建编辑器节点.

地图编辑器和客户端共用项目内`res://map`工作区. 工作区包含1299张地图, 53615个唯一frame_id和57个4096共享图集页, 不再维护单独的`map/runtime`或`assets/map.v2`副本.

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
  atlas/{map,npc,npc_patch}/.../{page.NNN.png,page.NNN.tpsheet}
  reports/
  .build/
```

- `map.source.bin`使用`SAM2`版本2小端格式, 保存ground uint32、building uint32、behavior uint16和blocked bitset.
- `map.entity.yaml`保存NPC、传送和交互物.
- `map.catalog.json`按map_id升序保存名称和尺寸.
- `.tpsheet`维护frame_id、图集矩形、offset、建筑占地、`hit_flag`和`priority_type`.
- `reports`保存迁移证据, 编辑器和客户端运行时不读取.
- `.build`预留给以后生成`map.data`, 当前不维护发布副本.

工作区通过`map/.gdignore`避免Godot自动导入全部资源; 编辑器和客户端使用文件系统直接加载.

## 编辑操作

左侧按`地图 -> 地面/建筑 -> frame_id`组织. 地图节点显示`map_id · 中文名 · 宽x高格`, 双击打开. frame节点显示引用次数并可高亮当前可见引用格. 搜索框支持map_id、名称和全局frame_id.

编辑器三栏会同时占满Godot主屏的可用宽度和高度. 调整Godot窗口尺寸时, 左侧地图列表、中央地图画布和右侧实体面板都会横纵扩展; 栏间分隔线继续用于调整三栏宽度. 地图实体列表与JSON编辑区之间的分隔线可以上下拖动, 按需调整两部分的可视高度.

- `选择`: 只选择地图格.
- `画笔`: 写入地面frame_id、建筑frame_id、behavior或0/1阻挡.
- `擦除`: 当前层写入0.
- `取样`: 读取当前格; 右键也可取样.
- 中键平移, 滚轮缩放.
- `撤销`、`重做`覆盖地图格和实体修改.
- `纯黑透明`只影响编辑器内存预览.

右侧可以独立显示地面、建筑、behavior、阻挡、传送、NPC、网格和建筑锚点. 建筑锚点用紫色圆点标记, 不写入地图数据.

实体面板支持增加、修改和删除NPC、传送与交互物. 三类实体共享地图内稳定正整数ID. 静态视觉直接保存一个frame_id; 动画视觉保存frame_id数组、持续时间和循环属性.

“服务端场景”页签读取`../server/config/enemy.group.yaml`, 可以配置整张地图共用的遇敌开关和敌人组相对权重. 一个地图可以引用多个敌人组; NPC的`functionOptions`在地图实体JSON中编辑, 保存当前地图时同步导出到`scene/<map_id>.yaml`.

## 保存

从工作区打开的地图直接关联`map/maps/<map_id>`. 点击“保存”以同一事务写回三份地图文件、`map.catalog.json`和`../server/config/scene/<map_id>.yaml`; 未保存修改每30秒自动保存. 新地图固定创建到同一工作区, 不再要求“另存为”.

事务先写入`user://make_map_v2_transaction`, 重新解析地图、JSON和YAML后再提交. 提交失败会恢复已经替换的文件.

`scene/<map_id>.yaml`由编辑器生成并带字段注释, 不包含格式版本字段, 包含地图ID、名称、尺寸、阻挡区间、全地图遇敌、NPC实体及功能选项和传送点. 客户端正式运行时不读取敌人组配置; 后续由服务端根据角色当前地图决定遇敌.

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

`SaMapRuntimeV2.open("res://map")`加载工作区总表和全局frame索引. `SaMapRendererV2`默认使用同一路径, F5出生地图为2006, 本地出生坐标为`(20,16)`.

运行时只读取工作区中的新版文件, 不读取DAT、ADRN、REAL、mapset、迁移报告或旧服务端地图.

## 验证

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_sa_map_runtime_v2.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_make_map_v2_editor.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_make_map_server_scene_v1.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_make_map_scene_save_transaction_v1.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_game_scene_map_display.tscn
```

完整查阅说明见[MAP_BROWSING_GUIDE.md](MAP_BROWSING_GUIDE.md), 迁移与验收要求见[MAP_V2_REQUIREMENTS.md](MAP_V2_REQUIREMENTS.md), 原客户端证据见[原版本说明.md](../../docs/原版本说明.md).

## 背景音乐标记

地图编辑器当前不提供BGM标记编辑控件, 但打开和保存时必须原样保留 `map.project.yaml` 的 `bgm_markers`. 编译器从原版DAT地面层、建筑层特殊值40-55生成 `[layer, x, y, code]`; 新地图写 `bgm_markers: []`.
