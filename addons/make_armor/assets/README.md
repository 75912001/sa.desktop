# 装备帧原图

`previews` 保存 1625 张按正整数帧 ID 命名的 PNG, 用于装备编辑器预览及后续 TexturePacker 打包. 文件名保留原始帧 ID, 图片像素、尺寸和 PNG 字节均未修改.

1624 张来自用户指定的道具资源目录, 已逐字节确认与工作簿对应图片一致. `354807.png` 在该目录中缺失, 从原装备工作簿的对应行保留.

另有 7 帧直接复用 `sa.desktop/assets/item` 中的现有图集, 已按 `.tpsheet` 的 region 和 margin 还原并逐像素核对原表图片:

| 图集 | 帧 ID |
| --- | --- |
| 资产 | 6965, 318831, 318832 |
| 武器.爪 | 232305, 352414 |
| 武器.棍 | 321949 |
| 武器.斧 | 352420 |

`server/docs/item.armor.catalog.yaml` 的 `frames` 对单张 PNG 保存项目内路径和 SHA256, 对已打包资源保存 `atlas: item/<图集名>`. 同一帧 ID 被多条记录复用, 不按相邻行或文件排序替换图片. 后续打包到 `sa.desktop/assets/item` 时, 继续使用这些帧 ID, 并按实际 `.tpsheet` 更新插件引用.
