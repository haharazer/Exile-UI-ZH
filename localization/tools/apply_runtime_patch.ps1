param(
    [string]$ExileUiRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
)

$ErrorActionPreference = "Stop"
$utf16 = New-Object System.Text.UnicodeEncoding($false, $true)

function Read-NormalizedUtf16([string]$Path) {
    return [IO.File]::ReadAllText($Path).Replace("`r`n", "`n")
}

function Write-Utf16([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text.Replace("`n", "`r`n"), $utf16)
}

$settingsPath = Join-Path $ExileUiRoot "modules\settings menu.ahk"
$mainPath = Join-Path $ExileUiRoot "Exile UI.ahk"
if (!(Test-Path -LiteralPath $settingsPath) -or !(Test-Path -LiteralPath $mainPath)) {
    throw "Exile UI source files were not found under: $ExileUiRoot"
}

$settings = Read-NormalizedUtf16 $settingsPath

$languageOriginal = @'
		Case "language":
			IniWrite, % LLK_ControlGet(vars.hwnd.settings.language), % "ini" vars.poe_version "\config.ini", settings, language
			IniWrite, % vars.settings.active, % "ini" vars.poe_version "\config.ini", Versions, reload settings
			Reload
'@
$languagePatched = @'
		Case "language":
			IniWrite, % LLK_ControlGet(vars.hwnd.settings.language), % "ini" vars.poe_version "\config.ini", settings, language
			;The language files are loaded during startup. Do not restore the settings window after this reload:
			;on some systems the restored GUI has no dimensions yet and Gui Show receives an empty x/y/w/h string.
			IniDelete, % "ini" vars.poe_version "\config.ini", Versions, reload settings
			Reload
'@
if ($settings.Contains($languageOriginal)) {
    $settings = $settings.Replace($languageOriginal, $languagePatched)
} elseif (!$settings.Contains($languagePatched)) {
    throw "The language-switch block does not match the supported Exile UI version."
}

$layoutOriginal = @'
	If (h > yLast_section + hLast_section)
	{
		Gui, %GUI_name%: Add, Text, % "x-1 Border BackgroundTrans y"vars.settings.ySelection - 1 - vars.settings.line1 " w"section_width " h"h - hWinbar + vars.settings.line1
		h := h + vars.settings.line1 - 1
	}

	GuiControl, Move, % vars.hwnd.settings.winbar, % "w"w - settings.general.fWidth*2 + 2
	GuiControl, Move, % vars.hwnd.settings.winx, % "x"w - settings.general.fWidth*2 " y-1"
	Sleep 50

	If (vars.settings.x != "") && (vars.settings.y != "")
	{
		vars.settings.x := (vars.settings.x + w > vars.monitor.x + vars.monitor.w) ? vars.monitor.x + vars.monitor.w - w - 1 : vars.settings.x
		vars.settings.y := (vars.settings.y + h > vars.monitor.y + vars.monitor.h) ? vars.monitor.y + vars.monitor.h - h : vars.settings.y
		Gui, %GUI_name%: Show, % "NA x"vars.settings.x " y"vars.settings.y " w"w - 1 " h"h - 2
	}
	Else
	{
		vars.settings.x := vars.monitor.x + vars.monitor.w/2 - w/2
		vars.settings.y := vars.monitor.y + vars.monitor.h/2 - h/2
		Gui, %GUI_name%: Show, % "NA x" vars.settings.x " y" vars.settings.y " w"w - 1 " h"h - 2
	}

	LLK_Overlay(vars.hwnd.settings.main, "show", NA, GUI_name), LLK_Overlay(hwnd_old, "destroy")
	vars.settings.w := w, vars.settings.h := h, vars.settings.restart := vars.settings.wait := ""
'@

