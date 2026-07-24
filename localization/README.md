# Exile UI 简体/繁体中文本地化工作区

此目录用于维护独立语言包，不是 Exile UI 主项目的 fork。生成的文件可安装到
`data/<语言代码>/`，但版本历史只应记录本目录中的源文件、翻译记忆和报告。

## 当前预览版

当前待发布版本为 `v0.1.0-preview.3`。详细资料：

- [本地化规则](docs/LOCALIZATION-RULES.md)
- [当前完成度、兼容方案与已知限制](docs/STATUS-v0.1.0-preview.3.md)
- [故障排查](docs/TROUBLESHOOTING.md)
- [发布与 Git 流程](docs/RELEASE-PROCESS.md)
- [预览版发布说明](releases/v0.1.0-preview.3/RELEASE_NOTES.md)

## 设计原则

- `data/english` 是当前安装包的上游基线，绝不直接修改。
- `zh-CN` 与 `zh-TW` 分开维护；两者都使用简体中文叙述。区别只在游戏专有名词：`zh-CN` 使用简中客户端术语，`zh-TW` 使用繁中客户端术语。例如分别写“找到并进入火葬场”和“找到并进入火葬場”，不能把繁中版本整句转换为“找到並進入火葬場”。
- `UI.txt` 可自由翻译；`client.txt` 的值必须来自对应游戏客户端，不能用普通机器翻译猜测。
- Act Tracker 指南按 JSON 路径拆分。`areaid...`、`(img:...)`、`(quest:...)`、`<...>`、`;;`、`||` 等标记会变成占位符，LLM 可以调整整句语序，但不能改写或遗漏标记。
- `areaid...` 在运行时会通过 `[leveltracker] areas.json` 再次替换为地名；`build` 会从三语术语库生成该文件。只复制指南而不复制区域文件会导致界面仍显示英文地名。
- `(quest:...)` 的括号和前缀是渲染语法，但其中的文本会直接显示给玩家。显示词统一维护在 `glossary/quest-labels.json`；同步时只替换内部显示词，并保留完整标记结构（包括 `(quest:(...))` 这种嵌套写法）。
- 渲染器按 ASCII 空格切分颜色作用域。构建器会为 `(quest:...)` 自动补边界，并修正常见的 `(color:...)`/`arena:` 中文粘连；人工翻译时仍应避免把后续动作直接粘在彩色术语后面。
- 只发布真正完成的文件。Exile UI 会对缺少的可选文件回退英文；不要把未翻译的英文模板塞进语言包。

## 快速开始

要求 Python 3.10+，脚本只使用标准库。

```powershell
# 1. 读取当前 data/english，合并既有翻译记忆并生成差异报告
python localization/tools/localize.py sync

# 2. 从 poe-trans-data 重建三语术语库
python localization/tools/localize.py glossary --poe-trans-data C:\Users\hanpe\Desktop\poe-trans-data

# 3. 导出给 LLM/人工处理的 JSONL（默认包括 UI、client、tooltip 和两个核心指南）
python localization/tools/localize.py export --locale zh-CN
python localization/tools/localize.py export --locale zh-TW

# 可选：把旧语言包导入为“待复审”翻译记忆（不会直接视为已校对）
python localization/tools/localize.py import-legacy --locale zh-TW --source-dir C:\path\to\old-pack

# 合并经过人工审阅、纳入版本管理的章节批次
python localization/tools/localize.py apply-curated --file localization/curated/poe1-act1.json

# 以简中句式为基线，只把标准游戏术语替换为繁中客户端译名；同时更新策展文件
python localization/tools/localize.py hybridize-tw

# 4. 编辑 localization/translations/<locale>.jsonl：
#    把 translation 填好，并将 status 改成 translated 或 reviewed

# 5. 回写完成度足够的文件并校验
python localization/tools/localize.py build --locale zh-CN
python localization/tools/localize.py build --locale zh-TW
python localization/tools/localize.py validate
python localization/tools/localize.py progress

# 生成经过白名单检查的预览发布包
python localization/tools/package_release.py

# 6. 仅在 client.txt 已完成实机校验后，安装到当前 Exile UI 的 data 目录
python localization/tools/localize.py install --locale zh-CN
python localization/tools/localize.py install --locale zh-TW
```

