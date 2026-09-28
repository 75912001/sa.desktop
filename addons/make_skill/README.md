# 技能编辑器

`make_skill` 是 Godot 4.6 主屏幕插件, 用于查看、修改、新增技能, 并把原版可用技能导入当前开发配置. 启用插件后点击编辑器顶部的 `技能` 打开.

主屏直接复用套装编辑器的 `make_set_theme.gd` 和共享石器主题, 统一使用暖沙色背景、纸面面板和深棕文字. 技能状态使用绿色已发布、蓝色已测试、橙色待测试和灰色草稿, 删除操作使用红色. 根背景、工具栏、筛选区、左右内容面板、列表、状态栏及弹窗随套装主题同步更新.

标题后提供技能目录整体的“发布/草稿”状态和备注编辑框, 分别保存到RAW顶层`status`和`note`, 不改变单条技能的实现状态或C/S导出范围. 顶部保存和导出按钮采用统一状态语义: 目录、运行参数或当前YAML块有修改时显示琥珀色`保存RAW *`, 保存后显示绿色`RAW已保存`; 正式渲染结果与任一C/S技能配置不一致时显示琥珀色`导出C/S *`, 两端一致时显示绿色`C/S已同步`. RAW未保存时导出按钮显示灰色`请先保存RAW`并禁用.

## 数据边界

- `config.raw/技能.yaml`: 唯一编辑源. 同时保存全量调研目录和 `runtimeSkills` 开发参数, 编辑器新增技能使用可选的自定义来源.
- `../server/config/技能.yaml`: server 运行配置, 只由"导出C/S"写入已发布技能.
- `../server/docs/pet.skill.runtime.yaml`: 218条宠物技能历史现代配置参考, 不是当前运行权威文件. 编辑器只通过目录查看其9000000段ID和参数, 不直接写回该文件.
- `config/技能.yaml`: client 运行配置, 与 server 版本由“导出C/S”同时事务更新.

目录中的 `firstVersion`、`versionConfidence` 和 `versionEvidence` 分别表达首发版本、证据可信度和证据来源. `confirmed` 表示原版版本区块可直接证明, `inferred` 表示根据无条件注册或系统引入版本归组, `unknown` 表示当前证据不足. 不得为了填满版本列表把最终8.5快照当成首发证据.

目录生成器写入的原版来源字段是可再生基线. 编辑器的人工作业写入每条来源记录的 `curation` 覆盖层, 重新扫描原版资料时按稳定 `key` 保留该覆盖层; 编辑器新增的完整 `custom:<现代ID>` 技能也会被生成器保留. 当前可人工校正功能分类、首发版本、版本可信度、版本证据、现代ID、角色/宠物可用主体和技能状态. 所有技能统一提供`已发布/已测试/待测试/草稿/删除`: 前4项分别保存为`published/tested/pending_test/draft`, `删除`是操作而不是持久状态. 旧值`implemented/configured/unimplemented`分别兼容显示为`已发布/待测试/草稿`. 已发布技能必须至少勾选一个可用主体.

## 使用方式

左侧按"技能实体"显示, 不是按原版来源记录显示. 已分配现代ID的全部来源记录按该ID合并为唯一一行; 尚未导入开发的原版技能显示为"待分配 · 原版ID". "原价"列只读显示 `config.raw/技能.yaml` 中由原版资料生成的学习基础价, 宠物技能和职业技能以石币计价; 无可证明价格时显示`-`, 同一实体存在多个原价时全部显示. "耗蓝"列显示运行配置顶层`mpCost`并允许直接修改非负整数; 没有运行配置或不具备`mpCost`字段的技能显示`-`且保持只读. 角色和宠物列可直接勾选, 勾选项决定技能的 `usableBy`; 状态列设置为"已发布"前必须至少勾选一项. 默认只显示至少有一条 `effective: true` 来源的技能.

