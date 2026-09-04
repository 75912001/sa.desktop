# 武器配置编辑器

`make_weapon` 是只在 Godot 编辑器中启用的主屏插件. 它不进入客户端主场景或 Autoload, 也不参与正式客户端运行时配置加载.

## 数据边界

- `../../../server/docs/item.weapon.catalog.yaml`: 唯一编辑来源, 保存全部draft和published记录.
- `../../../server/config/item.weapon.yaml`: published记录的确定性服务端运行输出.
- `assets/item/武器.<类型>.png/.tpsheet`: 帧预览与发布资源校验来源.
- `config/item.weapon.yaml`: 客户端手动同步副本, 插件不自动改写.

目录格式版本是`sa-weapon-catalog-v1`. 迁移条目使用`legacy:<originalId>`稳定键, 新增条目使用与现代ID无关的`custom:<sequence>`稳定键. `weaponType`决定协议ID区间与派生atlas, `idTier`只用于整理, `modernId`允许草稿留空, `frameId`引用对应武器图集. `legacyHitRight`和`legacyNeglectGuard`保留原版未支持值, 非0时阻止发布.

## 操作流程

左侧列表在武器名称前显示对应的 sprite 缩略图, 等比限制在 32 像素以内并复用现有图集帧, 不生成新的资源文件. 现代ID列按完整文本和当前字体自动测宽. 右侧只保留结构化表单, 发布校验和只读YAML预览, 不再显示重复的 sprite 预览区域. 修改或清空帧ID时, 列表图标同步更新或清空.

1. 打开Godot顶部`武器`, 使用搜索、类型和状态筛选选择记录.
2. 在右侧结构化表单编辑字段. draft允许缺少发布必填项, 但已填写值必须通过类型、区间、枚举、重复ID和范围校验.
3. 使用`发布`或`撤回发布`主动修改目录状态. 发布按钮只改内存状态, 不保存目录也不导出运行配置.
4. 使用`保存目录`写入`item.weapon.catalog.yaml`. 删除在这一步才永久生效.
5. 目录没有未保存修改后, 使用`导出item.weapon.yaml`显式更新服务端运行配置.
6. 需要客户端副本时, 在项目中另行运行`./cp.config.from.server.sh item.weapon.yaml`.

published现代ID在当前测试阶段可修改. 编辑器在修改前只读扫描server和sa.desktop中的数字引用, 排除目录及服务端运行输出自身, 显示命中位置并要求二次确认. 插件不迁移存档、不生成ID别名, 也不自动改写引用.

## 校验和写入安全

目录结构校验覆盖格式版本、稳定键、状态、类型、ID层级、现代ID分组区间与唯一性、帧ID、字段类型、枚举、元素关系、魔法耗蓝关系和全部最小/最大范围. 保存published记录和导出时额外要求现代ID, 名称和真实帧资源完整, 未支持原版字段为0. 仅导出时额外要求8个运行分组都非空.

保存和导出都会先渲染候选、写入`user://make_weapon_transaction`、使用同一模型重新解析, 再次检查源文件与目标文件指纹后事务替换. 提交失败会从事务备份回滚. 导出时目录有未保存修改会直接失败.

## Headless与测试

以下命令必须在sa.desktop目录执行:

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_weapon_core.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://addons/make_weapon/headless/weapon_catalog_cli.gd -- --check
Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://addons/make_weapon/headless/weapon_catalog_cli.gd -- --export
```

CLI还接受`--catalog=<路径>`和`--output=<路径>`. `--check`只校验和渲染候选, `--export`执行正式事务写入. 两者与编辑器共享目录模型、资源校验和运行YAML渲染器, 不维护第二套导出规则.

核心测试覆盖 16/24/32 号字体和宽窄分栏下的完整ID显示, 全部列表 sprite 的帧映射与尺寸限制, 帧ID编辑后的图标刷新, 以及右侧不再保留 sprite 预览区域.