$layoutPatched = @'
	If IsNumber(w) && IsNumber(h) && (w > 0) && (h > 0)
	{
		If (h > yLast_section + hLast_section)
		{
			Gui, %GUI_name%: Add, Text, % "x-1 Border BackgroundTrans y"vars.settings.ySelection - 1 - vars.settings.line1 " w"section_width " h"h - hWinbar + vars.settings.line1
			h := h + vars.settings.line1 - 1
		}

		GuiControl, Move, % vars.hwnd.settings.winbar, % "w" (w - settings.general.fWidth*2 + 2)
		GuiControl, Move, % vars.hwnd.settings.winx, % "x" (w - settings.general.fWidth*2) " y-1"
		Sleep 50

		If IsNumber(vars.settings.x) && IsNumber(vars.settings.y)
		{
			If IsObject(vars.monitor) && IsNumber(vars.monitor.x) && IsNumber(vars.monitor.y) && IsNumber(vars.monitor.w) && IsNumber(vars.monitor.h)
			{
				vars.settings.x := (vars.settings.x + w > vars.monitor.x + vars.monitor.w) ? vars.monitor.x + vars.monitor.w - w - 1 : vars.settings.x
				vars.settings.y := (vars.settings.y + h > vars.monitor.y + vars.monitor.h) ? vars.monitor.y + vars.monitor.h - h : vars.settings.y
			}
			Gui, %GUI_name%: Show, % "NA x" vars.settings.x " y" vars.settings.y " w" (w - 1) " h" (h - 2)
		}
		Else If IsObject(vars.monitor) && IsNumber(vars.monitor.x) && IsNumber(vars.monitor.y) && IsNumber(vars.monitor.w) && IsNumber(vars.monitor.h)
		{
			vars.settings.x := vars.monitor.x + vars.monitor.w/2 - w/2
			vars.settings.y := vars.monitor.y + vars.monitor.h/2 - h/2
			Gui, %GUI_name%: Show, % "NA x" vars.settings.x " y" vars.settings.y " w" (w - 1) " h" (h - 2)
		}
		Else Gui, %GUI_name%: Show, NA AutoSize Center
	}
	Else
	{
		;WinGetPos may temporarily return blank values while the GUI is being created.
		;Never pass those blanks as explicit x/y/w/h options.
		Gui, %GUI_name%: Show, NA AutoSize Center
	}

	LLK_Overlay(vars.hwnd.settings.main, "show", NA, GUI_name), LLK_Overlay(hwnd_old, "destroy")
	WinGetPos, xFinal, yFinal, wFinal, hFinal, % "ahk_id " vars.hwnd.settings.main
	If IsNumber(xFinal) && IsNumber(yFinal)
		vars.settings.x := xFinal, vars.settings.y := yFinal
	If IsNumber(wFinal) && IsNumber(hFinal) && (wFinal > 0) && (hFinal > 0)
		vars.settings.w := wFinal, vars.settings.h := hFinal
	vars.settings.restart := vars.settings.wait := ""
'@
if ($settings.Contains($layoutOriginal)) {
    $settings = $settings.Replace($layoutOriginal, $layoutPatched)
} elseif (!$settings.Contains($layoutPatched)) {
    throw "The settings-window layout block does not match the supported Exile UI version."
}
Write-Utf16 $settingsPath $settings

$main = Read-NormalizedUtf16 $mainPath
$startupOriginal = @'
If (check := LLK_IniRead("ini" vars.poe_version "\config.ini", "versions", "reload settings"))
{
	Settings_menu(check,, 0)
	IniDelete, % "ini" vars.poe_version "\config.ini", Versions, reload settings
}
'@
$startupPatched = @'
If (check := LLK_IniRead("ini" vars.poe_version "\config.ini", "versions", "reload settings"))
{
	;Clear the one-shot marker first, so a GUI error cannot make every later launch fail.
	IniDelete, % "ini" vars.poe_version "\config.ini", Versions, reload settings
	Settings_menu(check,, 0)
}
'@
if ($main.Contains($startupOriginal)) {
    $main = $main.Replace($startupOriginal, $startupPatched)
} elseif (!$main.Contains($startupPatched)) {
    throw "The startup restore block does not match the supported Exile UI version."
}
Write-Utf16 $mainPath $main

Write-Output "Exile UI runtime compatibility patch applied successfully."