筛选区提供独立的技能主体下拉框, 可选择"全部/宠物技能/角色技能"; 同时可供角色和宠物使用的技能会出现在两种主体筛选结果中. 实现状态可按"全部/已发布/已测试/待测试/草稿"过滤聚合后的技能状态, 两个下拉框均可与文本搜索、分组方式及"显示未生效/未注册技能"组合使用. 删除是动作, 不进入筛选项.

- 功能: 按机制族分组, 适合连续实现同类处理器.
- 版本: 按1.82、2.0、2.5、3.0、3.5、4.0、5.0、6.0、7.0、8.0、8.5和未知分组.
- 来源: 按技能主记录的基础动作、宠物/NPC、角色魔法、职业技能或自定义技能分组.

首发版本只在左侧版本列选择, 右侧不再提供首发版本选择框. 修改版本后会同步更新分组和搜索结果.

已发布技能右侧默认显示铺满右侧的"完整YAML"只读预览, 其中包含目录注入的 `usableBy` 和 RAW 中的全部技能字段; "RAW编辑"标签继续无损编辑运行参数及注释. 已测试、待测试和草稿技能保留详情、编辑表单和运行配置操作栏. 目录和 YAML 修改先保留在内存, 点击"保存RAW"后只写入 `config.raw/技能.yaml`; "导出C/S"再生成两端运行配置.

`8000001-8000007` 的攻击、防御、逃跑、捕获、换宠、使用道具和更换装备统一属于“基础动作”; 生成器不再根据处理器名称把它们拆到物理攻击、防御、逃跑或捕获分类. 原版宠物技能“待机”属于“其他机制”, “修复”属于“生产与生活技能”, 两者都不计入基础动作.

打开"显示未生效/未注册技能"后可检查全部技能实体. 右侧按来源逐条显示稳定键、原版ID、处理器、注册状态、适用主体、来源行、处理器证据和原始参数. 多条来源对应同一个现代ID时共用技能状态和角色/宠物可用主体. "扫描ID引用"按完整数字边界只读扫描 `config` 与 `../server/config`.

技能实体已有现代ID时, 右侧"完整YAML"显示客户端最终导出的单技能配置, "RAW编辑"显示 `runtimeSkills` 中对应的无损 YAML 块. 技能ID只读; 保存前会重新解析完整YAML并校验ID范围, 名称, 说明及各行为块字段. 三种治疗精灵在当前技能自己的 `healingSpirit`, `moistureSpirit`, `graceSpirit` 块中直接编辑治疗量和两段动画ID, 顶层直接编辑耗蓝和目标范围; 编辑器校验目标范围与行为类型匹配, 且单个技能只能拥有一个行为块. 原版技能尚无运行配置时, "导入开发"要求显式选择 `[8000000,9999999]` 内未占用ID, 同时建立来源对应关系和最小 `id/name/description` 骨架, 状态保持"草稿". 顶部"新增技能"用于创建没有原版来源的新技能, 同样要求全局唯一现代ID并同时创建运行骨架. 两种入口都不猜测处理器参数.

所有技能右侧均提供红色"删除技能"操作. 点击后必须在二次确认弹窗中再次确认, 才会移除该技能实体的全部来源记录及对应RAW运行配置; 点击"保存RAW"后持久化. 原版来源技能来自可再生目录, 以后主动重新运行目录生成器时可能按原始资料重新收录.

原版角色异常精灵130-139、150-159、160-169、170-179、180-189映射到现代ID `8200130-8200139`、`8200150-8200159`、`8200160-8200169`、`8200170-8200179`、`8200180-8200189`. 猛毒、石化、混乱、酒醉、睡眠分别使用 `poisonSpirit`, `stoneSpirit`, `confusionSpirit`, `drunkSpirit`, `sleepSpirit` 独立块; 每个技能自己的 `mpCost`, `targetScope`, 状态ID、时长、成功率和三类表现ID都集中在同一个运行YAML块中. 装备只保存授予技能ID, 不保存耗蓝或成功率. `python tools/migrate_status_spirit_skills.py` 可幂等迁移并强校验50个技能和3869条装备引用.

