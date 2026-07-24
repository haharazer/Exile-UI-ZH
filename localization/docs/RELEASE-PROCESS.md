# 发布与版本管理流程

## 版本命名

首个预览版使用 `v0.1.0-preview.1`。后续规则：

- 仅修正文案或渲染问题：递增 `preview.N`。
- 增加一个完整功能模块：递增次版本号。
- 达到完整稳定发布标准后移除 `preview`。

## 发布前命令

```powershell
python localization/tools/localize.py sync
python localization/tools/localize.py hybridize-tw
python -m unittest discover -s localization/tests -v
python localization/tools/localize.py build --locale zh-CN --allow-partial
python localization/tools/localize.py build --locale zh-TW --allow-partial
python localization/tools/localize.py validate
python localization/tools/localize.py progress
python localization/tools/package_release.py
```

使用 `--allow-partial` 是为了生成包含英文回退内容的 `help tooltips.json`。发布脚本使用白名单，
只打包以下五个文件：

- `UI.txt`
- `client.txt`（从 `data/english/client.txt` 取得的完整兼容副本）
- `help tooltips.json`
- `[leveltracker] default guide.json`
- `[leveltracker] areas.json`

脚本明确排除 PoE2 指南，并根据构建报告验证 UI、PoE1 指南和区域表是否完整。发布用
`client.txt` 不读取开发中的部分译文，而是强制取自上游英文原版。

## 产物

`localization/releases/<版本>/` 包含：

- 单独的简中压缩包；
- 单独的繁中术语版压缩包；
- 双语言合并压缩包；
- `manifest.json`；
- `SHA256SUMS.txt`；
- 发布说明。

每个单语言压缩包内部以 `zh-CN/` 或 `zh-TW/` 为顶层目录，可直接解压到 Exile UI 的
`data` 目录。

## Git 流程

本仓库是本地化覆盖层，不提交下载得到的 Exile UI 主程序。根目录 `.gitignore` 只放行：

- `localization/**`
- `data/zh-CN/**`
- `data/zh-TW/**`

开发用的部分 `localization/packs/*/client.txt` 也被忽略，避免误发布。

建议每次发布：

```powershell
git status --short
git add .gitignore localization data/zh-CN data/zh-TW
git commit -m "release: Exile UI Chinese v0.1.0-preview.2"
git tag -a v0.1.0-preview.2 -m "Add in-app language selection compatibility"
```

打标签前必须确认压缩包校验值与 `SHA256SUMS.txt` 一致。
