# 故障排查

## 切换 UI 语言后提示 `Invalid option: x y w h`

现象：在设置页切换 `zh-CN` 或 `zh-TW` 后，Exile UI 重载并在
`modules/settings menu.ahk` 的 `Gui Show` 处退出。

原因：语言选项已经成功写入，但原程序还会写入一次性的
`[versions] reload settings` 标记，要求重启后立即恢复设置窗口。部分环境中该窗口
尚未取得有效尺寸，最终向 `Gui Show` 传入空的 `x/y/w/h` 参数。异常又发生在标记
清除之前，因此后续启动可能重复报错。

当前兼容补丁位于
`localization/patches/language-switch-reload.patch`，包含两项保护：

1. 切换语言后只重载语言文件，不再自动恢复设置窗口；
2. 其他功能需要恢复设置窗口时，先清除一次性标记，再尝试创建窗口，避免启动循环。

若旧版本已经进入循环，可先删除对应 `ini/config.ini`（PoE 1）或
`ini2/config.ini`（PoE 2）中 `[versions]` 下的 `reload settings=...` 行，再启动程序。
这不会清除已选择的 `language=zh-CN` 或 `language=zh-TW`。