原版净化精灵毒70/71、石化90/91、混乱100/101、酒醉110/111、睡眠120/121映射为`8200070/8200071`、`8200090/8200091`、`8200100/8200101`、`8200110/8200111`、`8200120/8200121`. Lv1固定3 MP和`singleAlly`, Lv2固定9 MP和`allyCamp`; 五类互斥运行块保存对应状态ID、`castEffectId: 7004`及`cleanseEffectId: 7081`. 毒净化只清除普通Poison, 不清除独立DeepPoison; 石化净化同时覆盖硬化和石化写入的Stone状态. `python tools/migrate_status_recovery_skills.py`可幂等发布10个技能, 导出双端配置并校验当前1100条装备引用.

原版治愈0-4、滋润10-19、恩惠20-31映射到现代ID `8200000-8200004`、`8200010-8200019`、`8200020-8200031`. 三类技能分别使用 `healingSpirit`, `moistureSpirit`, `graceSpirit`; 每条技能独立保存 `healPower`, `castEffectId`, `healEffectId`, 顶层保存 `mpCost` 和 `targetScope`. `python tools/migrate_healing_spirit_skills.py` 可幂等迁移并强校验27个技能和1915条装备引用.

原版宠物30/31已映射到 `8100030/8100031`, 归入物理攻击并标记为已实现, 学习基础价4000/8000石币. `description` 逐字保留原版说明, 不用精确数值说明替换玩家可见文案. `chargeAttack` 保存1/2次蓄力和+90%/+110%基础攻击力; 第2/3次行动释放单次普通物理攻击, 服务端续招和客户端跳过宠物选择的细节记录在配置注释及内部文档. 原版宠物605映射到 `8100605`, RAW保存3次蓄力、+250%和8500石币证据, 人工状态为 `published`, 已进入正式C/S和商店配置. 重新生成目录保留30/31/605映射和605人工状态, `tests/test_combat_charge.tscn` 覆盖参数校验、真实正式配置和跨回合输入锁定.

原版宠物121已映射到`8100121`, 显示名“地球一周”, RAW状态`published`, `usableBy`只包含`pet`, 运行块使用`earthRound.damagePercentModifier: 200`, 已进入正式C/S和商店配置. 该字段只接受0至32767整数并与其他行为块互斥; 原说明继续保留, 配置注释说明实际结算是普通物理最终伤害3倍. 原版120记录由生成器稳定排除, 但来源审计文档不删除. `tests/test_combat_earth_round.tscn`覆盖目录状态、正式配置、参数校验、协议和客户端表现.

原版宠物20/21/22共用Guardian处理器但参数不同, 分别映射到`8100020/8100021/8100022`; 原始名称`T忠犬/T忠犬2`继续保留, 编辑器显示名为“忠犬改/忠犬2”. 三者学习基础价均为2500石币, `guardian.attackPercentModifier`分别为-20/-10/+50, 后两档另有`defensePercentModifier: 40/100`. `attackPercentModifier`要求int32整数, 防御修正可省略, `guardian`与其他行为块互斥. 三项人工状态均为`pending_test`, 重新生成目录会保留映射、运行块和状态, 导出C/S时继续排除. 旧`9000242/9000243/9000244`只保留为历史映射证据.

原版宠物150/151/152分别映射到`8100150/8100151/8100152`, 原始名称`T不防守战法2/T不防守战法3`、原说明及3000/15000/25000石币证据继续保留. `noGuard`要求完整整数`dodgePercent`(0-32767)、`counterPercent`(0-255)、`criticalPercent`(0-255), 并与其他行为块互斥. 会心字段只用于保存原版证据, 当前结算不读取. 三项均为`pending_test`, 重新生成目录会保留现代ID、参数和状态, 正式导出继续排除; 旧`9000008/9000009/9000010`只作为历史映射.

