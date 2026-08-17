# make.map v2 石器地图编辑器

`make.map` 是 Godot 编辑器插件, 默认入口已经切换到 frame_id-only 的 v2 场景 `make.map.v2.tscn`. 它不在主场景或 Autoload 中注册, 游戏启动不会创建编辑器节点, 也不会扫描本机迁移资源.

旧 `make.map.tscn`、v1 脚本和 v1 测试暂时保留作为历史兼容与回归依据, 但不再是插件默认入口.

## 当前交付物

| 内容 | 当前路径 | 状态 |
| --- | --- | --- |
| 地面与建筑完整源帧 | `D:/石器资源/.资源/地面` | 编辑期资源 |
| NPC 完整源帧 | `D:/石器资源/.资源/npc` | 编辑期资源 |
| 全局 frame 注册表 | `D:/石器资源/.资源/frame.id.yaml` | 45,949 个唯一 frame_id, 包含类型、尺寸、offset、占地、排序元数据和相对资源路径 |
| Godot v2 完整共享图集 | `D:/src/github.com/sa.project/sa.desktop/map/atlas` | 51 个4096图集页, `.tpsheet`携带 frame 的视觉与遮挡排序元数据 |
| 1281 张原客户端地图源工程 | `D:/石器资源/.资源/map.workspace/v2` | 原客户端 DAT 可直接验证的严格源工程 |
| 1290 张完整可编辑源工程 | `D:/src/github.com/sa.project/sa.desktop/map/project` | 1281 张原客户端地图加 9 张服务端重建地图, 有效客户端地图已合并两端阻挡 |
| Godot v2 完整运行包 | `D:/src/github.com/sa.project/sa.desktop/map/runtime` | 1290 张地图、45,949 帧、51 个共享图集页和中文地图总表 |
| 编辑器与运行时代码 | `D:/src/github.com/sa.project/sa.desktop/addons/make_map`、`scripts/map` | 游戏启动不自动加载编辑器 |

完整运行包共 3,975 个文件、342,914,233 字节, 包含 6,466,499 次 frame 引用和 0 个未解析传送目标. `runtime.summary.json` 的状态仍是 `incomplete`, 原因如下:

- 2915、8128、20002、20003、20004、20006、20007、20008、20009 共 9 张地图由服务端 LS2MAP 重建, behavior 和客户端原版碰撞无法逐格验证.
- 联合清单共发现 1,335 个地图 ID, 当前仍有 45 个没有可发布的地图源.
- NPC 视觉资源已经迁移, 但全部原版交互控制器、移动插值和联网 MMORPG 权威状态仍需继续实现.

这些限制不影响当前 1290 张地图包脱离旧文件加载. 它们影响的是“全部地图已经完整原版验证”的最终验收, 因此不能忽略.

## 打开方式

1. 使用 Godot 4.6.3 打开 `D:/src/github.com/sa.project/sa.desktop/project.godot`.
2. 在 `项目 -> 项目设置 -> 插件` 中启用“石器地图编辑器”.
3. 点击编辑器顶部主屏按钮“地图”.
4. 点击“选择运行包”, 选择 `D:/src/github.com/sa.project/sa.desktop/map/runtime`.
5. 编辑器会加载地图总表和全局 frame 目录, 左侧列出全部地图, 并在存在时自动打开玛丽娜丝村 2000 号地图.

也可以在启动 Godot 前设置 `SA_MAP_RUNTIME_ROOT`, 省略手动选择. 手动选择的路径保存在 `user://make_map_v2.settings.json`, 不会写入项目配置或游戏构建.

## 编辑操作

左侧资源树按`地图 -> 地面/建筑 -> frame_id`组织:

- 地图节点显示`map_id · 中文名 · 宽x高格`, 单击会同步顶部地图 ID, 双击才加载地图.
- 只有当前打开地图展开`地面`和`建筑`子节点, 避免一次创建全部地图的 frame 子树.
- 地面和建筑节点列出该层实际使用的唯一 frame_id 及引用次数. 单击 frame 会预览资源、切换到对应编辑层并设置画笔值, 同时在画布上标记当前可见的全部引用格. 地面使用青色半透明菱形和描边, 建筑使用橙色; 点击地图/分组或按 `Esc` 清除. 标记只属于编辑器显示, 不写入地图或导出文件.
- 搜索框支持 map_id、中文名和数字 frame_id. 数字搜索同时显示全局 frame 结果, 因而仍可选择当前地图尚未使用的新资源.

