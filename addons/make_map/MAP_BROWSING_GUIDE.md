# make.map v2 全部场景查阅手册

当前工作区包含1299张可打开地图, 53615个frame_id和57个共享图集页. 地图画面, NPC视觉, 传送, 交互物, 逐格阻挡和原版排序元数据均位于项目内`map`目录, 查阅时不需要原客户端或旧服务端.

## 1. 打开地图编辑器

1. 使用Godot 4.6.3打开`D:/src/github.com/sa.project/sa.desktop/project.godot`.
2. 在`项目 -> 项目设置 -> 插件`启用“石器地图编辑器”.
3. 点击顶部主屏按钮“地图”.
4. 插件会自动加载`D:/src/github.com/sa.project/sa.desktop/map`并默认打开地图2000.

地图工作区固定为项目内`res://map`, 不能切换到项目外目录.

## 2. 查找场景

左侧树按以下格式列出全部地图:

```text
map_id · 中文名 · 宽x高格
```

- 输入map_id或中文名筛选.
- 双击地图节点打开.
- 也可以在顶部输入map_id并点击“打开地图”.
- 展开当前地图可以查看地面和建筑使用的frame_id及引用次数.
- 输入数字frame_id可同时搜索全局资源.

地图总表位于`D:/src/github.com/sa.project/sa.desktop/map/map.catalog.json`.

所有地图工程位于`D:/src/github.com/sa.project/sa.desktop/map/maps/<map_id>`.

使用Git Bash列出全部编号:

```bash
find /d/src/github.com/sa.project/sa.desktop/map/maps \
  -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -n
```

地图编号不是连续序列, 不要通过从1递增来判断地图是否存在.

## 3. 常用玛丽娜丝场景

| map_id | 名称 |
| ---: | --- |
| 100 | 萨伊那斯 |
| 1995 | 大厨师的厨房 |
| 2000 | 玛丽娜丝渔村 |
| 2001 | 玛丽娜丝的武器店 |
| 2002 | 玛丽娜丝的道具店 |
| 2003 | 玛丽娜丝的宠物店 |
| 2004 | 玛丽娜丝的肉店 |
| 2005 | 玛丽娜丝的医院 |
| 2006 | 玛丽娜丝的村长家 |

## 4. 画布操作

- `选择`: 只查看地图格.
- `画笔`: 修改当前地面、建筑、behavior或阻挡层.
- `擦除`: 当前层写入0.
- `取样`: 读取当前格的值; 任意工具下右键也可取样.
- 中键拖动平移, 滚轮缩放, `居中`回到选择格.
- `撤销`和`重做`支持地图格及实体修改.
- 调整Godot窗口宽度或高度时, 左侧列表、中央画布和右侧面板会同步扩展.

左下角显示当前坐标. 文档标题出现`*`表示存在未保存修改.

## 5. 显示层

右侧可以独立显示地面、建筑、behavior、阻挡、传送、NPC、网格和建筑锚点.

- 地面和建筑保存全局唯一frame_id.
- behavior完整保留原版`uint16`值, 但不是新版通行层.
- 阻挡只有`0=可行走`和`1=阻挡`.
- 建筑锚点用紫色圆点显示真实地图格锚点, 只用于调试, 不写入地图.
- `纯黑透明`只切换编辑器预览, 不修改PNG和游戏设置.

地图2006用于重点回归:

- 沙发frame_id 5117, 锚点`(20,7)`, 阻挡`(20,7)`和`(21,7)`.
- 桌子frame_id 5128, 阻挡`x=12..14,y=10..11`.
- 当前`(17,8)`阻挡, `(18,8)`可行走.
- 当前全图阻挡格共950.

## 6. NPC、传送和交互物

右侧“地图实体”切换实体类型. 单击实体会定位其坐标并显示完整JSON. 可以增加、应用JSON或删除. 实体列表与JSON编辑区之间的分隔线可以上下拖动, 按需调整两部分的可视高度.

传送入口和落点允许与阻挡格重叠. 保存及生成服务端配置时只校验地图存在和坐标范围, 不会自动清除传送格阻挡.

- 静态视觉: `{"type":"static","frame_id":5882}`.
- 动画视觉: `animation_set`保存动作、方向、`duration_ms`、`loop`和frame_id数组.
- 传送点的`destinations`保存条件和目标地图坐标.
- 无视觉实体使用`{"type":"none"}`.

三类实体共享地图内稳定正整数ID, 编辑器会拒绝重复ID和越界坐标.

右侧“服务端场景”页签用于配置整张地图共用的遇敌开关和敌人组相对权重. 从`enemy.group.yaml`选择一个或多个敌人组后, 保存地图即可同步写入当前地图的服务端场景配置; 不再创建或涂抹逐格遇敌区域.

## 7. 保存地图

从左侧打开的地图就是正式可编辑数据. 点击“保存”会直接写回:

```text
map/maps/<map_id>/map.project.yaml
map/maps/<map_id>/map.source.bin
map/maps/<map_id>/map.entity.yaml
```

不再区分“快速运行地图”和“源工程”, 也不需要“打开工程”或“另存为”. 新地图保存后会加入`map.catalog.json`. 保存事务同时生成`../server/config/scene/<map_id>.yaml`, 包含阻挡、遇敌、NPC功能选项和传送配置. 已打开地图每30秒自动保存未保存改动.

保存前建议确认工具回到“选择”, 并使用Git查看该地图目录和`map.catalog.json`的差异.

## 8. 数据证据和未恢复地图

迁移报告位于:

```text
map/reports/migration.summary.json
map/reports/npc.migration.summary.json
map/reports/npc.full.merge.summary.json
map/reports/npc.reconstructed.maps.summary.json
map/reports/npc.recovered.projects.summary.json
```

联合清单曾发现1335个地图ID, 其中1299张已经转换进入工作区, 36张缺少可靠原版输入而未生成. 18张服务端回退地图仍明确标记为原客户端behavior/碰撞未逐格验证. 这些报告用于追踪复刻完整度, 客户端运行时不读取.

## 9. Git协作

`map`目录是所有开发者共享的唯一开发数据. BIN、PNG和TPSHEET由Git LFS管理. 新开发者首次克隆后执行:

```bash
git lfs install
git lfs pull
```

如果地图显示为空或图集无法读取, 先检查对应文件是不是Git LFS指针文本, 再检查`map.workspace.yaml`、`map.catalog.json`和`frame.atlas.json`是否存在.
