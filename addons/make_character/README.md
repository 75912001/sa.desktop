# 角色配置编辑器

`make_character` 是 sa.desktop 的独立 Godot 主屏幕编辑器插件, 用于编辑、查阅和人工测试已有角色、角色本体动画及角色骑宠动画. 插件不参与正式客户端运行时, 也不提供新增、删除或重排角色、sprite 和骑宠行的能力.

## 打开方式

插件已在 `project.godot` 中默认启用, 注册顺序位于 `make_pet` 之后. 打开 Godot 编辑器后, 点击顶部主屏幕中的 `角色`.

插件直接读取和保存以下唯一 RAW 编辑源:

- `../../config.raw/character.yaml`
- `../../config.raw/character.sprite.yaml`

`保存RAW`不修改运行配置. `同步C/S`在 RAW 已保存且完整校验通过后, 事务更新 `sa.desktop/config` 和 `server/config` 中的4个运行文件; 任一目标失败都会回滚.

## 编辑范围

角色页按原文件顺序列出全部角色. 可搜索、按测试状态筛选, 或切换上一项、下一项和下一未测试项. 选中角色后可编辑 `isRole`、`description`、`color`、5种武器的sprite引用, 以及每条既有骑宠记录的 `petId` 和 `spriteId`. `mounts` 字段必须显式存在, 允许包含0-N条记录; 配置某个 `petId` 表示该角色具备对应骑乘能力, `mounts: []` 表示没有骑乘能力.

全部精灵页独立列出 `character.sprite.yaml` 中的所有条目. 未被引用的精灵仍可编辑, 但没有资源上下文时不能播放预览.

以下结构保持固定:

- 角色 ID、名称和sprite ID只读.
- 不新增、删除或重排角色和sprite条目.
- 不新增、删除或重排角色已有的骑宠行; 行数由RAW配置决定, 不要求固定数量.
- 骑宠 `petId` 只能从当前角色实际存在且唯一匹配的骑宠资源中选择.
- 角色本体和骑宠 `spriteId` 下拉列表只提供在目标图集中包含全部生效帧的兼容sprite.
- 当前已存在但不兼容的引用会继续显示并标记, 保存时严格阻止, 不会静默改写.
- 所有顶层和方向动作的 `*Raw` 字段只读, 并显示与生效值是否一致.

编辑器提供原始 YAML 和当前内存 YAML 的只读预览. 未编辑的注释、空行、字段顺序、条目顺序、标量引号风格和换行风格保持不变.

## 测试状态

`character.yaml` 的 `character[]` 和 `character.sprite.yaml` 的 `sprite[]` 均支持可选字段:

```yaml
testStatus: 1
```

- 字段缺省或0: 未测试, 黄色, 状态0不落盘.
- 1: 通过, 绿色.
- 2: 未通过, 红色.

角色状态只表示角色主体字段已验证. sprite状态表示整套sprite已经在全部角色本体、武器和骑宠引用上下文中人工验证. 共享sprite标记为通过前会显示确认提示. 修改对应条目的其他字段会自动将该条目恢复为未测试.

角色列表的整体状态聚合角色自身和全部唯一sprite引用: 任一失败则整体失败, 只有全部通过才整体通过, 其余为未测试.

## 动画和声音测试

动画测试页先选择引用上下文, 再选择8个方向和13个动作. 角色本体上下文包含5种武器, 骑宠上下文使用已经合成角色和骑宠画面的对应骑宠图集. 同一sprite的所有引用上下文只列一次.

预览支持播放、暂停、逐帧、循环、脚底锚点和边界辅助线. 时间线保留重复帧, 可插入、删除、复制、移动或粘贴完整帧列表. 修改帧列表不会自动平移攻击或Throw事件位置; 越界事件会在保存校验中直接报错.

Attack时间线标记动作声音和表现命中事件, Throw时间线标记投射物释放和动作声音事件. 自动声音默认关闭, 也可逐个试听角色动作音和命中音.

## 保存与恢复

角色和sprite的改动通过一个全局 `保存RAW` 动作提交:

1. 严格校验完整双表、字段结构、引用、资源、全部生效帧、FPS、声音和事件边界.
2. 无损渲染到临时文件并重新解析, 核对结构语义.
3. 再次检查两个 RAW 文件指纹, 阻止覆盖编辑器打开后发生的外部修改.
4. 事务替换实际发生变化的 RAW 文件; 后续文件失败时回滚已经提交的文件.

`同步C/S`要求 RAW 没有未保存修改, 并重新执行完整校验. 同步前记录4个运行目标指纹, 防止覆盖编辑器打开后产生的外部修改; 客户端和服务端各两份文件以单次事务提交.

保存成功或重新加载后撤销历史会清空. 编辑期间使用 `Ctrl+Z` 撤销, 使用 `Ctrl+Y` 或 `Ctrl+Shift+Z` 重做.

## 测试

在 sa.desktop 项目目录运行:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_character_core.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_character_save_transaction.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . --editor --quit-after 15
```

`test_make_character_core` 覆盖共享主题、RAW默认路径、无损 YAML、固定结构、三态测试状态、撤销/重做、引用索引、兼容sprite筛选和完整资源校验. `test_make_character_save_transaction` 覆盖RAW双文件保存、C/S四文件同步、外部冲突阻止和提交失败回滚.
