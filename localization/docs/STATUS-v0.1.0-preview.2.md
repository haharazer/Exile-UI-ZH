# v0.1.0-preview.2 状态快照

快照日期：2026-07-24

本版本继承 `v0.1.0-preview.1` 的全部翻译、渲染修复和完成度。详细基线见
`STATUS-v0.1.0-preview.1.md`。

## 本版变化

- 每个语言包新增完整的原版英文 `client.txt`。
- 设置页现在能检测到中文语言目录并显示界面语言下拉框。
- 用户不再需要手工修改 `ini/config.ini`。
- 打包器强制从 `data/english/client.txt` 读取兼容文件，不会误用开发中的部分中文译文。

## `client.txt` 的准确含义

该文件是界面语言选择兼容文件，不是中文客户端翻译：

- 与上游英文原版完全一致；
- 提供完整键集合，不会因缺键显示 `0000`；
- 可触发 Exile UI 设置页中的语言下拉框；
- 不提供中文客户端日志、物品文本或 OCR 匹配能力。

开发中的中文 `client.txt` 进度仍为：

- zh-CN：48/322 已审校，8 条待复审；
- zh-TW：26/322 已审校，8 条待复审。

在完成真实客户端验证前，这些部分译文不会进入发布包。

## 发布文件

每个语言目录包含：

- `UI.txt`
- `client.txt`（英文兼容副本）
- `help tooltips.json`
- `[leveltracker] default guide.json`
- `[leveltracker] areas.json`

PoE2 指南仍不发布；其他模块未翻译的 tooltip 仍保留英文。

