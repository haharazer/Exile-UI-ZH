# Exile UI 中文本地化

这是 [Exile UI](https://github.com/Lailloken/Exile-UI) 的非官方简体中文与繁中术语版
本地化项目。

- `zh-CN`：简体中文叙述及简中客户端游戏术语。
- `zh-TW`：简体中文叙述及繁中客户端游戏术语。
- 当前范围：PoE1 第 1–10 章主线指南、区域名称、软件 UI 和主线追踪器相关提示。
- 暂未包含：PoE2 指南，以及中文客户端日志、物品文本和 OCR 的完整适配。

## 安装

1. 从 GitHub Releases 下载简中、繁中或双语言 ZIP。
2. 完全退出 Exile UI，包括系统托盘中的后台进程。
3. 将压缩包内的全部文件解压到 Exile UI 根目录，与 `Exile UI.ahk` 同级。
4. 启动 Exile UI，在设置的“常规/UI”区域选择 `zh-CN` 或 `zh-TW`。

三个主语言包只包含 `data` 目录文件，不修改 Exile UI 源码。仅在切换语言或打开 ESC
径向菜单时遇到 `Invalid option` 报错，才需要另行下载同版本的可选
`Exile-UI-runtime-compat` 补丁。补丁只修改 `modules/hotkeys.ahk` 中的 ESC 就绪检查，
会先完整备份该文件并附带还原脚本。若等待加载完成后使用 ESC 一切正常，则无需安装。

## 文档

- [当前版本状态与已知问题](localization/docs/STATUS-v0.1.0-preview.5.md)
- [本地化规则](localization/docs/LOCALIZATION-RULES.md)
- [故障排查](localization/docs/TROUBLESHOOTING.md)
- [发布与版本管理流程](localization/docs/RELEASE-PROCESS.md)

本项目与 Grinding Gear Games 及 Exile UI 原作者无隶属关系。