`build` 默认拒绝输出不完整的 JSON 文件。校对阶段可加 `--allow-partial` 生成预览，
但不要发布这种产物。`client.txt` 也必须完整才会生成，因为它缺键时不能像 UI 一样
安全地逐键回退英文；`install` 会拒绝没有完整 `client.txt` 的语言包。

修改 `glossary/quest-labels.json` 后要重新运行 `sync`，让现有翻译单元取得新的本地化
标记值。`validate` 会检查标记数量与占位符完整性，相关嵌套语法另有单元测试覆盖。

## LLM 翻译核心指南

把 `translations/zh-CN.jsonl` 或 `zh-TW.jsonl` 分批交给模型。每条记录只允许修改
`translation` 和 `status`。输入优先使用 `masked_source`，输出必须保留所有
`__XUI_TOKEN_###__`；占位符可以随中文语序移动。`glossary` 字段是 PoEDB/PoE2DB
标准术语建议，模型不得自行把同一实体译成另一名称。
可直接使用 `prompts/guide-translation.md` 作为系统/任务提示词。

推荐每批 30–60 条，并要求模型：

1. 以完整攻略步骤为单位意译，不逐词替换。
2. 保持短促、适合覆盖层显示。
3. 不翻译占位符、JSON 路径、`condition` 值和程序控制词。
4. 不确定的缩写将 `status` 设为 `needs-review`，不要猜。
5. 简中使用国服/PoEDB 简中术语；繁中版本仍使用简体叙述，只将区域、NPC、Boss、任务物品、技能石等专有名词替换为国际服繁中/PoEDB 繁中术语。

每次纳入新的双语策展批次后运行 `hybridize-tw`。该命令以已审阅的简中译文为句式
基线，通过三语术语库生成繁中版本，并同步改写 `curated/*.json`，从流程上避免全句
繁体化。`client.txt` 不参与自动迁移，因为其中的日志/OCR 文本必须匹配真实客户端。

## 上游更新流程

更新 Exile UI 后先运行 `sync`。报告位于 `localization/reports/sync.json`：

- `new`：上游新增，需要翻译。
- `changed`：路径相同但英文源文变化；旧译文保存在 `previous_translation`，状态变成 `needs-review`。
- `removed`：上游已删除，不再进入新产物。
- `unchanged`：源文未变，翻译记忆自动沿用。

建议把本目录单独复制为 `Exile-UI-ZH` 仓库再执行 `git init`。发布仓库只保留
`packs/zh-CN`、`packs/zh-TW`、`translations`、`glossary`、`reports` 和工具；不要提交
Exile UI 主程序。作者的语言包规则见：
https://github.com/Lailloken/Exile-UI/discussions/326

## 语言代码注意事项

Exile UI 使用游戏 `Production_Config.ini` 中 `language=` 的原值作为目录名。
`zh-CN`/`zh-TW` 是本工作区的规范名；实际客户端若显示其他代码（例如部分玩家使用
`ko-KR` 客户端），安装时使用 `--folder-name <实际代码>`。UI 语言可在 Exile UI
设置中独立选择。

## 当前边界

- `client.txt` 必须在真实简中/繁中客户端逐项采样验证，尤其是日志句式、物品复制文本和 OCR 相关值。
- 技能石标准译名若不在现有剧情术语库，会列入 `reports/glossary-gaps.json`，应补到
  `glossary/manual.csv`，不要依赖简繁转换。
- 现有社区繁中包可作为翻译记忆来源，但其 README 已注明部分 `client.txt`、地图词缀仍不能正常工作，导入后仍须通过本工具校验和实机测试。
