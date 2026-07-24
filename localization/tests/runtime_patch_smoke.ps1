param(
    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [string]$PatchArchive = ""
)

$ErrorActionPreference = "Stop"
$tempBase = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$smokeRoot = Join-Path $tempBase ("Exile-UI-runtime-smoke-" + [guid]::NewGuid().ToString("N"))
$utf16 = New-Object System.Text.UnicodeEncoding($false, $true)

function Read-Normalized([string]$Path) {
    return [IO.File]::ReadAllText($Path).Replace("`r`n", "`n")
}

function Write-Utf16([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text.Replace("`n", "`r`n"), $utf16)
}

try {
    New-Item -ItemType Directory -Path (Join-Path $smokeRoot "modules") -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $ProjectRoot "Exile UI.ahk") -Destination $smokeRoot
    Copy-Item -LiteralPath (Join-Path $ProjectRoot "modules\settings menu.ahk") -Destination (Join-Path $smokeRoot "modules")
    Copy-Item -LiteralPath (Join-Path $ProjectRoot "modules\GUI.ahk") -Destination (Join-Path $smokeRoot "modules")

    if (![string]::IsNullOrWhiteSpace($PatchArchive)) {
        Expand-Archive -LiteralPath $PatchArchive -DestinationPath $smokeRoot
        $patchScript = Join-Path $smokeRoot "apply-runtime-patch.ps1"
        $restoreScript = Join-Path $smokeRoot "restore-runtime-patch.ps1"
    } else {
        $patchScript = Join-Path $ProjectRoot "localization\tools\apply_runtime_patch.ps1"
        $restoreScript = Join-Path $ProjectRoot "localization\tools\restore_runtime_patch.ps1"
    }
    $scriptText = [IO.File]::ReadAllText($patchScript)
    $matches = [regex]::Matches(
        $scriptText,
        "(?ms)^\`$(?<name>[A-Za-z]+(?:(?:Original)|(?:Patched))) = @'\r?\n(?<text>.*?)\r?\n'@$"
    )
    $blocks = @{}
    foreach ($match in $matches) {
        $blocks[$match.Groups["name"].Value] = $match.Groups["text"].Value.Replace("`r`n", "`n")
    }

    $files = @{
        "Exile UI.ahk" = @("startup")
        "modules\settings menu.ahk" = @("language", "layout")
        "modules\GUI.ahk" = @("radial", "progress", "macroLabel", "fontDimensions")
    }
    foreach ($relative in $files.Keys) {
        $path = Join-Path $smokeRoot $relative
        $text = Read-Normalized $path
        foreach ($name in $files[$relative]) {
            $patched = $blocks[$name + "Patched"]
            $original = $blocks[$name + "Original"]
            if ([string]::IsNullOrEmpty($patched) -or [string]::IsNullOrEmpty($original) -or !$text.Contains($patched)) {
                throw "Could not reconstruct the unpatched fixture for: $name"
            }
            $text = $text.Replace($patched, $original)
        }
        Write-Utf16 $path $text
    }

    $before = @{}
    foreach ($relative in $files.Keys) {
        $before[$relative] = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $smokeRoot $relative)).Hash
    }

    & $patchScript -ExileUiRoot $smokeRoot
    $backup = Get-ChildItem -LiteralPath (Join-Path $smokeRoot "localization-backup") -Directory |
        Sort-Object Name -Descending |
        Select-Object -First 1
    if ($null -eq $backup) {
        throw "Runtime patch did not create a backup."
    }

    & $restoreScript -ExileUiRoot $smokeRoot
    foreach ($relative in $files.Keys) {
        $after = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $smokeRoot $relative)).Hash
        if ($after -ne $before[$relative]) {
            throw "Restore hash mismatch: $relative"
        }
    }

    Write-Output "Runtime patch backup/restore smoke test passed."
} finally {
    $resolvedSmoke = [IO.Path]::GetFullPath($smokeRoot)
    if ($resolvedSmoke.StartsWith($tempBase, [StringComparison]::OrdinalIgnoreCase) -and
        (Test-Path -LiteralPath $resolvedSmoke)) {
        Remove-Item -LiteralPath $resolvedSmoke -Recurse -Force
    }
}