原版宠物50-54分别映射到`8100050-8100054`, RAW使用必填int32字段`powerBalance.attackPercentModifier/defensePercentModifier`, 并与其他行为块互斥. 52保留`T`显示名及`Tb`学习限制证据, 53保留道具22045引用, 两条同名记录不会互相覆盖. 五项均为`pending_test`, 重新生成目录保留现代ID、运行参数和人工状态, 正式C/S导出继续排除.

原版宠物40-42已映射到 `8100040-8100042`, 归入物理攻击并标记为已实现. 三档一击必杀分别保存2/3/4倍最终伤害和30/40/50点目标基础闪避加值. 宠物39的文案与参数不符且用途未确认, 已从编辑器目录及生成器的宠物入口排除, 因此重新生成不会恢复. 原始审计资料及其他来源系统的同号技能仍保留.

原版宠物60“毒攻击”和61“猛毒攻击”是共用`PETSKILL_StatusChange`的两个参数等级, 不是重复记录. 60映射为`8100060`, RAW保存3次毒伤、-30%攻击修正和2500石币证据, 状态为`pending_test`, `usableBy`仅为`pet`, “导出C/S”不会输出该技能. 61保持已发布的`8100061`, 按实际加载的`petskill2.txt:29`保存5次毒伤和-30%攻击修正, 不采用该行说明文字中的50%; 基础学习价4000石币. 目录重新生成时保留两个映射, 开发参数以RAW的`runtimeSkills`为准. `tests/test_combat_poison.tscn`同时覆盖双等级目录、导出门槛和编辑器参数校验.

原版宠物80/509“石化攻击”是共用同一处理器的两个时长等级, 分别映射`8100080/8100509`. RAW保存`stoneAttack.durationActions: 3/9`、`attackPercentModifier: -30`和两项2300石币证据, 均为`pending_test`且仅允许`pet`; 原版708与509数据相同但保持未实现草稿. 编辑器要求两个参数均为整数、范围分别为1-32767和-100至0, 并拒绝其他行为块、`mpCost`或`targetScope`. 正式导出排除两个现代ID, `tests/test_combat_stone_attack.tscn`通过临时注入覆盖目录、选招、8626状态表现和战报播放.

原版宠物90/510“混乱攻击”是共用`PETSKILL_StatusChange`的3次与9次等级, 分别映射`8100090/8100510`. RAW保存`confusionAttack.durationActions: 3/9`、`attackPercentModifier: -30`和两项2000石币证据, 均为`pending_test`且仅允许`pet`; 原版709的6次版本保持未实现草稿, 历史`9000106`只作来源证据. 编辑器要求两个参数均为整数、范围分别为1-32767和-100至0, 拒绝未知字段、其他行为块、`mpCost`或`targetScope`. 正式导出排除两个现代ID, `tests/test_combat_confusion_attack.tscn`通过测试注入覆盖目录、选招、友方权威目标、8608状态表现和战报播放.

原版宠物100“泥醉攻击”映射为`8100100`, RAW保存`drunkAttack.durationActions: 3`和`attackPercentModifier: -30`, 状态为`published`且仅允许`pet`. 编辑器要求两个参数均为整数、范围分别为1-32767和-100至0, 拒绝未知字段、其他行为块、`mpCost`或`targetScope`. 正式C/S导出包含该技能; 客户端选招沿用单体敌方目标, 酒醉状态表现复用原版8615资源, 判定、持续次数和敏捷/闪避修正均以服务端事件为准.

原版宠物110/511“催眠攻击”是共用`PETSKILL_StatusChange`的3次与9次等级, 分别映射`8100110/8100511`. RAW保存`sleepAttack.durationActions: 3/9`、`attackPercentModifier: -30`和两项2500石币证据, 均为`pending_test`且仅允许`pet`; 原版710的6次版本保持未实现草稿, 历史`9000107`只作来源证据. 编辑器要求两个参数均为整数、范围分别为1-32767和-100至0, 拒绝未知字段、其他行为块、`mpCost`或`targetScope`. 正式导出排除两个现代ID, `tests/test_combat_sleep_attack.tscn`通过测试注入覆盖目录、选招、8610状态表现和权威唤醒/重施战报.

