# Uninstall AGY Meme Preload Patch (兼容 app.asar 与旧版解包目录)
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Stop"

function Resolve-AntigravityDir {
    $candidates = @()
    if ($env:LOCALAPPDATA) {
        $candidates += (Join-Path $env:LOCALAPPDATA "Programs\antigravity")
    }
    $proc = Get-Process -Name "Antigravity" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($proc -and $proc.Path) {
        $candidates += (Split-Path -Parent $proc.Path)
    }
    foreach ($dir in ($candidates | Select-Object -Unique)) {
        if ($dir -and (Test-Path (Join-Path $dir "resources"))) {
            return $dir
        }
    }
    return $null
}

function Resolve-PluginFile([string]$fileName) {
    $local = Join-Path $PSScriptRoot $fileName
    if (Test-Path $local) { return $local }
    $global = Join-Path $HOME ".gemini\config\plugins\agy-meme\$fileName"
    if (Test-Path $global) { return $global }
    return $null
}

function Invoke-AsarPatcher([string]$appDir, [string]$patcherPath, [hashtable]$envMap) {
    $antigravityExe = Join-Path $appDir "Antigravity.exe"
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    if (Test-Path $antigravityExe) {
        $psi.FileName = $antigravityExe
        $psi.EnvironmentVariables["ELECTRON_RUN_AS_NODE"] = "1"
    } else {
        $psi.FileName = "node"
    }
    $psi.Arguments = "`"$patcherPath`""
    foreach ($kv in $envMap.GetEnumerator()) {
        $psi.EnvironmentVariables[$kv.Key] = $kv.Value
    }
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true

    $proc = [System.Diagnostics.Process]::Start($psi)
    $stdout = $proc.StandardOutput.ReadToEnd()
    $stderr = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    return [PSCustomObject]@{
        ExitCode = $proc.ExitCode
        Stdout = $stdout.Trim()
        Stderr = $stderr.Trim()
    }
}

$appDir = Resolve-AntigravityDir
if (-not $appDir) {
    Write-Warning "未检测到 Antigravity 安装目录。"
    exit 0
}

$resourcesDir = Join-Path $appDir "resources"
$legacyPreload = Join-Path $resourcesDir "app\dist\preload.js"
$legacyBackup = Join-Path $resourcesDir "app\dist\preload.js.backup_agymeme"
$asarPath = Join-Path $resourcesDir "app.asar"
$asarBackup = Join-Path $resourcesDir "app.asar.backup_agymeme"

$bannerMarker = "/* AGY Meme Composer Injector */"

if (Test-Path $legacyPreload) {
    $currentPreload = [System.IO.File]::ReadAllText($legacyPreload, [System.Text.Encoding]::UTF8)
    if ((Test-Path $legacyBackup) -and -not ([System.IO.File]::ReadAllText($legacyBackup, [System.Text.Encoding]::UTF8)).Contains($bannerMarker)) {
        Copy-Item -Path $legacyBackup -Destination $legacyPreload -Force
        Write-Host "✅ AGY Meme 输入框补丁已成功卸载并从备份恢复原始 preload.js。" -ForegroundColor Green
    } elseif ($currentPreload.Contains($bannerMarker)) {
        $cleanPreload = [System.Text.RegularExpressions.Regex]::Replace($currentPreload, "(?s)(?:\r?\n\r?\n)?/\* AGY Meme Composer Injector \*/.*$", "")
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($legacyPreload, $cleanPreload, $utf8NoBom)
        Write-Host "✅ AGY Meme 输入框补丁已从 preload.js 剥离卸载。" -ForegroundColor Green
    } else {
        Write-Host "ℹ️ 当前 preload.js 未包含 AGY Meme 补丁，无需卸载。" -ForegroundColor Gray
    }
    exit 0
}

if (Test-Path $asarPath) {
    $patcherPath = Resolve-PluginFile "asar_patcher.js"
    if (-not $patcherPath) {
        Write-Error "未找到 asar_patcher.js，无法对 app.asar 执行卸载。"
        exit 1
    }

    $res = Invoke-AsarPatcher $appDir $patcherPath @{
        AGYM_MODE = "unpatch"
        AGYM_ASAR = $asarPath
        AGYM_BACKUP = $asarBackup
    }
    if ($res.ExitCode -ne 0) {
        $msg = if ($res.Stderr) { $res.Stderr } else { $res.Stdout }
        Write-Error $msg
        exit $res.ExitCode
    }

    $info = ($res.Stdout -split "`r?`n" | Select-Object -Last 1) | ConvertFrom-Json
    if ($info.status -eq "already_clean") {
        Write-Host ("ℹ️ 当前 app.asar ({0}) 未包含 AGY Meme 补丁，无需卸载。" -f $info.version) -ForegroundColor Gray
    } elseif ($info.status -eq "restored_backup") {
        Write-Host ("✅ AGY Meme 补丁已卸载，并从原版备份恢复 app.asar ({0})！" -f $info.version) -ForegroundColor Green
    } else {
        Write-Host ("✅ AGY Meme 补丁已从 app.asar ({0}) 中剥离卸载！" -f $info.version) -ForegroundColor Green
    }
    exit 0
}

Write-Warning "未找到 Antigravity 的 app.asar 或 preload.js 备份文件。"
exit 0
