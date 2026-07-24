# 故障排查

## 切换 UI 语言后提示 `Invalid option: x y w h`

现象：在设置页切换 `zh-CN` 或 `zh-TW` 后，Exile UI 重载并在
`modules/settings menu.ahk` 的 `Gui Show` 处退出。

原因：`Settings_menu()` 创建新窗口后立即通过 `WinGetPos` 读取尺寸。在部分环境中，
尤其是语言切换后的第一次打开，系统会短暂返回空尺寸；原代码未经验证就向
`Gui Show` 传入空的 `x/y/w/h` 参数。语言切换原本还会写入一次性的
`[versions] reload settings` 标记，因此重载时也可能触发同一问题。

此问题不影响纯语言文件。只有实际遇到报错时，才需要下载同版本的独立
`Exile-UI-runtime-compat` 可选兼容补丁。补丁由
`localization/tools/apply_runtime_patch.ps1` 应用，包含以下保护：

1. 切换语言后只重载语言文件，不再自动恢复设置窗口；
2. 其他功能需要恢复设置窗口时，先清除一次性标记，再尝试创建窗口，避免启动循环。
3. 打开设置窗口时验证尺寸、坐标与显示器信息；数据无效时改用
   `AutoSize Center`，显示成功后再保存真实窗口尺寸。
4. 字体尺寸测量使用隐藏布局、并发保护和数值回退；径向菜单也会在
   `wMenu` 缺失时重新测量，避免 `modules/GUI.ahk` 报
   `Invalid option: w`。

补丁会修改三个上游 AHK 源文件。执行前会验证全部目标代码，并把原文件备份到
`localization-backup`；可通过 `restore-runtime-patch.cmd` 使用最近一次备份还原。
三个主语言包不包含这些脚本，也不会修改上游源码。

若旧版本已经进入循环，可先删除对应 `ini/config.ini`（PoE 1）或
`ini2/config.ini`（PoE 2）中 `[versions]` 下的 `reload settings=...` 行，再启动程序。
这不会清除已选择的 `language=zh-CN` 或 `language=zh-TW`。
