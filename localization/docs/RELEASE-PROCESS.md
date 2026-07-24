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

从 `v0.1.0-preview.3` 起，压缩包使用 Exile UI 根目录布局：

- `data/zh-CN/` 和/或 `data/zh-TW/`：语言文件；
- `apply-runtime-patch.ps1`：中文字体与语言切换 GUI 兼容补丁；
- `install-runtime-patch.cmd`：用户双击运行的补丁入口；
- `安装说明.txt`：安装、更新与卸载说明。

用户应将压缩包完整解压到 Exile UI 根目录，而不是 `data` 目录。运行时补丁脚本对
目标代码做精确匹配；遇到不兼容的上游版本会停止，不会继续模糊替换。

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
git commit -m "release: Exile UI Chinese v0.1.0-preview.3"
git tag -a v0.1.0-preview.3 -m "Package localized UI with runtime compatibility patch"
```

打标签前必须确认压缩包校验值与 `SHA256SUMS.txt` 一致。