- `选择`: 选择地图格, 不修改数据.
- `画笔`: 把当前数值写入地面 frame_id、建筑 frame_id、behavior 或阻挡层.
- `擦除`: 地面、建筑、behavior 和阻挡层均写入 0.
- `取样`: 读取当前格的当前层值. 任意工具下右键也可以取样.
- 中键拖动平移画布, 滚轮以光标为中心缩放.
- `撤销`和`重做`覆盖地图格与实体修改.
- 地面和建筑只接受全局注册表中存在的 frame_id, 不再使用原版逻辑图号.
- behavior 保留完整 `uint16` 数值.
- 阻挡层只有 `0=可行走`和`1=阻挡`, 以 LSB-first 位图保存, 不存在 255 或运行时继承.
- `纯黑透明`只改变编辑器内存预览, 不覆盖源 PNG, 也不修改游戏透明背景设置.

右侧显示层可以独立开关地面、建筑、behavior、阻挡、传送、NPC、交互物、网格和建筑锚点. `建筑锚点`默认关闭, 开启后用带深紫色描边的紫色圆点标记当前可见建筑的真实地图格锚点; 即使关闭建筑画面也可单独保留锚点, 该标记不写入地图或导出数据.

实体面板支持 NPC、传送点和交互物的增加、修改和删除. 三类实体共享地图内稳定正整数 ID 空间, 编辑器会拒绝重复 ID 或越界坐标. 当前使用完整 JSON 对象编辑类型特有字段:

- 静态视觉: `{"type":"static","frame_id":5882}`.
- 动画视觉: `animation_set` 中直接保存 action、方向、`duration_ms`、`loop` 和 frame_id 数组.
- 传送: 每个源格一个实体, `destinations` 保存全部时间条件和精确目标地图坐标.
- 无视觉实体: `{"type":"none"}`.

## 源工程格式

保存后的单地图工程结构:

```text
<project-dir>/
  map.project.yaml
  map.source.bin
  map.entity.yaml
```

- `map.project.yaml` 保存格式、map_id、名称、宽高、默认坐标和相对文件名.
- `map.source.bin` 使用 `SAM2`、版本 2、28 字节小端头, 后接 ground uint32、building uint32、behavior uint16 和 blocked bitset.
- `map.entity.yaml` 保存 NPC、传送和交互物, 不保存任意脚本路径.
- 已有工程每 30 秒自动保存一次. 未指定工程目录的新地图必须先“另存为”.

## 单地图运行输出

点击“生成单图”会写入所选目录:

```text
<map-output>/
  map.bin
  map.entity.yaml
  map.frame.id.yaml
```

`map.frame.id.yaml` 统计地面、建筑及实体动画数组中每次实际出现的 frame_id, 保留重复帧计数, 并列出打包时计算出的全部 `required_atlas_pages`. 它不复制图片尺寸、offset、资源路径或图集矩形.

“生成单图”不会复制全局图集. 发布完整客户端资源包时必须使用批量打包器, 让所有地图共享同一套图集页.

## 全量图集与运行包

构建器只接受不存在的新输出目录, 不覆盖已有校验包. 当前包的结构是:

```text
<runtime-root>/
  runtime.summary.json
  map.catalog.json
  frame.atlas.json
  atlas/<type>/<frame-id-bucket>/page.NNN.png
  atlas/<type>/<frame-id-bucket>/page.NNN.tpsheet
  maps/<map-id>/map.bin
  maps/<map-id>/map.entity.yaml
  maps/<map-id>/map.frame.id.yaml
```

`map.catalog.json` 是运行包内的地图总表, 按 map_id 升序保存每张地图的`map_id`、`display_name`、`width`和`height`. 中文名来自对应源工程的 `map.project.yaml`, 打包时一次性计算完成. 客户端和编辑器查询名称时只读取该总表, 不依赖迁移报告或旧版文件.

