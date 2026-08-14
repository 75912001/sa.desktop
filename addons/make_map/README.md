# make.map 石器地图编辑器

`make.map` 是 Godot 编辑器插件, 不是游戏运行场景. 它只在 Godot 编辑器启用, 不在项目主场景或 Autoload 中注册, 游戏启动时不会创建地图编辑器节点, 也不会读取本机原版资源目录.

## 打开方式

1. 使用 Godot 4.6.3 打开 `sa.desktop/project.godot`.
2. 点击编辑器顶部主屏按钮`地图`.
3. 首次打开会自动载入项目内的玛丽娜丝村 2000 号验证地图.
4. 点击`资源配置`, 检查原版资源、旧服务端配置和地图工作区路径.

默认资源配置保存在 Godot 的 `user://make_map_resource_profile.json`, 不会把本机绝对路径写入项目配置或游戏构建.

## 资源来源

| 配置 | 默认来源 | 用途 |
|---|---|---|
| 地面/建筑素材 | `D:/石器资源/.资源/地面` | 按 ADRN 帧号加载 BMP/PNG, 预览地面和建筑物件 |
| NPC 素材 | `D:/石器资源/.资源/npc` | 优先按 `graphicname` 查找独立 NPC 帧 |
| ADRN | `D:/csa_8.0/data/adrn_136.bin` | 原版地图图号到帧号、尺寸、绘制 offset 的最终映射 |
| offset.yaml | `D:/src/github.com/sa.project/server/docs/offset.yaml` | 独立 NPC 帧的绘制 offset, 并供 Godot 地图包编译校验 |
| mapset.txt | `D:/csa_8.0/gmsv/data/map/mapset.txt` | 按原服务端规则推导地面和物件的默认可行走状态 |
| mapwarp.txt | `D:/csa_8.0/gmsv/data/map/mapwarp.txt` | 导入当前地图的出站传送关系 |
| 旧服务端地图根目录 | `D:/csa_8.0/gmsv/data/map` | 读取 LS2MAP 原始名称字节, 导出时保持原编码 |
| 旧服务端 NPC 根目录 | `D:/csa_8.0/gmsv/data/npc` | 导入 `genout/<mapid>npc_m.create` |
| 角色图集目录 | `res://assets/character` | 独立 NPC 目录缺帧时, 按 `graphicname` 回退到 `.tpsheet` |
| 地图工作区 | `D:/石器资源/.资源/map.workspace` | 保存项目、自动保存和导出结果 |

原服 NPCCREATE 文本使用 GBK/GB18030 的情况由 `tools/map/import_legacy_map_entities.py` 转为 UTF-8 JSON, 避免 Godot 直接按 UTF-8 读取造成中文名称损坏. 导出旧服 NPCCREATE 时再由 `tools/map/convert_legacy_text_encoding.py` 严格转回 GB18030. 这些离线操作和 Godot 地图包编译需要本机可执行 `python`, 地图包编译还需要现有 Pillow 依赖.

## 编辑操作

- `选择`: 只选择地图格, 不修改数据.
- `画笔`: 把`值/图号`写入当前编辑层. 按住左键可连续绘制.
- `擦除`: 地面、建筑和行为层写入 0; 通行覆盖层写入 255, 即恢复继承.
- `取样`: 从地图格读取当前层的值. 右键在任意工具下也可取样.
- 中键拖动平移画布, 滚轮以光标位置为中心缩放.
- 所有显示层都是独立开关.`纯黑透明`只改变 make.map 预览, 不覆盖游戏已有的背景透明设置.
- 地面和建筑物件编辑的是原版`图号`, 不是素材文件名中的帧号. ADRN 负责图号到帧号的映射.
- 素材列表默认显示当前地图已经使用的图号. 在搜索框输入一个 ADRN 中存在的精确图号, 可以把地图尚未使用的原版图号加入列表并绘制.

通行覆盖层使用以下值:

- `0`: 强制阻挡.
- `1`: 强制可行走.
- `255`: 继承原服务端 `mapset.txt` 的地面/物件组合规则.

实体面板支持传送点、NPC 和交互物的增加、修改、删除. 公共字段为名称和坐标, 类型特有字段保存在`附加属性(JSON 对象)`中.

传送点示例:

