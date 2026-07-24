param(
    [string]$ExileUiRoot = ""
)

$ErrorActionPreference = "Stop"
$utf16 = New-Object System.Text.UnicodeEncoding($false, $true)
$patchVersion = "v0.1.0-preview.4"

if ([string]::IsNullOrWhiteSpace($ExileUiRoot)) {
    $rootCandidates = @(
        $PSScriptRoot,
        (Join-Path $PSScriptRoot "..\..")
    )
    foreach ($candidate in $rootCandidates) {
        $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($candidate)
        if (Test-Path -LiteralPath (Join-Path $resolved "Exile UI.ahk")) {
            $ExileUiRoot = $resolved
            break
        }
    }
}
if ([string]::IsNullOrWhiteSpace($ExileUiRoot)) {
    throw "Exile UI root was not detected. Pass -ExileUiRoot with the installation path."
}
$ExileUiRoot = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ExileUiRoot)

function Read-NormalizedUtf16([string]$Path) {
    return [IO.File]::ReadAllText($Path).Replace("`r`n", "`n")
}

function Write-Utf16([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text.Replace("`n", "`r`n"), $utf16)
}

$settingsPath = Join-Path $ExileUiRoot "modules\settings menu.ahk"
$guiPath = Join-Path $ExileUiRoot "modules\GUI.ahk"
$mainPath = Join-Path $ExileUiRoot "Exile UI.ahk"
if (!(Test-Path -LiteralPath $settingsPath) -or
    !(Test-Path -LiteralPath $guiPath) -or
    !(Test-Path -LiteralPath $mainPath)) {
    throw "Exile UI source files were not found under: $ExileUiRoot"
}

$settings = Read-NormalizedUtf16 $settingsPath
$settingsNeedsPatch = $false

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
    $settingsNeedsPatch = $true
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
    $settingsNeedsPatch = $true
} elseif (!$settings.Contains($layoutPatched)) {
    throw "The settings-window layout block does not match the supported Exile UI version."
}

$gui = Read-NormalizedUtf16 $guiPath
$guiNeedsPatch = $false
$radialOriginal = @'
	active := (vars.radial.active = "menu" ? "menu" : "macros"), height := 4 * settings[(active = "menu" ? "general" : "macros")].wMenu, toggle := !toggle, GUI := "radial_menu" toggle
'@
$radialPatched = @'
	active := (vars.radial.active = "menu" ? "menu" : "macros"), menu_settings := settings[(active = "menu" ? "general" : "macros")]
	height := 4 * menu_settings.wMenu
	If !IsNumber(height) || (height <= 0)
	{
		LLK_FontDimensions(menu_settings.sMenu, font_height, font_width)
		menu_settings.wMenu := font_width, height := 4 * font_width
	}
	toggle := !toggle, GUI := "radial_menu" toggle
'@
if ($gui.Contains($radialOriginal)) {
    $gui = $gui.Replace($radialOriginal, $radialPatched)
    $guiNeedsPatch = $true
} elseif (!$gui.Contains($radialPatched)) {
    throw "The radial-menu size block does not match the supported Exile UI version."
}

$progressOriginal = @'
			Gui, %GUI%: Add, Progress, % style " w" height + 2 " h" height + 2 " Disabled BackgroundTrans Hidden Border HWNDhwnd"
'@
$progressPatched = @'
			Gui, %GUI%: Add, Progress, % style " w" (height + 2) " h" (height + 2) " Disabled BackgroundTrans Hidden Border HWNDhwnd"
'@
if ($gui.Contains($progressOriginal)) {
    $gui = $gui.Replace($progressOriginal, $progressPatched)
    $guiNeedsPatch = $true
} elseif (!$gui.Contains($progressPatched)) {
    throw "The radial-menu progress block does not match the supported Exile UI version."
}

$macroLabelOriginal = @'
			Gui, %GUI%: Add, Text, % style " w" height + 2 " h" height + 2 " Center 0x200 BackgroundTrans Border HWNDhwnd0", % settings.macros["label_" val]
'@
$macroLabelPatched = @'
			Gui, %GUI%: Add, Text, % style " w" (height + 2) " h" (height + 2) " Center 0x200 BackgroundTrans Border HWNDhwnd0", % settings.macros["label_" val]
