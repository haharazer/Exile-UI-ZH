param(
    [string]$ExileUiRoot = ""
)

$ErrorActionPreference = "Stop"
$utf16 = New-Object System.Text.UnicodeEncoding($false, $true)
$patchVersion = "v0.1.0-preview.5"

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

$hotkeysPath = Join-Path $ExileUiRoot "modules\hotkeys.ahk"
if (!(Test-Path -LiteralPath $hotkeysPath)) {
    throw "The Exile UI source file was not found: $hotkeysPath"
}

$hotkeys = Read-NormalizedUtf16 $hotkeysPath
$escOriginal = @'
Hotkeys_ESC()
{
	local
	global vars, settings

	If vars.hwnd.radial.main && WinExist("ahk_id " vars.hwnd.radial.main)
'@
$escPatched = @'
Hotkeys_ESC()
{
	local
	global vars, settings

	;The ESC hotkey is active while startup is still initializing. Ignore a long press
	;until every object used by the radial menu exists, instead of passing blank GUI options.
	If !IsObject(vars) || !IsObject(settings)
	{
		KeyWait, ESC
		Return
	}
	If !IsObject(vars.hwnd) || !IsObject(vars.monitor) || !IsObject(vars.pics)
	|| !IsObject(vars.pics.radial) || !IsObject(vars.pics.radial.menu)
	|| !IsObject(settings.general) || !IsObject(settings.features) || !IsObject(settings.qol)
	|| !IsObject(settings.hotkeys) || !IsNumber(settings.general.wMenu) || (settings.general.wMenu <= 0)
	{
		KeyWait, ESC
		Return
	}

	If vars.hwnd.radial.main && WinExist("ahk_id " vars.hwnd.radial.main)
'@

$openOriginal = @'
	If ErrorLevel
	{
		Gui_MenuWidget()
'@
$openPatched = @'
	If ErrorLevel
	{
		;Use the current cursor position instead of waiting for the first Loop_main timer tick.
		MouseHover()
		Gui_MenuWidget()
'@

$needsPatch = $false
if ($hotkeys.Contains($escOriginal)) {
    $hotkeys = $hotkeys.Replace($escOriginal, $escPatched)
    $needsPatch = $true
} elseif (!$hotkeys.Contains($escPatched)) {
    throw "The ESC hotkey block does not match the supported Exile UI version."
}

if ($hotkeys.Contains($openOriginal)) {
    $hotkeys = $hotkeys.Replace($openOriginal, $openPatched)
    $needsPatch = $true
} elseif (!$hotkeys.Contains($openPatched)) {
    throw "The radial-menu open block does not match the supported Exile UI version."
}

if (!$needsPatch) {
    Write-Output "The minimal ESC readiness patch is already applied. No files were changed."
    exit 0
}

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupRoot = Join-Path $ExileUiRoot "localization-backup\$patchVersion-$timestamp"
$backupPath = Join-Path $backupRoot "modules\hotkeys.ahk"
New-Item -ItemType Directory -Path (Split-Path -Parent $backupPath) -Force | Out-Null
Copy-Item -LiteralPath $hotkeysPath -Destination $backupPath

try {
    Write-Utf16 $hotkeysPath $hotkeys
} catch {
    Copy-Item -LiteralPath $backupPath -Destination $hotkeysPath -Force
    throw "Runtime patch failed and the original file was restored from: $backupRoot`n$($_.Exception.Message)"
}

Write-Output "Minimal ESC readiness patch applied successfully."
Write-Output "Original modules\hotkeys.ahk was backed up to: $backupRoot"
