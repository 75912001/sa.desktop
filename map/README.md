# 地图工作区

`map`是新版客户端和Godot地图编辑器共用的唯一地图开发数据. 所有内容进入Git版本管理, 新客户端运行时不读取原版DAT、ADRN、REAL、`mapset.txt`、旧NPC或旧服务端地图文件.

## 目录结构

```text
map/
├─ map.workspace.yaml
├─ map.catalog.json
├─ frame.atlas.json
├─ maps/<map_id>/
│  ├─ map.project.yaml
│  ├─ map.source.bin
│  └─ map.entity.yaml
├─ published/maps/<map_id>/  # 已发布新图运行快照
├─ atlas/
│  ├─ map/<frame_id分桶>/page.NNN.{png,tpsheet}
│  ├─ npc/<frame_id分桶>/page.NNN.{png,tpsheet}
│  └─ npc_patch/<frame_id分桶>/page.NNN.{png,tpsheet}
├─ reports/
│  ├─ migration.summary.json
│  ├─ npc.migration.summary.json
│  ├─ npc.full.merge.summary.json
│  ├─ npc.reconstructed.maps.summary.json
│  └─ npc.recovered.projects.summary.json
└─ .build/
```

- `map.workspace.yaml`是工作区入口.
- `map.catalog.json`按map_id升序保存地图名称和尺寸.
- `frame.atlas.json`登记全部共享图集页.
- `maps`保存1299张可编辑地图. 地面、建筑、behavior和0/1阻挡位于`map.source.bin`; NPC、传送和交互物位于`map.entity.yaml`.
- `.tpsheet`维护`frame_id -> 图集页/矩形/offset/占地/排序属性`.
- `reports`只保存迁移证据, 客户端运行时不读取.

NPC迁移递归读取原版服务端`data/npc`下346个`.create`文件. 当前工作区保存3704个坐标有效的可视NPC; 原配置另有3个坐标越界NPC未写入实体层, 8个NPC因原版客户端缺少对应图形描述而保留为`visual: none`, 1个未闭合配置块不构成有效NPC. 详细来源和异常见`reports/npc.full.merge.summary.json`.
- `.build`预留给以后生成`map.data`或其他发布二进制, 不进入Git.

每张地图不再保存`map.frame.id.yaml`. 编辑器和客户端加载时直接统计`map.source.bin`及实体动画中的frame_id, 再通过全局图集索引计算所需图集页.

## Git规则

- `map`工作区进入Git, 供所有开发者直接使用.
- `map/maps/**/*.bin`、`map/atlas/**/*.png`和`map/atlas/**/*.tpsheet`使用Git LFS.
- YAML、JSON和Markdown使用普通Git, 便于审阅.
- `.build`是可重建发布产物, 由`.gitignore`排除.
- `.gdignore`只阻止Godot为数百MiB地图资源生成导入缓存; 地图加载器通过文件系统直接读取, 不影响编辑器和F5.

新开发者克隆后需要安装Git LFS并执行`git lfs pull`, 否则得到的PNG、TPSHEET和BIN可能只是LFS指针文件.

## 编辑流程

1. 使用Godot 4.6.3打开项目并启用“石器地图编辑器”插件.
2. 点击顶部“地图”. 插件默认自动加载`res://map`.
3. 在左侧搜索并双击地图, 或输入map_id后点击“打开地图”.
4. 编辑地面、建筑、behavior、阻挡、NPC、传送或交互物.
5. 点击“保存”. 文件直接写回`map/maps/<map_id>`, 同时同步`map.catalog.json`.
6. 已打开地图有未保存改动时, 每30秒自动保存.

编辑器工作区固定为`res://map`, 不提供外部目录选择、环境变量覆盖或本机路径设置.

## 客户端运行

F5默认从`res://map/published/maps`读取已发布新图, 当前出生地图是102006“玛丽娜丝的村长家”. 原图与新图草稿仅供编辑器使用. `SaMapRuntimeV2`建立全局frame索引, `SaMapDataV2`按当前地图计算引用并只加载需要的图集页.

以后发布版本可由该工作区生成单一`map.data`, 输出到`map/.build`; 当前阶段不维护第二套发布数据.

## 验证

在项目根目录执行:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_sa_map_runtime_v2.tscn

Godot_v4.6.3-stable_win64_console.exe --headless --path . tests/test_make_map_v2_editor.tscn
```

当前应验证出1299张地图, 53615个frame, 57个图集页和0个未解析传送目标. 地图2000当前阻挡格为11912, 地图2006当前阻挡格为949.

原版传送入口和落点允许与阻挡格重叠. 传送只校验地图存在及坐标范围, 不修改或放宽地图自己的逐格阻挡数据.

### 地图背景音乐标记

`map.project.yaml` 使用 `bgm_markers` 稀疏保存 `[ground|building, x, y, 40..55]`. `map.source.bin`继续只保存frame、behavior和blocked_bits. 当前1299张地图共13976个标记: 13969个来自主原版DAT, 7个来自已恢复DAT; 无可靠恢复源的地图使用空数组.