'@
if ($gui.Contains($macroLabelOriginal)) {
    $gui = $gui.Replace($macroLabelOriginal, $macroLabelPatched)
    $guiNeedsPatch = $true
} elseif (!$gui.Contains($macroLabelPatched)) {
    throw "The radial-menu macro-label block does not match the supported Exile UI version."
}

$fontDimensionsOriginal = @'
LLK_FontDimensions(size, ByRef font_height_x, ByRef font_width_x)
{
	local
	global vars

	Gui, font_size: New, -DPIScale -Caption +LastFound +AlwaysOnTop +ToolWindow +Border
	Gui, font_size: Margin, 0, 0
	Gui, font_size: Color, Black
	Gui, font_size: Font, % "cWhite s"size, % vars.system.font
	Gui, font_size: Add, Text, % "Border HWNDhwnd", % "7"
	GuiControlGet, font_check_, Pos, % hwnd
	font_height_x := font_check_h
	font_width_x := font_check_w
	Gui, font_size: Destroy
}
'@
$fontDimensionsPatched = @'
LLK_FontDimensions(size, ByRef font_height_x, ByRef font_width_x)
{
	local
	global vars
	static toggle := 0

	size := IsNumber(size) && (size > 0) ? size : 10
	font_height_x := Max(1, Round(size * 1.5)), font_width_x := Max(1, Round(size * 0.75))
	GUI_name := "font_size" (toggle := !toggle)
	Critical
	Gui, %GUI_name%: New, -DPIScale -Caption +LastFound +AlwaysOnTop +ToolWindow +Border
	Gui, %GUI_name%: Margin, 0, 0
	Gui, %GUI_name%: Color, Black
	Gui, %GUI_name%: Font, % "cWhite s" size, % vars.system.font
	Gui, %GUI_name%: Add, Text, % "Border HWNDhwnd", % "7"
	Gui, %GUI_name%: Show, Hide AutoSize
	ControlGetPos,,, measured_width, measured_height,, % "ahk_id " hwnd
	If IsNumber(measured_height) && IsNumber(measured_width) && (measured_height > 0) && (measured_width > 0)
		font_height_x := measured_height, font_width_x := measured_width
	Gui, %GUI_name%: Destroy
	Critical, Off
}
'@
if ($gui.Contains($fontDimensionsOriginal)) {
    $gui = $gui.Replace($fontDimensionsOriginal, $fontDimensionsPatched)
    $guiNeedsPatch = $true
} elseif (!$gui.Contains($fontDimensionsPatched)) {
    throw "The font-dimension function does not match the supported Exile UI version."
}

$main = Read-NormalizedUtf16 $mainPath
$mainNeedsPatch = $false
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
    $mainNeedsPatch = $true
} elseif (!$main.Contains($startupPatched)) {
    throw "The startup restore block does not match the supported Exile UI version."
}

if (!$settingsNeedsPatch -and !$guiNeedsPatch -and !$mainNeedsPatch) {
    Write-Output "The Exile UI runtime compatibility patch is already applied. No files were changed."
    exit 0
}

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupRoot = Join-Path $ExileUiRoot "localization-backup\$patchVersion-$timestamp"
$targets = @(
    @{ Path = $mainPath; Relative = "Exile UI.ahk"; Text = $main; Change = $mainNeedsPatch },
    @{ Path = $settingsPath; Relative = "modules\settings menu.ahk"; Text = $settings; Change = $settingsNeedsPatch },
    @{ Path = $guiPath; Relative = "modules\GUI.ahk"; Text = $gui; Change = $guiNeedsPatch }
)

foreach ($target in $targets) {
    $backupPath = Join-Path $backupRoot $target.Relative
    $backupParent = Split-Path -Parent $backupPath
    New-Item -ItemType Directory -Path $backupParent -Force | Out-Null
    Copy-Item -LiteralPath $target.Path -Destination $backupPath
}

try {
    foreach ($target in $targets) {
        if ($target.Change) {
            Write-Utf16 $target.Path $target.Text
        }
    }
} catch {
    foreach ($target in $targets) {
        $backupPath = Join-Path $backupRoot $target.Relative
        Copy-Item -LiteralPath $backupPath -Destination $target.Path -Force
    }
    throw "Runtime patch failed and the original files were restored from: $backupRoot`n$($_.Exception.Message)"
}

Write-Output "Exile UI runtime compatibility patch applied successfully."
Write-Output "Original files were backed up to: $backupRoot"