原版宠物513/707“剧毒攻击”分别映射`8100513/8100707`, 不复用历史`9000104`. RAW保存`deepPoisonAttack.durationActions: 9/6`、`attackPercentModifier: -30/+20`和两项4000石币证据, 均为`pending_test`且仅允许`pet`. 编辑器要求两个参数均为整数、范围分别为1-32767和-100至32767, 拒绝未知字段、其他行为块、`mpCost`或`targetScope`. 保存RAW会刷新目录统计, 正式C/S导出继续排除两项; `tests/test_combat_deep_poison_attack.tscn`覆盖目录、参数校验、选招、101417资源和状态生命周期.

原版626手下留情映射 `8100626`, 分类 `physical_attack`, 状态为已实现, 基础学习价10000石币. `description` 保留原文, 运行配置为 `showMercy: {}`. 生成器保留626映射及历史9000025参考映射. 技能通过普通物理攻击保留目标至少1HP, 不参加合击, 使用者本回合不能反击; 无需新增特效或声音. `tests/test_combat_show_mercy.tscn` 覆盖真实配置和目录, 空对象校验, 手动/自动请求及0伤害命中结果.

原版130/607/608旅程伙伴映射`8100130/8100607/8100608`, 当前均为`pending_test`, 人工覆盖层把现代`usableBy`限定为宠物. 运行块使用互斥行为`abduct`: 130为空对象, 607/608分别保存`loyaltyThreshold: 60/80`; 该可选字段只接受1-100整数. 608继续保留原始`E旅程伙伴3`和`enemy_only`证据, 现代显示名为“旅程伙伴3”. 重新生成目录保留现代ID、状态和参数, “导出C/S”继续排除三项; `tests/test_combat_abduct.tscn`覆盖RAW、编辑器校验、选目标、协议和离场表现.

## 保存安全

点击“保存RAW”时执行以下流程:

1. 应用并校验当前运行YAML块.
2. 更新目录统计, 合并目录和 `runtimeSkills` 后写入暂存文件并重新解析核对.
3. 再次检查源文件指纹, 外部修改时拒绝覆盖.
4. 原子替换唯一 RAW 文件.

运行参数块的注释、空行、条目顺序和分隔行保存在 RAW 中. "导出C/S"拒绝未保存RAW, 只选择已发布技能并注入 `usableBy`; client 保留完整技能字段, server 仅移除展示用的 `name/description`. 两份输出分别暂存并核验后事务替换 server/client 文件.

客户端与服务端都会校验宠物技能的 `usableBy`: 宠物初始槽位、账号档案、学习菜单和学习请求均拒绝未勾选宠物的技能.

## 重新生成目录

在 `server` 目录执行:

```bash
python tool/skill_catalog.py --write
```

生成器读取 `docs/pet.skill.yaml`、`docs/pet.skill.runtime.yaml`、`docs/character.skill.yaml`、8.0 `profession.txt`、8.5职业处理器注册表及 `config.raw/技能.yaml` 的 `runtimeSkills`. 不带 `--write` 时只检查生成结果是否与来源一致. 已有 `curation`、自定义技能和运行参数段都会保留.

## 验证

```bash
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_make_skill_core.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_status_spirit.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_healing_spirit.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_charge.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_earth_round.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_guardian.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_power_balance.tscn
Godot_v4.6.3-stable_win64_console.exe --headless --path . res://tests/test_combat_no_guard.tscn
```

测试覆盖真实RAW加载, 相同现代ID来源聚合, 已发布/已测试/待测试/草稿四态与删除动作及颜色, 角色/宠物勾选及已发布约束, 唯一ID冲突拒绝, 原版技能导入开发, 自定义技能新增、删除二次确认与生成器保留, 人工覆盖层往返, 运行YAML块无损编辑, C/S筛选导出与回滚, ID引用扫描和主屏加载.
