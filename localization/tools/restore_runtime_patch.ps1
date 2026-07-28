param(
    [string]$ExileUiRoot = "",
    [string]$BackupPath = ""
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($ExileUiRoot)) {
    $rootCandidates = @($PSScriptRoot, (Join-Path $PSScriptRoot "..\.."))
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

if ([string]::IsNullOrWhiteSpace($BackupPath)) {
    $backupBase = Join-Path $ExileUiRoot "localization-backup"
    $latest = Get-ChildItem -LiteralPath $backupBase -Directory -Filter "v0.1.0-preview.6-*" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending |
        Select-Object -First 1
    if ($null -eq $latest) {
        throw "No preview.6 runtime-patch backup was found under: $backupBase"
    }
    $BackupPath = $latest.FullName
}
$BackupPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($BackupPath)

$relative = "modules\hotkeys.ahk"
$source = Join-Path $BackupPath $relative
if (!(Test-Path -LiteralPath $source)) {
    throw "Backup is incomplete; missing: $source"
}

Copy-Item -LiteralPath $source -Destination (Join-Path $ExileUiRoot $relative) -Force
Write-Output "Original modules\hotkeys.ahk restored from: $BackupPath"