当前1290条记录中, 1164条名称有唯一服务端来源, 2条有多个同名来源候选, 124条没有可确认的原版名称证据并明确保留为`地图 <id>`生成标签. `map.catalog.json` 只承担运行时显示查询; 名称证据状态继续保存在迁移报告中, 不能把生成标签视为已确认原版名称.

图集固定使用 4096 最大边长、10,000 frame_id 分桶、2 像素 padding 和 1 像素页边界. 禁止 trimming、rotation 和 scaling. `.tpsheet` 是 frame_id 到图集页、矩形和 offset 的唯一运行时映射.

重新生成时应先输出到新的 staging 目录, 验证通过后再发布. 核心命令:

```bash
python tools/map/batch_compile_sa_maps_v2.py \
  --inventory <map-inventory.json> \
  --adrn D:/csa_8.0/data/adrn_136.bin \
  --mapset D:/csa_8.0/gmsv/data/map/mapset.txt \
  --frame-registry D:/石器资源/.资源/frame.id.yaml \
  --output <new-source-root>

python tools/map/build_sa_frame_atlases_v2.py build \
  --resource-root D:/石器资源/.资源 \
  --frame-registry D:/石器资源/.资源/frame.id.yaml \
  --output <new-atlas-root> \
  --atlas-size 4096 --bucket-size 10000 --padding 2 --border 1

python tools/map/build_sa_map_runtime_v2.py build \
  --source-root map/project \
  --atlas-root <new-atlas-root> \
  --output <new-runtime-root>

python tools/map/build_sa_frame_atlases_v2.py validate \
  --resource-root D:/石器资源/.资源 \
  --frame-registry D:/石器资源/.资源/frame.id.yaml \
  --atlas-root <new-atlas-root> --verify-pixels

python tools/map/build_sa_map_runtime_v2.py validate \
  --runtime-root <new-runtime-root>
```

`--mapset`是离线迁移的必填输入, 用于把原服务端校验与客户端本地碰撞合并成`original_mmo_effective`. 生成后的源工程、图集、编辑器和客户端运行时不再读取它.

只重建项目内出生地图时, 使用同一打包器指定`--map-id`. 它只复制该地图实际引用的图集页; 因为目标地图1998/2000没有一起交付, 单地图包必须显式允许并记录缺失传送目标:

```bash
python tools/map/build_sa_map_runtime_v2.py build \
  --source-root map/project \
  --atlas-root map/atlas \
  --output D:/csa_8.0/.godot-map-runtime-2006-anchor-sort-staging \
  --allow-unresolved-targets --map-id 2006
```

输出目录必须事先不存在. 生成并验证后, 才把其中18个运行文件发布到`assets/map.v2`; 项目内已有的Godot `.import`缓存不属于运行包生成结果.

`build` 会自动生成并验证 `map.catalog.json`. 仅为早期 v2 运行包补充总表时, 可以执行以下命令; 如果目标总表已经存在, 命令会直接失败而不会覆盖:

```bash
python tools/map/build_sa_map_runtime_v2.py catalog \
  --source-root map/project \
  --runtime-root <existing-runtime-root>
```

迁移阶段如何发现、恢复、转换和分组全部地图, 见 [MAP_V2_REQUIREMENTS.md](MAP_V2_REQUIREMENTS.md). 原版客户端证据见 [原版本说明.md](../../docs/原版本说明.md).

## 原版绘制和碰撞