```json
{
  "command": "NONE",
  "condition": "NULL",
  "target_map_id": 100,
  "target_x": 79,
  "target_y": 614,
  "extra": "NULL"
}
```

NPC 示例:

```json
{
  "graphic_name": 16036,
  "direction": 4,
  "enemy": "npcgen_man|file:genout/example"
}
```

交互物没有原版统一格式, 因此由新服务端使用明确的类型和处理器契约:

```json
{
  "kind": "script",
  "handler": "village_board",
  "arguments": {}
}
```

## 项目目录

保存后的可编辑项目结构如下:

```text
<workspace>/projects/<mapid>/
  project.json
  map.dat
  walkability_overrides.bin
  entities.json
```

- `map.dat`始终保持原客户端格式: 小端 `uint32 width + uint32 height`, 后接地面、物件、行为三个连续的小端 `uint16` 数组.
- `walkability_overrides.bin`每格一个字节, 只保存编辑器的三态通行覆盖.
- `entities.json`保存传送、NPC 和交互物, 因为这些实体不属于原客户端 DAT.
- 编辑器每 30 秒把脏文档写入 `<workspace>/autosave/<mapid>`, 不改变当前项目路径或清除脏标记.

## 导出结果

每次导出创建带时间戳的新目录, 不覆盖以前的导出:

```text
<selected>/<mapid>.<timestamp>/
  client/map/<mapid>.dat
  godot/assets/map/<mapid>/
    map.dat
    walkable.bin
    manifest.json
    map.atlas.*.png
    map.atlas.*.tpsheet
  legacy-server/map/<mapid>
  legacy-server/mapwarp.fragment.txt
  legacy-server/<mapid>npc_m.create
  server/maps/<mapid>/
    map.dat
    walkable.bin
    entities.json
    manifest.json
  export-report.json
```

- `client/map/<mapid>.dat`可供原版客户端格式的地图加载器使用. 当前第一版只允许 ADRN 已注册的原版图号, 因此不会生成原客户端无法识别的自定义图号.
- `godot/assets/map/<mapid>`与当前 `SaMapData.load_package()` 契约一致. 复制到项目 `assets/map/<mapid>`并导入资源后, 可由 `SaMapRenderer.initialize(package_dir)`加载.
- `legacy-server/map/<mapid>`严格写为 `LS2MAP + 大端 uint16 ID + 32 字节名称 + 大端宽高 + 地面/物件层`. 从原服地图导入时会保留 32 字节原始名称, 避免中文编码变化.
- `legacy-server/<mapid>npc_m.create`使用 GB18030 写出, 并把实体面板修改后的名称、坐标、图号、方向和 enemy 模板覆盖回原始 properties.
- `server/maps/<mapid>`是新服务端明确版本化的地图 bundle, 包含完整 DAT、最终通行数据和实体清单.
- `export-report.json`记录输出位置和不能无损表达的警告.

## 原版限制和当前边界

1. 原版客户端 DAT 只有地面、物件、行为三层, 不包含 NPC、交互物或传送目标配置. 这些数据必须作为实体清单独立维护.
2. 旧服务端 LS2MAP 只有地面和物件两层, 不保存逐格通行覆盖. 旧服务端仍按全局 `mapset.txt` 推导碰撞; 独立的 0/1/255 通行编辑只会无损进入新服务端 `walkable.bin` 和 Godot 地图包.
3. 单张地图只能完整编辑出站传送. 入站关系属于其他地图的出站记录, 全局关系图需要扫描所有地图项目后生成.
4. NPCCREATE 可以保留和修改原有属性, 但原服不同 `enemy` 模板的业务参数没有统一模式. 编辑器保留原始 `properties`, 不猜测模板语义.
5. 新服务端 bundle 已生成稳定数据契约, 但当前 Go 服务尚未实现该 bundle 的运行时加载器. 在服务端接入前, “导出成功”只表示数据完整并通过格式测试, 不表示线上服务已经消费它.
6. 自定义 PNG/BMP 要进入原版客户端, 仍需为原客户端资源表注册新图号和帧号. 仅把图片放进素材目录不能让原客户端识别. 后续版本应单独实现资源注册/分配流程, 不应在地图保存时隐式修改 ADRN/REAL.

## 验证命令

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_map_document.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_map_exporter.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_map_editor.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --editor --path . --quit
```
