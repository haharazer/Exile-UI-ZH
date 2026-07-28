param(
    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [string]$PatchToolsRoot = "",
    [string]$PatchArchive = ""
)

$ErrorActionPreference = "Stop"
$tempBase = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$smokeRoot = Join-Path $tempBase ("Exile-UI-runtime-smoke-" + [guid]::NewGuid().ToString("N"))
if ([string]::IsNullOrWhiteSpace($PatchToolsRoot)) {
    $PatchToolsRoot = $ProjectRoot
}

try {
    New-Item -ItemType Directory -Path (Join-Path $smokeRoot "modules") -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $ProjectRoot "Exile UI.ahk") -Destination $smokeRoot
    Copy-Item -LiteralPath (Join-Path $ProjectRoot "modules\hotkeys.ahk") -Destination (Join-Path $smokeRoot "modules")

    if (![string]::IsNullOrWhiteSpace($PatchArchive)) {
        Expand-Archive -LiteralPath $PatchArchive -DestinationPath $smokeRoot
        $patchScript = Join-Path $smokeRoot "apply-runtime-patch.ps1"
        $restoreScript = Join-Path $smokeRoot "restore-runtime-patch.ps1"
    } else {
        $patchScript = Join-Path $PatchToolsRoot "localization\tools\apply_runtime_patch.ps1"
        $restoreScript = Join-Path $PatchToolsRoot "localization\tools\restore_runtime_patch.ps1"
    }

    $before = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $smokeRoot "modules\hotkeys.ahk")).Hash

    & $patchScript -ExileUiRoot $smokeRoot
    $patchedText = [IO.File]::ReadAllText((Join-Path $smokeRoot "modules\hotkeys.ahk"))
    if (!$patchedText.Contains("If !IsObject(vars) || !IsObject(settings)") -or
        !$patchedText.Contains("MouseHover()")) {
        throw "The minimal ESC guards were not applied."
    }

    & $patchScript -ExileUiRoot $smokeRoot
    $backups = @(Get-ChildItem -LiteralPath (Join-Path $smokeRoot "localization-backup") -Directory)
    if ($backups.Count -ne 1) {
        throw "Idempotency check failed: expected one backup, found $($backups.Count)."
    }

    & $restoreScript -ExileUiRoot $smokeRoot
    $after = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $smokeRoot "modules\hotkeys.ahk")).Hash
    if ($after -ne $before) {
        throw "Restore hash mismatch: modules\hotkeys.ahk"
    }

    Write-Output "Minimal runtime patch backup/idempotency/restore smoke test passed."
} finally {
    $resolvedSmoke = [IO.Path]::GetFullPath($smokeRoot)
    if ($resolvedSmoke.StartsWith($tempBase, [StringComparison]::OrdinalIgnoreCase) -and
        (Test-Path -LiteralPath $resolvedSmoke)) {
        Remove-Item -LiteralPath $resolvedSmoke -Recurse -Force
    }
}