- 等距锚点使用 `screen_x=(map_x+map_y)*32`, `screen_y=(map_y-map_x)*24`, frame offset 以地图格锚点定位.
- 原版先由`FUN_00444720`按屏幕Y从大到小建立`type=0`动态实体链表, 再由`FUN_004445e0`按地图扫描顺序插入建筑. 建筑只与`type=0`动态实体运行`FUN_00444810`, 遇到`type=1/2`建筑直接跳过; 建筑之间不比较、不重排. `FUN_00444980`只负责把中间链表提交到全局第10层队列, `FUN_0047d8c0`随后按层升序、同层提交序号降序排序, 最后由`FUN_0047dc60`绘制, 因而最终像素顺序是中间链表的反序.
- `FUN_00444810`直接使用动态实体连续逻辑坐标、建筑逻辑锚点及双方屏幕锚点, 不镜像地图X坐标. `priority_type=1`使用逻辑坐标分支; 有效frame的`priority_type=3`分支不依赖`hit_flag`; 普通建筑按屏幕左右方向分别使用`footprint.x`或`footprint.y`计算背面排序线, 原版为0的占地不得强制改为1.
- v2 不使用Godot默认YSort. 当前静态绘制命令是最终静态顺序, 运行时先将其反转以重建原地图扫描顺序, 再构造中间链表并执行同层反序, 得到可见建筑、NPC和本地人物的最终像素顺序. 人物连续坐标或动画帧变化时只重建可见队列. 地图2006中人物`(22,11)`和周围25个可见建筑的完整顺序已有固定回归.
- `frame.id.yaml`和`.tpsheet`中的`footprint`与`priority_type`服务视觉排序, `hit_flag`只保留迁移来源信息; 它们都不推导可行走状态.
- 原客户端本地碰撞由 `FUN_00441b90` 对地面特殊值、物件特殊值、物件锚点区间和 behavior 低位组合计算. 直接检查2000号地图原始逐格值时有2,402个阻挡格; 应用原版多格建筑占地后有2,892个阻挡格.
- 原服务端还会使用 `mapset.txt` 再次校验已发送的移动. 直接检查原始逐格值时地图2000有13,099个可行走格; 应用同一占地后有12,611个可行走格. 两端任一方阻挡都不能完成原版MMORPG移动, 因此正式迁移使用两端可行走值的逐格交集, 最终有11,900个阻挡格, 记录为`original_mmo_effective`.
- 地图2006已经使用有效碰撞重建为941个阻挡格. 村长后方单人沙发锚点位于`(20,7)`, building frame_id为5117, 2x1阻挡占格是`(20,7)`和`(21,7)`; 下方桌子frame_id 5128的3x2阻挡范围是`x=12..14,y=10..11`. 原客户端专有阻挡也必须保留.
- 地图2006的原始DAT、服务端同地图和原客户端直接坐标查询均确认`(17,8)`可行走、`(18,8)`阻挡. 原客户端按`y*width+x`直接查询, 不允许用坐标右移补丁改变结果.
- 当前完整包的1281张有效客户端DAT地图已经全部重建为`original_mmo_effective`; 另外9张服务端恢复地图继续标记为`reconstructed_server_fallback`.

## Godot 运行时

`SaMapRuntimeV2`、`SaMapDataV2` 和 `SaMapRendererV2` 可以直接加载完整包. 默认项目路径是 `res://assets/map.v2`; 调试和编辑器也可以传入上面的绝对运行包路径. 运行时只读取新包中的 `runtime.summary.json`、`map.catalog.json`、`frame.atlas.json`、地图文件和图集, 不读取 DAT、ADRN、REAL、mapset、迁移报告、旧 NPC 或旧服务端文件. `get_map_metadata(map_id)` 和 `get_map_display_name(map_id)` 提供统一查询入口.

当前游戏主场景默认从项目内 `res://assets/map.v2` 加载地图2006, 本地角色出生在`(20,16)`. 地图模式使用frame_id 8828显示鼠标选格框, 左键按原版8方向路径和碰撞移动, 长按1秒后每250ms按当前鼠标格更新目标; `透明背景`仍作为显示选项保留. 编辑器继续是独立工具, 游戏启动不会加载它.

## 验证命令

在 `D:/src/github.com/sa.project/sa.desktop` 下执行:

```bash
SA_MAP_RUNTIME_ROOT=D:/src/github.com/sa.project/sa.desktop/map/runtime \
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_sa_map_runtime_v2.tscn

SA_MAP_RUNTIME_ROOT=D:/src/github.com/sa.project/sa.desktop/map/runtime \
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_map_v2_editor.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_sa_map_data.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_sa_map_movement_v2.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_game_scene_map_display.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_map_display_setting.tscn
Godot_v4.6.3-stable_win64_console.exe --path . res://tests/test_sa_map_cursor_v2.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --editor --path . --quit
```

Python 全量迁移与格式测试使用:

```bash
python -m unittest discover -s tools/map -p 'test_*v2.py'
```
